use crate::store::clips::Clip;
use crate::store::db::DB;
use std::collections::BTreeMap;
use std::sync::{Arc, Mutex};
use tray_icon::menu::{Menu, MenuItem, PredefinedMenuItem, Submenu};

const ID_OPEN_UI: &str = "open_ui";
const ID_RECORDING: &str = "recording";
const ID_QUIT: &str = "quit";
const ID_CLIP_PREFIX: &str = "clip_";
const ID_SAVED_PREFIX: &str = "saved_";
const ID_PINNED_PREFIX: &str = "pinned_";
const ID_TAG_MENU_PREFIX: &str = "tag_menu_";
const ID_TAG_CLIP_PREFIX: &str = "tag_clip_";

fn log_error(operation: &str, error: impl std::fmt::Display) {
    let message = format!("{} - {}: {}\n", chrono::Utc::now().to_rfc3339(), operation, error);
    eprint!("{}", message);
    if let Ok(exe_path) = std::env::current_exe() {
        if let Some(dir) = exe_path.parent() {
            let log_file = dir.join("clipboard.log");
            if let Ok(metadata) = std::fs::metadata(&log_file) {
                // Cap log file at 5 MB
                if metadata.len() > 5 * 1024 * 1024 {
                    let _ = std::fs::remove_file(&log_file);
                }
            }
            let result = std::fs::OpenOptions::new().create(true).append(true)
                .open(&log_file)
                .and_then(|mut file| std::io::Write::write_all(&mut file, message.as_bytes()));
            if let Err(error) = result { eprintln!("failed to write clipboard.log: {}", error); }
        }
    }
}

fn clip_label(clip: &Clip) -> String {
    let text = clip.content.replace('\n', " ").replace('\r', "");
    if text.chars().count() > 30 {
        format!("{}...", text.chars().take(27).collect::<String>())
    } else if text.is_empty() {
        "(empty clip)".to_string()
    } else {
        text
    }
}

fn add_clip_to_menu(menu: &Submenu, prefix: &str, clip: &Clip) {
    let item = MenuItem::with_id(format!("{}{}", prefix, clip.id), clip_label(clip), true, None);
    if let Err(error) = menu.append(&item) { log_error("append clip menu item", error); }
}

pub fn build_tray_menu(db: Arc<Mutex<DB>>) -> Menu {
    let db_lock = db.lock().unwrap_or_else(|e| e.into_inner());
    let menu = Menu::new();
    if let Err(error) = menu.append(&MenuItem::with_id(ID_OPEN_UI, "Open App", true, None)) { log_error("append open UI menu item", error); }
    if let Err(error) = menu.append(&PredefinedMenuItem::separator()) { log_error("append tray separator", error); }

    let recording = db_lock.get_setting("recording").ok().flatten().unwrap_or_else(|| "true".to_string());
    let label = if recording == "true" { "Store Clipboard: On" } else { "Store Clipboard: Off" };
    if let Err(error) = menu.append(&MenuItem::with_id(ID_RECORDING, label, true, None)) { log_error("append recording menu item", error); }

    // Submenus: fetch up to 50 saved, 50 pinned, and 50 recent clips
    let saved_clips = db_lock.get_saved_clips(50).unwrap_or_default();
    let pinned_clips = db_lock.get_pinned_clips(50).unwrap_or_default();
    let recent_clips = db_lock.get_recent_clips(50).unwrap_or_default();

    let saved = Submenu::with_id("saved_menu", "Saved", !saved_clips.is_empty());
    for clip in &saved_clips {
        add_clip_to_menu(&saved, ID_SAVED_PREFIX, clip);
    }

    let pinned = Submenu::with_id("pinned_menu", "Pinned", !pinned_clips.is_empty());
    for clip in &pinned_clips {
        add_clip_to_menu(&pinned, ID_PINNED_PREFIX, clip);
    }

    let mut tags: BTreeMap<String, Vec<&Clip>> = BTreeMap::new();
    for clip in &recent_clips {
        for tag in clip.tags.split(',').map(str::trim).filter(|t| !t.is_empty()) {
            tags.entry(tag.to_string()).or_default().push(clip);
        }
    }
    let tags_menu = Submenu::with_id("tags_menu", "Tags", !tags.is_empty());
    for (tag, tagged_clips) in tags {
        let tag_menu = Submenu::with_id(format!("{}{}", ID_TAG_MENU_PREFIX, tag), tag, true);
        for clip in tagged_clips {
            add_clip_to_menu(&tag_menu, ID_TAG_CLIP_PREFIX, clip);
        }
        if let Err(error) = tags_menu.append(&tag_menu) {
            log_error("append tag submenu", error);
        }
    }

    if let Err(error) = menu.append(&PredefinedMenuItem::separator()) {
        log_error("append tray separator", error);
    }
    if let Err(error) = menu.append(&saved) {
        log_error("append saved submenu", error);
    }
    if let Err(error) = menu.append(&pinned) {
        log_error("append pinned submenu", error);
    }
    if let Err(error) = menu.append(&tags_menu) {
        log_error("append tags submenu", error);
    }
    if let Err(error) = menu.append(&PredefinedMenuItem::separator()) {
        log_error("append tray separator", error);
    }
    for clip in recent_clips.iter().take(10) {
        let item = MenuItem::with_id(format!("{}{}", ID_CLIP_PREFIX, clip.id), clip_label(clip), true, None);
        if let Err(error) = menu.append(&item) {
            log_error("append recent clip menu item", error);
        }
    }

    if let Err(error) = menu.append(&MenuItem::with_id(ID_QUIT, "Quit", true, None)) { log_error("append quit menu item", error); }
    menu
}

fn copy_clip(id: i64, db: &Arc<Mutex<DB>>) {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    match db.get_clip_by_id(id) {
        Ok(Some(clip)) => {
            if !clip.content.starts_with("[FILE]:") {
                match arboard::Clipboard::new() {
                    Ok(mut clipboard) => if let Err(error) = clipboard.set_text(&clip.content) { log_error("copy clip to clipboard", error); },
                    Err(error) => log_error("open clipboard", error),
                }
            }
        }
        Ok(None) => {}
        Err(error) => log_error("load clip for tray action", error),
    }
}

pub fn handle_menu_event(id: &str, db: &Arc<Mutex<DB>>) {
    match id {
        ID_OPEN_UI => crate::windows_utils::open_app_window("http://127.0.0.1:1947"),
        ID_RECORDING => {
            let db = db.lock().unwrap_or_else(|e| e.into_inner());
            let current = db.get_setting("recording").ok().flatten().unwrap_or_else(|| "true".to_string());
            if let Err(error) = db.set_setting("recording", if current == "true" { "false" } else { "true" }) {
                log_error("save recording setting", error);
            }
        }
        ID_QUIT => {
            let db = db.lock().unwrap_or_else(|e| e.into_inner());
            if let Err(error) = db.cleanup_unpinned_images() {
                log_error("cleanup images on quit", error);
            }
            db.checkpoint();
            crate::windows_utils::close_app_window();
            std::thread::sleep(std::time::Duration::from_millis(200));
            std::process::exit(0);
        }
        _ => {
            for prefix in [ID_CLIP_PREFIX, ID_SAVED_PREFIX, ID_PINNED_PREFIX, ID_TAG_CLIP_PREFIX] {
                if let Some(value) = id.strip_prefix(prefix) {
                    if let Ok(clip_id) = value.parse::<i64>() {
                        copy_clip(clip_id, db);
                        return;
                    }
                }
            }
        }
    }
}
