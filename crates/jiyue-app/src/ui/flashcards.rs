//! Flashcards with SM-2 Spaced Repetition (Noteriv parity):
//! Extracts `Q:`/`A:` pairs, `Front :: Back` single-line cards, and `{{cloze}}` deletions from
//! the active note or the entire vault. Scheduling state is stored in `<vault>/.opal/flashcards.json`.

use std::collections::HashMap;
use std::fs;
use std::path::Path;
use std::time::{SystemTime, UNIX_EPOCH};

use gpui::{AnyElement, Context, FontWeight, MouseButton, SharedString, div, prelude::*, px};
use serde::{Deserialize, Serialize};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button, segmented};

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum CardKind {
    Qa,
    Cloze,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Flashcard {
    pub id: String,
    pub note_path: String,
    pub note_title: String,
    pub front: String,
    pub back: String,
    pub kind: CardKind,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct Sm2Progress {
    pub ease_factor: f64,
    pub interval_days: u32,
    pub repetitions: u32,
    pub due_epoch_day: u64,
}

impl Default for Sm2Progress {
    fn default() -> Self {
        Self {
            ease_factor: 2.5,
            interval_days: 0,
            repetitions: 0,
            due_epoch_day: 0,
        }
    }
}

pub fn today_epoch_day() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs() / 86_400)
        .unwrap_or(0)
}

/// Applies one SM-2 review grade (`1` = Again, `2` = Hard, `3` = OK, `4` = Good, `5` = Easy).
pub fn sm2_review(prev: &Sm2Progress, grade: u8, today: u64) -> Sm2Progress {
    let q = grade.clamp(1, 5) as f64;
    let mut ease = prev.ease_factor + (0.1 - (5.0 - q) * (0.08 + (5.0 - q) * 0.02));
    if ease < 1.3 {
        ease = 1.3;
    }

    let (reps, interval) = if grade < 3 {
        (0, 1)
    } else if prev.repetitions == 0 {
        (1, 1)
    } else if prev.repetitions == 1 {
        (2, 6)
    } else {
        let bonus = match grade {
            5 => 1.3,
            3 => 0.85,
            _ => 1.0,
        };
        let next_days = ((prev.interval_days.max(1) as f64) * ease * bonus).round() as u32;
        (prev.repetitions + 1, next_days.max(1))
    };

    Sm2Progress {
        ease_factor: ease,
        interval_days: interval,
        repetitions: reps,
        due_epoch_day: today + interval as u64,
    }
}

/// Extracts flashcards from a Markdown note body.
pub fn extract_cards(note_path: &str, note_title: &str, markdown: &str) -> Vec<Flashcard> {
    let mut cards = Vec::new();
    let lines: Vec<&str> = markdown.lines().collect();
    let mut in_fence = false;
    let mut i = 0;

    while i < lines.len() {
        let line = lines[i].trim();
        if line.starts_with("```") || line.starts_with("~~~") {
            in_fence = !in_fence;
            i += 1;
            continue;
        }
        if in_fence {
            i += 1;
            continue;
        }

        // Q: ... / A: ...
        if let Some(q) = line.strip_prefix("Q:").or_else(|| line.strip_prefix("q:")) {
            let q = q.trim();
            if !q.is_empty() && i + 1 < lines.len() {
                let next = lines[i + 1].trim();
                if let Some(a) = next.strip_prefix("A:").or_else(|| next.strip_prefix("a:")) {
                    let a = a.trim();
                    if !a.is_empty() {
                        cards.push(Flashcard {
                            id: format!("{note_path}:qa:{q}"),
                            note_path: note_path.to_string(),
                            note_title: note_title.to_string(),
                            front: q.to_string(),
                            back: a.to_string(),
                            kind: CardKind::Qa,
                        });
                        i += 2;
                        continue;
                    }
                }
            }
        }

        // Front :: Back
        if let Some((front, back)) = line.split_once("::") {
            let f = front.trim();
            let b = back.trim();
            if !f.is_empty() && !b.is_empty() && !f.contains("http") {
                cards.push(Flashcard {
                    id: format!("{note_path}:sep:{f}"),
                    note_path: note_path.to_string(),
                    note_title: note_title.to_string(),
                    front: f.to_string(),
                    back: b.to_string(),
                    kind: CardKind::Qa,
                });
                i += 1;
                continue;
            }
        }

        // {{cloze}} deletion
        if let Some(open) = line.find("{{")
            && let Some(rel_close) = line[open + 2..].find("}}")
        {
            let answer = line[open + 2..open + 2 + rel_close].trim();
            if !answer.is_empty() {
                let prompt = format!(
                    "{}[...]{}",
                    &line[..open],
                    &line[open + 2 + rel_close + 2..]
                );
                cards.push(Flashcard {
                    id: format!("{note_path}:cloze:{answer}:{open}"),
                    note_path: note_path.to_string(),
                    note_title: note_title.to_string(),
                    front: prompt,
                    back: answer.to_string(),
                    kind: CardKind::Cloze,
                });
            }
        }

        i += 1;
    }

    cards
}

