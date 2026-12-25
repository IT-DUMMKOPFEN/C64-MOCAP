// C64-MOCAP mit dem Browser des Systems statt Electron: Fenster, Speichern, Einstellungen
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
use std::{fs, io::Write, path::PathBuf, sync::Mutex};
use tauri::{ipc::{InvokeBody, Request}, AppHandle, Emitter, Manager, State, Theme, WebviewUrl, WebviewWindow, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons};
use tauri_plugin_opener::OpenerExt;

const REPO: &str = "https://github.com/IT-DUMMKOPFEN/C64-MOCAP";

#[derive(Default, Clone, serde::Serialize, serde::Deserialize)]
struct Conf { lang: Option<String>, theme: Option<String> }
#[derive(Default)]
struct Mem { conf: Mutex<Conf>, dir: Mutex<Option<PathBuf>>, prg: Mutex<Option<PathBuf>> }

fn file(app: &AppHandle, name: &str) -> Option<PathBuf> { let d = app.path().app_data_dir().ok()?; fs::create_dir_all(&d).ok()?; Some(d.join(name)) }
fn theme(s: &Option<String>) -> Option<Theme> { match s.as_deref() { Some("dark") => Some(Theme::Dark), Some("light") => Some(Theme::Light), _ => None } }

// Beide Fenster gleich; die Einstellungen stehen schon bereit, wenn die Seite lädt
fn window(app: &AppHandle, label: &str, page: &str, title: &str, size: [f64; 4]) -> tauri::Result<WebviewWindow> {
    let c = app.state::<Mem>().conf.lock().unwrap().clone(); let v = app.package_info().version.to_string();
    let os = match std::env::consts::OS { "macos" => "macOS", "windows" => "Windows", _ => "Linux" };
    let web = tauri::webview_version().unwrap_or_default();
    let conf = serde_json::json!({ "lang": c.lang, "theme": c.theme, "version": v.strip_suffix(".0").unwrap_or(&v), "system": format!("C64-MOCAP {v} · {os} · {} · Tauri {} · WebView {web}", std::env::consts::ARCH, tauri::VERSION) });
    #[allow(unused_mut)] let mut js = format!("window.MOCAP_CONF={conf};");
    #[cfg(feature = "selftest")] if let Ok(t) = std::env::var("MOCAP_TESTJS") { js += &fs::read_to_string(t).unwrap(); }
    let w = WebviewWindowBuilder::new(app, label, WebviewUrl::App(page.into())).title(title).inner_size(size[0], size[1]).min_inner_size(size[2], size[3])
        .theme(theme(&c.theme)).initialization_script(js.as_str()).disable_drag_drop_handler() // Dateien und Ablauf zieht die Seite selbst
        .on_navigation(|u| u.scheme() == "tauri" || u.host_str() == Some("tauri.localhost")).build()?;
    Ok(w)
}

#[tauri::command]
fn set(app: AppHandle, win: WebviewWindow, mem: State<Mem>, lang: String, theme: String) {
    if !["de", "en"].contains(&lang.as_str()) || !["dark", "light"].contains(&theme.as_str()) { return; }
    let c = Conf { lang: Some(lang), theme: Some(theme) }; *mem.conf.lock().unwrap() = c.clone();
    for (n, w) in app.webview_windows() { let _ = w.set_theme(self::theme(&c.theme)); if n != win.label() { let _ = w.emit_to(n.as_str(), "conf", &c); } }
    if let Some(f) = file(&app, "settings.json") { let _ = fs::write(f, serde_json::to_string(&c).unwrap_or_default()); }
}

#[tauri::command]
async fn join(app: AppHandle, lang: String, theme: String) -> Result<(), String> {
    if let Some(w) = app.get_webview_window("join") { let _ = w.unminimize(); return w.set_focus().map_err(|e| e.to_string()); }
    { let m = app.state::<Mem>(); let mut c = m.conf.lock().unwrap(); c.lang.get_or_insert(lang); c.theme.get_or_insert(theme); }
    window(&app, "join", "join.html", "C64-MOCAP Join", [1360., 920., 1000., 700.]).map(|_| ()).map_err(|e| e.to_string())
}

#[tauri::command]
fn link(app: AppHandle, k: String) { let u = match k.as_str() { "repo" => REPO.to_string(), "releases" | "issues" => format!("{REPO}/{k}"), _ => return }; let _ = app.opener().open_url(u, None::<&str>); }

#[tauri::command]
fn log(app: AppHandle, text: String) {
    #[cfg(feature = "selftest")] println!("Meldung: {text}");
    if let Some(p) = file(&app, "error.log") { if let Ok(mut f) = fs::OpenOptions::new().create(true).append(true).open(p) { let t = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0); let _ = writeln!(f, "{t} {}", text.chars().take(2000).collect::<String>()); } }
}

