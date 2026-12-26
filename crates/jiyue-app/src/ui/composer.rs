//! Note Composer (Noteriv parity):
//! - Split the active note into one note per heading (`H1` / `H2` / `H3`), optionally replacing
//!   the sections with `[[wikilink]]` references.
//! - Merge selected notes from the vault into the active note separated by `---`, optionally
//!   moving merged source notes to `.opal/trash/`.

use std::fs;
use std::path::Path;

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, SharedString, div, prelude::*, px,
};
use jiyue_md::frontmatter;

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::trash_ui;
use crate::ui::widgets::controls::{ButtonKind, button, segmented};

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SplitSection {
    pub title: String,
    pub body: String,
}

/// Splits Markdown by a target heading level (e.g. `2` for `## `).
pub fn split_by_heading(markdown: &str, level: usize) -> (String, Vec<SplitSection>) {
    let prefix = format!("{} ", "#".repeat(level.clamp(1, 6)));
    let normalized = markdown.replace("\r\n", "\n");
    let (_, body_start) = frontmatter::split(&normalized);
    let fm = &normalized[..body_start];
    let body = &normalized[body_start..];

    let mut intro = Vec::new();
    let mut sections: Vec<SplitSection> = Vec::new();
    let mut in_fence = false;

    for line in body.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with("```") || trimmed.starts_with("~~~") {
            in_fence = !in_fence;
        }
        if !in_fence && let Some(h) = line.strip_prefix(&prefix) {
            sections.push(SplitSection {
                title: h.trim().to_string(),
                body: String::new(),
            });
            continue;
        }
        if let Some(sec) = sections.last_mut() {
            sec.body.push_str(line);
            sec.body.push('\n');
        } else {
            intro.push(line);
        }
    }

    let mut preamble = fm.to_string();
    let intro_text = intro.join("\n");
    if !intro_text.trim().is_empty() {
        preamble.push_str(intro_text.trim_end());
        preamble.push('\n');
    }

    for sec in &mut sections {
        sec.body = sec.body.trim().to_string();
    }
    (preamble, sections)
}

/// Merges several Markdown bodies with `---` separators.
pub fn merge_bodies(base: &str, extras: &[(&str, &str)]) -> String {
    let mut out = base.trim_end().to_string();
    for (title, body) in extras {
        if !out.is_empty() {
            out.push_str("\n\n---\n\n");
        }
        let cleaned = body.trim();
        if !cleaned.starts_with('#') && !title.is_empty() {
            out.push_str("# ");
            out.push_str(title);
            out.push_str("\n\n");
        }
        out.push_str(cleaned);
    }
    out.push('\n');
    out
}

fn sanitize_filename(title: &str) -> String {
    let cleaned: String = title
        .chars()
        .map(|c| match c {
            '<' | '>' | ':' | '"' | '/' | '\\' | '|' | '?' | '*' => '-',
            _ => c,
        })
        .collect();
    let trimmed = cleaned.trim().trim_matches('.');
    if trimmed.is_empty() {
        "Section".to_string()
    } else {
        trimmed.to_string()
    }
}

#[derive(Clone, Debug, Default)]
pub struct ComposerState {
    pub open: bool,
    /// `0` = Split by Heading, `1` = Merge Notes.
    pub tab: usize,
    pub split_level: usize,
    pub replace_with_links: bool,
    pub trash_merged_sources: bool,
    pub selected_merge_paths: Vec<String>,
}

impl ComposerState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_composer(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    if app.active_path().is_none() {
        app.toast(
            ToastKind::Info,
            crate::i18n::tr(
                "Abre una nota para combinar o dividir",
                "Open a note to merge or split",
            ),
        );
        return;
    }
    app.composer = ComposerState {
        open: true,
        tab: 0,
        split_level: 2,
        replace_with_links: true,
        trash_merged_sources: false,
        selected_merge_paths: Vec::new(),
    };
    cx.notify();
}

