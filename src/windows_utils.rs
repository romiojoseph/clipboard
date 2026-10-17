use std::ffi::OsStr;
use std::os::windows::ffi::OsStrExt;
use std::thread::sleep;
use std::time::Duration;
use windows::core::PCWSTR;
use windows::Win32::UI::WindowsAndMessaging::{
    FindWindowW, GetWindowThreadProcessId, PostMessageW, SetForegroundWindow, ShowWindow,
    SW_MAXIMIZE, WM_CLOSE,
};

pub fn open_app_window(url: &str) {
    if bring_window_to_front() {
        return;
    }

    if let Ok(exe_path) = std::env::current_exe() {
        if let Some(exe_dir) = exe_path.parent() {
            let candidates = [
                exe_dir.join("flutter").join("build").join("windows").join("x64").join("runner").join("Release").join("Clipboard.exe"),
                exe_dir.join("flutter").join("build").join("windows").join("x64").join("runner").join("Debug").join("Clipboard.exe"),
                exe_dir.join("..").join("flutter").join("build").join("windows").join("x64").join("runner").join("Release").join("Clipboard.exe"),
                exe_dir.join("..").join("flutter").join("build").join("windows").join("x64").join("runner").join("Debug").join("Clipboard.exe"),
                exe_dir.join("flutter_ui").join("Clipboard.exe"),
                exe_dir.join("Clipboard.exe"),
            ];

            for candidate in &candidates {
                if candidate != &exe_path && candidate.exists() {
                    if std::process::Command::new(candidate).spawn().is_ok() {
                        sleep(Duration::from_millis(1500));
                        bring_window_to_front();
                        return;
                    }
                }
            }
        }
    }

    if let Err(e) = webbrowser::open(url) {
        eprintln!("Failed to open browser: {}", e);
    }
}

fn bring_window_to_front() -> bool {
    unsafe {
        let title: Vec<u16> = OsStr::new("Clipboard")
            .encode_wide()
            .chain(std::iter::once(0))
            .collect();
        if let Ok(hwnd) = FindWindowW(None, PCWSTR::from_raw(title.as_ptr())) {
            let _ = ShowWindow(hwnd, SW_MAXIMIZE);
            let _ = SetForegroundWindow(hwnd);
            return true;
        }
        false
    }
}

/// Send WM_CLOSE to the clipboard app window (if it exists) and terminate Flutter process.
pub fn close_app_window() {
    unsafe {
        let title: Vec<u16> = std::ffi::OsStr::new("Clipboard")
            .encode_wide()
            .chain(std::iter::once(0))
            .collect();
        if let Ok(hwnd) = FindWindowW(None, windows::core::PCWSTR::from_raw(title.as_ptr())) {
            let mut pid = 0;
            GetWindowThreadProcessId(hwnd, Some(&mut pid));

            let _ = PostMessageW(
                Some(hwnd),
                WM_CLOSE,
                windows::Win32::Foundation::WPARAM(0),
                windows::Win32::Foundation::LPARAM(0),
            );

            if pid != 0 && pid != std::process::id() {
                use std::os::windows::process::CommandExt;
                let _ = std::process::Command::new("taskkill")
                    .args(["/PID", &pid.to_string(), "/T", "/F"])
                    .creation_flags(0x08000000)
                    .spawn();
            }
        }
    }
}
