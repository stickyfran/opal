//! Kanban Board View (Noteriv parity): renders a Markdown note containing `## Column` headings
//! and `- [ ]` / `- [x]` / `- Card` list items as an interactive multi-column board, keeping
//! YAML frontmatter and intro text intact on write-back.

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, SharedString, div, prelude::*, px,
};
use jiyue_md::frontmatter;

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::LineInput;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct KanbanCard {
    pub text: String,
    pub done: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct KanbanColumn {
    pub title: String,
    pub cards: Vec<KanbanCard>,
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct KanbanBoard {
    pub preamble: String,
    pub columns: Vec<KanbanColumn>,
}

impl KanbanBoard {
    /// Parses a Markdown document into columns (`## Heading`) and cards (`- [ ]`, `- [x]`, `- `).
    pub fn parse(markdown: &str) -> Self {
        let normalized = markdown.replace("\r\n", "\n");
        let (_, body_start) = frontmatter::split(&normalized);
        let prefix = &normalized[..body_start];
        let body = &normalized[body_start..];

        let mut preamble_lines: Vec<String> = Vec::new();
        let mut columns: Vec<KanbanColumn> = Vec::new();
        let mut in_fence = false;

        for line in body.lines() {
            let trimmed = line.trim();
            if trimmed.starts_with("```") || trimmed.starts_with("~~~") {
                in_fence = !in_fence;
            }
            if !in_fence && let Some(heading) = trimmed.strip_prefix("## ") {
                columns.push(KanbanColumn {
                    title: heading.trim().to_string(),
                    cards: Vec::new(),
                });
                continue;
            }
            if let Some(col) = columns.last_mut() {
                if let Some(rest) = trimmed
                    .strip_prefix("- [x] ")
                    .or_else(|| trimmed.strip_prefix("- [X] "))
                    .or_else(|| trimmed.strip_prefix("* [x] "))
                    .or_else(|| trimmed.strip_prefix("* [X] "))
                {
                    col.cards.push(KanbanCard {
                        text: rest.trim().to_string(),
                        done: true,
                    });
                    continue;
                }
                if let Some(rest) = trimmed
                    .strip_prefix("- [ ] ")
                    .or_else(|| trimmed.strip_prefix("* [ ] "))
                {
                    col.cards.push(KanbanCard {
                        text: rest.trim().to_string(),
                        done: false,
                    });
                    continue;
                }
                if let Some(rest) = trimmed
                    .strip_prefix("- ")
                    .or_else(|| trimmed.strip_prefix("* "))
                {
                    let t = rest.trim();
                    if !t.is_empty() {
                        col.cards.push(KanbanCard {
                            text: t.to_string(),
                            done: false,
                        });
                    }
                    continue;
                }
            } else {
                preamble_lines.push(line.to_string());
            }
        }

        let mut preamble = prefix.to_string();
        let intro = preamble_lines.join("\n");
        let intro_trimmed = intro.trim_end();
        if !intro_trimmed.is_empty() {
            preamble.push_str(intro_trimmed);
            preamble.push('\n');
        }

        if columns.is_empty() {
            columns.push(KanbanColumn {
                title: crate::i18n::trs("Por hacer", "To Do"),
                cards: Vec::new(),
            });
            columns.push(KanbanColumn {
                title: crate::i18n::trs("En curso", "In Progress"),
                cards: Vec::new(),
            });
            columns.push(KanbanColumn {
                title: crate::i18n::trs("Hecho", "Done"),
                cards: Vec::new(),
            });
        }

        Self { preamble, columns }
    }

    /// Serializes the board back to Markdown, preserving YAML frontmatter and intro text.
    pub fn to_markdown(&self) -> String {
        let mut out = String::new();
        if !self.preamble.is_empty() {
            out.push_str(&self.preamble);
            if !self.preamble.ends_with('\n') {
                out.push('\n');
            }
            out.push('\n');
        }
        for (i, col) in self.columns.iter().enumerate() {
            if i > 0 {
                out.push('\n');
            }
            out.push_str("## ");
            out.push_str(&col.title);
            out.push('\n');
            for card in &col.cards {
                if card.done {
                    out.push_str("- [x] ");
                } else {
                    out.push_str("- [ ] ");
                }
                out.push_str(&card.text);
                out.push('\n');
            }
        }
        out
    }

    pub fn toggle_card(&mut self, col_idx: usize, card_idx: usize) -> bool {
        if let Some(card) = self
            .columns
            .get_mut(col_idx)
            .and_then(|c| c.cards.get_mut(card_idx))
        {
            card.done = !card.done;
            return true;
        }
        false
    }

    pub fn move_card(&mut self, col_idx: usize, card_idx: usize, dir: isize) -> bool {
        let target = col_idx as isize + dir;
        if target < 0 || target >= self.columns.len() as isize {
            return false;
        }
        let target = target as usize;
        if col_idx >= self.columns.len() || card_idx >= self.columns[col_idx].cards.len() {
            return false;
        }
        let card = self.columns[col_idx].cards.remove(card_idx);
        self.columns[target].cards.push(card);
        true
    }

    pub fn delete_card(&mut self, col_idx: usize, card_idx: usize) -> bool {
        if let Some(col) = self.columns.get_mut(col_idx)
            && card_idx < col.cards.len()
        {
            col.cards.remove(card_idx);
            return true;
        }
        false
    }

    pub fn add_card(&mut self, col_idx: usize, text: String) -> bool {
        let trimmed = text.trim();
        if trimmed.is_empty() {
            return false;
        }
        if let Some(col) = self.columns.get_mut(col_idx) {
            col.cards.push(KanbanCard {
                text: trimmed.to_string(),
                done: false,
            });
            return true;
        }
        false
    }

    pub fn add_column(&mut self, title: String) {
        let trimmed = title.trim();
        let name = if trimmed.is_empty() {
            crate::i18n::trs("Nueva columna", "New Column")
        } else {
            trimmed.to_string()
        };
        self.columns.push(KanbanColumn {
            title: name,
            cards: Vec::new(),
        });
    }
}

#[derive(Default)]
pub struct KanbanState {
    pub open: bool,
    pub note_path: String,
    pub note_title: String,
    pub board: KanbanBoard,
    pub dirty: bool,
    pub new_text_input: Option<gpui::Entity<LineInput>>,
}

impl KanbanState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_for_active(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let Some(path) = app.active_path().map(str::to_string) else {
        app.toast(
            ToastKind::Info,
            crate::i18n::tr(
                "Abre una nota para ver el tablero Kanban",
                "Open a note to view its Kanban board",
            ),
        );
        return;
    };
    let Some(note) = app.vault.notes.iter().find(|n| n.path == path) else {
        return;
    };
    let text = app
        .editor_for(&path)
        .map(|e| e.read(cx).text())
        .unwrap_or_else(|| note.content().to_string());
    let theme = app.theme;
    let input = cx.new(|cx| {
        let mut li = LineInput::new(
            cx,
            crate::i18n::tr("Nombre de tarjeta o columna…", "Card or column title…"),
        );
        li.set_theme(theme, cx);
        li
    });
    app.kanban = KanbanState {
        open: true,
        note_path: path,
        note_title: note.title.clone(),
        board: KanbanBoard::parse(&text),
        dirty: false,
        new_text_input: Some(input),
    };
    cx.notify();
}

pub fn save_board(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let path = app.kanban.note_path.clone();
    if path.is_empty() {
        return;
    }
    let md = app.kanban.board.to_markdown();
    let full = app.vault.root_dir.join(&path);
    match std::fs::write(&full, &md) {
        Ok(()) => {
            if let Some(editor) = app.editor_for(&path) {
                editor.update(cx, |ed, cx| ed.set_text(&md, cx));
            }
            if let Some(note) = app.vault.notes.iter_mut().find(|n| n.path == path) {
                note.set_content(&md);
            }
            app.kanban.dirty = false;
            app.toast(
                ToastKind::Success,
                crate::i18n::tr("Tablero Kanban guardado", "Kanban board saved"),
            );
        }
        Err(e) => {
            app.toast(
                ToastKind::Error,
                format!(
                    "{}: {e}",
                    crate::i18n::tr("Error al guardar", "Save failed")
                ),
            );
        }
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let col_count = app.kanban.board.columns.len();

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
                .child(icon("layout-columns", 18.0, t.ac))
                .child(
                    div()
                        .text_size(px(16.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(SharedString::from(format!(
                            "{} — {}",
                            tr("Tablero Kanban", "Kanban Board"),
                            app.kanban.note_title
                        ))),
                ),
        )
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(8.0))
                .when_some(app.kanban.new_text_input.clone(), |row, inp| {
                    row.child(div().w(px(210.0)).child(inp))
                })
                .child(button(
                    &t,
                    tr("+ Columna", "+ Column"),
                    ButtonKind::Secondary,
                    Some("plus"),
                    cx.listener(|this, _, _, cx| {
                        let typed = this
                            .kanban
                            .new_text_input
                            .as_ref()
                            .map(|i| i.read(cx).text().trim().to_string())
                            .unwrap_or_default();
                        let next_n = this.kanban.board.columns.len() + 1;
                        let name = if typed.is_empty() {
                            format!("{} {next_n}", tr("Columna", "Column"))
                        } else {
                            if let Some(i) = &this.kanban.new_text_input {
                                i.update(cx, |li, cx| li.set_text("", cx));
                            }
                            typed
                        };
                        this.kanban.board.add_column(name);
                        this.kanban.dirty = true;
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    if app.kanban.dirty {
                        tr("Guardar *", "Save *")
                    } else {
                        tr("Guardar", "Save")
                    },
                    ButtonKind::Primary,
                    Some("check"),
                    cx.listener(|this, _, _, cx| save_board(this, cx)),
                ))
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        if this.kanban.dirty {
                            save_board(this, cx);
                        }
                        this.kanban.close();
                        cx.notify();
                    }),
                )),
        );

    let mut cols_row = div()
        .id("kanban_cols_scroll")
        .flex_1()
        .min_h_0()
        .w_full()
        .overflow_x_scroll()
        .p(px(20.0))
        .flex()
        .flex_row()
        .items_start()
        .gap(px(14.0));

    for (ci, col) in app.kanban.board.columns.iter().enumerate() {
        let mut cards_el = div().flex().flex_col().gap(px(8.0));
        for (ki, card) in col.cards.iter().enumerate() {
            let can_left = ci > 0;
            let can_right = ci + 1 < col_count;
            cards_el = cards_el.child(
                div()
                    .p(px(10.0))
                    .rounded(px(8.0))
                    .bg(t.surface)
                    .border_1()
                    .border_color(t.border_subtle)
                    .flex()
                    .flex_col()
                    .gap(px(8.0))
                    .child(
                        div()
                            .flex()
                            .items_start()
                            .gap(px(8.0))
                            .child(
                                div()
                                    .id(("kb_chk", ci * 1000 + ki))
                                    .cursor_pointer()
                                    .pt(px(2.0))
                                    .child(icon(
                                        if card.done { "checkbox" } else { "square" },
                                        15.0,
                                        if card.done { t.ac } else { t.tx3 },
                                    ))
                                    .on_mouse_down(
                                        MouseButton::Left,
                                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                            this.kanban.board.toggle_card(ci, ki);
                                            this.kanban.dirty = true;
                                            cx.notify();
                                        }),
                                    ),
                            )
                            .child(
                                div()
                                    .flex_1()
                                    .text_size(px(13.0))
                                    .text_color(if card.done { t.tx3 } else { t.tx })
                                    .when(card.done, |d| d.line_through())
                                    .child(SharedString::from(card.text.clone())),
                            ),
                    )
                    .child(
                        div()
                            .flex()
                            .items_center()
                            .justify_end()
                            .gap(px(4.0))
                            .when(can_left, |row| {
                                row.child(
                                    div()
                                        .id(("kb_left", ci * 1000 + ki))
                                        .cursor_pointer()
                                        .px(px(5.0))
                                        .py(px(2.0))
                                        .rounded(px(4.0))
                                        .hover(|s| s.bg(t.hover))
                                        .child(icon("chevron-left", 13.0, t.tx2))
                                        .on_mouse_down(
                                            MouseButton::Left,
                                            cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                                this.kanban.board.move_card(ci, ki, -1);
                                                this.kanban.dirty = true;
                                                cx.notify();
                                            }),
                                        ),
                                )
                            })
                            .when(can_right, |row| {
                                row.child(
                                    div()
                                        .id(("kb_right", ci * 1000 + ki))
                                        .cursor_pointer()
                                        .px(px(5.0))
                                        .py(px(2.0))
                                        .rounded(px(4.0))
                                        .hover(|s| s.bg(t.hover))
                                        .child(icon("chevron-right", 13.0, t.tx2))
                                        .on_mouse_down(
                                            MouseButton::Left,
                                            cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                                this.kanban.board.move_card(ci, ki, 1);
                                                this.kanban.dirty = true;
                                                cx.notify();
                                            }),
                                        ),
                                )
                            })
                            .child(
                                div()
                                    .id(("kb_del", ci * 1000 + ki))
                                    .cursor_pointer()
                                    .px(px(5.0))
                                    .py(px(2.0))
                                    .rounded(px(4.0))
                                    .hover(|s| s.bg(t.hover))
                                    .child(icon("trash", 13.0, t.tx3))
                                    .on_mouse_down(
                                        MouseButton::Left,
                                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                            this.kanban.board.delete_card(ci, ki);
                                            this.kanban.dirty = true;
                                            cx.notify();
                                        }),
                                    ),
                            ),
                    ),
            );
        }

        cols_row = cols_row.child(
            div()
                .w(px(280.0))
                .flex_none()
                .p(px(12.0))
                .rounded(px(10.0))
                .bg(t.panel)
                .border_1()
                .border_color(t.border_subtle)
                .flex()
                .flex_col()
                .gap(px(10.0))
                .child(
                    div()
                        .flex()
                        .items_center()
                        .justify_between()
                        .child(
                            div()
                                .text_size(px(13.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(SharedString::from(col.title.clone())),
                        )
                        .child(
                            div()
                                .text_size(px(11.0))
                                .text_color(t.tx3)
                                .child(SharedString::from(col.cards.len().to_string())),
                        ),
                )
                .child(cards_el)
                .child(button(
                    &t,
                    tr("+ Añadir tarjeta", "+ Add card"),
                    ButtonKind::Ghost,
                    Some("plus"),
                    cx.listener(move |this, _, _, cx| {
                        let typed = this
                            .kanban
                            .new_text_input
                            .as_ref()
                            .map(|i| i.read(cx).text().trim().to_string())
                            .unwrap_or_default();
                        let count = this
                            .kanban
                            .board
                            .columns
                            .get(ci)
                            .map(|c| c.cards.len() + 1)
                            .unwrap_or(1);
                        let card_text = if typed.is_empty() {
                            format!("{} #{count}", tr("Tarea", "Task"))
                        } else {
                            if let Some(i) = &this.kanban.new_text_input {
                                i.update(cx, |li, cx| li.set_text("", cx));
                            }
                            typed
                        };
                        this.kanban.board.add_card(ci, card_text);
                        this.kanban.dirty = true;
                        cx.notify();
                    }),
                )),
        );
    }

    div()
        .id("kanban_overlay")
        .absolute()
        .inset_0()
        .bg(t.canvas)
        .flex()
        .flex_col()
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(header)
        .child(cols_row)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_toggle_move_and_roundtrip() {
        let md = "---\ntags: [board]\n---\nIntro text\n\n## Todo\n- [ ] Alpha\n- [x] Beta\n\n## Done\n- Gamma\n";
        let mut board = KanbanBoard::parse(md);
        assert_eq!(board.columns.len(), 2);
        assert_eq!(board.columns[0].title, "Todo");
        assert_eq!(board.columns[0].cards.len(), 2);
        assert!(!board.columns[0].cards[0].done);
        assert!(board.columns[0].cards[1].done);
        assert_eq!(board.columns[1].cards[0].text, "Gamma");

        assert!(board.toggle_card(0, 0));
        assert!(board.columns[0].cards[0].done);
        assert!(board.move_card(0, 0, 1));
        assert_eq!(board.columns[0].cards.len(), 1);
        assert_eq!(board.columns[1].cards.len(), 2);

        let saved = board.to_markdown();
        assert!(saved.starts_with("---\ntags: [board]\n---"));
        assert!(saved.contains("Intro text"));
        assert!(saved.contains("## Done"));
        assert!(saved.contains("- [x] Alpha"));
    }
}
