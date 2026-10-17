use crate::sensitive;
use crate::store::db::DB;
use axum::{
    body::Body,
    extract::{Extension, Path, Query},
    http::{HeaderMap, StatusCode},
    response::{IntoResponse, Json, Response},
};
use serde::Deserialize;
use std::collections::HashMap;
use std::sync::{Arc, Mutex};

pub async fn static_handler() -> impl IntoResponse {
    (StatusCode::NOT_FOUND, "UI running via Flutter desktop app.")
}

fn is_authorized(db: &DB, headers: &HeaderMap) -> bool {
    let expected = match db.get_setting("app_token") {
        Ok(Some(token)) if !token.is_empty() => token,
        _ => return true,
    };
    if let Some(token) = headers.get("x-app-token").and_then(|v| v.to_str().ok()) {
        token == expected
    } else {
        false
    }
}

// ---------- clips ----------
pub async fn handle_clips_get(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Query(params): Query<HashMap<String, String>>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    let query = params.get("q").map(String::as_str).unwrap_or("");
    let limit = params.get("limit").and_then(|v| v.parse::<u32>().ok());
    let offset = params.get("offset").and_then(|v| v.parse::<u32>().ok());
    match db.get_clips(query, limit, offset) {
        Ok((clips, total)) => Json(serde_json::json!({
            "clips": clips,
            "total": total,
            "limit": limit.unwrap_or(200),
            "offset": offset.unwrap_or(0),
        }))
        .into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({"error": e.to_string()})),
        )
            .into_response(),
    }
}

#[derive(Deserialize)]
pub struct CreateClipPayload {
    content: String,
}

pub async fn handle_clips_post(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Json(payload): Json<CreateClipPayload>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    match db.save_clip(&payload.content) {
        Ok(_) => StatusCode::CREATED.into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({"error": e.to_string()})),
        )
            .into_response(),
    }
}

pub async fn handle_clips_clear(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    match db.clear_unpinned_clips() {
        Ok(_) => StatusCode::NO_CONTENT.into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({"error": e.to_string()})),
        )
            .into_response(),
    }
}

pub async fn handle_clip_delete(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Path(id): Path<i64>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    match db.delete_clip(id) {
        Ok(_) => StatusCode::NO_CONTENT.into_response(),
        Err(rusqlite::Error::QueryReturnedNoRows) => {
            (StatusCode::NOT_FOUND, "clip not found").into_response()
        }
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({"error": e.to_string()})),
        )
            .into_response(),
    }
}

#[derive(Deserialize)]
pub struct PatchClipPayload {
    pinned: Option<bool>,
    saved: Option<bool>,
    tags: Option<String>,
    content: Option<String>,
}

pub async fn handle_clip_patch(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Path(id): Path<i64>,
    Json(payload): Json<PatchClipPayload>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    if let Some(pinned) = payload.pinned {
        if let Err(e) = db.toggle_pin(id, pinned) {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({"error": e.to_string()})),
            )
                .into_response();
        }
    }
    if let Some(saved) = payload.saved {
        if let Err(e) = db.toggle_save(id, saved) {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({"error": e.to_string()})),
            )
                .into_response();
        }
    }
    if let Some(tags) = payload.tags {
        if let Err(e) = db.update_clip_tags(id, &tags) {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({"error": e.to_string()})),
            )
                .into_response();
        }
    }
    if let Some(content) = payload.content {
        if let Err(e) = db.update_clip_content(id, &content) {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({"error": e.to_string()})),
            )
                .into_response();
        }
    }
    StatusCode::NO_CONTENT.into_response()
}

// ---------- settings ----------
pub async fn handle_settings_get(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    let recording = db
        .get_setting("recording")
        .ok()
        .flatten()
        .unwrap_or_else(|| "true".to_string());
    Json(serde_json::json!({"recording": recording})).into_response()
}

#[derive(Deserialize)]
pub struct SettingPayload {
    recording: String,
}

pub async fn handle_settings_post(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Json(payload): Json<SettingPayload>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    if payload.recording != "true" && payload.recording != "false" {
        return (
            StatusCode::BAD_REQUEST,
            Json(serde_json::json!({"error": "recording must be 'true' or 'false'"})),
        )
            .into_response();
    }
    match db.set_setting("recording", &payload.recording) {
        Ok(_) => StatusCode::NO_CONTENT.into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({"error": e.to_string()})),
        )
            .into_response(),
    }
}

// ---------- export ----------
/// Maximum number of clips returned in a single export to avoid loading
/// the entire database into memory in one allocation.
const EXPORT_MAX_CLIPS: u32 = 10_000;

pub async fn handle_export(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Query(params): Query<HashMap<String, String>>,
) -> impl IntoResponse {
    let db = db.lock().unwrap_or_else(|e| e.into_inner());
    if !is_authorized(&db, &headers) {
        return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
    }
    let clips = match db.get_clips("", Some(EXPORT_MAX_CLIPS), Some(0)) {
        Ok((c, _)) => c,
        Err(e) => {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({"error": e.to_string()})),
            )
                .into_response()
        }
    };
    let format = params.get("format").map(String::as_str).unwrap_or("text");
    let (body, filename) = if format == "markdown" {
        let mut md = String::new();
        for clip in &clips {
            if clip.pinned {
                md.push_str(&format!("- **[PINNED]** {}\n", clip.content));
            } else {
                md.push_str(&format!("- {}\n", clip.content));
            }
        }
        (md, "clips.md")
    } else {
        let mut txt = String::new();
        for clip in &clips {
            if clip.pinned {
                txt.push_str(&format!("[PINNED] {}\n", clip.content));
            } else {
                txt.push_str(&format!("{}\n", clip.content));
            }
        }
        (txt, "clips.txt")
    };

    axum::response::Response::builder()
        .header("Content-Type", "text/plain; charset=utf-8")
        .header("Content-Disposition", format!("attachment; filename=\"{}\"", filename))
        .body(Body::from(body))
        .unwrap()
}

