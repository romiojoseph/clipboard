#![windows_subsystem = "windows"]

mod clipboard;
mod sensitive;
mod server;
mod store;
mod tray;
mod windows_utils;

use std::sync::{Arc, Mutex};
use std::sync::mpsc;
use std::thread;
use std::time::Duration;
use store::db::DB;
use tray_icon::menu::MenuEvent;
use tray_icon::{TrayIconBuilder, TrayIconEvent};
use tao::event_loop::{ControlFlow, EventLoopBuilder};

fn resolve_db_path() -> std::path::PathBuf {
    // 1. If running as ./bin/Clipboard.exe, adjacent clipboard.db
    if let Ok(exe_path) = std::env::current_exe() {
        if let Some(exe_dir) = exe_path.parent() {
            let adj = exe_dir.join("clipboard.db");
            if adj.exists() && exe_dir.file_name().and_then(|n| n.to_str()) == Some("bin") {
                return adj;
            }
        }
    }

    // 2. If running from project root (e.g. cargo run), check ./bin/clipboard.db
    if let Ok(cwd) = std::env::current_dir() {
        let bin_db = cwd.join("bin").join("clipboard.db");
        if bin_db.exists() {
            return bin_db;
        }
    }

    // 3. Check relative to exe_dir (e.g. target/debug/../../bin/clipboard.db)
    if let Ok(exe_path) = std::env::current_exe() {
        if let Some(exe_dir) = exe_path.parent() {
            let bin_db = exe_dir.join("..").join("..").join("bin").join("clipboard.db");
            if bin_db.exists() {
                return bin_db;
            }
            return exe_dir.join("clipboard.db");
        }
    }

    std::path::PathBuf::from("bin/clipboard.db")
}

fn main() {
    let db_path = resolve_db_path();
    let db = DB::new(db_path.to_str().unwrap()).expect("failed to open database");
    let db = Arc::new(Mutex::new(db));

    {
        let db = db.lock().unwrap_or_else(|e| e.into_inner());
        db.cleanup_unpinned_images().expect("cleanup failed");
    }

    let server_db = db.clone();
    thread::spawn(move || {
        // current_thread is sufficient — axum manages its own async tasks internally.
        let rt = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap();
        rt.block_on(server::server::start_server(server_db, "127.0.0.1:1947"));
    });

    thread::spawn(move || {
        std::thread::sleep(Duration::from_secs(1));
        windows_utils::open_app_window("http://127.0.0.1:1947");
    });

    let watcher_db = db.clone();
    thread::spawn(move || clipboard::watcher::clipboard_watcher(watcher_db));
    let screenshot_db = db.clone();
    thread::spawn(move || clipboard::watcher::screenshot_watcher(screenshot_db));

    // Run database change polling in a background thread to prevent blocking the GUI thread.
    // Uses a lightweight aggregate query instead of fetching all rows each tick.
    let (tx, rx) = mpsc::channel();
    let poll_db = db.clone();
    thread::spawn(move || {
        let mut last_sig: Option<(i64, i64, i64, String, String)> = None; // (count, pinned, saved, max_created_at, recording)
        loop {
            std::thread::sleep(Duration::from_secs(1));
            if let Ok(db_lock) = poll_db.lock() {
                // Aggregate signature tracking count, pinned, saved, max_created_at, and recording
                let sig: Option<(i64, i64, i64, String)> = db_lock
                    .conn()
                    .query_row(
                        "SELECT COUNT(*), COALESCE(SUM(pinned), 0), COALESCE(SUM(saved), 0), COALESCE(MAX(created_at), '') FROM clips",
                        [],
                        |row| Ok((
                            row.get::<_, i64>(0)?,
                            row.get::<_, i64>(1)?,
                            row.get::<_, i64>(2)?,
                            row.get::<_, String>(3)?,
                        )),
                    )
                    .ok();
                let recording = db_lock
                    .get_setting("recording")
                    .unwrap_or_default()
                    .unwrap_or_else(|| "true".to_string());

                let new_sig = sig.map(|(c, p, s, t)| (c, p, s, t, recording.clone()));
                if new_sig != last_sig {
                    last_sig = new_sig;
                    let _ = tx.send(());
                }
            }
        }
    });

    let event_loop = EventLoopBuilder::new().build();

    let tray_db = db.clone();
    let icon = load_tray_icon();
    let menu = tray::build_tray_menu(tray_db.clone());
    let tray_icon = TrayIconBuilder::new()
        .with_tooltip("Clipboard")
        .with_icon(icon)
        .with_menu(Box::new(menu))
        .with_menu_on_left_click(false)
        .build()
        .expect("failed to build tray icon");

    let rebuild_db = db.clone();
    let mut last_rebuild = std::time::Instant::now();
    let mut pending_rebuild = false;

    event_loop.run(move |_event, _, control_flow| {
        *control_flow = ControlFlow::WaitUntil(std::time::Instant::now() + Duration::from_millis(100));

        // Check if database state changed in the background thread
        while let Ok(_) = rx.try_recv() {
            pending_rebuild = true;
        }

        // Debounce tray menu rebuilds on database changes
        if pending_rebuild && last_rebuild.elapsed() >= Duration::from_secs(2) {
            pending_rebuild = false;
            last_rebuild = std::time::Instant::now();
            let new_menu = tray::build_tray_menu(rebuild_db.clone());
            let _ = tray_icon.set_menu(Some(Box::new(new_menu)));
            tray_icon.set_show_menu_on_left_click(false);
        }

        // Handle Menu events (rebuild menu immediately so toggle labels update)
        if let Ok(event) = MenuEvent::receiver().try_recv() {
            tray::handle_menu_event(event.id.as_ref(), &db);
            last_rebuild = std::time::Instant::now();
            pending_rebuild = false;
            let new_menu = tray::build_tray_menu(rebuild_db.clone());
            let _ = tray_icon.set_menu(Some(Box::new(new_menu)));
            tray_icon.set_show_menu_on_left_click(false);
        }

        // Handle Tray Icon events (single-click or double-click to open UI)
        while let Ok(event) = TrayIconEvent::receiver().try_recv() {
            match event {
                TrayIconEvent::Click { button: tray_icon::MouseButton::Left, button_state: tray_icon::MouseButtonState::Up, .. }
                | TrayIconEvent::DoubleClick { button: tray_icon::MouseButton::Left, .. } => {
                    windows_utils::open_app_window("http://127.0.0.1:1947");
                }
                _ => {}
            }
        }
    });
}

fn load_tray_icon() -> tray_icon::Icon {
    let icon_bytes = include_bytes!("../flutter/assets/icon.png");
    let img = image::load_from_memory(icon_bytes)
        .expect("failed to load icon")
        .into_rgba8();
    let (w, h) = img.dimensions();
    let rgba = img.into_raw();
    tray_icon::Icon::from_rgba(rgba, w, h).expect("failed to create icon")
}
