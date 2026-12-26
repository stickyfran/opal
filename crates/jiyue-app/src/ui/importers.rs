//! Multi-format Importers & Pure-Rust ZIP Export (Noteriv parity):
//! - Evernote `.enex` -> Markdown notes with YAML frontmatter
//! - Google Keep `.json` -> Markdown with labels as tags and checklist items
//! - Roam Research `.json` -> indented bullet outlines
//! - Notion folder -> strips trailing 32-hex IDs from `.md` filenames
//! - CSV -> Markdown table
//! - HTML -> clean Markdown
//! - Pure-Rust PKZIP stored archive writer (CRC32 + local/central headers, zero extra crates).

use std::fs::{self, File};
use std::io::Write;
use std::path::Path;

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, PathPromptOptions, SharedString, div, prelude::*,
    px,
};
use serde_json::Value;

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

// ---------------------------------------------------------------------------
// Pure-Rust CRC32 & PKZIP (STORE method, zero dependencies)
// ---------------------------------------------------------------------------

pub fn crc32(data: &[u8]) -> u32 {
    let mut crc = 0xFFFF_FFFFu32;
    for &b in data {
        crc ^= b as u32;
        for _ in 0..8 {
            let mask = (crc & 1).wrapping_neg();
            crc = (crc >> 1) ^ (0xEDB8_8320 & mask);
        }
    }
    !crc
}

/// Writes a valid standard `.zip` archive using uncompressed STORE entries.
pub fn write_zip(dest: &Path, entries: &[(String, Vec<u8>)]) -> std::io::Result<()> {
    let mut out = File::create(dest)?;
    let mut central = Vec::<u8>::new();
    let mut offset = 0u32;

    for (raw_name, data) in entries {
        let name = raw_name.replace('\\', "/");
        let name_bytes = name.as_bytes();
        let crc = crc32(data);
        let size = data.len() as u32;

        // Local file header
        out.write_all(&0x0403_4b50u32.to_le_bytes())?;
        out.write_all(&20u16.to_le_bytes())?; // version needed
        out.write_all(&0x0800u16.to_le_bytes())?; // UTF-8 flag
        out.write_all(&0u16.to_le_bytes())?; // method = STORE
        out.write_all(&0u16.to_le_bytes())?; // mod time
        out.write_all(&0u16.to_le_bytes())?; // mod date
        out.write_all(&crc.to_le_bytes())?;
        out.write_all(&size.to_le_bytes())?;
        out.write_all(&size.to_le_bytes())?;
        out.write_all(&(name_bytes.len() as u16).to_le_bytes())?;
        out.write_all(&0u16.to_le_bytes())?; // extra len
        out.write_all(name_bytes)?;
        out.write_all(data)?;

        // Central directory header
        central.extend_from_slice(&0x0201_4b50u32.to_le_bytes());
        central.extend_from_slice(&20u16.to_le_bytes()); // version made by
        central.extend_from_slice(&20u16.to_le_bytes()); // version needed
        central.extend_from_slice(&0x0800u16.to_le_bytes()); // UTF-8 flag
        central.extend_from_slice(&0u16.to_le_bytes()); // method = STORE
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&crc.to_le_bytes());
        central.extend_from_slice(&size.to_le_bytes());
        central.extend_from_slice(&size.to_le_bytes());
        central.extend_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes()); // extra len
        central.extend_from_slice(&0u16.to_le_bytes()); // comment len
        central.extend_from_slice(&0u16.to_le_bytes()); // disk number
        central.extend_from_slice(&0u16.to_le_bytes()); // internal attr
        central.extend_from_slice(&0u32.to_le_bytes()); // external attr
        central.extend_from_slice(&offset.to_le_bytes());
        central.extend_from_slice(name_bytes);

        offset = offset
            .saturating_add(30)
            .saturating_add(name_bytes.len() as u32)
            .saturating_add(size);
    }

    let cd_offset = offset;
    let cd_size = central.len() as u32;
    let count = entries.len() as u16;

    out.write_all(&central)?;
    // End of central directory record
    out.write_all(&0x0605_4b50u32.to_le_bytes())?;
    out.write_all(&0u16.to_le_bytes())?;
    out.write_all(&0u16.to_le_bytes())?;
    out.write_all(&count.to_le_bytes())?;
    out.write_all(&count.to_le_bytes())?;
    out.write_all(&cd_size.to_le_bytes())?;
    out.write_all(&cd_offset.to_le_bytes())?;
    out.write_all(&0u16.to_le_bytes())?;
    Ok(())
}

