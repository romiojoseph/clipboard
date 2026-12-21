use crate::sensitive;
use crate::store::db::{sha256_hex, DB};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

#[cfg(windows)]
fn get_clipboard_sequence_number() -> u32 {
    extern "system" {
        fn GetClipboardSequenceNumber() -> u32;
    }
    unsafe { GetClipboardSequenceNumber() }
}

#[cfg(not(windows))]
fn get_clipboard_sequence_number() -> u32 {
    0
}

pub fn clipboard_watcher(db: Arc<Mutex<DB>>) {
    let mut last_seq = get_clipboard_sequence_number();
    let mut last_text = String::new();

    loop {
        thread::sleep(Duration::from_millis(1000));
        let recording = {
            let db = db.lock().unwrap_or_else(|e| e.into_inner());
            db.get_setting("recording")
                .ok()
                .flatten()
                .unwrap_or_else(|| "true".to_string())
        };

        let current_seq = get_clipboard_sequence_number();

        if recording == "false" {
            last_seq = current_seq;
            continue;
        }

        if current_seq != 0 && current_seq == last_seq {
            continue;
        }

        let mut clipboard = match arboard::Clipboard::new() {
            Ok(c) => c,
            Err(_) => continue,
        };

        let text = match clipboard.get_text() {
            Ok(t) => t.trim().to_string(),
            Err(_) => {
                last_seq = current_seq;
                continue;
            }
        };

        last_seq = current_seq;

        if text.is_empty() {
            continue;
        }

        if current_seq == 0 && text == last_text {
            continue;
        }
        last_text = text.clone();

        // Sensitive content detection → update indicator but still save.
        // The clip gets auto-tagged "Passwords" by detect_tags() and masked in the UI.
        if sensitive::is_sensitive_content(&text) {
            let snippet = if text.chars().count() > 50 {
                format!("{}...", text.chars().take(50).collect::<String>())
            } else {
                text.clone()
            };
            let mut block = sensitive::LAST_SENSITIVE_BLOCK
                .lock()
                .unwrap_or_else(|e| e.into_inner());
            *block = Some(sensitive::SensitiveBlockInfo {
                snippet,
                timestamp: chrono::Utc::now(),
            });
            // Fall through — save the clip so nothing is silently lost.
        }

        // Save clip
        let db = db.lock().unwrap_or_else(|e| e.into_inner());
        if let Err(e) = db.save_clip(&text) {
            eprintln!("failed to save clip: {}", e);
        }
    }
}

pub fn screenshot_watcher(db: Arc<Mutex<DB>>) {
    let dirs = get_screenshots_dirs();
    if dirs.is_empty() {
        return;
    }
    let start_time = chrono::Utc::now();

    loop {
        thread::sleep(Duration::from_millis(1500));
        let recording = {
            let db = db.lock().unwrap_or_else(|e| e.into_inner());
            db.get_setting("recording")
                .ok()
                .flatten()
                .unwrap_or_else(|| "true".to_string())
        };
        if recording == "false" {
            continue;
        }

        // Collect candidate new screenshots without holding the DB lock.
        let mut candidates: Vec<String> = Vec::new();
        for dir in &dirs {
            if let Ok(entries) = std::fs::read_dir(dir) {
                for entry in entries.flatten() {
                    if let Ok(ft) = entry.file_type() {
                        if !ft.is_file() {
                            continue;
                        }
                        let path = entry.path();
                        let ext = path
                            .extension()
                            .and_then(|e| e.to_str())
                            .unwrap_or("")
                            .to_lowercase();
                        if ext != "png" && ext != "jpg" && ext != "jpeg" {
                            continue;
                        }
                        if let Ok(meta) = path.metadata() {
                            if let Ok(modified) = meta.modified() {
                                let modified: chrono::DateTime<chrono::Utc> = modified.into();
                                if modified < start_time {
                                    continue;
                                }
                            }
                        }
                        candidates.push(format!("[FILE]:{}", path.display()));
                    }
                }
            }
        }

        if candidates.is_empty() {
            continue;
        }

        // Acquire the lock once and save all new files in a batch.
        let db_lock = db.lock().unwrap_or_else(|e| e.into_inner());
        for db_content in candidates {
            match db_lock.clip_exists_by_hash(&sha256_hex(&db_content)) {
                Ok(false) => {
                    let _ = db_lock.save_clip(&db_content);
                }
                _ => {}
            }
        }
        // Lock is released here when db_lock is dropped.
    }
}

fn get_screenshots_dirs() -> Vec<std::path::PathBuf> {
    let profile = match std::env::var("USERPROFILE") {
        Ok(p) => p,
        Err(_) => return vec![],
    };
    let mut dirs = vec![];
    for sub in &[r"Pictures\Screenshots", r"OneDrive\Pictures\Screenshots"] {
        let full = std::path::Path::new(&profile).join(sub);
        if full.exists() {
            dirs.push(full);
        }
    }
    dirs
}
