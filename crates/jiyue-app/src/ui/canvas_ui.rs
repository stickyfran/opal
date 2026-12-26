//! Infinite Canvas / Whiteboard (JSON Canvas 1.0, Noteriv parity):
//! Supports text cards, sticky notes (6 colors), file/link nodes, edges connecting nodes,
//! pan/zoom controls, and saving `.canvas` JSON files inside the vault.

use std::fs;
use std::path::Path;

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, PathBuilder, Rgba, SharedString,
    canvas, div, point, prelude::*, px,
};
use serde::{Deserialize, Serialize};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct CanvasNode {
    pub id: String,
    #[serde(rename = "type")]
    pub kind: String,
    pub x: f32,
    pub y: f32,
    pub width: f32,
    pub height: f32,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub text: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub file: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub struct CanvasEdge {
    pub id: String,
    #[serde(rename = "fromNode")]
    pub from_node: String,
    #[serde(rename = "toNode")]
    pub to_node: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
}

#[derive(Clone, Debug, Default, Serialize, Deserialize, PartialEq)]
pub struct CanvasDoc {
    pub nodes: Vec<CanvasNode>,
    pub edges: Vec<CanvasEdge>,
}

impl CanvasDoc {
    pub fn from_json(raw: &str) -> Result<Self, serde_json::Error> {
        serde_json::from_str(raw)
    }

    pub fn to_json(&self) -> String {
        serde_json::to_string_pretty(self).unwrap_or_else(|_| r#"{"nodes":[],"edges":[]}"#.into())
    }
}

fn sticky_bg(color: Option<&str>, fallback: Rgba) -> Rgba {
    match color {
        Some("1") => Rgba {
            r: 0.90,
            g: 0.35,
            b: 0.35,
            a: 0.22,
        },
        Some("2") => Rgba {
            r: 0.95,
            g: 0.62,
            b: 0.22,
            a: 0.22,
        },
        Some("3") => Rgba {
            r: 0.96,
            g: 0.84,
            b: 0.28,
            a: 0.22,
        },
        Some("4") => Rgba {
            r: 0.34,
            g: 0.78,
            b: 0.45,
            a: 0.22,
        },
        Some("5") => Rgba {
            r: 0.31,
            g: 0.70,
            b: 0.92,
            a: 0.22,
        },
        Some("6") => Rgba {
            r: 0.68,
            g: 0.48,
            b: 0.92,
            a: 0.22,
        },
        _ => fallback,
    }
}

#[derive(Clone, Debug)]
pub struct CanvasState {
    pub open: bool,
    pub file_name: String,
    pub doc: CanvasDoc,
    pub pan_x: f32,
    pub pan_y: f32,
    pub zoom: f32,
    pub selected_id: Option<String>,
    pub connect_from: Option<String>,
    pub next_seq: usize,
}

impl Default for CanvasState {
    fn default() -> Self {
        Self {
            open: false,
            file_name: "Board.canvas".into(),
            doc: CanvasDoc::default(),
            pan_x: 0.0,
            pan_y: 0.0,
            zoom: 1.0,
            selected_id: None,
            connect_from: None,
            next_seq: 1,
        }
    }
}

impl CanvasState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_canvas(app: &mut RustdianApp, rel_path: Option<&str>, cx: &mut Context<RustdianApp>) {
    let name = rel_path.unwrap_or("Board.canvas").to_string();
    let full = app.vault.root_dir.join(&name);
    let doc = fs::read_to_string(&full)
        .ok()
        .and_then(|s| CanvasDoc::from_json(&s).ok())
        .unwrap_or_default();
    let next_seq = doc.nodes.len() + doc.edges.len() + 1;
    app.canvas = CanvasState {
        open: true,
        file_name: name,
        doc,
        pan_x: 0.0,
        pan_y: 0.0,
        zoom: 1.0,
        selected_id: None,
        connect_from: None,
        next_seq,
    };
    cx.notify();
}

pub fn save_canvas(vault_root: &Path, state: &CanvasState) -> std::io::Result<()> {
    let full = vault_root.join(&state.file_name);
    if let Some(p) = full.parent() {
        fs::create_dir_all(p)?;
    }
    fs::write(full, state.doc.to_json())
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let st = &app.canvas;
    let zoom = st.zoom.clamp(0.4, 2.5);
    let pan_x = st.pan_x;
    let pan_y = st.pan_y;

    let nodes_snapshot = st.doc.nodes.clone();
    let edges_snapshot = st.doc.edges.clone();

    // Edge lines painted on a GPUI canvas layer
    let edge_layer = canvas(
        move |_, _, _| {},
        move |bounds, _, window, _| {
            let origin_x = f32::from(bounds.origin.x);
            let origin_y = f32::from(bounds.origin.y);
            for edge in &edges_snapshot {
                let Some(a) = nodes_snapshot.iter().find(|n| n.id == edge.from_node) else {
                    continue;
                };
                let Some(b) = nodes_snapshot.iter().find(|n| n.id == edge.to_node) else {
                    continue;
                };
                let ax = origin_x + (a.x + a.width * 0.5) * zoom + pan_x;
                let ay = origin_y + (a.y + a.height * 0.5) * zoom + pan_y;
                let bx = origin_x + (b.x + b.width * 0.5) * zoom + pan_x;
                let by = origin_y + (b.y + b.height * 0.5) * zoom + pan_y;
                let mut builder = PathBuilder::stroke(px(2.0));
                builder.move_to(point(px(ax), px(ay)));
                builder.line_to(point(px(bx), px(by)));
                if let Ok(path) = builder.build() {
                    window.paint_path(path, t.ac);
                }
            }
        },
    )
    .absolute()
    .inset_0();

    let mut stage = div()
        .id("canvas_stage")
        .flex_1()
        .min_h_0()
        .w_full()
        .relative()
        .overflow_hidden()
        .bg(t.canvas)
        .child(edge_layer);

    for (ni, node) in st.doc.nodes.iter().enumerate() {
        let is_selected = st.selected_id.as_deref() == Some(&node.id);
        let node_id = node.id.clone();
        let label = node
            .text
            .clone()
            .or_else(|| node.file.clone())
            .or_else(|| node.url.clone())
            .unwrap_or_default();
        stage = stage.child(
            div()
                .id(("canvas_node", ni))
                .absolute()
                .left(px(node.x * zoom + pan_x))
                .top(px(node.y * zoom + pan_y))
                .w(px(node.width * zoom))
                .h(px(node.height * zoom))
                .p(px(12.0 * zoom))
                .rounded(px(8.0))
                .bg(sticky_bg(node.color.as_deref(), t.surface))
                .border_1()
                .border_color(if is_selected { t.ac } else { t.border_default })
                .cursor_pointer()
                .overflow_hidden()
                .child(
                    div()
                        .text_size(px((13.0 * zoom).clamp(10.0, 22.0)))
                        .text_color(t.tx)
                        .child(SharedString::from(label)),
                )
                .on_mouse_down(
                    MouseButton::Left,
                    cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                        if let Some(from) = this.canvas.connect_from.take()
                            && from != node_id
                        {
                            let eid = format!("edge_{}", this.canvas.next_seq);
                            this.canvas.next_seq += 1;
                            this.canvas.doc.edges.push(CanvasEdge {
                                id: eid,
                                from_node: from,
                                to_node: node_id.clone(),
                                label: None,
                            });
                        }
                        this.canvas.selected_id = Some(node_id.clone());
                        cx.stop_propagation();
                        cx.notify();
                    }),
                ),
        );
    }

    let toolbar = div()
        .flex()
        .items_center()
        .justify_between()
        .px(px(16.0))
        .py(px(10.0))
        .border_b_1()
        .border_color(t.border_subtle)
        .bg(t.panel)
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(8.0))
                .child(icon("layout-columns", 17.0, t.ac))
                .child(
                    div()
                        .text_size(px(14.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(SharedString::from(format!(
                            "{} — {}",
                            tr("Lienzo", "Canvas"),
                            st.file_name
                        ))),
                ),
        )
        .child(
            div()
                .flex()
                .items_center()
                .gap(px(6.0))
                .child(button(
                    &t,
                    tr("+ Tarjeta", "+ Card"),
                    ButtonKind::Secondary,
                    Some("plus"),
                    cx.listener(|this, _, _, cx| {
                        let seq = this.canvas.next_seq;
                        this.canvas.next_seq += 1;
                        let offset = ((seq % 6) as f32) * 32.0;
                        this.canvas.doc.nodes.push(CanvasNode {
                            id: format!("node_{seq}"),
                            kind: "text".into(),
                            x: 80.0 + offset,
                            y: 80.0 + offset,
                            width: 220.0,
                            height: 110.0,
                            text: Some(format!("{} #{seq}", tr("Idea", "Card"))),
                            file: None,
                            url: None,
                            color: None,
                        });
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    tr("+ Nota adhesiva", "+ Sticky"),
                    ButtonKind::Secondary,
                    Some("sparkles"),
                    cx.listener(|this, _, _, cx| {
                        let seq = this.canvas.next_seq;
                        this.canvas.next_seq += 1;
                        let color = ((seq % 6) + 1).to_string();
                        let offset = ((seq % 6) as f32) * 36.0;
                        this.canvas.doc.nodes.push(CanvasNode {
                            id: format!("sticky_{seq}"),
                            kind: "text".into(),
                            x: 180.0 + offset,
                            y: 120.0 + offset,
                            width: 190.0,
                            height: 120.0,
                            text: Some(format!("{} #{seq}", tr("Nota", "Note"))),
                            file: None,
                            url: None,
                            color: Some(color),
                        });
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    if st.connect_from.is_some() {
                        tr("Elige destino…", "Pick target…")
                    } else {
                        tr("Conectar", "Connect")
                    },
                    ButtonKind::Secondary,
                    Some("link"),
                    cx.listener(|this, _, _, cx| {
                        this.canvas.connect_from = this.canvas.selected_id.clone();
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    tr("Borrar", "Delete"),
                    ButtonKind::Ghost,
                    Some("trash"),
                    cx.listener(|this, _, _, cx| {
                        if let Some(sel) = this.canvas.selected_id.take() {
                            this.canvas.doc.nodes.retain(|n| n.id != sel);
                            this.canvas
                                .doc
                                .edges
                                .retain(|e| e.from_node != sel && e.to_node != sel);
                        }
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    "-",
                    ButtonKind::Ghost,
                    None,
                    cx.listener(|this, _, _, cx| {
                        this.canvas.zoom = (this.canvas.zoom - 0.15).max(0.4);
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    "+",
                    ButtonKind::Ghost,
                    None,
                    cx.listener(|this, _, _, cx| {
                        this.canvas.zoom = (this.canvas.zoom + 0.15).min(2.5);
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    tr("Guardar", "Save"),
                    ButtonKind::Primary,
                    Some("check"),
                    cx.listener(|this, _, _, cx| {
                        match save_canvas(&this.vault.root_dir, &this.canvas) {
                            Ok(()) => this
                                .toast(ToastKind::Success, tr("Lienzo guardado", "Canvas saved")),
                            Err(e) => this.toast(ToastKind::Error, format!("{e}")),
                        }
                        cx.notify();
                    }),
                ))
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        this.canvas.close();
                        cx.notify();
                    }),
                )),
        );

    div()
        .id("canvas_overlay")
        .absolute()
        .inset_0()
        .bg(t.canvas)
        .flex()
        .flex_col()
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(toolbar)
        .child(stage)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn json_canvas_roundtrip() {
        let doc = CanvasDoc {
            nodes: vec![CanvasNode {
                id: "n1".into(),
                kind: "text".into(),
                x: 10.0,
                y: 20.0,
                width: 200.0,
                height: 100.0,
                text: Some("Hello Canvas".into()),
                file: None,
                url: None,
                color: Some("3".into()),
            }],
            edges: vec![CanvasEdge {
                id: "e1".into(),
                from_node: "n1".into(),
                to_node: "n2".into(),
                label: Some("links".into()),
            }],
        };
        let json = doc.to_json();
        let parsed = CanvasDoc::from_json(&json).unwrap();
        assert_eq!(parsed, doc);
    }
}
