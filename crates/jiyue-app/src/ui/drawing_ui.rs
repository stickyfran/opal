//! Freehand Drawing Editor (`.drawing` + SVG export, Noteriv parity):
//! Vector strokes with Pen, Line, Rect, and Eraser tools, color swatches, Undo/Clear, and
//! export to `<vault>/Attachments/<name>.drawing` + sibling `.svg`.

use std::fs;
use std::path::Path;
use std::time::{SystemTime, UNIX_EPOCH};

use gpui::{
    AnyElement, Context, MouseButton, MouseDownEvent, MouseMoveEvent, MouseUpEvent, PathBuilder,
    Rgba, canvas, div, point, prelude::*, px,
};
use serde::{Deserialize, Serialize};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button, segmented};

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq, Eq)]
pub enum DrawTool {
    #[default]
    Pen,
    Line,
    Rect,
    Eraser,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct DrawStroke {
    pub tool: DrawTool,
    pub color: String,
    pub width: f32,
    pub points: Vec<(f32, f32)>,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
pub struct DrawingDoc {
    pub width: f32,
    pub height: f32,
    pub strokes: Vec<DrawStroke>,
}

impl Default for DrawingDoc {
    fn default() -> Self {
        Self {
            width: 1200.0,
            height: 800.0,
            strokes: Vec::new(),
        }
    }
}

/// Exports vector strokes into a clean standalone SVG document.
pub fn to_svg(doc: &DrawingDoc) -> String {
    let mut s = format!(
        r#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {} {}" width="{}" height="{}">"#,
        doc.width, doc.height, doc.width, doc.height
    );
    s.push('\n');
    for stroke in &doc.strokes {
        if stroke.points.is_empty() {
            continue;
        }
        match stroke.tool {
            DrawTool::Pen => {
                let mut d = String::new();
                for (i, (x, y)) in stroke.points.iter().enumerate() {
                    if i == 0 {
                        d.push_str(&format!("M {x:.1} {y:.1}"));
                    } else {
                        d.push_str(&format!(" L {x:.1} {y:.1}"));
                    }
                }
                s.push_str(&format!(
                    r#"  <path d="{d}" fill="none" stroke="{}" stroke-width="{:.1}" stroke-linecap="round" stroke-linejoin="round"/>"#,
                    stroke.color, stroke.width
                ));
                s.push('\n');
            }
            DrawTool::Line => {
                let Some(&(x1, y1)) = stroke.points.first() else {
                    continue;
                };
                let Some(&(x2, y2)) = stroke.points.last() else {
                    continue;
                };
                s.push_str(&format!(
                    r#"  <line x1="{x1:.1}" y1="{y1:.1}" x2="{x2:.1}" y2="{y2:.1}" stroke="{}" stroke-width="{:.1}" stroke-linecap="round"/>"#,
                    stroke.color, stroke.width
                ));
                s.push('\n');
            }
            DrawTool::Rect => {
                let Some(&(x1, y1)) = stroke.points.first() else {
                    continue;
                };
                let Some(&(x2, y2)) = stroke.points.last() else {
                    continue;
                };
                let x = x1.min(x2);
                let y = y1.min(y2);
                let w = (x2 - x1).abs();
                let h = (y2 - y1).abs();
                s.push_str(&format!(
                    r#"  <rect x="{x:.1}" y="{y:.1}" width="{w:.1}" height="{h:.1}" fill="none" stroke="{}" stroke-width="{:.1}"/>"#,
                    stroke.color, stroke.width
                ));
                s.push('\n');
            }
            DrawTool::Eraser => {}
        }
    }
    s.push_str("</svg>\n");
    s
}

fn hex_to_rgba(hex: &str) -> Rgba {
    let h = hex.trim_start_matches('#');
    if h.len() == 6
        && let Ok(v) = u32::from_str_radix(h, 16)
    {
        return Rgba {
            r: ((v >> 16) & 0xff) as f32 / 255.0,
            g: ((v >> 8) & 0xff) as f32 / 255.0,
            b: (v & 0xff) as f32 / 255.0,
            a: 1.0,
        };
    }
    Rgba {
        r: 0.9,
        g: 0.9,
        b: 0.9,
        a: 1.0,
    }
}

const PALETTE: [&str; 6] = [
    "#E5E7EB", "#60A5FA", "#34D399", "#FBBF24", "#F87171", "#A78BFA",
];

#[derive(Clone, Debug)]
pub struct DrawingState {
    pub open: bool,
    pub tool: DrawTool,
    pub color: String,
    pub stroke_width: f32,
    pub doc: DrawingDoc,
    pub active_stroke: Option<DrawStroke>,
}

impl Default for DrawingState {
    fn default() -> Self {
        Self {
            open: false,
            tool: DrawTool::Pen,
            color: "#60A5FA".into(),
            stroke_width: 3.0,
            doc: DrawingDoc::default(),
            active_stroke: None,
        }
    }
}

impl DrawingState {
    pub fn close(&mut self) {
        self.open = false;
        self.active_stroke = None;
    }
}

pub fn open_drawing(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    app.drawing = DrawingState {
        open: true,
        ..DrawingState::default()
    };
    cx.notify();
}

pub fn save_drawing(vault_root: &Path, doc: &DrawingDoc) -> std::io::Result<String> {
    let dir = vault_root.join("Attachments");
    fs::create_dir_all(&dir)?;
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let stem = format!("drawing-{ts}");
    let json = serde_json::to_string_pretty(doc).unwrap_or_else(|_| "{}".into());
    fs::write(dir.join(format!("{stem}.drawing")), json)?;
    fs::write(dir.join(format!("{stem}.svg")), to_svg(doc))?;
    Ok(format!("{stem}.svg"))
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let st = &app.drawing;

    let mut strokes = st.doc.strokes.clone();
    if let Some(active) = &st.active_stroke {
        strokes.push(active.clone());
    }

    let surface = canvas(
        move |_, _, _| {},
        move |bounds, _, window, _| {
            let ox = f32::from(bounds.origin.x);
            let oy = f32::from(bounds.origin.y);
            for s in &strokes {
                if s.points.is_empty() {
                    continue;
                }
                let col = hex_to_rgba(&s.color);
                match s.tool {
                    DrawTool::Pen => {
                        let mut b = PathBuilder::stroke(px(s.width));
                        for (i, (x, y)) in s.points.iter().enumerate() {
                            if i == 0 {
                                b.move_to(point(px(ox + *x), px(oy + *y)));
                            } else {
                                b.line_to(point(px(ox + *x), px(oy + *y)));
                            }
                        }
                        if let Ok(path) = b.build() {
                            window.paint_path(path, col);
                        }
                    }
                    DrawTool::Line => {
                        let Some(&(x1, y1)) = s.points.first() else {
                            continue;
                        };
                        let Some(&(x2, y2)) = s.points.last() else {
                            continue;
                        };
                        let mut b = PathBuilder::stroke(px(s.width));
                        b.move_to(point(px(ox + x1), px(oy + y1)));
                        b.line_to(point(px(ox + x2), px(oy + y2)));
                        if let Ok(path) = b.build() {
                            window.paint_path(path, col);
                        }
                    }
                    DrawTool::Rect => {
                        let Some(&(x1, y1)) = s.points.first() else {
                            continue;
                        };
                        let Some(&(x2, y2)) = s.points.last() else {
                            continue;
                        };
                        let mut b = PathBuilder::stroke(px(s.width));
                        b.move_to(point(px(ox + x1), px(oy + y1)));
                        b.line_to(point(px(ox + x2), px(oy + y1)));
                        b.line_to(point(px(ox + x2), px(oy + y2)));
                        b.line_to(point(px(ox + x1), px(oy + y2)));
                        b.close();
                        if let Ok(path) = b.build() {
                            window.paint_path(path, col);
                        }
                    }
                    DrawTool::Eraser => {}
                }
            }
        },
    )
    .size_full();

    let tool_idx = match st.tool {
        DrawTool::Pen => 0,
        DrawTool::Line => 1,
        DrawTool::Rect => 2,
        DrawTool::Eraser => 3,
    };

    let mut swatches = div().flex().items_center().gap(px(4.0));
    for (ci, hex) in PALETTE.iter().enumerate() {
        let h = hex.to_string();
        let active = st.color == *hex;
        swatches = swatches.child(
            div()
                .id(("draw_color", ci))
                .w(px(18.0))
                .h(px(18.0))
                .rounded(px(999.0))
                .bg(hex_to_rgba(hex))
                .border_1()
                .border_color(if active { t.tx } else { t.border_subtle })
                .cursor_pointer()
                .on_mouse_down(
                    MouseButton::Left,
                    cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                        this.drawing.color = h.clone();
                        cx.notify();
                    }),
                ),
        );
    }