#[tauri::command]
fn show_log(app: AppHandle) -> bool { match file(&app, "error.log") { Some(p) if p.exists() => app.opener().reveal_item_in_dir(p).is_ok(), _ => false } }

#[tauri::command]
async fn ask(app: AppHandle, win: WebviewWindow, text: String, no: String) -> bool {
    app.dialog().message(text).title("C64-MOCAP Join").parent(&win).buttons(MessageDialogButtons::OkCancelCustom("OK".into(), no)).blocking_show()
}

// Der Inhalt kommt als Bytes, der vorgeschlagene Name in der Kopfzeile
#[tauri::command]
async fn save(app: AppHandle, win: WebviewWindow, request: Request<'_>) -> Result<Option<String>, String> {
    let name = request.headers().get("x-name").and_then(|v| v.to_str().ok()).map(|v| percent_encoding::percent_decode_str(v).decode_utf8_lossy().into_owned()).ok_or("name")?;
    let data: Vec<u8> = match request.body() { InvokeBody::Raw(b) => b.clone(), InvokeBody::Json(j) => serde_json::from_value(j.clone()).map_err(|e| e.to_string())? };
    let ext = name.rsplit('.').next().unwrap_or("").to_string();
    #[cfg(feature = "selftest")] if let Ok(d) = std::env::var("MOCAP_OUT") { let p = PathBuf::from(d).join(&name); fs::write(&p, &data).map_err(|e| e.to_string())?; return Ok(Some(p.to_string_lossy().into_owned())); }
    let label = match ext.as_str() { "mocap" => "C64-MOCAP".to_string(), "mocapjoin" => "C64-MOCAP Join".to_string(), e => e.to_uppercase() };
    let dir = app.state::<Mem>().dir.lock().unwrap().clone().or_else(|| app.path().download_dir().ok());
    let mut d = app.dialog().file().set_parent(&win).set_file_name(&name).add_filter(label, &[ext.as_str()]); if let Some(x) = dir { d = d.set_directory(x); }
    let Some(p) = d.blocking_save_file() else { return Ok(None) }; let p = p.into_path().map_err(|e| e.to_string())?;
    fs::write(&p, &data).map_err(|e| e.to_string())?;
    let m = app.state::<Mem>(); *m.dir.lock().unwrap() = p.parent().map(|q| q.to_path_buf()); if ext == "prg" { *m.prg.lock().unwrap() = Some(p.clone()); }
    Ok(Some(p.to_string_lossy().into_owned()))
}

// PRG mit dem Standard-Emulator starten
#[tauri::command]
fn open(app: AppHandle, mem: State<Mem>) -> Result<(), String> { let p = mem.prg.lock().unwrap().clone().ok_or("no file")?; app.opener().open_path(p.to_string_lossy(), None::<&str>).map_err(|e| e.to_string()) }

#[cfg(feature = "selftest")]
#[tauri::command]
fn test_read(name: String) -> Result<tauri::ipc::Response, String> { fs::read(&name).map(tauri::ipc::Response::new).map_err(|e| format!("{name}: {e}")) }
#[cfg(feature = "selftest")]
#[tauri::command]
fn test_say(text: String) { println!("{text}"); let _ = std::io::stdout().flush(); }
#[cfg(feature = "selftest")]
#[tauri::command]
fn test_done(app: AppHandle, code: i32) { app.exit(code) }

fn main() {
    let b = tauri::Builder::default().plugin(tauri_plugin_dialog::init()).plugin(tauri_plugin_opener::init()).manage(Mem::default());
    #[cfg(not(feature = "selftest"))] let b = b.invoke_handler(tauri::generate_handler![set, join, link, log, show_log, ask, save, open]);
    #[cfg(feature = "selftest")] let b = b.invoke_handler(tauri::generate_handler![set, join, link, log, show_log, ask, save, open, test_read, test_say, test_done]);
    b.setup(|app| {
        let h = app.handle();
        if let Some(c) = file(h, "settings.json").and_then(|f| fs::read_to_string(f).ok()).and_then(|t| serde_json::from_str::<Conf>(&t).ok()) {
            let ok = |v: Option<String>, l: [&str; 2]| v.filter(|x| l.contains(&x.as_str())); *h.state::<Mem>().conf.lock().unwrap() = Conf { lang: ok(c.lang, ["de", "en"]), theme: ok(c.theme, ["dark", "light"]) };
        }
        let w = window(h, "main", "index.html", "C64-MOCAP", [1240., 880., 980., 720.])?; let a = h.clone();
        w.on_window_event(move |e| if let WindowEvent::Destroyed = e { a.exit(0) }); // mit dem Hauptfenster endet alles
        Ok(())
    }).run(tauri::generate_context!()).expect("C64-MOCAP");
}