// ---------- shutdown ----------
pub async fn handle_shutdown(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
) -> Response {
    // Checkpoint and cleanup while we still hold the lock.
    {
        let db = db.lock().unwrap_or_else(|e| e.into_inner());
        if !is_authorized(&db, &headers) {
            return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
        }
        let _ = db.cleanup_unpinned_images();
        db.checkpoint();
    }
    // Spawn a thread to exit after a short delay so the HTTP 204 response
    // is fully flushed to the caller before the process dies.
    std::thread::spawn(|| {
        std::thread::sleep(std::time::Duration::from_millis(300));
        std::process::exit(0);
    });
    StatusCode::NO_CONTENT.into_response()
}

// ---------- view image ----------
/// Returns the safe base directories that image files are allowed to be served from.
/// This prevents path traversal attacks (e.g. `?path=../../Windows/SAM`).
fn allowed_image_dirs() -> Vec<std::path::PathBuf> {
    let mut dirs = Vec::new();
    if let Ok(profile) = std::env::var("USERPROFILE") {
        let base = std::path::Path::new(&profile);
        for sub in &[
            r"Pictures\Screenshots",
            r"OneDrive\Pictures\Screenshots",
            "Pictures",
        ] {
            dirs.push(base.join(sub));
        }
    }
    dirs
}

pub async fn handle_view_image(
    Query(params): Query<HashMap<String, String>>,
) -> impl IntoResponse {
    let path = match params.get("path") {
        Some(p) => p.clone(),
        None => return (StatusCode::BAD_REQUEST, "missing path parameter").into_response(),
    };
    let requested = std::path::Path::new(&path);
    // Resolve symlinks and `..` components before any comparison.
    let canonical = match requested.canonicalize() {
        Ok(c) => c,
        Err(_) => return (StatusCode::NOT_FOUND, "image file not found").into_response(),
    };
    // Enforce extension check on the canonical path.
    let ext = canonical
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_lowercase();
    if ext != "png" && ext != "jpg" && ext != "jpeg" {
        return (StatusCode::BAD_REQUEST, "invalid image type").into_response();
    }
    // Enforce that the file lives inside one of the allowed directories.
    let allowed = allowed_image_dirs();
    let in_allowed = allowed.iter().any(|dir| {
        dir.canonicalize()
            .map(|d| canonical.starts_with(&d))
            .unwrap_or(false)
    });
    if !in_allowed {
        return (StatusCode::FORBIDDEN, "access denied").into_response();
    }
    match std::fs::read(&canonical) {
        Ok(data) => {
            let mime = if ext == "png" { "image/png" } else { "image/jpeg" };
            ([(axum::http::header::CONTENT_TYPE, mime)], data).into_response()
        }
        Err(_) => (StatusCode::INTERNAL_SERVER_ERROR, "failed to read file").into_response(),
    }
}

// ---------- reveal ----------
#[derive(Deserialize)]
pub struct RevealPayload {
    path: String,
}

pub async fn handle_reveal(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
    Json(payload): Json<RevealPayload>,
) -> impl IntoResponse {
    {
        let db = db.lock().unwrap_or_else(|e| e.into_inner());
        if !is_authorized(&db, &headers) {
            return (StatusCode::UNAUTHORIZED, "access denied").into_response();
        }
    }
    let target = payload.path.trim().trim_matches('"').to_string();
    if target.is_empty() {
        return (StatusCode::BAD_REQUEST, "missing path").into_response();
    }
    let p = std::path::Path::new(&target);
    // Canonicalize to resolve symlinks and `..` before the existence check.
    let canonical = match p.canonicalize() {
        Ok(c) => c,
        Err(_) => return (StatusCode::NOT_FOUND, format!("path not found: {}", target)).into_response(),
    };
    // Only allow paths inside the current user's profile to prevent
    // an attacker from revealing arbitrary system paths.
    let allowed = std::env::var("USERPROFILE")
        .ok()
        .map(|p| std::path::PathBuf::from(p));
    if let Some(profile) = allowed {
        if let Ok(canonical_profile) = profile.canonicalize() {
            if !canonical.starts_with(&canonical_profile) {
                return (StatusCode::FORBIDDEN, "access denied").into_response();
            }
        }
    }
    if canonical.is_dir() {
        let _ = std::process::Command::new("explorer.exe").arg(&canonical).spawn();
    } else {
        let _ = std::process::Command::new("explorer.exe")
            .arg("/select,")
            .arg(&canonical)
            .spawn();
    }
    StatusCode::NO_CONTENT.into_response()
}

// ---------- sensitive indicator ----------
pub async fn handle_sensitive_indicator(
    Extension(db): Extension<Arc<Mutex<DB>>>,
    headers: HeaderMap,
) -> impl IntoResponse {
    {
        let db = db.lock().unwrap_or_else(|e| e.into_inner());
        if !is_authorized(&db, &headers) {
            return (StatusCode::UNAUTHORIZED, "unauthorized").into_response();
        }
    }
    let block = sensitive::get_sensitive_block();
    match block {
        Some(info) => Json(serde_json::json!({
            "blocked": true,
            "snippet": info.snippet,
            "timestamp": info.timestamp,
        }))
        .into_response(),
        None => Json(serde_json::json!({"blocked": false})).into_response(),
    }
}