/// Collects every non-hidden file in `vault_root` and writes `<vault>.zip`.
pub fn export_vault_zip(vault_root: &Path, dest: &Path) -> std::io::Result<usize> {
    let mut entries = Vec::new();
    collect_files(vault_root, vault_root, &mut entries);
    write_zip(dest, &entries)?;
    Ok(entries.len())
}

fn collect_files(root: &Path, dir: &Path, out: &mut Vec<(String, Vec<u8>)>) {
    let Ok(rd) = fs::read_dir(dir) else { return };
    for entry in rd.flatten() {
        let path = entry.path();
        let name = entry.file_name().to_string_lossy().to_string();
        if name.starts_with('.') {
            continue;
        }
        if path.is_dir() {
            collect_files(root, &path, out);
        } else if let Ok(bytes) = fs::read(&path)
            && let Ok(rel) = path.strip_prefix(root)
        {
            out.push((rel.to_string_lossy().replace('\\', "/"), bytes));
        }
    }
}

// ---------------------------------------------------------------------------
// Format Converters
// ---------------------------------------------------------------------------

pub fn strip_notion_id(name: &str) -> String {
    let (stem, ext) = match name.rsplit_once('.') {
        Some((s, e)) => (s, Some(e)),
        None => (name, None),
    };
    let trimmed = stem.trim_end();
    let cleaned = if trimmed.len() > 33 {
        let tail = &trimmed[trimmed.len() - 32..];
        let sep = trimmed.as_bytes()[trimmed.len() - 33];
        if sep == b' ' && tail.bytes().all(|b| b.is_ascii_hexdigit()) {
            trimmed[..trimmed.len() - 33].trim_end()
        } else {
            trimmed
        }
    } else {
        trimmed
    };
    match ext {
        Some(e) => format!("{cleaned}.{e}"),
        None => cleaned.to_string(),
    }
}

pub fn html_to_markdown(html: &str) -> String {
    let mut s = html
        .replace("\r\n", "\n")
        .replace("<br>", "\n")
        .replace("<br/>", "\n")
        .replace("<br />", "\n")
        .replace("</h1>", "\n\n")
        .replace("</h2>", "\n\n")
        .replace("</h3>", "\n\n")
        .replace("</p>", "\n\n")
        .replace("</div>", "\n")
        .replace("</li>", "\n")
        .replace("<h1>", "# ")
        .replace("<h2>", "## ")
        .replace("<h3>", "### ")
        .replace("<li>", "- ")
        .replace("<strong>", "**")
        .replace("</strong>", "**")
        .replace("<b>", "**")
        .replace("</b>", "**")
        .replace("<em>", "*")
        .replace("</em>", "*")
        .replace("<i>", "*")
        .replace("</i>", "*")
        .replace("<code>", "`")
        .replace("</code>", "`");

    // Strip remaining HTML tags
    let mut out = String::with_capacity(s.len());
    let mut in_tag = false;
    for ch in s.drain(..) {
        if ch == '<' {
            in_tag = true;
        } else if ch == '>' {
            in_tag = false;
        } else if !in_tag {
            out.push(ch);
        }
    }
    out.replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&nbsp;", " ")
        .trim()
        .to_string()
}

pub fn csv_to_markdown_table(csv: &str) -> String {
    let normalized = csv.replace("\r\n", "\n");
    let lines: Vec<&str> = normalized
        .lines()
        .filter(|l| !l.trim().is_empty())
        .collect();
    if lines.is_empty() {
        return String::new();
    }
    let parse_row = |line: &str| -> Vec<String> {
        line.split(',')
            .map(|c| c.trim().trim_matches('"').to_string())
            .collect()
    };
    let headers = parse_row(lines[0]);
    let mut out = vec![
        format!("| {} |", headers.join(" | ")),
        format!(
            "| {} |",
            headers
                .iter()
                .map(|_| "---")
                .collect::<Vec<_>>()
                .join(" | ")
        ),
    ];
    for line in lines.iter().skip(1) {
        let cells = parse_row(line);
        out.push(format!("| {} |", cells.join(" | ")));
    }
    out.join("\n") + "\n"
}