    div()
        .id("drawing_overlay")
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
                .px(px(16.0))
                .py(px(10.0))
                .border_b_1()
                .border_color(t.border_subtle)
                .bg(t.panel)
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(px(10.0))
                        .child(icon("pencil", 17.0, t.ac))
                        .child(segmented(
                            &t,
                            &[
                                tr("Lápiz", "Pen"),
                                tr("Línea", "Line"),
                                tr("Rect", "Rect"),
                                tr("Borrador", "Eraser"),
                            ],
                            tool_idx,
                            std::rc::Rc::new(cx.listener(|this, &idx, _, cx| {
                                this.drawing.tool = match idx {
                                    1 => DrawTool::Line,
                                    2 => DrawTool::Rect,
                                    3 => DrawTool::Eraser,
                                    _ => DrawTool::Pen,
                                };
                                cx.notify();
                            })),
                        ))
                        .child(swatches),
                )
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(px(6.0))
                        .child(button(
                            &t,
                            tr("Deshacer", "Undo"),
                            ButtonKind::Secondary,
                            None,
                            cx.listener(|this, _, _, cx| {
                                this.drawing.doc.strokes.pop();
                                cx.notify();
                            }),
                        ))
                        .child(button(
                            &t,
                            tr("Limpiar", "Clear"),
                            ButtonKind::Ghost,
                            Some("trash"),
                            cx.listener(|this, _, _, cx| {
                                this.drawing.doc.strokes.clear();
                                cx.notify();
                            }),
                        ))
                        .child(button(
                            &t,
                            tr("Guardar SVG", "Save SVG"),
                            ButtonKind::Primary,
                            Some("check"),
                            cx.listener(|this, _, _, cx| {
                                match save_drawing(&this.vault.root_dir, &this.drawing.doc) {
                                    Ok(svg_name) => {
                                        this.toast(
                                            ToastKind::Success,
                                            format!(
                                                "{}: Attachments/{svg_name}",
                                                tr("Dibujo guardado", "Drawing saved")
                                            ),
                                        );
                                        this.drawing.close();
                                    }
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
                                this.drawing.close();
                                cx.notify();
                            }),
                        )),
                ),
        )
        .child(
            div()
                .id("draw_surface")
                .flex_1()
                .w_full()
                .min_h_0()
                .bg(t.surface)
                .cursor_crosshair()
                .child(surface)
                .on_mouse_down(
                    MouseButton::Left,
                    cx.listener(|this, ev: &MouseDownEvent, _, cx| {
                        let x = f32::from(ev.position.x);
                        let y = f32::from(ev.position.y) - 52.0;
                        if this.drawing.tool == DrawTool::Eraser {
                            this.drawing.doc.strokes.retain(|s| {
                                !s.points
                                    .iter()
                                    .any(|(px_, py_)| (px_ - x).hypot(py_ - y) < 20.0)
                            });
                        } else {
                            this.drawing.active_stroke = Some(DrawStroke {
                                tool: this.drawing.tool,
                                color: this.drawing.color.clone(),
                                width: this.drawing.stroke_width,
                                points: vec![(x, y)],
                            });
                        }
                        cx.notify();
                    }),
                )
                .on_mouse_move(cx.listener(|this, ev: &MouseMoveEvent, _, cx| {
                    if let Some(stroke) = &mut this.drawing.active_stroke {
                        let x = f32::from(ev.position.x);
                        let y = f32::from(ev.position.y) - 52.0;
                        if stroke.tool == DrawTool::Pen {
                            stroke.points.push((x, y));
                        } else if stroke.points.len() > 1 {
                            stroke.points[1] = (x, y);
                        } else {
                            stroke.points.push((x, y));
                        }
                        cx.notify();
                    }
                }))
                .on_mouse_up(
                    MouseButton::Left,
                    cx.listener(|this, _: &MouseUpEvent, _, cx| {
                        if let Some(stroke) = this.drawing.active_stroke.take() {
                            this.drawing.doc.strokes.push(stroke);
                            cx.notify();
                        }
                    }),
                ),
        )
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exports_strokes_to_svg() {
        let doc = DrawingDoc {
            width: 800.0,
            height: 600.0,
            strokes: vec![
                DrawStroke {
                    tool: DrawTool::Pen,
                    color: "#ff0000".into(),
                    width: 2.0,
                    points: vec![(10.0, 20.0), (30.0, 40.0)],
                },
                DrawStroke {
                    tool: DrawTool::Rect,
                    color: "#00ff00".into(),
                    width: 3.0,
                    points: vec![(0.0, 0.0), (50.0, 60.0)],
                },
            ],
        };
        let svg = to_svg(&doc);
        assert!(svg.contains("<svg"));
        assert!(svg.contains("<path d=\"M 10.0 20.0 L 30.0 40.0\""));
        assert!(svg.contains("<rect x=\"0.0\" y=\"0.0\" width=\"50.0\" height=\"60.0\""));
    }
}
