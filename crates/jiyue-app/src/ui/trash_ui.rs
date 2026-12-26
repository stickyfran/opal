//! Soft Trash / Recycle Bin (Noteriv parity):
//! Moves deleted notes to `<vault>/.opal/trash/` with metadata in `index.json` so they can be
//! restored or permanently deleted.

use std::fs;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use gpui::{AnyElement, Context, FontWeight, MouseButton, SharedString, div, prelude::*, px};
use serde::{Deserialize, Serialize};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub struct TrashEntry {
    pub original_path: String,
    pub trashed_name: String,
    pub deleted_ms: u64,
}

fn trash_dir(vault_root: &Path) -> PathBuf {
    vault_root.join(".opal").join("trash")
}

fn index_path(vault_root: &Path) -> PathBuf {
    trash_dir(vault_root).join("index.json")
}

fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

pub fn load_index(vault_root: &Path) -> Vec<TrashEntry> {
    fs::read_to_string(index_path(vault_root))
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

fn save_index(vault_root: &Path, entries: &[TrashEntry]) {
    let dir = trash_dir(vault_root);
    let _ = fs::create_dir_all(&dir);
    if let Ok(json) = serde_json::to_string_pretty(entries) {
        let _ = fs::write(index_path(vault_root), json);
    }
}

pub fn move_to_trash(vault_root: &Path, rel_path: &str) -> std::io::Result<TrashEntry> {
    let src = vault_root.join(rel_path);
    let dir = trash_dir(vault_root);
    fs::create_dir_all(&dir)?;
    let ts = now_ms();
    let base = Path::new(rel_path)
        .file_name()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_else(|| "note.md".to_string());
    let trashed_name = format!("{ts}_{base}");
    let dest = dir.join(&trashed_name);
    fs::rename(&src, &dest).or_else(|_| {
        fs::copy(&src, &dest)?;
        fs::remove_file(&src)
    })?;
    let entry = TrashEntry {
        original_path: rel_path.to_string(),
        trashed_name,
        deleted_ms: ts,
    };
    let mut entries = load_index(vault_root);
    entries.insert(0, entry.clone());
    save_index(vault_root, &entries);
    Ok(entry)
}

pub fn restore_from_trash(vault_root: &Path, trashed_name: &str) -> std::io::Result<String> {
    let mut entries = load_index(vault_root);
    let Some(pos) = entries.iter().position(|e| e.trashed_name == trashed_name) else {
        return Err(std::io::Error::new(
            std::io::ErrorKind::NotFound,
            "trash entry not found",
        ));
    };
    let entry = entries.remove(pos);
    let src = trash_dir(vault_root).join(&entry.trashed_name);
    let dest = vault_root.join(&entry.original_path);
    if let Some(parent) = dest.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::rename(&src, &dest).or_else(|_| {
        fs::copy(&src, &dest)?;
        fs::remove_file(&src)
    })?;
    save_index(vault_root, &entries);
    Ok(entry.original_path)
}

pub fn delete_permanently(vault_root: &Path, trashed_name: &str) -> std::io::Result<()> {
    let mut entries = load_index(vault_root);
    entries.retain(|e| e.trashed_name != trashed_name);
    let file = trash_dir(vault_root).join(trashed_name);
    if file.exists() {
        fs::remove_file(file)?;
    }
    save_index(vault_root, &entries);
    Ok(())
}

pub fn empty_trash(vault_root: &Path) -> std::io::Result<()> {
    let entries = load_index(vault_root);
    let dir = trash_dir(vault_root);
    for entry in entries {
        let f = dir.join(&entry.trashed_name);
        if f.exists() {
            let _ = fs::remove_file(f);
        }
    }
    save_index(vault_root, &[]);
    Ok(())
}

#[derive(Clone, Debug, Default)]
pub struct TrashState {
    pub open: bool,
    pub entries: Vec<TrashEntry>,
}

impl TrashState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_trash(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let entries = load_index(&app.vault.root_dir);
    app.trash = TrashState {
        open: true,
        entries,
    };
    cx.notify();
}

pub fn trash_active_note(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let Some(path) = app.active_path().map(str::to_string) else {
        app.toast(
            ToastKind::Info,
            crate::i18n::tr("No hay nota activa", "No active note"),
        );
        return;
    };
    match move_to_trash(&app.vault.root_dir, &path) {
        Ok(_) => {
            app.vault.reload_from_disk(&[], &[]);
            app.toast(
                ToastKind::Success,
                crate::i18n::tr("Nota movida a la papelera", "Note moved to Trash"),
            );
        }
        Err(e) => {
            app.toast(
                ToastKind::Error,
                format!("{}: {e}", crate::i18n::tr("Error", "Error")),
            );
        }
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let entries = &app.trash.entries;

    let mut list = div()
        .id("trash_scroll")
        .flex_1()
        .min_h_0()
        .overflow_y_scroll()
        .p(px(20.0))
        .flex()
        .flex_col()
        .gap(px(8.0));

    if entries.is_empty() {
        list = list.child(
            div()
                .flex()
                .flex_col()
                .items_center()
                .justify_center()
                .gap(px(8.0))
                .py(px(40.0))
                .child(icon("trash", 28.0, t.tx3))
                .child(
                    div()
                        .text_size(px(14.0))
                        .text_color(t.tx3)
                        .child(tr("La papelera está vacía", "Trash is empty")),
                ),
        );
    } else {
        for entry in entries {
            let name_restore = entry.trashed_name.clone();
            let name_delete = entry.trashed_name.clone();
            list = list.child(
                div()
                    .px(px(12.0))
                    .py(px(10.0))
                    .rounded(px(8.0))
                    .bg(t.surface)
                    .border_1()
                    .border_color(t.border_subtle)
                    .flex()
                    .items_center()
                    .gap(px(10.0))
                    .child(icon("file-text", 15.0, t.tx3))
                    .child(
                        div()
                            .flex_1()
                            .text_size(px(13.0))
                            .text_color(t.tx)
                            .child(SharedString::from(entry.original_path.clone())),
                    )
                    .child(button(
                        &t,
                        tr("Restaurar", "Restore"),
                        ButtonKind::Secondary,
                        Some("refresh"),
                        cx.listener(move |this, _, _, cx| {
                            if restore_from_trash(&this.vault.root_dir, &name_restore).is_ok() {
                                this.vault.reload_from_disk(&[], &[]);
                                this.trash.entries = load_index(&this.vault.root_dir);
                                this.toast(
                                    ToastKind::Success,
                                    tr("Nota restaurada", "Note restored"),
                                );
                            }
                            cx.notify();
                        }),
                    ))
                    .child(button(
                        &t,
                        tr("Borrar", "Delete"),
                        ButtonKind::Ghost,
                        Some("trash"),
                        cx.listener(move |this, _, _, cx| {
                            let _ = delete_permanently(&this.vault.root_dir, &name_delete);
                            this.trash.entries = load_index(&this.vault.root_dir);
                            cx.notify();
                        }),
                    )),
            );
        }
    }

    div()
        .id("trash_overlay")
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
                        .child(icon("trash", 18.0, t.ac))
                        .child(
                            div()
                                .text_size(px(16.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(SharedString::from(format!(
                                    "{} ({})",
                                    tr("Papelera", "Trash"),
                                    entries.len()
                                ))),
                        ),
                )
                .child(
                    div()
                        .flex()
                        .gap(px(8.0))
                        .when(!entries.is_empty(), |row| {
                            row.child(button(
                                &t,
                                tr("Vaciar papelera", "Empty Trash"),
                                ButtonKind::Secondary,
                                Some("trash"),
                                cx.listener(|this, _, _, cx| {
                                    let _ = empty_trash(&this.vault.root_dir);
                                    this.trash.entries.clear();
                                    this.toast(
                                        ToastKind::Info,
                                        tr("Papelera vaciada", "Trash emptied"),
                                    );
                                    cx.notify();
                                }),
                            ))
                        })
                        .child(button(
                            &t,
                            tr("Cerrar", "Close"),
                            ButtonKind::Ghost,
                            Some("x"),
                            cx.listener(|this, _, _, cx| {
                                this.trash.close();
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
    fn move_restore_and_empty_trash() {
        let tmp = std::env::temp_dir().join(format!("opal_trash_test_{}", now_ms()));
        fs::create_dir_all(&tmp).unwrap();
        let note = tmp.join("hello.md");
        fs::write(&note, "# Hello").unwrap();

        let entry = move_to_trash(&tmp, "hello.md").unwrap();
        assert!(!note.exists());
        assert_eq!(load_index(&tmp).len(), 1);

        let restored = restore_from_trash(&tmp, &entry.trashed_name).unwrap();
        assert_eq!(restored, "hello.md");
        assert!(note.exists());
        assert!(load_index(&tmp).is_empty());

        move_to_trash(&tmp, "hello.md").unwrap();
        empty_trash(&tmp).unwrap();
        assert!(load_index(&tmp).is_empty());
        let _ = fs::remove_dir_all(&tmp);
    }
}
