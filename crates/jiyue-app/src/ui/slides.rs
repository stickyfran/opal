//! Slide Presentation Mode (Noteriv parity): splits the active Markdown note on standalone
//! `---` horizontal rules (outside YAML frontmatter and fenced code blocks) and renders a clean
//! full-window presentation overlay with keyboard and button navigation.

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, Rgba, SharedString, div,
    prelude::*, px,
};

use crate::RustdianApp;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};
use jiyue_md::frontmatter;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Slide {
    pub title: Option<String>,
    pub lines: Vec<String>,
    pub notes: Option<String>,
}

/// Active presentation state held on `RustdianApp`.
#[derive(Clone, Debug, Default)]
pub struct PresentationState {
    pub open: bool,
    pub note_title: String,
    pub slides: Vec<Slide>,
    pub index: usize,
    pub show_notes: bool,
}

impl PresentationState {
    pub fn start(&mut self, note_title: String, markdown: &str) {
        self.note_title = note_title;
        self.slides = split_slides(markdown);
        self.index = 0;
        self.show_notes = false;
        self.open = true;
    }

    pub fn close(&mut self) {
        self.open = false;
    }

    pub fn toggle_notes(&mut self) {
        self.show_notes = !self.show_notes;
    }

    pub fn jump_to(&mut self, idx: usize) {
        if idx < self.slides.len() {
            self.index = idx;
        }
    }

    pub fn next(&mut self) {
        if !self.slides.is_empty() && self.index + 1 < self.slides.len() {
            self.index += 1;
        }
    }

    pub fn prev(&mut self) {
        if self.index > 0 {
            self.index -= 1;
        }
    }
}

/// Splits Markdown into presentation slides using standalone `---` lines outside fenced code
/// blocks. Strips YAML frontmatter first.
pub fn split_slides(markdown: &str) -> Vec<Slide> {
    let (_, body_start) = frontmatter::split(markdown);
    let body = &markdown[body_start..];
    let mut chunks: Vec<Vec<String>> = vec![Vec::new()];
    let mut in_fence = false;

    for raw in body.lines() {
        let trimmed = raw.trim();
        if trimmed.starts_with("```") || trimmed.starts_with("~~~") {
            in_fence = !in_fence;
            if let Some(cur) = chunks.last_mut() {
                cur.push(raw.to_string());
            }
            continue;
        }
        if !in_fence && trimmed == "---" {
            chunks.push(Vec::new());
            continue;
        }
        if let Some(cur) = chunks.last_mut() {
            cur.push(raw.to_string());
        }
    }

    let mut slides: Vec<Slide> = Vec::new();
    for chunk in chunks {
        let non_empty: Vec<String> = chunk
            .into_iter()
            .skip_while(|l| l.trim().is_empty())
            .collect();
        let mut end = non_empty.len();
        while end > 0 && non_empty[end - 1].trim().is_empty() {
            end -= 1;
        }
        let lines = non_empty[..end].to_vec();
        if lines.is_empty() {
            continue;
        }
        let mut body_only = Vec::new();
        let mut note_lines = Vec::new();
        for l in lines {
            let trimmed = l.trim();
            if let Some(n) = trimmed
                .strip_prefix("Note:")
                .or_else(|| trimmed.strip_prefix("note:"))
            {
                note_lines.push(n.trim().to_string());
            } else if let Some(inner) = trimmed
                .strip_prefix("<!-- notes:")
                .or_else(|| trimmed.strip_prefix("<!-- note:"))
                .and_then(|r| r.strip_suffix("-->"))
            {
                note_lines.push(inner.trim().to_string());
            } else {
                body_only.push(l);
            }
        }
        let notes = if note_lines.is_empty() {
            None
        } else {
            Some(note_lines.join("\n"))
        };

        let (title, body_lines) = if let Some(h) = body_only
            .first()
            .and_then(|s| s.trim_start().strip_prefix('#'))
        {
            let h = h.trim_start_matches('#').trim();
            if !h.is_empty() {
                (Some(h.to_string()), body_only[1..].to_vec())
            } else {
                (None, body_only)
            }
        } else {
            (None, body_only)
        };
        slides.push(Slide {
            title,
            lines: body_lines,
            notes,
        });
    }

    if slides.is_empty() {
        slides.push(Slide {
            title: Some(crate::i18n::trs("Diapositiva vacía", "Empty Slide")),
            lines: Vec::new(),
            notes: None,
        });
    }
    slides
}