pub fn convert_keep_json(json_str: &str) -> Option<(String, String)> {
    let v: Value = serde_json::from_str(json_str).ok()?;
    let title = v
        .get("title")
        .and_then(Value::as_str)
        .unwrap_or("Keep Note")
        .trim();
    let title = if title.is_empty() { "Keep Note" } else { title };
    let tags: Vec<&str> = v
        .get("labels")
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|item| item.get("name").and_then(Value::as_str))
                .collect()
        })
        .unwrap_or_default();
    let mut md = String::new();
    if !tags.is_empty() {
        md.push_str("---\ntags: [");
        md.push_str(&tags.join(", "));
        md.push_str("]\n---\n\n");
    }
    md.push_str(&format!("# {title}\n\n"));
    if let Some(text) = v.get("textContent").and_then(Value::as_str)
        && !text.trim().is_empty()
    {
        md.push_str(text.trim());
        md.push('\n');
    }
    if let Some(items) = v.get("listContent").and_then(Value::as_array) {
        for item in items {
            let checked = item
                .get("isChecked")
                .and_then(Value::as_bool)
                .unwrap_or(false);
            let txt = item
                .get("text")
                .and_then(Value::as_str)
                .unwrap_or("")
                .trim();
            md.push_str(&format!("- [{}] {txt}\n", if checked { "x" } else { " " }));
        }
    }
    Some((title.to_string(), md))
}

pub fn convert_roam_json(json_str: &str) -> Vec<(String, String)> {
    fn render_children(children: &[Value], depth: usize, out: &mut String) {
        for node in children {
            if let Some(s) = node.get("string").and_then(Value::as_str) {
                out.push_str(&format!("{}- {}\n", "  ".repeat(depth), s.trim()));
            }
            if let Some(sub) = node.get("children").and_then(Value::as_array) {
                render_children(sub, depth + 1, out);
            }
        }
    }

    let Ok(Value::Array(pages)) = serde_json::from_str::<Value>(json_str) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    for page in pages {
        let title = page
            .get("title")
            .and_then(Value::as_str)
            .unwrap_or("Roam Page")
            .trim()
            .to_string();
        let mut md = format!("# {title}\n\n");
        if let Some(children) = page.get("children").and_then(Value::as_array) {
            render_children(children, 0, &mut md);
        }
        out.push((title, md));
    }
    out
}

pub fn convert_enex(xml: &str) -> Vec<(String, String)> {
    let mut notes = Vec::new();
    let mut search = 0;
    while let Some(start) = xml[search..].find("<note>") {
        let s = search + start + 6;
        let Some(end_rel) = xml[s..].find("</note>") else {
            break;
        };
        let block = &xml[s..s + end_rel];
        let title = extract_tag(block, "title").unwrap_or_else(|| "Evernote Note".into());
        let raw_content = extract_tag(block, "content").unwrap_or_default();
        let stripped = raw_content
            .trim()
            .trim_start_matches("<![CDATA[")
            .trim_end_matches("]]>");
        let body = html_to_markdown(stripped);
        let md = format!("---\nsource: evernote\n---\n\n# {title}\n\n{body}\n");
        notes.push((title, md));
        search = s + end_rel + 7;
    }
    notes
}

fn extract_tag(xml: &str, tag: &str) -> Option<String> {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    let s = xml.find(&open)? + open.len();
    let e = xml[s..].find(&close)? + s;
    Some(xml[s..e].trim().to_string())
}

fn safe_filename(title: &str) -> String {
    let cleaned: String = title
        .chars()
        .map(|c| match c {
            '<' | '>' | ':' | '"' | '/' | '\\' | '|' | '?' | '*' => '-',
            _ => c,
        })
        .collect();
    let t = cleaned.trim();
    if t.is_empty() {
        "Imported".into()
    } else {
        t.to_string()
    }
}

#[derive(Clone, Debug, Default)]
pub struct ImportersState {
    pub open: bool,
    pub last_status: Option<String>,
}

impl ImportersState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_importers(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    app.importers.open = true;
    cx.notify();
}