pub fn run_split(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let Some(path) = app.active_path().map(str::to_string) else {
        return;
    };
    let text = app
        .editor_for(&path)
        .map(|e| e.read(cx).text())
        .or_else(|| {
            app.vault
                .notes
                .iter()
                .find(|n| n.path == path)
                .map(|n| n.content().to_string())
        })
        .unwrap_or_default();

    let (preamble, sections) = split_by_heading(&text, app.composer.split_level);
    if sections.is_empty() {
        app.toast(
            ToastKind::Warn,
            crate::i18n::tr(
                "No se encontraron encabezados de ese nivel",
                "No headings of that level found",
            ),
        );
        return;
    }

    let parent_dir = Path::new(&path)
        .parent()
        .map(|p| app.vault.root_dir.join(p))
        .unwrap_or_else(|| app.vault.root_dir.clone());
    let _ = fs::create_dir_all(&parent_dir);

    let mut links = Vec::new();
    let mut created = 0usize;
    for sec in &sections {
        let safe = sanitize_filename(&sec.title);
        let dest = parent_dir.join(format!("{safe}.md"));
        let note_content = format!("# {}\n\n{}\n", sec.title, sec.body);
        if fs::write(&dest, note_content).is_ok() {
            created += 1;
            links.push(format!("- [[{safe}]]"));
        }
    }

    if app.composer.replace_with_links && created > 0 {
        let replacement = if preamble.is_empty() {
            format!("{}\n", links.join("\n"))
        } else {
            format!("{preamble}\n{}\n", links.join("\n"))
        };
        let full = app.vault.root_dir.join(&path);
        let _ = fs::write(&full, &replacement);
        if let Some(editor) = app.editor_for(&path) {
            editor.update(cx, |ed, cx| ed.set_text(&replacement, cx));
        }
        if let Some(note) = app.vault.notes.iter_mut().find(|n| n.path == path) {
            note.set_content(&replacement);
        }
    }

    app.vault.reload_from_disk(&[], &[]);
    app.composer.close();
    app.toast(
        ToastKind::Success,
        format!(
            "{created} {}",
            crate::i18n::tr("notas creadas", "notes created")
        ),
    );
    cx.notify();
}