pub fn load_progress(vault_root: &Path) -> HashMap<String, Sm2Progress> {
    let path = vault_root.join(".opal").join("flashcards.json");
    fs::read_to_string(path)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

pub fn save_progress(vault_root: &Path, map: &HashMap<String, Sm2Progress>) {
    let dir = vault_root.join(".opal");
    let _ = fs::create_dir_all(&dir);
    if let Ok(json) = serde_json::to_string_pretty(map) {
        let _ = fs::write(dir.join("flashcards.json"), json);
    }
}

#[derive(Clone, Debug, Default)]
pub struct FlashcardsState {
    pub open: bool,
    /// `0` = current note, `1` = entire vault.
    pub scope: usize,
    pub queue: Vec<Flashcard>,
    pub total_found: usize,
    pub index: usize,
    pub revealed: bool,
    pub reviewed_today: usize,
    pub progress: HashMap<String, Sm2Progress>,
}

impl FlashcardsState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_flashcards(app: &mut RustdianApp, scope: usize, cx: &mut Context<RustdianApp>) {
    let today = today_epoch_day();
    let progress = load_progress(&app.vault.root_dir);
    let mut all_cards = Vec::new();

    if scope == 0
        && let Some(active) = app.vault.active_note()
    {
        all_cards.extend(extract_cards(&active.path, &active.title, active.content()));
    } else {
        for note in &app.vault.notes {
            all_cards.extend(extract_cards(&note.path, &note.title, note.content()));
        }
    }

    let total_found = all_cards.len();
    let queue: Vec<Flashcard> = all_cards
        .into_iter()
        .filter(|c| progress.get(&c.id).map(|p| p.due_epoch_day).unwrap_or(0) <= today)
        .collect();

    app.flashcards = FlashcardsState {
        open: true,
        scope,
        queue,
        total_found,
        index: 0,
        revealed: false,
        reviewed_today: 0,
        progress,
    };
    cx.notify();
}

pub fn grade_current(app: &mut RustdianApp, grade: u8, cx: &mut Context<RustdianApp>) {
    let Some(card) = app.flashcards.queue.get(app.flashcards.index).cloned() else {
        return;
    };
    let prev = app
        .flashcards
        .progress
        .get(&card.id)
        .cloned()
        .unwrap_or_default();
    let next = sm2_review(&prev, grade, today_epoch_day());
    app.flashcards.progress.insert(card.id, next);
    save_progress(&app.vault.root_dir, &app.flashcards.progress);
    app.flashcards.index += 1;
    app.flashcards.revealed = false;
    app.flashcards.reviewed_today += 1;
    if app.flashcards.index >= app.flashcards.queue.len() {
        app.toast(
            ToastKind::Success,
            crate::i18n::tr(
                "¡Sesión de tarjetas completada!",
                "Flashcard review complete!",
            ),
        );
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let st = &app.flashcards;
    let remaining = st.queue.len().saturating_sub(st.index);

    let header = div()
        .flex()
        .items_center()
        .justify_between()
        .px(px(20.0))
        .py(px(14.0))
        .border_b_1()
        .border_color(t.border_subtle)
        .bg(t.panel)
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(10.0))
                .child(icon("sparkles", 18.0, t.ac))
                .child(
                    div()
                        .text_size(px(16.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Tarjetas (SM-2)", "Flashcards (SM-2)")),
                ),
        )
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(10.0))
                .child(segmented(
                    &t,
                    &[
                        tr("Nota actual", "Current Note"),
                        tr("Toda la bóveda", "Entire Vault"),
                    ],
                    st.scope,
                    std::rc::Rc::new(cx.listener(|this, &idx, _, cx| {
                        open_flashcards(this, idx, cx);
                    })),
                ))
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        this.flashcards.close();
                        cx.notify();
                    }),
                )),
        );

    let body: AnyElement = if let Some(card) = st.queue.get(st.index) {
        let mut card_box = div()
            .w(px(620.0))
            .p(px(28.0))
            .rounded(px(12.0))
            .bg(t.surface)
            .border_1()
            .border_color(t.border_subtle)
            .flex()
            .flex_col()
            .gap(px(16.0))
            .child(
                div()
                    .flex()
                    .items_center()
                    .justify_between()
                    .text_size(px(12.0))
                    .text_color(t.tx3)
                    .child(SharedString::from(format!(
                        "{} · {}",
                        card.note_title,
                        if card.kind == CardKind::Cloze {
                            "Cloze"
                        } else {
                            "Q/A"
                        }
                    )))
                    .child(SharedString::from(format!(
                        "{}: {remaining}",
                        tr("Pendientes", "Due")
                    ))),
            )
            .child(
                div()
                    .text_size(px(20.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(t.tx)
                    .child(SharedString::from(card.front.clone())),
            );

        if st.revealed {
            card_box = card_box
                .child(div().h(px(1.0)).bg(t.border_subtle))
                .child(
                    div()
                        .text_size(px(17.0))
                        .text_color(t.ac)
                        .child(SharedString::from(card.back.clone())),
                )
                .child(
                    div()
                        .flex()
                        .items_center()
                        .justify_center()
                        .gap(px(8.0))
                        .pt(px(8.0))
                        .child(button(
                            &t,
                            tr("Otra vez", "Again"),
                            ButtonKind::Secondary,
                            None,
                            cx.listener(|this, _, _, cx| grade_current(this, 1, cx)),
                        ))
                        .child(button(
                            &t,
                            tr("Difícil", "Hard"),
                            ButtonKind::Secondary,
                            None,
                            cx.listener(|this, _, _, cx| grade_current(this, 2, cx)),
                        ))
                        .child(button(
                            &t,
                            "OK",
                            ButtonKind::Secondary,
                            None,
                            cx.listener(|this, _, _, cx| grade_current(this, 3, cx)),
                        ))
                        .child(button(
                            &t,
                            tr("Bien", "Good"),
                            ButtonKind::Primary,
                            None,
                            cx.listener(|this, _, _, cx| grade_current(this, 4, cx)),
                        ))
                        .child(button(
                            &t,
                            tr("Fácil", "Easy"),
                            ButtonKind::Secondary,
                            None,
                            cx.listener(|this, _, _, cx| grade_current(this, 5, cx)),
                        )),
                );
        } else {
            card_box = card_box.child(div().flex().justify_center().pt(px(8.0)).child(button(
                &t,
                tr("Mostrar respuesta (Espacio)", "Show Answer (Space)"),
                ButtonKind::Primary,
                Some("eye"),
                cx.listener(|this, _, _, cx| {
                    this.flashcards.revealed = true;
                    cx.notify();
                }),
            )));
        }

        div()
            .flex_1()
            .flex()
            .items_center()
            .justify_center()
            .p(px(24.0))
            .child(card_box)
            .into_any_element()
    } else {
        div()
            .flex_1()
            .flex()
            .flex_col()
            .items_center()
            .justify_center()
            .gap(px(12.0))
            .p(px(24.0))
            .child(icon("check", 32.0, t.ac))
            .child(
                div()
                    .text_size(px(18.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(t.tx)
                    .child(if st.total_found == 0 {
                        tr(
                            "No hay tarjetas en este ámbito",
                            "No flashcards found in this scope",
                        )
                    } else {
                        tr(
                            "¡Al día! No quedan tarjetas pendientes",
                            "All caught up! No cards due",
                        )
                    }),
            )
            .child(div().text_size(px(13.0)).text_color(t.tx3).child(tr(
                "Usa pares «Q: / A:», «Pregunta :: Respuesta» o «{{hueco}}» en tus notas.",
                "Use \"Q: / A:\" pairs, \"Front :: Back\", or \"{{cloze}}\" in your notes.",
            )))
            .into_any_element()
    };

    div()
        .id("flashcards_overlay")
        .absolute()
        .inset_0()
        .bg(t.canvas)
        .flex()
        .flex_col()
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(header)
        .child(body)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn extracts_qa_sep_and_cloze() {
        let md = "Q: Capital of France?\nA: Paris\n\nRust :: Systems language\nThe sky is {{blue}} today.\n```\nQ: ignored\nA: ignored\n```\n";
        let cards = extract_cards("test.md", "Test", md);
        assert_eq!(cards.len(), 3);
        assert_eq!(cards[0].front, "Capital of France?");
        assert_eq!(cards[0].back, "Paris");
        assert_eq!(cards[1].front, "Rust");
        assert_eq!(cards[1].back, "Systems language");
        assert_eq!(cards[2].kind, CardKind::Cloze);
        assert_eq!(cards[2].back, "blue");
        assert!(cards[2].front.contains("[...]"));
    }

    #[test]
    fn sm2_progresses_and_resets_on_again() {
        let p0 = Sm2Progress::default();
        let p1 = sm2_review(&p0, 4, 100);
        assert_eq!(p1.repetitions, 1);
        assert_eq!(p1.interval_days, 1);
        assert_eq!(p1.due_epoch_day, 101);

        let p2 = sm2_review(&p1, 4, 101);
        assert_eq!(p2.repetitions, 2);
        assert_eq!(p2.interval_days, 6);

        let p3 = sm2_review(&p2, 1, 107);
        assert_eq!(p3.repetitions, 0);
        assert_eq!(p3.interval_days, 1);
    }
}