fn import_picked_file(
    app: &mut RustdianApp,
    src: &Path,
    kind: &str,
    cx: &mut Context<RustdianApp>,
) {
    let dest_dir = app.vault.root_dir.join("Imported");
    let _ = fs::create_dir_all(&dest_dir);
    let mut written = 0usize;

    match kind {
        "enex" => {
            if let Ok(xml) = fs::read_to_string(src) {
                for (title, md) in convert_enex(&xml) {
                    if fs::write(dest_dir.join(format!("{}.md", safe_filename(&title))), md).is_ok()
                    {
                        written += 1;
                    }
                }
            }
        }
        "keep" => {
            if let Ok(raw) = fs::read_to_string(src)
                && let Some((title, md)) = convert_keep_json(&raw)
                && fs::write(dest_dir.join(format!("{}.md", safe_filename(&title))), md).is_ok()
            {
                written = 1;
            }
        }
        "roam" => {
            if let Ok(raw) = fs::read_to_string(src) {
                for (title, md) in convert_roam_json(&raw) {
                    if fs::write(dest_dir.join(format!("{}.md", safe_filename(&title))), md).is_ok()
                    {
                        written += 1;
                    }
                }
            }
        }
        "csv" => {
            if let Ok(raw) = fs::read_to_string(src) {
                let stem = src
                    .file_stem()
                    .map(|s| s.to_string_lossy().to_string())
                    .unwrap_or_else(|| "table".into());
                let md = format!("# {stem}\n\n{}", csv_to_markdown_table(&raw));
                if fs::write(dest_dir.join(format!("{}.md", safe_filename(&stem))), md).is_ok() {
                    written = 1;
                }
            }
        }
        "html" => {
            if let Ok(raw) = fs::read_to_string(src) {
                let stem = src
                    .file_stem()
                    .map(|s| s.to_string_lossy().to_string())
                    .unwrap_or_else(|| "page".into());
                let md = html_to_markdown(&raw);
                if fs::write(dest_dir.join(format!("{}.md", safe_filename(&stem))), md).is_ok() {
                    written = 1;
                }
            }
        }
        "notion" => {
            if let Ok(rd) = fs::read_dir(src) {
                for entry in rd.flatten() {
                    let p = entry.path();
                    if p.extension().and_then(|e| e.to_str()) == Some("md")
                        && let Ok(content) = fs::read_to_string(&p)
                    {
                        let orig = entry.file_name().to_string_lossy().to_string();
                        let clean = strip_notion_id(&orig);
                        if fs::write(dest_dir.join(clean), content).is_ok() {
                            written += 1;
                        }
                    }
                }
            }
        }
        _ => {}
    }

    if written > 0 {
        app.vault.reload_from_disk(&[], &[]);
        let msg = format!(
            "{written} {}",
            crate::i18n::tr(
                "notas importadas en Imported/",
                "notes imported into Imported/"
            )
        );
        app.importers.last_status = Some(msg.clone());
        app.toast(ToastKind::Success, msg);
    } else {
        app.toast(
            ToastKind::Warn,
            crate::i18n::tr("No se importaron notas", "No notes imported"),
        );
    }
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;

    let formats = [
        ("enex", tr("Evernote (.enex)", "Evernote (.enex)"), false),
        (
            "keep",
            tr("Google Keep (.json)", "Google Keep (.json)"),
            false,
        ),
        (
            "roam",
            tr("Roam Research (.json)", "Roam Research (.json)"),
            false,
        ),
        (
            "notion",
            tr("Carpeta Notion (.md)", "Notion Folder (.md)"),
            true,
        ),
        ("csv", tr("Tabla CSV (.csv)", "CSV Table (.csv)"), false),
        (
            "html",
            tr("Página HTML (.html)", "HTML Page (.html)"),
            false,
        ),
    ];

    let mut grid = div().flex().flex_col().gap(px(10.0)).p(px(20.0));
    for (kind, label, is_dir) in &formats {
        let kind_owned = kind.to_string();
        let pick_dirs = *is_dir;
        grid = grid.child(
            div()
                .p(px(12.0))
                .rounded(px(8.0))
                .bg(t.surface)
                .border_1()
                .border_color(t.border_subtle)
                .flex()
                .items_center()
                .justify_between()
                .child(
                    div()
                        .text_size(px(13.0))
                        .text_color(t.tx)
                        .child(SharedString::from(label.to_string())),
                )
                .child(button(
                    &t,
                    if pick_dirs {
                        tr("Elegir carpeta", "Choose Folder")
                    } else {
                        tr("Elegir archivo", "Choose File")
                    },
                    ButtonKind::Secondary,
                    Some("folder-open"),
                    cx.listener(move |_, _, _, cx| {
                        let rx = cx.prompt_for_paths(PathPromptOptions {
                            files: !pick_dirs,
                            directories: pick_dirs,
                            multiple: false,
                            prompt: None,
                        });
                        let k = kind_owned.clone();
                        cx.spawn(async move |this, cx| {
                            if let Ok(Ok(Some(paths))) = rx.await
                                && let Some(src) = paths.into_iter().next()
                            {
                                let _ = this.update(cx, |app, cx| {
                                    import_picked_file(app, &src, &k, cx);
                                });
                            }
                        })
                        .detach();
                    }),
                )),
        );
    }

    // ZIP Export row
    grid = grid.child(
        div()
            .mt(px(8.0))
            .p(px(12.0))
            .rounded(px(8.0))
            .bg(t.panel)
            .border_1()
            .border_color(t.border_subtle)
            .flex()
            .items_center()
            .justify_between()
            .child(
                div()
                    .text_size(px(13.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(t.tx)
                    .child(tr(
                        "Exportar bóveda completa como ZIP",
                        "Export Whole Vault as ZIP",
                    )),
            )
            .child(button(
                &t,
                tr("Exportar .zip", "Export .zip"),
                ButtonKind::Primary,
                Some("download"),
                cx.listener(|this, _, _, cx| {
                    let dest = this.vault.root_dir.join("opal-vault-export.zip");
                    match export_vault_zip(&this.vault.root_dir, &dest) {
                        Ok(n) => this.toast(
                            ToastKind::Success,
                            format!(
                                "{n} {} -> opal-vault-export.zip",
                                tr("archivos guardados", "files saved")
                            ),
                        ),
                        Err(e) => this.toast(ToastKind::Error, format!("{e}")),
                    }
                    cx.notify();
                }),
            )),
    );

    if let Some(status) = &app.importers.last_status {
        grid = grid.child(
            div()
                .text_size(px(12.0))
                .text_color(t.ac)
                .child(SharedString::from(status.clone())),
        );
    }

    div()
        .id("importers_overlay")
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
                        .child(icon("download", 18.0, t.ac))
                        .child(
                            div()
                                .text_size(px(16.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(tr("Importadores y ZIP", "Importers & ZIP Export")),
                        ),
                )
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        this.importers.close();
                        cx.notify();
                    }),
                )),
        )
        .child(grid)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn converts_all_formats_and_writes_valid_zip() {
        assert_eq!(
            strip_notion_id("My Page 0123456789abcdef0123456789abcdef.md"),
            "My Page.md"
        );
        assert!(html_to_markdown("<h1>Hi</h1><p><b>Bold</b></p>").contains("# Hi"));
        let table = csv_to_markdown_table("a,b\n1,2\n");
        assert!(table.contains("| a | b |"));
        assert!(table.contains("| 1 | 2 |"));

        let keep = r#"{"title":"Shop","labels":[{"name":"home"}],"listContent":[{"text":"Milk","isChecked":true}]}"#;
        let (kt, km) = convert_keep_json(keep).unwrap();
        assert_eq!(kt, "Shop");
        assert!(km.contains("- [x] Milk"));

        let roam =
            r#"[{"title":"Daily","children":[{"string":"Top","children":[{"string":"Sub"}]}]}]"#;
        let r_pages = convert_roam_json(roam);
        assert_eq!(r_pages.len(), 1);
        assert!(r_pages[0].1.contains("  - Sub"));

        let enex = "<en-export><note><title>Test</title><content><![CDATA[<h1>Hello</h1>]]></content></note></en-export>";
        let e_notes = convert_enex(enex);
        assert_eq!(e_notes.len(), 1);
        assert!(e_notes[0].1.contains("# Hello"));

        let tmp = std::env::temp_dir().join(format!("opal_zip_test_{}.zip", std::process::id()));
        write_zip(&tmp, &[("hello.md".into(), b"# Hi".to_vec())]).unwrap();
        let bytes = fs::read(&tmp).unwrap();
        assert_eq!(&bytes[..4], b"PK\x03\x04");
        let _ = fs::remove_file(&tmp);
    }
}
