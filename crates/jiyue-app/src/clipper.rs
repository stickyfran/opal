//! Localhost Web Clipper HTTP API (Noteriv parity, `127.0.0.1:27123`):
//! Opt-in local server for browser extensions to clip web pages straight into the active vault.
//! - `GET /health` -> `200 {"ok":true,"app":"Opal"}`
//! - `POST /clip` -> JSON `{title, content, url, tags, folder}` saved as Markdown + frontmatter.

use std::fs;
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;

use serde::Deserialize;

pub const CLIPPER_ADDR: &str = "127.0.0.1:27123";

#[derive(Clone, Debug, Deserialize, Default)]
pub struct ClipPayload {
    pub title: Option<String>,
    pub content: Option<String>,
    pub url: Option<String>,
    pub tags: Option<Vec<String>>,
    pub folder: Option<String>,
}

pub fn format_clip_markdown(payload: &ClipPayload) -> (String, String) {
    let raw_title = payload
        .title
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Web Clip");
    let safe_name: String = raw_title
        .chars()
        .map(|c| match c {
            '<' | '>' | ':' | '"' | '/' | '\\' | '|' | '?' | '*' => '-',
            _ => c,
        })
        .collect();
    let filename = format!("{}.md", safe_name.trim());

    let mut md = String::from("---\n");
    md.push_str(&format!("title: \"{}\"\n", raw_title.replace('"', "\\\"")));
    if let Some(url) = payload.url.as_deref().filter(|s| !s.trim().is_empty()) {
        md.push_str(&format!(
            "source: \"{}\"\n",
            url.trim().replace('"', "\\\"")
        ));
    }
    if let Some(tags) = &payload.tags
        && !tags.is_empty()
    {
        md.push_str("tags: [");
        md.push_str(&tags.join(", "));
        md.push_str("]\n");
    }
    md.push_str("---\n\n");
    md.push_str(&format!("# {raw_title}\n\n"));
    if let Some(body) = payload.content.as_deref() {
        md.push_str(body.trim());
        md.push('\n');
    }
    (filename, md)
}

pub fn sanitize_subfolder(raw: Option<&str>) -> PathBuf {
    let mut pb = PathBuf::new();
    if let Some(folder) = raw {
        for seg in folder.replace('\\', "/").split('/') {
            let s = seg.trim();
            if !s.is_empty() && s != "." && s != ".." {
                pb.push(s);
            }
        }
    }
    if pb.as_os_str().is_empty() {
        pb.push("Clippings");
    }
    pb
}

pub struct ClipperHandle {
    running: Arc<AtomicBool>,
    vault_root: Arc<Mutex<PathBuf>>,
}

impl ClipperHandle {
    pub fn start(initial_vault: PathBuf) -> std::io::Result<Self> {
        let listener = TcpListener::bind(CLIPPER_ADDR)?;
        let _ = listener.set_nonblocking(true);
        let running = Arc::new(AtomicBool::new(true));
        let vault_root = Arc::new(Mutex::new(initial_vault));

        let r = running.clone();
        let vr = vault_root.clone();
        thread::spawn(move || {
            while r.load(Ordering::Relaxed) {
                match listener.accept() {
                    Ok((stream, _)) => {
                        let root = vr.lock().map(|g| g.clone()).unwrap_or_default();
                        handle_conn(stream, &root);
                    }
                    Err(ref e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                        thread::sleep(std::time::Duration::from_millis(80));
                    }
                    Err(_) => break,
                }
            }
        });
        Ok(Self {
            running,
            vault_root,
        })
    }

    pub fn set_vault(&self, root: PathBuf) {
        if let Ok(mut g) = self.vault_root.lock() {
            *g = root;
        }
    }

    pub fn stop(&self) {
        self.running.store(false, Ordering::Relaxed);
    }
}

fn handle_conn(mut stream: TcpStream, vault_root: &Path) {
    let mut buf = vec![0u8; 65536];
    let Ok(n) = stream.read(&mut buf) else { return };
    if n == 0 {
        return;
    }
    let req = String::from_utf8_lossy(&buf[..n]);
    let first_line = req.lines().next().unwrap_or("");
    let cors = "Access-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS\r\nAccess-Control-Allow-Headers: Content-Type\r\n";

    let resp = if first_line.starts_with("OPTIONS ") {
        format!("HTTP/1.1 204 No Content\r\n{cors}\r\n")
    } else if first_line.starts_with("GET /health") {
        let body = r#"{"ok":true,"app":"Opal"}"#;
        format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n{cors}Content-Length: {}\r\n\r\n{body}",
            body.len()
        )
    } else if first_line.starts_with("POST /clip") {
        let body = req.split_once("\r\n\r\n").map(|(_, b)| b).unwrap_or("");
        match serde_json::from_str::<ClipPayload>(body) {
            Ok(payload) => {
                let (name, md) = format_clip_markdown(&payload);
                let dir = vault_root.join(sanitize_subfolder(payload.folder.as_deref()));
                let _ = fs::create_dir_all(&dir);
                let out_path = dir.join(&name);
                match fs::write(&out_path, md) {
                    Ok(()) => {
                        let resp_body = format!(r#"{{"ok":true,"file":"{name}"}}"#);
                        format!(
                            "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n{cors}Content-Length: {}\r\n\r\n{resp_body}",
                            resp_body.len()
                        )
                    }
                    Err(e) => {
                        let resp_body = format!(r#"{{"ok":false,"error":"{e}"}}"#);
                        format!(
                            "HTTP/1.1 500 Internal Server Error\r\nContent-Type: application/json\r\n{cors}Content-Length: {}\r\n\r\n{resp_body}",
                            resp_body.len()
                        )
                    }
                }
            }
            Err(_) => {
                let resp_body = r#"{"ok":false,"error":"invalid json"}"#;
                format!(
                    "HTTP/1.1 400 Bad Request\r\nContent-Type: application/json\r\n{cors}Content-Length: {}\r\n\r\n{resp_body}",
                    resp_body.len()
                )
            }
        }
    } else {
        format!("HTTP/1.1 404 Not Found\r\n{cors}Content-Length: 0\r\n\r\n")
    };

    let _ = stream.write_all(resp.as_bytes());
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn formats_clip_and_sanitizes_folder() {
        let p = ClipPayload {
            title: Some("Hello: World".into()),
            content: Some("Clipped body".into()),
            url: Some("https://example.com".into()),
            tags: Some(vec!["web".into(), "read".into()]),
            folder: Some("../../Inbox".into()),
        };
        let (fname, md) = format_clip_markdown(&p);
        assert_eq!(fname, "Hello- World.md");
        assert!(md.contains("source: \"https://example.com\""));
        assert!(md.contains("tags: [web, read]"));
        assert!(md.contains("Clipped body"));
        assert_eq!(
            sanitize_subfolder(p.folder.as_deref()),
            PathBuf::from("Inbox")
        );
    }
}
