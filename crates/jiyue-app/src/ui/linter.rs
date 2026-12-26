//! Markdown Linter + Auto-fix (Noteriv parity):
//! Checks trailing whitespace, excessive blank lines, missing space after `#`, unclosed fences,
//! duplicate headings, multiple H1s, empty links `[]()`, and broken `[[wikilinks]]`.

use std::collections::HashSet;

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, SharedString, div, prelude::*, px,
};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Severity {
    Warn,
    Error,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LintIssue {
    pub line: usize,
    pub severity: Severity,
    pub message: String,
    pub fixable: bool,
}

pub fn lint_markdown(markdown: &str, known_titles: &HashSet<String>) -> Vec<LintIssue> {
    use crate::i18n::trs;
    let mut issues = Vec::new();
    let mut in_fence = false;
    let mut fence_start_line = 0usize;
    let mut blank_run = 0usize;
    let mut h1_count = 0usize;
    let mut seen_headings: HashSet<String> = HashSet::new();

    for (idx, line) in markdown.replace("\r\n", "\n").lines().enumerate() {
        let ln = idx + 1;
        let trimmed = line.trim();

        if trimmed.starts_with("```") || trimmed.starts_with("~~~") {
            if !in_fence {
                in_fence = true;
                fence_start_line = ln;
            } else {
                in_fence = false;
            }
            blank_run = 0;
            continue;
        }
        if in_fence {
            continue;
        }

        if line.ends_with(' ') || line.ends_with('\t') {
            issues.push(LintIssue {
                line: ln,
                severity: Severity::Warn,
                message: trs("Espacios al final de línea", "Trailing whitespace"),
                fixable: true,
            });
        }

        if trimmed.is_empty() {
            blank_run += 1;
            if blank_run == 3 {
                issues.push(LintIssue {
                    line: ln,
                    severity: Severity::Warn,
                    message: trs(
                        "Más de 2 líneas en blanco seguidas",
                        "More than 2 consecutive blank lines",
                    ),
                    fixable: true,
                });
            }
            continue;
        }
        blank_run = 0;

        // Missing space after # heading
        if let Some(rest) = trimmed.strip_prefix('#') {
            let hashes = rest.chars().take_while(|&c| c == '#').count();
            if hashes <= 5 {
                let after = &rest[hashes..];
                if !after.is_empty() && !after.starts_with(' ') && !after.starts_with('#') {
                    // Skip likely #tags (single hash followed by word chars)
                    if hashes >= 1 {
                        issues.push(LintIssue {
                            line: ln,
                            severity: Severity::Warn,
                            message: trs("Falta espacio tras '#'", "Missing space after '#'"),
                            fixable: true,
                        });
                    }
                }
            }
        }

        // Heading checks
        if let Some(hashes) = line
            .bytes()
            .take_while(|&b| b == b'#')
            .count()
            .checked_sub(0)
            && (1..=6).contains(&hashes)
            && line.as_bytes().get(hashes) == Some(&b' ')
        {
            let h_text = line[hashes + 1..].trim().to_lowercase();
            if hashes == 1 {
                h1_count += 1;
                if h1_count > 1 {
                    issues.push(LintIssue {
                        line: ln,
                        severity: Severity::Warn,
                        message: trs("Múltiples encabezados H1", "Multiple H1 headings"),
                        fixable: false,
                    });
                }
            }
            if !h_text.is_empty() && !seen_headings.insert(h_text.clone()) {
                issues.push(LintIssue {
                    line: ln,
                    severity: Severity::Warn,
                    message: format!(
                        "{} ({h_text})",
                        trs("Encabezado duplicado", "Duplicate heading")
                    ),
                    fixable: false,
                });
            }
        }

        // Empty link []()
        if line.contains("[]()") {
            issues.push(LintIssue {
                line: ln,
                severity: Severity::Error,
                message: trs("Enlace vacío []()", "Empty link []()"),
                fixable: false,
            });
        }

        // Broken wikilinks
        let mut search = 0;
        while let Some(open) = line[search..].find("[[") {
            let start = search + open + 2;
            let Some(rel_close) = line[start..].find("]]") else {
                break;
            };
            let inner = line[start..start + rel_close].trim();
            let target = inner
                .split('|')
                .next()
                .unwrap_or("")
                .split('#')
                .next()
                .unwrap_or("")
                .trim();
            if !target.is_empty()
                && !known_titles.is_empty()
                && !known_titles.contains(&target.to_lowercase())
            {
                issues.push(LintIssue {
                    line: ln,
                    severity: Severity::Warn,
                    message: format!("{} [[{target}]]", trs("Enlace roto", "Broken link")),
                    fixable: false,
                });
            }
            search = start + rel_close + 2;
        }
    }

    if in_fence {
        issues.push(LintIssue {
            line: fence_start_line,
            severity: Severity::Error,
            message: trs("Bloque de código sin cerrar", "Unclosed fenced code block"),
            fixable: false,
        });
    }

    issues
}

/// Automatically fixes trailing whitespace, >2 consecutive blank lines, and `##Heading` spacing.
pub fn auto_fix(markdown: &str) -> String {
    let mut out = Vec::new();
    let mut in_fence = false;
    let mut blank_run = 0usize;

    for raw in markdown.replace("\r\n", "\n").lines() {
        let trimmed_start = raw.trim_start();
        if trimmed_start.starts_with("```") || trimmed_start.starts_with("~~~") {
            in_fence = !in_fence;
            blank_run = 0;
            out.push(raw.to_string());
            continue;
        }
        if in_fence {
            out.push(raw.to_string());
            continue;
        }

        let no_trail = raw.trim_end_matches([' ', '\t']);
        if no_trail.trim().is_empty() {
            blank_run += 1;
            if blank_run <= 2 {
                out.push(String::new());
            }
            continue;
        }
        blank_run = 0;

        // Fix missing space on ##Heading (only 2+ hashes to avoid mutating #tags)
        let hashes = no_trail.bytes().take_while(|&b| b == b'#').count();
        if (2..=6).contains(&hashes) {
            let after = &no_trail[hashes..];
            if !after.is_empty() && !after.starts_with(' ') && !after.starts_with('#') {
                out.push(format!("{} {}", &no_trail[..hashes], after));
                continue;
            }
        }
        out.push(no_trail.to_string());
    }

    let mut result = out.join("\n");
    if markdown.ends_with('\n') {
        result.push('\n');
    }
    result
}

#[derive(Clone, Debug, Default)]
pub struct LinterState {
    pub open: bool,
    pub note_path: String,
    pub note_title: String,
    pub issues: Vec<LintIssue>,
}

impl LinterState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_linter(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let Some(path) = app.active_path().map(str::to_string) else {
        app.toast(
            ToastKind::Info,
            crate::i18n::tr("Abre una nota para analizarla", "Open a note to lint"),
        );
        return;
    };
    let known: HashSet<String> = app
        .vault
        .notes
        .iter()
        .map(|n| n.title.to_lowercase())
        .collect();
    let Some(note) = app.vault.notes.iter().find(|n| n.path == path) else {
        return;
    };
    let title = note.title.clone();
    let text = app
        .editor_for(&path)
        .map(|e| e.read(cx).text())
        .unwrap_or_else(|| note.content().to_string());
    let issues = lint_markdown(&text, &known);
    app.linter = LinterState {
        open: true,
        note_path: path,
        note_title: title,
        issues,
    };
    cx.notify();
}

pub fn apply_autofix(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let path = app.linter.note_path.clone();
    if path.is_empty() {
        return;
    }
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
    let fixed = auto_fix(&text);
    let full = app.vault.root_dir.join(&path);
    if std::fs::write(&full, &fixed).is_ok() {
        if let Some(editor) = app.editor_for(&path) {
            editor.update(cx, |ed, cx| ed.set_text(&fixed, cx));
        }
        if let Some(note) = app.vault.notes.iter_mut().find(|n| n.path == path) {
            note.set_content(&fixed);
        }
        let known: HashSet<String> = app
            .vault
            .notes
            .iter()
            .map(|n| n.title.to_lowercase())
            .collect();
        app.linter.issues = lint_markdown(&fixed, &known);
        app.toast(
            ToastKind::Success,
            crate::i18n::tr("Autocorrección aplicada", "Auto-fix applied"),
        );
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let st = &app.linter;
    let fixable = st.issues.iter().any(|i| i.fixable);

    let mut list = div()
        .id("linter_scroll")
        .flex_1()
        .min_h_0()
        .overflow_y_scroll()
        .p(px(20.0))
        .flex()
        .flex_col()
        .gap(px(8.0));

    if st.issues.is_empty() {
        list = list.child(
            div()
                .flex()
                .flex_col()
                .items_center()
                .justify_center()
                .gap(px(8.0))
                .py(px(40.0))
                .child(icon("check", 28.0, t.ac))
                .child(
                    div()
                        .text_size(px(15.0))
                        .text_color(t.tx)
                        .child(tr("Sin problemas detectados", "No issues detected")),
                ),
        );
    } else {
        for (i, issue) in st.issues.iter().enumerate() {
            let line = issue.line;
            list = list.child(
                div()
                    .id(("lint_row", i))
                    .cursor_pointer()
                    .px(px(12.0))
                    .py(px(8.0))
                    .rounded(px(6.0))
                    .bg(t.surface)
                    .border_1()
                    .border_color(t.border_subtle)
                    .hover(|s| s.bg(t.hover))
                    .flex()
                    .items_center()
                    .gap(px(10.0))
                    .child(icon(
                        "alert-triangle",
                        15.0,
                        if issue.severity == Severity::Error {
                            t.danger
                        } else {
                            t.ac
                        },
                    ))
                    .child(
                        div()
                            .w(px(54.0))
                            .text_size(px(12.0))
                            .text_color(t.tx3)
                            .child(SharedString::from(format!("L{line}"))),
                    )
                    .child(
                        div()
                            .flex_1()
                            .text_size(px(13.0))
                            .text_color(t.tx)
                            .child(SharedString::from(issue.message.clone())),
                    )
                    .on_mouse_down(
                        MouseButton::Left,
                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                            this.linter.close();
                            this.caret_at = Some((line.saturating_sub(1), 0));
                            this.want_focus = true;
                            cx.notify();
                        }),
                    ),
            );
        }
    }

    div()
        .id("linter_overlay")
        .absolute()
        .inset_0()
        .bg(t.canvas)
        .flex()
        .flex_col()
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(
            div()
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
                        .child(icon("check", 18.0, t.ac))
                        .child(
                            div()
                                .text_size(px(16.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(SharedString::from(format!(
                                    "{} — {}",
                                    tr("Linter Markdown", "Markdown Linter"),
                                    st.note_title
                                ))),
                        ),
                )
                .child(
                    div()
                        .flex()
                        .gap(px(8.0))
                        .when(fixable, |row| {
                            row.child(button(
                                &t,
                                tr("Autocorregir", "Auto-fix"),
                                ButtonKind::Primary,
                                Some("sparkles"),
                                cx.listener(|this, _, _, cx| apply_autofix(this, cx)),
                            ))
                        })
                        .child(button(
                            &t,
                            tr("Cerrar", "Close"),
                            ButtonKind::Ghost,
                            Some("x"),
                            cx.listener(|this, _, _, cx| {
                                this.linter.close();
                                cx.notify();
                            }),
                        )),
                ),
        )
        .child(list)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_and_autofixes_issues() {
        let md =
            "# Title\ntext   \n\n\n\n##NoSpace\n# Second\n[]()\n[[MissingNote]]\n```\nunclosed";
        let known: HashSet<String> = ["title".into()].into_iter().collect();
        let issues = lint_markdown(md, &known);
        assert!(
            issues
                .iter()
                .any(|i| i.message.contains("Trailing") || i.message.contains("final"))
        );
        assert!(issues.iter().any(|i| i.message.contains("[]()")));
        assert!(issues.iter().any(|i| i.message.contains("MissingNote")));
        assert!(
            issues
                .iter()
                .any(|i| i.message.contains("Unclosed") || i.message.contains("sin cerrar"))
        );

        let fixed = auto_fix("# Title\ntext   \n\n\n\n##NoSpace\n");
        assert!(fixed.contains("text\n"));
        assert!(fixed.contains("## NoSpace\n"));
        assert!(!fixed.contains("\n\n\n\n"));
    }
}
