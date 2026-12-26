//! Guided Assistant (Wizard) to connect Opal to an external **Git** repository or **WebDAV**
//! server:
//! - **New Vault**: Clone a Git repo or configure a new local folder synced with WebDAV and open it.
//! - **Link & Sync**: Attach the current vault to a Git remote (init/set-origin/pull/commit/push)
//!   or WebDAV server (save config/credentials and trigger sync).
//! - **Import**: Copy notes and attachments from a Git repo (shallow clone) or WebDAV remote into
//!   a subfolder of the current vault without touching existing notes.

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::rc::Rc;
use std::time::{SystemTime, UNIX_EPOCH};

use gpui::{
    AnyElement, Context, Entity, FontWeight, MouseDownEvent, PathPromptOptions, SharedString, div,
    prelude::*, px,
};
use jiyue_sync::RemoteStore;
use jiyue_sync::store::{OpendalStore, WebDavConfig};

use crate::RustdianApp;
use crate::ui::ext::ToastKind;
use crate::ui::files_ui;
use crate::ui::icons::icon;
use crate::ui::sync_ui::config::{Backend, SyncConfig};
use crate::ui::sync_ui::{self, secrets};
use crate::ui::vaults_ui;
use crate::ui::widgets::controls::{ButtonKind, button, segmented};
use crate::ui::widgets::{LineInput, modal};

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum WizardAction {
    #[default]
    LinkAndSync,
    NewVault,
    Import,
}

impl WizardAction {
    fn index(self) -> usize {
        match self {
            WizardAction::NewVault => 0,
            WizardAction::LinkAndSync => 1,
            WizardAction::Import => 2,
        }
    }