/// Renders the full-window slide presentation overlay.
pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    let t = app.theme;
    let state = &app.presentation;
    let total = state.slides.len().max(1);
    let idx = state.index.min(total - 1);
    let slide = &state.slides[idx];
    let progress = (idx + 1) as f32 / total as f32;

    let mut content = div()
        .flex()
        .flex_col()
        .justify_center()
        .items_start()
        .gap(px(14.0))
        .w_full()
        .max_w(px(860.0))
        .px(px(48.0))
        .py(px(36.0));

    if let Some(title) = &slide.title {
        content = content.child(
            div()
                .text_size(px(36.0))
                .font_weight(FontWeight::BOLD)
                .text_color(t.tx)
                .child(SharedString::from(title.clone())),
        );
    }

    for line in &slide.lines {
        let tr = line.trim();
        if tr.is_empty() {
            content = content.child(div().h(px(6.0)));
            continue;
        }
        if let Some(h) = tr.strip_prefix("## ") {
            content = content.child(
                div()
                    .text_size(px(26.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(t.tx)
                    .child(SharedString::from(h.to_string())),
            );
        } else if let Some(b) = tr
            .strip_prefix("- ")
            .or_else(|| tr.strip_prefix("* "))
            .or_else(|| tr.strip_prefix("+ "))
        {
            content = content.child(
                div()
                    .flex()
                    .items_start()
                    .gap(px(10.0))
                    .text_size(px(21.0))
                    .text_color(t.tx2)
                    .child(div().text_color(t.ac).child("•"))
                    .child(SharedString::from(b.to_string())),
            );
        } else if let Some(q) = tr.strip_prefix("> ") {
            content = content.child(
                div()
                    .pl(px(16.0))
                    .border_l_2()
                    .border_color(t.ac)
                    .text_size(px(20.0))
                    .italic()
                    .text_color(t.tx2)
                    .child(SharedString::from(q.to_string())),
            );
        } else {
            content = content.child(
                div()
                    .text_size(px(21.0))
                    .line_height(px(32.0))
                    .text_color(t.tx2)
                    .child(SharedString::from(line.clone())),
            );
        }
    }

    let prev_btn = button(
        &t,
        crate::i18n::tr("Anterior", "Previous"),
        ButtonKind::Secondary,
        Some("chevron-left"),
        cx.listener(|this, _: &MouseDownEvent, _, cx| {
            this.presentation.prev();
            cx.notify();
        }),
    );
    let next_btn = button(
        &t,
        crate::i18n::tr("Siguiente", "Next"),
        ButtonKind::Primary,
        Some("chevron-right"),
        cx.listener(|this, _: &MouseDownEvent, _, cx| {
            this.presentation.next();
            cx.notify();
        }),
    );
    let close_btn = button(
        &t,
        crate::i18n::tr("Salir (Esc)", "Exit (Esc)"),
        ButtonKind::Ghost,
        Some("x"),
        cx.listener(|this, _: &MouseDownEvent, _, cx| {
            this.presentation.close();
            cx.notify();
        }),
    );

    let bg = Rgba { a: 0.98, ..t.sheet };

    div()
        .id("slide_presentation")
        .absolute()
        .inset_0()
        .flex()
        .flex_col()
        .justify_between()
        .bg(bg)
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(
            div()
                .flex()
                .items_center()
                .justify_between()
                .px(px(24.0))
                .py(px(14.0))
                .border_b_1()
                .border_color(t.line)
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(px(8.0))
                        .text_size(px(13.0))
                        .text_color(t.tx2)
                        .child(icon("eye", 15.0, t.ac))
                        .child(SharedString::from(state.note_title.clone())),
                )
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(px(8.0))
                        .child(button(
                            &t,
                            crate::i18n::tr("Notas (N)", "Notes (N)"),
                            if state.show_notes {
                                ButtonKind::Secondary
                            } else {
                                ButtonKind::Ghost
                            },
                            Some("file-text"),
                            cx.listener(|this, _: &MouseDownEvent, _, cx| {
                                this.presentation.toggle_notes();
                                cx.notify();
                            }),
                        ))
                        .child(close_btn),
                ),
        )
        .child(
            div()
                .flex_1()
                .flex()
                .items_center()
                .justify_center()
                .overflow_hidden()
                .child(content),
        )
        .when(state.show_notes, |root| {
            let note_text = slide.notes.clone().unwrap_or_else(|| {
                crate::i18n::trs(
                    "Sin notas del orador para esta diapositiva.",
                    "No speaker notes for this slide.",
                )
            });
            root.child(
                div()
                    .w_full()
                    .px(px(28.0))
                    .py(px(14.0))
                    .bg(t.panel)
                    .border_t_1()
                    .border_color(t.line)
                    .text_size(px(14.0))
                    .text_color(t.tx2)
                    .child(SharedString::from(note_text)),
            )
        })
        .child(
            div()
                .flex()
                .flex_col()
                .w_full()
                .child(
                    div()
                        .w_full()
                        .h(px(3.0))
                        .bg(t.line)
                        .child(div().h_full().w(gpui::relative(progress)).bg(t.ac)),
                )
                .child(
                    div()
                        .flex()
                        .items_center()
                        .justify_between()
                        .px(px(24.0))
                        .py(px(12.0))
                        .child(
                            div()
                                .flex()
                                .items_center()
                                .gap(px(6.0))
                                .child(
                                    div()
                                        .text_size(px(13.0))
                                        .text_color(t.tx3)
                                        .mr(px(8.0))
                                        .child(SharedString::from(format!(
                                            "{} / {}",
                                            idx + 1,
                                            total
                                        ))),
                                )
                                .children((0..total.min(16)).map(|si| {
                                    div()
                                        .id(("slide_pill", si))
                                        .cursor_pointer()
                                        .w(px(22.0))
                                        .h(px(22.0))
                                        .rounded(px(4.0))
                                        .flex()
                                        .items_center()
                                        .justify_center()
                                        .text_size(px(11.0))
                                        .bg(if si == idx { t.ac } else { t.raised })
                                        .text_color(if si == idx { t.ac_on } else { t.tx2 })
                                        .child(SharedString::from((si + 1).to_string()))
                                        .on_mouse_down(
                                            MouseButton::Left,
                                            cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                                this.presentation.jump_to(si);
                                                cx.notify();
                                            }),
                                        )
                                })),
                        )
                        .child(
                            div()
                                .flex()
                                .items_center()
                                .gap(px(8.0))
                                .child(prev_btn)
                                .child(next_btn),
                        ),
                ),
        )
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splits_slides_ignoring_frontmatter_and_fences() {
        let md = "---\ntitle: Demo\n---\n# Slide One\nHello\n---\n# Slide Two\n```\n---\n```\nDone";
        let slides = split_slides(md);
        assert_eq!(slides.len(), 2);
        assert_eq!(slides[0].title.as_deref(), Some("Slide One"));
        assert_eq!(slides[0].lines, vec!["Hello".to_string()]);
        assert_eq!(slides[1].title.as_deref(), Some("Slide Two"));
        assert!(slides[1].lines.iter().any(|l| l == "---"));
    }
}