pub fn run_merge(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let Some(active_path) = app.active_path().map(str::to_string) else {
        return;
    };
    let selected = app.composer.selected_merge_paths.clone();
    if selected.is_empty() {
        app.toast(
            ToastKind::Info,
            crate::i18n::tr(
                "Selecciona al menos una nota para combinar",
                "Select at least one note to merge",
            ),
        );
        return;
    }

    let base_text = app
        .editor_for(&active_path)
        .map(|e| e.read(cx).text())
        .or_else(|| {
            app.vault
                .notes
                .iter()
                .find(|n| n.path == active_path)
                .map(|n| n.content().to_string())
        })
        .unwrap_or_default();

    let mut owned_extras: Vec<(String, String)> = Vec::new();
    for p in &selected {
        if let Some(note) = app.vault.notes.iter().find(|n| n.path == *p) {
            owned_extras.push((note.title.clone(), note.content().to_string()));
        }
    }
    let refs: Vec<(&str, &str)> = owned_extras
        .iter()
        .map(|(t, b)| (t.as_str(), b.as_str()))
        .collect();
    let merged = merge_bodies(&base_text, &refs);

    let full = app.vault.root_dir.join(&active_path);
    if fs::write(&full, &merged).is_ok() {
        if let Some(editor) = app.editor_for(&active_path) {
            editor.update(cx, |ed, cx| ed.set_text(&merged, cx));
        }
        if let Some(note) = app.vault.notes.iter_mut().find(|n| n.path == active_path) {
            note.set_content(&merged);
        }
        if app.composer.trash_merged_sources {
            for p in &selected {
                let _ = trash_ui::move_to_trash(&app.vault.root_dir, p);
            }
            app.vault.reload_from_disk(&[], &[]);
        }
        app.composer.close();
        app.toast(
            ToastKind::Success,
            format!(
                "{} {}",
                selected.len(),
                crate::i18n::tr("notas combinadas", "notes merged")
            ),
        );
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let st = &app.composer;
    let active_path = app.active_path().unwrap_or("");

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
                .child(icon("file-plus", 18.0, t.ac))
                .child(
                    div()
                        .text_size(px(16.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Compositor de notas", "Note Composer")),
                ),
        )
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(10.0))
                .child(segmented(
                    &t,
                    &[tr("Dividir", "Split"), tr("Combinar", "Merge")],
                    st.tab,
                    std::rc::Rc::new(cx.listener(|this, &idx, _, cx| {
                        this.composer.tab = idx;
                        cx.notify();
                    })),
                ))
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        this.composer.close();
                        cx.notify();
                    }),
                )),
        );

    let body: AnyElement = if st.tab == 0 {
        div()
            .flex_1()
            .p(px(24.0))
            .flex()
            .flex_col()
            .gap(px(16.0))
            .child(div().text_size(px(14.0)).text_color(t.tx2).child(tr(
                "Divide la nota activa en varias notas usando encabezados de nivel seleccionado.",
                "Split the active note into separate notes using headings of the selected level.",
            )))
            .child(div().flex().items_center().gap(px(10.0)).child(segmented(
                &t,
                &["H1", "H2", "H3"],
                st.split_level.saturating_sub(1).min(2),
                std::rc::Rc::new(cx.listener(|this, &idx, _, cx| {
                    this.composer.split_level = idx + 1;
                    cx.notify();
                })),
            )))
            .child(
                div()
                    .id("comp_replace_links")
                    .cursor_pointer()
                    .flex()
                    .items_center()
                    .gap(px(8.0))
                    .child(icon(
                        if st.replace_with_links {
                            "checkbox"
                        } else {
                            "square"
                        },
                        16.0,
                        if st.replace_with_links { t.ac } else { t.tx3 },
                    ))
                    .child(div().text_size(px(13.0)).text_color(t.tx).child(tr(
                        "Reemplazar secciones con enlaces [[wikilink]]",
                        "Replace sections with [[wikilink]] references",
                    )))
                    .on_mouse_down(
                        MouseButton::Left,
                        cx.listener(|this, _: &MouseDownEvent, _, cx| {
                            this.composer.replace_with_links = !this.composer.replace_with_links;
                            cx.notify();
                        }),
                    ),
            )
            .child(div().flex().child(button(
                &t,
                tr("Dividir nota ahora", "Split Note Now"),
                ButtonKind::Primary,
                Some("layout-columns"),
                cx.listener(|this, _, _, cx| run_split(this, cx)),
            )))
            .into_any_element()
    } else {
        let mut list = div()
            .id("comp_merge_scroll")
            .flex_1()
            .min_h_0()
            .overflow_y_scroll()
            .flex()
            .flex_col()
            .gap(px(4.0));
        for (idx, note) in app.vault.notes.iter().enumerate() {
            if note.path == active_path {
                continue;
            }
            let p = note.path.clone();
            let selected = st.selected_merge_paths.contains(&p);
            list = list.child(
                div()
                    .id(("comp_note", idx))
                    .cursor_pointer()
                    .px(px(10.0))
                    .py(px(7.0))
                    .rounded(px(6.0))
                    .bg(if selected { t.selected } else { t.surface })
                    .hover(|s| s.bg(t.hover))
                    .flex()
                    .items_center()
                    .gap(px(8.0))
                    .child(icon(
                        if selected { "checkbox" } else { "square" },
                        15.0,
                        if selected { t.ac } else { t.tx3 },
                    ))
                    .child(
                        div()
                            .flex_1()
                            .text_size(px(13.0))
                            .text_color(t.tx)
                            .child(SharedString::from(note.title.clone())),
                    )
                    .child(
                        div()
                            .text_size(px(11.0))
                            .text_color(t.tx3)
                            .child(SharedString::from(note.path.clone())),
                    )
                    .on_mouse_down(
                        MouseButton::Left,
                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                            if let Some(pos) = this
                                .composer
                                .selected_merge_paths
                                .iter()
                                .position(|x| x == &p)
                            {
                                this.composer.selected_merge_paths.remove(pos);
                            } else {
                                this.composer.selected_merge_paths.push(p.clone());
                            }
                            cx.notify();
                        }),
                    ),
            );
        }

        div()
            .flex_1()
            .min_h_0()
            .p(px(20.0))
            .flex()
            .flex_col()
            .gap(px(12.0))
            .child(list)
            .child(
                div()
                    .flex()
                    .items_center()
                    .justify_between()
                    .child(
                        div()
                            .id("comp_trash_src")
                            .cursor_pointer()
                            .flex()
                            .items_center()
                            .gap(px(8.0))
                            .child(icon(
                                if st.trash_merged_sources {
                                    "checkbox"
                                } else {
                                    "square"
                                },
                                15.0,
                                if st.trash_merged_sources { t.ac } else { t.tx3 },
                            ))
                            .child(div().text_size(px(12.0)).text_color(t.tx2).child(tr(
                                "Mover notas origen a la papelera",
                                "Move source notes to Trash",
                            )))
                            .on_mouse_down(
                                MouseButton::Left,
                                cx.listener(|this, _: &MouseDownEvent, _, cx| {
                                    this.composer.trash_merged_sources =
                                        !this.composer.trash_merged_sources;
                                    cx.notify();
                                }),
                            ),
                    )
                    .child(button(
                        &t,
                        tr("Combinar en nota activa", "Merge into Active Note"),
                        ButtonKind::Primary,
                        Some("check"),
                        cx.listener(|this, _, _, cx| run_merge(this, cx)),
                    )),
            )
            .into_any_element()
    };

    div()
        .id("composer_overlay")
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
    fn splits_by_h2_and_merges_with_hr() {
        let md = "# Main\nIntro\n\n## First\nBody 1\n\n## Second\nBody 2\n";
        let (pre, secs) = split_by_heading(md, 2);
        assert!(pre.contains("Intro"));
        assert_eq!(secs.len(), 2);
        assert_eq!(secs[0].title, "First");
        assert_eq!(secs[1].body, "Body 2");

        let merged = merge_bodies("# A\nOne", &[("B", "Two"), ("C", "# C\nThree")]);
        assert!(merged.contains("---"));
        assert!(merged.contains("# B\n\nTwo"));
        assert!(merged.contains("# C\nThree"));
    }
}