    fn from_index(i: usize) -> Self {
        match i {
            0 => WizardAction::NewVault,
            2 => WizardAction::Import,
            _ => WizardAction::LinkAndSync,
        }
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum WizardProtocol {
    #[default]
    Git,
    WebDav,
}

impl WizardProtocol {
    fn index(self) -> usize {
        match self {
            WizardProtocol::Git => 0,
            WizardProtocol::WebDav => 1,
        }
    }

    fn from_index(i: usize) -> Self {
        if i == 1 {
            WizardProtocol::WebDav
        } else {
            WizardProtocol::Git
        }
    }
}

pub struct WizardInputs {
    git_url: Entity<LineInput>,
    git_branch: Entity<LineInput>,
    git_token: Entity<LineInput>,
    dav_url: Entity<LineInput>,
    dav_user: Entity<LineInput>,
    dav_pass: Entity<LineInput>,
    dav_root: Entity<LineInput>,
    local_dest: Entity<LineInput>,
    import_folder: Entity<LineInput>,
}

#[derive(Default)]
pub struct RemoteWizardState {
    pub open: bool,
    pub action: WizardAction,
    pub protocol: WizardProtocol,
    pub busy: bool,
    pub status: Option<String>,
    pub error: Option<String>,
    pub inputs: Option<WizardInputs>,
}

impl RemoteWizardState {
    pub fn close(&mut self) {
        self.open = false;
        self.busy = false;
        self.error = None;
        self.status = None;
    }
}

/// Opens the wizard, lazily creating inputs and prefilling from the current vault's Git/WebDAV
/// config if present.
pub fn open_wizard(
    app: &mut RustdianApp,
    action: WizardAction,
    protocol: WizardProtocol,
    cx: &mut Context<RustdianApp>,
) {
    let t = app.theme;
    let vault_root = app.vault.root_dir.clone();
    let origin = detect_git_origin(&vault_root).unwrap_or_default();
    let existing_sync = SyncConfig::load(&vault_root).unwrap_or_default();
    let mut cfg_with_id = existing_sync.clone();
    secrets::fill_identity(&mut cfg_with_id);

    if app.remote_wizard.inputs.is_none() {
        let mk = |cx: &mut Context<RustdianApp>, placeholder: &str, pw: bool| {
            cx.new(|cx| {
                let mut i = LineInput::new(cx, placeholder.to_string());
                i.set_theme(t, cx);
                if pw {
                    i.set_password(true, cx);
                }
                i
            })
        };
        app.remote_wizard.inputs = Some(WizardInputs {
            git_url: mk(cx, "https://github.com/user/notes.git", false),
            git_branch: mk(cx, "main", false),
            git_token: mk(cx, "ghp_... (opcional / optional)", true),
            dav_url: mk(cx, "https://dav.example.com/dav", false),
            dav_user: mk(cx, "usuario / username", false),
            dav_pass: mk(cx, "••••••••", true),
            dav_root: mk(cx, "opal/notes/", false),
            local_dest: mk(cx, "/home/user/Documents/MiBoveda", false),
            import_folder: mk(cx, "Imported", false),
        });
    }

    if let Some(inputs) = &app.remote_wizard.inputs {
        if inputs.git_url.read(cx).text().is_empty() && !origin.is_empty() {
            inputs.git_url.update(cx, |i, cx| i.set_text(&origin, cx));
        }
        if inputs.dav_url.read(cx).text().is_empty() && !cfg_with_id.webdav_endpoint.is_empty() {
            let v = cfg_with_id.webdav_endpoint.clone();
            inputs.dav_url.update(cx, |i, cx| i.set_text(&v, cx));
        }
        if inputs.dav_user.read(cx).text().is_empty() && !cfg_with_id.webdav_username.is_empty() {
            let v = cfg_with_id.webdav_username.clone();
            inputs.dav_user.update(cx, |i, cx| i.set_text(&v, cx));
        }
        if inputs.dav_root.read(cx).text().is_empty() && !cfg_with_id.webdav_root.is_empty() {
            let v = cfg_with_id.webdav_root.clone();
            inputs.dav_root.update(cx, |i, cx| i.set_text(&v, cx));
        }
        if inputs.import_folder.read(cx).text().is_empty() {
            inputs
                .import_folder
                .update(cx, |i, cx| i.set_text("Imported", cx));
        }
        if inputs.local_dest.read(cx).text().is_empty() {
            let default_dir = jiyue_core::platform::documents_dir().join("OpalVault");
            let s = default_dir.display().to_string();
            inputs.local_dest.update(cx, |i, cx| i.set_text(&s, cx));
        }
    }

    app.remote_wizard.action = action;
    app.remote_wizard.protocol = protocol;
    app.remote_wizard.busy = false;
    app.remote_wizard.error = None;
    app.remote_wizard.status = None;
    app.remote_wizard.open = true;
    cx.notify();
}

/// Runs a quick Git pull+commit+push on the current vault if `.git` and `origin` exist;
/// otherwise opens the wizard on Git `LinkAndSync`.
pub fn quick_git_sync(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let root = app.vault.root_dir.clone();
    let Some(origin) = detect_git_origin(&root) else {
        open_wizard(app, WizardAction::LinkAndSync, WizardProtocol::Git, cx);
        return;
    };
    app.toast(
        ToastKind::Info,
        crate::i18n::tr("Sincronizando con Git…", "Syncing with Git…"),
    );
    let task = cx
        .background_executor()
        .spawn(async move { git_link_and_sync(&root, &origin, "", "", false) });
    cx.spawn(async move |this, cx| {
        let res = task.await;
        let _ = this.update(cx, |app, cx| {
            match res {
                Ok(msg) => {
                    files_ui::actions::reload(app, &[], cx);
                    app.toast(ToastKind::Success, msg);
                }
                Err(err) => {
                    app.toast(ToastKind::Error, err);
                }
            }
            cx.notify();
        });
    })
    .detach();
}

// ---------------------------------------------------------------------------
// Pure helpers (unit tested)
// ---------------------------------------------------------------------------

/// Encodes a Git personal access token as an HTTP Basic Auth header value (RFC 4648 base64).
pub fn encode_basic_auth_header(token: &str) -> String {
    let raw = format!("x-access-token:{token}");
    let encoded = base64_encode(raw.as_bytes());
    format!("AUTHORIZATION: basic {encoded}")
}

fn base64_encode(input: &[u8]) -> String {
    const TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(input.len().div_ceil(3) * 4);
    for chunk in input.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(TABLE[((triple >> 18) & 0x3f) as usize] as char);
        out.push(TABLE[((triple >> 12) & 0x3f) as usize] as char);
        if chunk.len() > 1 {
            out.push(TABLE[((triple >> 6) & 0x3f) as usize] as char);
        } else {
            out.push('=');
        }
        if chunk.len() > 2 {
            out.push(TABLE[(triple & 0x3f) as usize] as char);
        } else {
            out.push('=');
        }
    }
    out
}

/// Validates and cleans an import subfolder name inside the vault (no `..` or absolute paths).
pub fn sanitize_subfolder(raw: &str) -> String {
    let clean: Vec<String> = raw
        .trim()
        .replace('\\', "/")
        .split('/')
        .filter(|s| !s.is_empty() && *s != "." && *s != "..")
        .map(str::to_string)
        .collect();
    if clean.is_empty() {
        "Imported".to_string()
    } else {
        clean.join("/")
    }
}

/// Recursively copies all files from `src` into `dst`, skipping `.git/`. Returns file count.
pub fn copy_tree_excluding_git(src: &Path, dst: &Path) -> Result<usize, String> {
    fs::create_dir_all(dst).map_err(|e| e.to_string())?;
    let mut count = 0usize;
    let entries = fs::read_dir(src).map_err(|e| e.to_string())?;
    for entry in entries {
        let entry = entry.map_err(|e| e.to_string())?;
        let name = entry.file_name();
        if name == ".git" {
            continue;
        }
        let from = entry.path();
        let to = dst.join(&name);
        let ty = entry.file_type().map_err(|e| e.to_string())?;
        if ty.is_dir() {
            count += copy_tree_excluding_git(&from, &to)?;
        } else if ty.is_file() {
            if let Some(parent) = to.parent() {
                fs::create_dir_all(parent).map_err(|e| e.to_string())?;
            }
            fs::copy(&from, &to).map_err(|e| e.to_string())?;
            count += 1;
        }
    }
    Ok(count)
}

fn generate_vault_id() -> String {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(1);
    format!("{:016x}", (nanos as u64) ^ (std::process::id() as u64))
}

// ---------------------------------------------------------------------------
// Git backend (runs on background executor)
// ---------------------------------------------------------------------------

fn git_cmd(token: &str) -> Command {
    let mut cmd = Command::new("git");
    cmd.env("GIT_TERMINAL_PROMPT", "0");
    if !token.trim().is_empty() {
        cmd.arg("-c").arg(format!(
            "http.extraheader={}",
            encode_basic_auth_header(token.trim())
        ));
    }
    cmd
}

fn run_git(cmd: &mut Command, context: &str) -> Result<String, String> {
    let out = cmd.output().map_err(|e| format!("{context}: {e}"))?;
    if out.status.success() {
        Ok(String::from_utf8_lossy(&out.stdout).trim().to_string())
    } else {
        let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
        let stdout = String::from_utf8_lossy(&out.stdout).trim().to_string();
        let msg = if !stderr.is_empty() { stderr } else { stdout };
        Err(format!("{context}: {msg}"))
    }
}

pub fn detect_git_origin(vault_root: &Path) -> Option<String> {
    if !vault_root.join(".git").exists() {
        return None;
    }
    let out = Command::new("git")
        .arg("-C")
        .arg(vault_root)
        .args(["remote", "get-url", "origin"])
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
    (!s.is_empty()).then_some(s)
}

fn git_clone(url: &str, branch: &str, token: &str, dest_dir: &Path) -> Result<String, String> {
    if url.trim().is_empty() {
        return Err("Git URL is required".to_string());
    }
    if dest_dir.exists()
        && fs::read_dir(dest_dir)
            .ok()
            .is_some_and(|mut it| it.next().is_some())
    {
        return Err("Destination folder is not empty".to_string());
    }
    if let Some(parent) = dest_dir.parent() {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }
    let mut cmd = git_cmd(token);
    cmd.arg("clone");
    if !branch.trim().is_empty() {
        cmd.arg("--branch").arg(branch.trim());
    }
    cmd.arg(url.trim()).arg(dest_dir);
    run_git(&mut cmd, "git clone")?;
    Ok(format!("Cloned {}", dest_dir.display()))
}

fn git_link_and_sync(
    vault_root: &Path,
    url: &str,
    branch: &str,
    token: &str,
    pull_only: bool,
) -> Result<String, String> {
    if url.trim().is_empty() {
        return Err("Git URL is required".to_string());
    }
    if !vault_root.join(".git").exists() {
        let mut init = Command::new("git");
        init.arg("-C").arg(vault_root).arg("init");
        run_git(&mut init, "git init")?;
    }
    let has_origin = detect_git_origin(vault_root).is_some();
    let mut remote = Command::new("git");
    remote.arg("-C").arg(vault_root);
    if has_origin {
        remote.args(["remote", "set-url", "origin", url.trim()]);
    } else {
        remote.args(["remote", "add", "origin", url.trim()]);
    }
    run_git(&mut remote, "git remote")?;

    let mut fetch = git_cmd(token);
    fetch.arg("-C").arg(vault_root).args(["fetch", "origin"]);
    let _ = run_git(&mut fetch, "git fetch");

    let target_branch = if !branch.trim().is_empty() {
        branch.trim().to_string()
    } else {
        let mut cur = Command::new("git");
        cur.arg("-C")
            .arg(vault_root)
            .args(["rev-parse", "--abbrev-ref", "HEAD"]);
        run_git(&mut cur, "git branch")
            .ok()
            .filter(|b| !b.is_empty() && b != "HEAD")
            .unwrap_or_else(|| "main".to_string())
    };

    let mut pull = git_cmd(token);
    pull.arg("-C").arg(vault_root).args([
        "pull",
        "--rebase",
        "--autostash",
        "origin",
        &target_branch,
    ]);
    let _ = run_git(&mut pull, "git pull");

    if pull_only {
        return Ok(format!("Git pull complete ({target_branch})"));
    }

    let mut add = Command::new("git");
    add.arg("-C").arg(vault_root).args(["add", "-A"]);
    run_git(&mut add, "git add")?;

    let mut st = Command::new("git");
    st.arg("-C").arg(vault_root).args(["status", "--porcelain"]);
    let dirty = !run_git(&mut st, "git status")?.is_empty();
    if dirty {
        let mut commit = Command::new("git");
        commit
            .arg("-C")
            .arg(vault_root)
            .args(["commit", "-m", "Opal sync"]);
        run_git(&mut commit, "git commit")?;
    }

    let mut push = git_cmd(token);
    push.arg("-C")
        .arg(vault_root)
        .args(["push", "-u", "origin", &format!("HEAD:{target_branch}")]);
    run_git(&mut push, "git push")?;
    Ok(format!("Git sync complete ({target_branch})"))
}

fn git_import(
    url: &str,
    branch: &str,
    token: &str,
    vault_root: &Path,
    subfolder: &str,
) -> Result<usize, String> {
    if url.trim().is_empty() {
        return Err("Git URL is required".to_string());
    }
    let tmp = std::env::temp_dir().join(format!(
        "opal-git-import-{}-{}",
        std::process::id(),
        generate_vault_id()
    ));
    let mut cmd = git_cmd(token);
    cmd.arg("clone").arg("--depth").arg("1");
    if !branch.trim().is_empty() {
        cmd.arg("--branch").arg(branch.trim());
    }
    cmd.arg(url.trim()).arg(&tmp);
    let res = run_git(&mut cmd, "git clone").and_then(|_| {
        let dst = vault_root.join(sanitize_subfolder(subfolder));
        copy_tree_excluding_git(&tmp, &dst)
    });
    let _ = fs::remove_dir_all(&tmp);
    res
}

// ---------------------------------------------------------------------------
// WebDAV backend (runs on background executor)
// ---------------------------------------------------------------------------

fn build_webdav_store(
    endpoint: &str,
    username: &str,
    password: &str,
    root: &str,
) -> Result<OpendalStore, String> {
    let ep = endpoint.trim();
    if !(ep.starts_with("http://") || ep.starts_with("https://")) {
        return Err("WebDAV URL must start with http:// or https://".to_string());
    }
    let cfg = WebDavConfig {
        endpoint: ep.to_string(),
        username: username.trim().to_string(),
        password: password.to_string(),
        root: root.trim().trim_start_matches('/').to_string(),
        e2ee_passphrase: None,
    };
    OpendalStore::webdav(&cfg).map_err(|e| e.to_string())
}

fn webdav_test(
    endpoint: &str,
    username: &str,
    password: &str,
    root: &str,
) -> Result<String, String> {
    let store = build_webdav_store(endpoint, username, password, root)?;
    let report = store.check_connection();
    if report.reachable && report.can_list {
        Ok(format!(
            "OK (list={}, write={}, delete={})",
            report.can_list, report.can_write, report.can_delete
        ))
    } else {
        Err(report.message)
    }
}

fn webdav_configure_vault(
    vault_root: &Path,
    endpoint: &str,
    username: &str,
    password: &str,
    dav_root: &str,
) -> Result<SyncConfig, String> {
    let ep = endpoint.trim();
    if !(ep.starts_with("http://") || ep.starts_with("https://")) {
        return Err("WebDAV URL must start with http:// or https://".to_string());
    }
    fs::create_dir_all(vault_root).map_err(|e| e.to_string())?;
    let mut cfg = SyncConfig::load(vault_root).unwrap_or_default();
    if cfg.vault_id.trim().is_empty() {
        cfg.vault_id = generate_vault_id();
    }
    cfg.backend = Backend::WebDav;
    cfg.enabled = true;
    cfg.sync_on_start = true;
    cfg.webdav_endpoint = ep.to_string();
    cfg.webdav_username = username.trim().to_string();
    cfg.webdav_root = dav_root.trim().trim_start_matches('/').to_string();
    cfg.save(vault_root).map_err(|e| e.to_string())?;
    secrets::save_identity(&cfg)?;
    if !password.is_empty() {
        secrets::save(&cfg, password)?;
    }
    Ok(cfg)
}

fn webdav_import(
    endpoint: &str,
    username: &str,
    password: &str,
    dav_root: &str,
    vault_root: &Path,
    subfolder: &str,
) -> Result<usize, String> {
    let store = build_webdav_store(endpoint, username, password, dav_root)?;
    let entries = store.list("").map_err(|e| e.to_string())?;
    let dst_root = vault_root.join(sanitize_subfolder(subfolder));
    fs::create_dir_all(&dst_root).map_err(|e| e.to_string())?;
    let mut count = 0usize;
    for entry in entries {
        let rel = entry.path.trim_start_matches('/');
        if rel.is_empty()
            || rel.ends_with('/')
            || rel.starts_with(".jiyue/")
            || rel.starts_with(".git/")
        {
            continue;
        }
        let data = store.get(&entry.path, None).map_err(|e| e.to_string())?;
        let out_path = dst_root.join(rel);
        if let Some(parent) = out_path.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        fs::write(&out_path, data).map_err(|e| e.to_string())?;
        count += 1;
    }
    Ok(count)
}

// ---------------------------------------------------------------------------
// Actions invoked from modal buttons
// ---------------------------------------------------------------------------

type WizardInputValues = (
    String,
    String,
    String,
    String,
    String,
    String,
    String,
    String,
    String,
);

fn read_inputs(app: &RustdianApp, cx: &Context<RustdianApp>) -> Option<WizardInputValues> {
    let i = app.remote_wizard.inputs.as_ref()?;
    Some((
        i.git_url.read(cx).text(),
        i.git_branch.read(cx).text(),
        i.git_token.read(cx).text(),
        i.dav_url.read(cx).text(),
        i.dav_user.read(cx).text(),
        i.dav_pass.read(cx).text(),
        i.dav_root.read(cx).text(),
        i.local_dest.read(cx).text(),
        i.import_folder.read(cx).text(),
    ))
}

fn run_primary(app: &mut RustdianApp, pull_only: bool, cx: &mut Context<RustdianApp>) {
    if app.remote_wizard.busy {
        return;
    }
    let Some((
        git_url,
        git_branch,
        git_token,
        dav_url,
        dav_user,
        dav_pass,
        dav_root,
        local_dest,
        import_folder,
    )) = read_inputs(app, cx)
    else {
        return;
    };
    let action = app.remote_wizard.action;
    let protocol = app.remote_wizard.protocol;
    let vault_root = app.vault.root_dir.clone();
    app.remote_wizard.busy = true;
    app.remote_wizard.error = None;
    app.remote_wizard.status = Some(crate::i18n::trs("Ejecutando…", "Working…"));
    cx.notify();

    match (protocol, action) {
        (WizardProtocol::Git, WizardAction::NewVault) => {
            let dest = PathBuf::from(local_dest.trim());
            let dest_str = dest.display().to_string();
            let task = cx
                .background_executor()
                .spawn(async move { git_clone(&git_url, &git_branch, &git_token, &dest) });
            cx.spawn(async move |this, cx| {
                let res = task.await;
                let _ = this.update(cx, |app, cx| {
                    app.remote_wizard.busy = false;
                    match res {
                        Ok(msg) => {
                            app.remote_wizard.close();
                            app.toast(ToastKind::Success, msg);
                            vaults_ui::switch_now(app, dest_str, cx);
                        }
                        Err(e) => {
                            app.remote_wizard.status = None;
                            app.remote_wizard.error = Some(e);
                        }
                    }
                    cx.notify();
                });
            })
            .detach();
        }
        (WizardProtocol::Git, WizardAction::LinkAndSync) => {
            let task = cx.background_executor().spawn(async move {
                git_link_and_sync(&vault_root, &git_url, &git_branch, &git_token, pull_only)
            });
            cx.spawn(async move |this, cx| {
                let res = task.await;
                let _ = this.update(cx, |app, cx| {
                    app.remote_wizard.busy = false;
                    match res {
                        Ok(msg) => {
                            files_ui::actions::reload(app, &[], cx);
                            app.remote_wizard.status = Some(msg.clone());
                            app.toast(ToastKind::Success, msg);
                        }
                        Err(e) => {
                            app.remote_wizard.status = None;
                            app.remote_wizard.error = Some(e);
                        }
                    }
                    cx.notify();
                });
            })
            .detach();
        }
        (WizardProtocol::Git, WizardAction::Import) => {
            let task = cx.background_executor().spawn(async move {
                git_import(
                    &git_url,
                    &git_branch,
                    &git_token,
                    &vault_root,
                    &import_folder,
                )
            });
            cx.spawn(async move |this, cx| {
                let res = task.await;
                let _ = this.update(cx, |app, cx| {
                    app.remote_wizard.busy = false;
                    match res {
                        Ok(n) => {
                            files_ui::actions::reload(app, &[], cx);
                            let msg = format!(
                                "{} {n}",
                                crate::i18n::tr("Archivos importados:", "Imported files:")
                            );
                            app.remote_wizard.status = Some(msg.clone());
                            app.toast(ToastKind::Success, msg);
                        }
                        Err(e) => {
                            app.remote_wizard.status = None;
                            app.remote_wizard.error = Some(e);
                        }
                    }
                    cx.notify();
                });
            })
            .detach();
        }
        (WizardProtocol::WebDav, WizardAction::NewVault) => {
            let dest = PathBuf::from(local_dest.trim());
            let dest_str = dest.display().to_string();
            let res = webdav_configure_vault(&dest, &dav_url, &dav_user, &dav_pass, &dav_root);
            app.remote_wizard.busy = false;
            match res {
                Ok(_) => {
                    app.remote_wizard.close();
                    app.toast(
                        ToastKind::Success,
                        crate::i18n::tr("Bóveda WebDAV configurada", "WebDAV vault configured"),
                    );
                    vaults_ui::switch_now(app, dest_str, cx);
                }
                Err(e) => {
                    app.remote_wizard.status = None;
                    app.remote_wizard.error = Some(e);
                }
            }
            cx.notify();
        }
        (WizardProtocol::WebDav, WizardAction::LinkAndSync) => {
            let res =
                webdav_configure_vault(&vault_root, &dav_url, &dav_user, &dav_pass, &dav_root);
            app.remote_wizard.busy = false;
            match res {
                Ok(cfg) => {
                    app.ext.sync.saved = cfg.clone();
                    app.ext.sync.draft = cfg.clone();
                    app.ext.sync.secret_stored = secrets::exists(&cfg);
                    app.ext.sync.secret_display = secrets::display(&cfg);
                    app.remote_wizard.close();
                    sync_ui::run(app, sync_ui::Command::SyncNow, cx);
                }
                Err(e) => {
                    app.remote_wizard.status = None;
                    app.remote_wizard.error = Some(e);
                }
            }
            cx.notify();
        }
        (WizardProtocol::WebDav, WizardAction::Import) => {
            let task = cx.background_executor().spawn(async move {
                webdav_import(
                    &dav_url,
                    &dav_user,
                    &dav_pass,
                    &dav_root,
                    &vault_root,
                    &import_folder,
                )
            });
            cx.spawn(async move |this, cx| {
                let res = task.await;
                let _ = this.update(cx, |app, cx| {
                    app.remote_wizard.busy = false;
                    match res {
                        Ok(n) => {
                            files_ui::actions::reload(app, &[], cx);
                            let msg = format!(
                                "{} {n}",
                                crate::i18n::tr("Archivos importados:", "Imported files:")
                            );
                            app.remote_wizard.status = Some(msg.clone());
                            app.toast(ToastKind::Success, msg);
                        }
                        Err(e) => {
                            app.remote_wizard.status = None;
                            app.remote_wizard.error = Some(e);
                        }
                    }
                    cx.notify();
                });
            })
            .detach();
        }
    }
}

fn run_webdav_test(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    if app.remote_wizard.busy {
        return;
    }
    let Some((_, _, _, dav_url, dav_user, dav_pass, dav_root, _, _)) = read_inputs(app, cx) else {
        return;
    };
    app.remote_wizard.busy = true;
    app.remote_wizard.error = None;
    app.remote_wizard.status = Some(crate::i18n::trs(
        "Probando conexión…",
        "Testing connection…",
    ));
    cx.notify();
    let task = cx
        .background_executor()
        .spawn(async move { webdav_test(&dav_url, &dav_user, &dav_pass, &dav_root) });
    cx.spawn(async move |this, cx| {
        let res = task.await;
        let _ = this.update(cx, |app, cx| {
            app.remote_wizard.busy = false;
            match res {
                Ok(msg) => app.remote_wizard.status = Some(msg),
                Err(e) => {
                    app.remote_wizard.status = None;
                    app.remote_wizard.error = Some(e);
                }
            }
            cx.notify();
        });
    })
    .detach();
}

fn pick_dest_folder(_app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let prompt = cx.prompt_for_paths(PathPromptOptions {
        files: false,
        directories: true,
        multiple: false,
        prompt: Some(SharedString::from(crate::i18n::tr(
            "Elegir carpeta local",
            "Choose local folder",
        ))),
    });
    cx.spawn(async move |this, cx| {
        if let Ok(Ok(Some(paths))) = prompt.await
            && let Some(dir) = paths.into_iter().next()
        {
            let _ = this.update(cx, |app, cx| {
                if let Some(inputs) = &app.remote_wizard.inputs {
                    let s = dir.display().to_string();
                    inputs.local_dest.update(cx, |i, cx| i.set_text(&s, cx));
                }
                cx.notify();
            });
        }
    })
    .detach();
}

// ---------------------------------------------------------------------------
// Modal UI
// ---------------------------------------------------------------------------

fn field_row(t: &crate::theme::ActiveTheme, label: &str, input: Entity<LineInput>) -> gpui::Div {
    div()
        .flex()
        .flex_col()
        .gap(px(4.0))
        .w_full()
        .child(
            div()
                .text_size(px(12.0))
                .font_weight(FontWeight::MEDIUM)
                .text_color(t.tx2)
                .child(SharedString::from(label.to_string())),
        )
        .child(input)
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    let t = app.theme;
    let me = cx.entity().clone();
    let action = app.remote_wizard.action;
    let protocol = app.remote_wizard.protocol;
    let busy = app.remote_wizard.busy;

    let action_opts = [
        crate::i18n::tr("Nueva bóveda", "New Vault"),
        crate::i18n::tr("Vincular y sinc.", "Link & Sync"),
        crate::i18n::tr("Importar", "Import"),
    ];
    let proto_opts = ["Git", "WebDAV"];

    let me_a = me.clone();
    let action_seg = segmented(
        &t,
        &action_opts,
        action.index(),
        Rc::new(move |idx, _, cx| {
            me_a.update(cx, |app, cx| {
                app.remote_wizard.action = WizardAction::from_index(*idx);
                app.remote_wizard.error = None;
                app.remote_wizard.status = None;
                cx.notify();
            });
        }),
    );

    let me_p = me.clone();
    let proto_seg = segmented(
        &t,
        &proto_opts,
        protocol.index(),
        Rc::new(move |idx, _, cx| {
            me_p.update(cx, |app, cx| {
                app.remote_wizard.protocol = WizardProtocol::from_index(*idx);
                app.remote_wizard.error = None;
                app.remote_wizard.status = None;
                cx.notify();
            });
        }),
    );

    let desc = match (action, protocol) {
        (WizardAction::NewVault, WizardProtocol::Git) => crate::i18n::tr(
            "Clona un repositorio Git en una carpeta local y lo abre como tu bóveda.",
            "Clone a Git repository to a local folder and open it as your vault.",
        ),
        (WizardAction::NewVault, WizardProtocol::WebDav) => crate::i18n::tr(
            "Crea una carpeta local vinculada al servidor WebDAV y descarga todas tus notas al abrir.",
            "Create a local folder linked to your WebDAV server and pull your notes on open.",
        ),
        (WizardAction::LinkAndSync, WizardProtocol::Git) => crate::i18n::tr(
            "Inicializa Git en esta bóveda (si hace falta), configura 'origin', hace pull/rebase, commit y push.",
            "Initialize Git in this vault (if needed), set 'origin', pull/rebase, commit, and push.",
        ),
        (WizardAction::LinkAndSync, WizardProtocol::WebDav) => crate::i18n::tr(
            "Guarda las credenciales WebDAV en esta bóveda, activa la sincronización y sincroniza ahora.",
            "Save WebDAV credentials to this vault, enable sync, and sync now.",
        ),
        (WizardAction::Import, WizardProtocol::Git) => crate::i18n::tr(
            "Copia las notas y adjuntos del repositorio dentro de una subcarpeta de esta bóveda.",
            "Copy notes and attachments from the repository into a subfolder of this vault.",
        ),
        (WizardAction::Import, WizardProtocol::WebDav) => crate::i18n::tr(
            "Descarga los archivos del servidor WebDAV dentro de una subcarpeta de esta bóveda.",
            "Download files from the WebDAV server into a subfolder of this vault.",
        ),
    };

    let mut body = div()
        .flex()
        .flex_col()
        .gap(px(12.0))
        .w_full()
        .font_family(crate::ui::fonts::ui_name())
        .child(
            div()
                .flex()
                .flex_wrap()
                .items_center()
                .justify_between()
                .gap(px(8.0))
                .child(action_seg)
                .child(proto_seg),
        )
        .child(
            div()
                .flex()
                .items_start()
                .gap(px(8.0))
                .p(px(10.0))
                .rounded(px(8.0))
                .bg(t.raised)
                .text_size(px(12.5))
                .text_color(t.tx2)
                .child(icon("info-circle", 15.0, t.ac))
                .child(desc),
        );

    if let Some(inputs) = &app.remote_wizard.inputs {
        match protocol {
            WizardProtocol::Git => {
                body = body
                    .child(field_row(
                        &t,
                        crate::i18n::tr("URL del repositorio Git", "Git repository URL"),
                        inputs.git_url.clone(),
                    ))
                    .child(field_row(
                        &t,
                        crate::i18n::tr(
                            "Rama (opcional, ej. main)",
                            "Branch (optional, e.g. main)",
                        ),
                        inputs.git_branch.clone(),
                    ))
                    .child(field_row(
                        &t,
                        crate::i18n::tr(
                            "Token de acceso / PAT (opcional, no se guarda en .git)",
                            "Access Token / PAT (optional, never stored in .git)",
                        ),
                        inputs.git_token.clone(),
                    ));
            }
            WizardProtocol::WebDav => {
                body = body
                    .child(field_row(
                        &t,
                        crate::i18n::tr("URL del servidor WebDAV", "WebDAV server URL"),
                        inputs.dav_url.clone(),
                    ))
                    .child(field_row(
                        &t,
                        crate::i18n::tr("Usuario", "Username"),
                        inputs.dav_user.clone(),
                    ))
                    .child(field_row(
                        &t,
                        crate::i18n::tr("Contraseña", "Password"),
                        inputs.dav_pass.clone(),
                    ))
                    .child(field_row(
                        &t,
                        crate::i18n::tr("Carpeta remota", "Remote directory"),
                        inputs.dav_root.clone(),
                    ));
            }
        }
        match action {
            WizardAction::NewVault => {
                let me_browse = me.clone();
                body = body.child(
                    div()
                        .flex()
                        .items_end()
                        .gap(px(8.0))
                        .w_full()
                        .child(div().flex_1().child(field_row(
                            &t,
                            crate::i18n::tr("Carpeta local destino", "Local destination folder"),
                            inputs.local_dest.clone(),
                        )))
                        .child(button(
                            &t,
                            crate::i18n::tr("Explorar…", "Browse…"),
                            ButtonKind::Secondary,
                            Some("folder-open"),
                            move |_, _, cx| {
                                me_browse.update(cx, pick_dest_folder);
                            },
                        )),
                );
            }
            WizardAction::Import => {
                body = body.child(field_row(
                    &t,
                    crate::i18n::tr(
                        "Subcarpeta destino en esta bóveda",
                        "Destination subfolder in this vault",
                    ),
                    inputs.import_folder.clone(),
                ));
            }
            WizardAction::LinkAndSync => {}
        }
    }

    if let Some(status) = &app.remote_wizard.status {
        body = body.child(
            div()
                .p(px(8.0))
                .rounded(px(6.0))
                .bg(t.ac_soft)
                .text_size(px(12.5))
                .text_color(t.tx)
                .child(SharedString::from(status.clone())),
        );
    }
    if let Some(err) = &app.remote_wizard.error {
        body = body.child(
            div()
                .p(px(8.0))
                .rounded(px(6.0))
                .bg(gpui::Rgba {
                    a: 0.14,
                    ..t.danger
                })
                .text_size(px(12.5))
                .text_color(t.danger)
                .child(SharedString::from(err.clone())),
        );
    }

    let primary_label = if busy {
        crate::i18n::tr("Procesando…", "Working…")
    } else {
        match (action, protocol) {
            (WizardAction::NewVault, WizardProtocol::Git) => {
                crate::i18n::tr("Clonar y abrir", "Clone & Open")
            }
            (WizardAction::NewVault, WizardProtocol::WebDav) => {
                crate::i18n::tr("Conectar y abrir", "Connect & Open")
            }
            (WizardAction::LinkAndSync, WizardProtocol::Git) => {
                crate::i18n::tr("Vincular y sincronizar", "Link & Sync")
            }
            (WizardAction::LinkAndSync, WizardProtocol::WebDav) => {
                crate::i18n::tr("Guardar y sincronizar", "Save & Sync")
            }
            (WizardAction::Import, _) => crate::i18n::tr("Importar archivos", "Import Files"),
        }
    };

    let me_cancel = me.clone();
    let mut footer: Vec<AnyElement> = vec![
        button(
            &t,
            crate::i18n::tr("Cancelar", "Cancel"),
            ButtonKind::Ghost,
            None,
            move |_, _, cx| {
                me_cancel.update(cx, |app, cx| {
                    app.remote_wizard.close();
                    cx.notify();
                });
            },
        )
        .into_any_element(),
    ];

    if protocol == WizardProtocol::WebDav {
        let me_test = me.clone();
        footer.push(
            button(
                &t,
                crate::i18n::tr("Probar conexión", "Test Connection"),
                ButtonKind::Secondary,
                Some("refresh"),
                move |_, _, cx| {
                    me_test.update(cx, run_webdav_test);
                },
            )
            .into_any_element(),
        );
    } else if action == WizardAction::LinkAndSync {
        let me_pull = me.clone();
        footer.push(
            button(
                &t,
                crate::i18n::tr("Solo Pull", "Pull Only"),
                ButtonKind::Secondary,
                Some("download"),
                move |_, _, cx| {
                    me_pull.update(cx, |app, cx| run_primary(app, true, cx));
                },
            )
            .into_any_element(),
        );
    }

    let me_ok = me.clone();
    footer.push(
        button(
            &t,
            primary_label,
            ButtonKind::Primary,
            Some("cloud"),
            move |_: &MouseDownEvent, _, cx| {
                me_ok.update(cx, |app, cx| run_primary(app, false, cx));
            },
        )
        .into_any_element(),
    );

    let me_close = me;
    modal(
        &t,
        crate::i18n::tr("Asistente Git / WebDAV", "Git / WebDAV Wizard"),
        body,
        footer,
        580.0,
        move |_, _, cx| {
            me_close.update(cx, |app, cx| {
                app.remote_wizard.close();
                cx.notify();
            });
        },
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn basic_auth_header_matches_rfc4648() {
        let h = encode_basic_auth_header("secret123");
        // "x-access-token:secret123" in base64
        assert_eq!(h, "AUTHORIZATION: basic eC1hY2Nlc3MtdG9rZW46c2VjcmV0MTIz");
    }

    #[test]
    fn sanitize_subfolder_blocks_traversal_and_defaults() {
        assert_eq!(sanitize_subfolder(""), "Imported");
        assert_eq!(sanitize_subfolder("../../../etc"), "etc");
        assert_eq!(sanitize_subfolder("notes/./work"), "notes/work");
        assert_eq!(sanitize_subfolder(".."), "Imported");
    }

    #[test]
    fn copy_tree_skips_git_dir() {
        let base = std::env::temp_dir().join(format!("opal-rw-test-{}", std::process::id()));
        let src = base.join("src");
        let dst = base.join("dst");
        let _ = fs::remove_dir_all(&base);
        fs::create_dir_all(src.join(".git/objects")).unwrap();
        fs::create_dir_all(src.join("notes")).unwrap();
        fs::write(src.join(".git/HEAD"), "ref: refs/heads/main").unwrap();
        fs::write(src.join("notes/a.md"), "# Hello").unwrap();
        fs::write(src.join("readme.md"), "hi").unwrap();

        let count = copy_tree_excluding_git(&src, &dst).unwrap();
        assert_eq!(count, 2);
        assert!(dst.join("notes/a.md").is_file());
        assert!(dst.join("readme.md").is_file());
        assert!(!dst.join(".git").exists());
        let _ = fs::remove_dir_all(&base);
    }
}
