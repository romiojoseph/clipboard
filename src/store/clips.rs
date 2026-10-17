use super::db::DB;
use chrono::{DateTime, Utc};
use rusqlite::{params, Result};
use std::path::Path;

#[derive(Debug, Clone, serde::Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Clip {
    pub id: i64,
    pub content: String,
    pub pinned: bool,
    pub saved: bool,
    pub tags: String,
    pub created_at: DateTime<Utc>,
}

impl DB {
    pub fn save_clip(&self, content: &str) -> Result<()> {
        if content.trim().is_empty() {
            return Ok(());
        }
        let tags = crate::sensitive::detect_tags(content);
        self.conn().execute(
            "INSERT INTO clips (content, pinned, saved, tags) VALUES (?1, 0, 0, ?2)",
            params![content, tags],
        )?;
        Ok(())
    }

    pub fn update_clip_content(&self, id: i64, content: &str) -> Result<()> {
        let tags = crate::sensitive::detect_tags(content);
        self.conn().execute(
            "UPDATE clips SET content = ?1, tags = ?2 WHERE id = ?3",
            params![content, tags, id],
        )?;
        Ok(())
    }

    pub fn get_clips(&self, query: &str, limit: Option<u32>, offset: Option<u32>) -> Result<(Vec<Clip>, i64)> {
        let trimmed = query.trim();
        let like_pattern = if trimmed.is_empty() { None } else { Some(format!("%{}%", trimmed)) };

        // Count query
        let count_sql = if like_pattern.is_some() {
            "SELECT COUNT(*) FROM clips WHERE content LIKE ?1 ESCAPE '\\'"
        } else {
            "SELECT COUNT(*) FROM clips"
        };
        let total: i64 = if let Some(ref pattern) = like_pattern {
            let mut stmt = self.conn().prepare(count_sql)?;
            stmt.query_row(params![pattern], |row| row.get(0))?
        } else {
            let mut stmt = self.conn().prepare(count_sql)?;
            stmt.query_row([], |row| row.get(0))?
        };

        let sql = if like_pattern.is_some() {
            "SELECT id, content, pinned, saved, tags, created_at FROM clips WHERE content LIKE ?1 ESCAPE '\\' ORDER BY pinned DESC, created_at DESC LIMIT ?2 OFFSET ?3"
        } else {
            "SELECT id, content, pinned, saved, tags, created_at FROM clips ORDER BY pinned DESC, created_at DESC LIMIT ?1 OFFSET ?2"
        };
        let mut stmt = self.conn().prepare(sql)?;
        let map_row = |row: &rusqlite::Row<'_>| {
            Ok(Clip {
                id: row.get(0)?,
                content: row.get(1)?,
                pinned: row.get::<_, i32>(2)? == 1,
                saved: row.get::<_, i32>(3)? == 1,
                tags: row.get(4)?,
                created_at: row.get(5)?,
            })
        };
        let lim = limit.unwrap_or(200) as i64;
        let off = offset.unwrap_or(0) as i64;
        let rows: Vec<Clip> = if let Some(ref pattern) = like_pattern {
            stmt.query_map(params![pattern, lim, off], map_row)?
                .collect::<Result<Vec<_>>>()?  
        } else {
            stmt.query_map(params![lim, off], map_row)?
                .collect::<Result<Vec<_>>>()?  
        };
        let clips = rows
            .into_iter()
            .filter(|clip| {
                if clip.content.starts_with("[FILE]:") {
                    let file_path = clip.content.trim_start_matches("[FILE]:");
                    Path::new(file_path).exists()
                } else {
                    true
                }
            })
            .collect();
        Ok((clips, total))
    }

    pub fn delete_clip(&self, id: i64) -> Result<()> {
        // Fetch the content first so we can clean up any associated file.
        let content: Option<String> = {
            let mut stmt = self.conn().prepare("SELECT content FROM clips WHERE id = ?1")?;
            let mut rows = stmt.query_map(params![id], |row| row.get(0))?;
            match rows.next() {
                Some(r) => Some(r?),
                None => None,
            }
        };
        let affected = self.conn().execute("DELETE FROM clips WHERE id = ?1", params![id])?;
        if affected == 0 {
            return Err(rusqlite::Error::QueryReturnedNoRows);
        }
        // Delete the on-disk file for image clips (best-effort, ignore errors).
        if let Some(c) = content {
            if let Some(file_path) = c.strip_prefix("[FILE]:") {
                let _ = std::fs::remove_file(file_path);
            }
        }
        Ok(())
    }

    pub fn toggle_pin(&self, id: i64, pinned: bool) -> Result<()> {
        let v = if pinned { 1 } else { 0 };
        self.conn()
            .execute("UPDATE clips SET pinned = ?1 WHERE id = ?2", params![v, id])?;
        Ok(())
    }

    pub fn toggle_save(&self, id: i64, saved: bool) -> Result<()> {
        let v = if saved { 1 } else { 0 };
        self.conn()
            .execute("UPDATE clips SET saved = ?1 WHERE id = ?2", params![v, id])?;
        Ok(())
    }

    pub fn clear_unpinned_clips(&self) -> Result<()> {
        let deleted = self.conn().execute("DELETE FROM clips WHERE pinned = 0 AND saved = 0", [])?;
        if deleted > 500 {
            let _ = self.conn().execute("VACUUM", []);
        } else {
            // For smaller deletions, a WAL checkpoint is cheaper than VACUUM
            // but still frees the disk pages in the WAL file.
            let _ = self.conn().execute_batch("PRAGMA wal_checkpoint(PASSIVE);");
        }
        Ok(())
    }

    pub fn get_recent_clips(&self, limit: usize) -> Result<Vec<Clip>> {
        let sql = "SELECT id, content, pinned, saved, tags, created_at FROM clips ORDER BY created_at DESC LIMIT ?1";
        let mut stmt = self.conn().prepare(sql)?;
        let rows = stmt.query_map(params![limit as i64], |row| {
            Ok(Clip {
                id: row.get(0)?,
                content: row.get(1)?,
                pinned: row.get::<_, i32>(2)? == 1,
                saved: row.get::<_, i32>(3)? == 1,
                tags: row.get(4)?,
                created_at: row.get(5)?,
            })
        })?;
        let mut clips = Vec::new();
        for r in rows {
            let clip = r?;
            if clip.content.starts_with("[FILE]:") {
                let file_path = clip.content.trim_start_matches("[FILE]:");
                if Path::new(file_path).exists() {
                    clips.push(clip);
                }
            } else {
                clips.push(clip);
            }
        }
        Ok(clips)
    }

    pub fn get_pinned_clips(&self, limit: usize) -> Result<Vec<Clip>> {
        let sql = "SELECT id, content, pinned, saved, tags, created_at FROM clips WHERE pinned = 1 ORDER BY created_at DESC LIMIT ?1";
        let mut stmt = self.conn().prepare(sql)?;
        let rows = stmt.query_map(params![limit as i64], |row| {
            Ok(Clip {
                id: row.get(0)?,
                content: row.get(1)?,
                pinned: true,
                saved: row.get::<_, i32>(3)? == 1,
                tags: row.get(4)?,
                created_at: row.get(5)?,
            })
        })?;
        let mut clips = Vec::new();
        for r in rows {
            let clip = r?;
            if clip.content.starts_with("[FILE]:") {
                let file_path = clip.content.trim_start_matches("[FILE]:");
                if Path::new(file_path).exists() {
                    clips.push(clip);
                }
            } else {
                clips.push(clip);
            }
        }
        Ok(clips)
    }

    pub fn get_saved_clips(&self, limit: usize) -> Result<Vec<Clip>> {
        let sql = "SELECT id, content, pinned, saved, tags, created_at FROM clips WHERE saved = 1 ORDER BY created_at DESC LIMIT ?1";
        let mut stmt = self.conn().prepare(sql)?;
        let rows = stmt.query_map(params![limit as i64], |row| {
            Ok(Clip {
                id: row.get(0)?,
                content: row.get(1)?,
                pinned: row.get::<_, i32>(2)? == 1,
                saved: true,
                tags: row.get(4)?,
                created_at: row.get(5)?,
            })
        })?;
        let mut clips = Vec::new();
        for r in rows {
            let clip = r?;
            if clip.content.starts_with("[FILE]:") {
                let file_path = clip.content.trim_start_matches("[FILE]:");
                if Path::new(file_path).exists() {
                    clips.push(clip);
                }
            } else {
                clips.push(clip);
            }
        }
        Ok(clips)
    }

    pub fn get_clip_by_id(&self, id: i64) -> Result<Option<Clip>> {
        let sql = "SELECT id, content, pinned, saved, tags, created_at FROM clips WHERE id = ?1";
        let mut stmt = self.conn().prepare(sql)?;
        let mut rows = stmt.query_map(params![id], |row| {
            Ok(Clip {
                id: row.get(0)?,
                content: row.get(1)?,
                pinned: row.get::<_, i32>(2)? == 1,
                saved: row.get::<_, i32>(3)? == 1,
                tags: row.get(4)?,
                created_at: row.get(5)?,
            })
        })?;
        match rows.next() {
            Some(row) => Ok(Some(row?)),
            None => Ok(None),
        }
    }

    pub fn update_clip_tags(&self, id: i64, tags: &str) -> Result<()> {
        self.conn()
            .execute("UPDATE clips SET tags = ?1 WHERE id = ?2", params![tags, id])?;
        Ok(())
    }

    pub fn clip_exists(&self, content: &str) -> Result<bool> {
        let mut stmt = self
            .conn()
            .prepare("SELECT EXISTS(SELECT 1 FROM clips WHERE content = ?1)")?;
        stmt.query_row(params![content], |row| row.get(0))
    }
}