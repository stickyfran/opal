//! Workspaces & Per-File View Mode persistence (Noteriv parity):
//! - Saves/loads named workspace layouts (`open_tabs`, `active_path`, sidebar visibility) in
//!   `<vault>/.opal/workspaces.json`.
//! - Stores per-file preferred view mode (`live`/`source`/`read`) in `<vault>/.opal/view_modes.json`.

use std::collections::HashMap;
use std::fs;
use std::path::Path;

use gpui::{AnyElement, Context, FontWeight, MouseButton, SharedString, div, prelude::*, px};
use serde::{Deserialize, Serialize};

use crate::RustdianApp;
use crate::session::ViewMode;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub struct WorkspaceSnapshot {
    pub name: String,
    pub open_tabs: Vec<String>,
    pub active_path: Option<String>,
    pub left_sidebar_open: bool,
    pub right_sidebar_open: bool,
}

pub fn load_workspaces(vault_root: &Path) -> Vec<WorkspaceSnapshot> {
    let p = vault_root.join(".opal").join("workspaces.json");
    fs::read_to_string(p)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

pub fn save_workspaces(vault_root: &Path, items: &[WorkspaceSnapshot]) {
    let dir = vault_root.join(".opal");
    let _ = fs::create_dir_all(&dir);
    if let Ok(json) = serde_json::to_string_pretty(items) {
        let _ = fs::write(dir.join("workspaces.json"), json);
    }
}

pub fn load_view_modes(vault_root: &Path) -> HashMap<String, String> {
    let p = vault_root.join(".opal").join("view_modes.json");
    fs::read_to_string(p)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

pub fn save_view_mode(vault_root: &Path, rel_path: &str, mode: ViewMode) {
    let dir = vault_root.join(".opal");
    let _ = fs::create_dir_all(&dir);
    let mut map = load_view_modes(vault_root);
    let val = match mode {
        ViewMode::Source => "source",
        ViewMode::Read => "read",
        ViewMode::Live => "live",
    };
    map.insert(rel_path.to_string(), val.to_string());
    if let Ok(json) = serde_json::to_string_pretty(&map) {
        let _ = fs::write(dir.join("view_modes.json"), json);
    }
}

pub fn preferred_view_mode(vault_root: &Path, rel_path: &str) -> Option<ViewMode> {
    let map = load_view_modes(vault_root);
    match map.get(rel_path)?.as_str() {
        "source" => Some(ViewMode::Source),
        "read" => Some(ViewMode::Read),
        "live" => Some(ViewMode::Live),
        _ => None,
    }
}

#[derive(Clone, Debug, Default)]
pub struct WorkspacesState {
    pub open: bool,
    pub items: Vec<WorkspaceSnapshot>,
}

impl WorkspacesState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_workspaces(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    app.workspaces = WorkspacesState {
        open: true,
        items: load_workspaces(&app.vault.root_dir),
    };
    cx.notify();
}

pub fn capture_current_workspace(app: &mut RustdianApp, name: String) -> WorkspaceSnapshot {
    let active_path = app.active_path().map(str::to_string);
    let mut open_tabs: Vec<String> = app.editors.keys().cloned().collect();
    open_tabs.sort();
    WorkspaceSnapshot {
        name,
        open_tabs,
        active_path,
        left_sidebar_open: app.left_sidebar_open,
        right_sidebar_open: app.right_sidebar_open,
    }
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let items = &app.workspaces.items;

    let mut list = div()
        .id("ws_scroll")
        .flex_1()
        .min_h_0()
        .overflow_y_scroll()
        .p(px(20.0))
        .flex()
        .flex_col()
        .gap(px(8.0));

    if items.is_empty() {
        list = list.child(
            div()
                .py(px(40.0))
                .text_size(px(14.0))
                .text_color(t.tx3)
                .child(tr(
                    "No hay espacios de trabajo guardados todavía.",
                    "No saved workspaces yet.",
                )),
        );
    } else {
        for ws in items {
            let ws_load = ws.clone();
            let ws_name_del = ws.name.clone();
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
                    .child(icon("layout-columns", 16.0, t.ac))
                    .child(
                        div()
                            .flex_1()
                            .flex()
                            .flex_col()
                            .child(
                                div()
                                    .text_size(px(13.0))
                                    .font_weight(FontWeight::SEMIBOLD)
                                    .text_color(t.tx)
                                    .child(SharedString::from(ws.name.clone())),
                            )
                            .child(div().text_size(px(11.0)).text_color(t.tx3).child(
                                SharedString::from(format!(
                                    "{} {}",
                                    ws.open_tabs.len(),
                                    tr("pestañas", "tabs")
                                )),
                            )),
                    )
                    .child(button(
                        &t,
                        tr("Cargar", "Load"),
                        ButtonKind::Primary,
                        Some("check"),
                        cx.listener(move |this, _, _, cx| {
                            this.left_sidebar_open = ws_load.left_sidebar_open;
                            this.right_sidebar_open = ws_load.right_sidebar_open;
                            if let Some(target) = &ws_load.active_path
                                && let Some(idx) =
                                    this.vault.notes.iter().position(|n| n.path == *target)
                            {
                                this.open_note_by_index(idx);
                            }
                            this.workspaces.close();
                            this.toast(
                                ToastKind::Success,
                                tr("Espacio de trabajo cargado", "Workspace loaded"),
                            );
                            cx.notify();
                        }),
                    ))
                    .child(button(
                        &t,
                        tr("Eliminar", "Delete"),
                        ButtonKind::Ghost,
                        Some("trash"),
                        cx.listener(move |this, _, _, cx| {
                            this.workspaces.items.retain(|w| w.name != ws_name_del);
                            save_workspaces(&this.vault.root_dir, &this.workspaces.items);
                            cx.notify();
                        }),
                    )),
            );
        }
    }

    div()
        .id("workspaces_overlay")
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
                        .child(icon("layout-columns", 18.0, t.ac))
                        .child(
                            div()
                                .text_size(px(16.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(tr("Espacios de trabajo", "Workspaces")),
                        ),
                )
                .child(
                    div()
                        .flex()
                        .gap(px(8.0))
                        .child(button(
                            &t,
                            tr("+ Guardar actual", "+ Save Current"),
                            ButtonKind::Primary,
                            Some("plus"),
                            cx.listener(|this, _, _, cx| {
                                let n = this.workspaces.items.len() + 1;
                                let snap = capture_current_workspace(
                                    this,
                                    format!("{} {n}", tr("Espacio", "Workspace")),
                                );
                                this.workspaces.items.push(snap);
                                save_workspaces(&this.vault.root_dir, &this.workspaces.items);
                                this.toast(
                                    ToastKind::Success,
                                    tr("Espacio de trabajo guardado", "Workspace saved"),
                                );
                                cx.notify();
                            }),
                        ))
                        .child(button(
                            &t,
                            tr("Cerrar", "Close"),
                            ButtonKind::Ghost,
                            Some("x"),
                            cx.listener(|this, _, _, cx| {
                                this.workspaces.close();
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
    fn persists_workspaces_and_view_modes() {
        let tmp = std::env::temp_dir().join(format!("opal_ws_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        fs::create_dir_all(&tmp).unwrap();

        let snap = WorkspaceSnapshot {
            name: "Deep Work".into(),
            open_tabs: vec!["a.md".into(), "b.md".into()],
            active_path: Some("a.md".into()),
            left_sidebar_open: false,
            right_sidebar_open: true,
        };
        save_workspaces(&tmp, std::slice::from_ref(&snap));
        assert_eq!(load_workspaces(&tmp), vec![snap]);

        save_view_mode(&tmp, "notes/spec.md", ViewMode::Read);
        assert_eq!(
            preferred_view_mode(&tmp, "notes/spec.md"),
            Some(ViewMode::Read)
        );
        let _ = fs::remove_dir_all(&tmp);
    }
}
