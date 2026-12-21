use super::db::{sha256_hex, utc_now_iso, DB};
use chrono::{DateTime, Utc};
use rusqlite::{params, OptionalExtension, Result};
use std::path::Path;

/// Builds a safe FTS5 MATCH expression from arbitrary user input.
///
/// Every whitespace-separated term is wrapped in a quoted phrase, with embedded
/// double quotes escaped by doubling them. This keeps URLs, Windows paths,
/// punctuation and code symbols from being interpreted as FTS5 operators.
pub fn fts5_match_query(input: &str) -> Option<String> {
    let trimmed = input.trim();
    if trimmed.is_empty() {
        return None;
    }

    let terms: Vec<String> = trimmed
        .split_whitespace()
        .filter(|term| term.chars().any(|c| c.is_alphanumeric()))
        .map(|term| format!("\"{}\"*", term.replace('"', "\"\"")))
        .collect();

    if terms.is_empty() {
        None
    } else {
        Some(terms.join(" AND "))
    }
}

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

        let hash = sha256_hex(content);
        let now = utc_now_iso();

        // Deduplicate by content hash. An existing clip keeps its pinned,
        // saved and tags values; only its position in the timeline is bumped.
        let existing_id: Option<i64> = self
            .conn()
            .query_row(
                "SELECT id FROM clips WHERE content_hash = ?1 LIMIT 1",
                params![hash],
                |row| row.get(0),
            )
            .optional()?;

        if let Some(id) = existing_id {
            self.conn().execute(
                "UPDATE clips SET created_at = ?1 WHERE id = ?2",
                params![now, id],
            )?;
            return Ok(());
        }

        let tags = crate::sensitive::detect_tags(content);
        self.conn().execute(
            "INSERT INTO clips (content, pinned, saved, tags, created_at, content_hash) \
             VALUES (?1, 0, 0, ?2, ?3, ?4)",
            params![content, tags, now, hash],
        )?;
        Ok(())
    }

    pub fn update_clip_content(&self, id: i64, content: &str) -> Result<()> {
        let tags = crate::sensitive::detect_tags(content);
        self.conn().execute(
            "UPDATE clips SET content = ?1, tags = ?2, content_hash = ?3 WHERE id = ?4",
            params![content, tags, sha256_hex(content), id],
        )?;
        Ok(())
    }

    pub fn get_clips(
        &self,
        query: &str,
        limit: Option<u32>,
        offset: Option<u32>,
    ) -> Result<(Vec<Clip>, i64)> {
        let fts_query = fts5_match_query(query);

        // Count query. Joining here keeps the pagination total consistent with
        // the FTS-filtered result set.
        let count_sql = if fts_query.is_some() {
            "SELECT COUNT(*) FROM clips JOIN clips_fts ON clips.id = clips_fts.rowid \
             WHERE clips_fts MATCH ?1"
        } else {
            "SELECT COUNT(*) FROM clips"
        };
        let total: i64 = if let Some(ref fts) = fts_query {
            let mut stmt = self.conn().prepare(count_sql)?;
            stmt.query_row(params![fts], |row| row.get(0))?
        } else {
            let mut stmt = self.conn().prepare(count_sql)?;
            stmt.query_row([], |row| row.get(0))?
        };

        let sql = if fts_query.is_some() {
            "SELECT clips.id, clips.content, clips.pinned, clips.saved, clips.tags, clips.created_at \
             FROM clips JOIN clips_fts ON clips.id = clips_fts.rowid \
             WHERE clips_fts MATCH ?1 \
             ORDER BY clips.pinned DESC, clips.created_at DESC LIMIT ?2 OFFSET ?3"
        } else {
            "SELECT id, content, pinned, saved, tags, created_at FROM clips \
             ORDER BY pinned DESC, created_at DESC LIMIT ?1 OFFSET ?2"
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
        let rows: Vec<Clip> = if let Some(ref fts) = fts_query {
            stmt.query_map(params![fts, lim, off], map_row)?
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
            let mut stmt = self
                .conn()
                .prepare("SELECT content FROM clips WHERE id = ?1")?;
            let mut rows = stmt.query_map(params![id], |row| row.get(0))?;
            match rows.next() {
                Some(r) => Some(r?),
                None => None,
            }
        };
        let affected = self
            .conn()
            .execute("DELETE FROM clips WHERE id = ?1", params![id])?;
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
        let deleted = self
            .conn()
            .execute("DELETE FROM clips WHERE pinned = 0 AND saved = 0", [])?;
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
        self.conn().execute(
            "UPDATE clips SET tags = ?1 WHERE id = ?2",
            params![tags, id],
        )?;
        Ok(())
    }

    pub fn clip_exists_by_hash(&self, hash: &str) -> Result<bool> {
        let mut stmt = self
            .conn()
            .prepare("SELECT EXISTS(SELECT 1 FROM clips WHERE content_hash = ?1)")?;
        stmt.query_row(params![hash], |row| row.get(0))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn db() -> DB {
        DB::new(":memory:").unwrap()
    }

    #[test]
    fn dedupe_bumps_created_at_without_touching_flags_or_tags() {
        let db = db();
        db.save_clip("duplicate me").unwrap();

        let id: i64 = db
            .conn()
            .query_row(
                "SELECT id FROM clips WHERE content = 'duplicate me'",
                [],
                |r| r.get(0),
            )
            .unwrap();
        db.toggle_pin(id, true).unwrap();
        db.toggle_save(id, true).unwrap();
        db.update_clip_tags(id, "Code,Work").unwrap();

        let first_created: String = db
            .conn()
            .query_row(
                "SELECT created_at FROM clips WHERE id = ?1",
                params![id],
                |r| r.get(0),
            )
            .unwrap();

        std::thread::sleep(std::time::Duration::from_millis(5));
        db.save_clip("duplicate me").unwrap();

        let count: i64 = db
            .conn()
            .query_row(
                "SELECT COUNT(*) FROM clips WHERE content = 'duplicate me'",
                [],
                |r| r.get(0),
            )
            .unwrap();
        assert_eq!(count, 1);

        let (pinned, saved, tags, created_at, hash): (i64, i64, String, String, String) = db
            .conn()
            .query_row(
                "SELECT pinned, saved, tags, created_at, content_hash FROM clips WHERE id = ?1",
                params![id],
                |row| {
                    Ok((
                        row.get(0)?,
                        row.get(1)?,
                        row.get(2)?,
                        row.get(3)?,
                        row.get(4)?,
                    ))
                },
            )
            .unwrap();
        assert_eq!(pinned, 1);
        assert_eq!(saved, 1);
        assert_eq!(tags, "Code,Work");
        assert_eq!(hash, sha256_hex("duplicate me"));
        assert!(
            created_at > first_created,
            "{created_at} should be newer than {first_created}"
        );
        assert_eq!(created_at.len(), 24);
        assert!(created_at.ends_with('Z'));
    }

    #[test]
    fn fts_search_handles_urls_paths_and_quotes() {
        let db = db();
        db.save_clip("https://example.com/a?x=1&y=\"quoted\"")
            .unwrap();
        db.save_clip(r"C:\Users\romio\My File\test.dart").unwrap();
        db.save_clip("plain text clip").unwrap();

        let (url_clips, url_total) = db
            .get_clips("https://example.com/a?x=1&y=\"quoted\"", None, None)
            .unwrap();
        assert_eq!(url_total, 1);
        assert_eq!(url_clips.len(), 1);
        assert!(url_clips[0].content.starts_with("https://"));

        let (path_clips, path_total) = db
            .get_clips(r"C:\Users\romio\My File\test.dart", None, None)
            .unwrap();
        assert_eq!(path_total, 1);
        assert_eq!(path_clips.len(), 1);
        assert!(path_clips[0].content.contains("test.dart"));

        // Bare punctuation must not raise an FTS5 syntax error.
        let (_, punctuation_total) = db.get_clips("\"", None, None).unwrap();
        assert_eq!(punctuation_total, 3);

        let (quoted_clips, quoted_total) = db.get_clips("quoted", None, None).unwrap();
        assert_eq!(quoted_total, 1);
        assert_eq!(quoted_clips.len(), 1);
    }

    #[test]
    fn editing_content_updates_hash_and_fts_index() {
        let db = db();
        db.save_clip("old content").unwrap();
        let id: i64 = db
            .conn()
            .query_row(
                "SELECT id FROM clips WHERE content = 'old content'",
                [],
                |r| r.get(0),
            )
            .unwrap();

        db.update_clip_content(id, "new searchable content")
            .unwrap();

        let hash: String = db
            .conn()
            .query_row(
                "SELECT content_hash FROM clips WHERE id = ?1",
                params![id],
                |r| r.get(0),
            )
            .unwrap();
        assert_eq!(hash, sha256_hex("new searchable content"));

        let (_, old_total) = db.get_clips("old", None, None).unwrap();
        assert_eq!(old_total, 0);
        let (new_clips, new_total) = db.get_clips("searchable", None, None).unwrap();
        assert_eq!(new_total, 1);
        assert_eq!(new_clips.len(), 1);
    }

    #[test]
    fn fts_query_builder_sanitises_terms() {
        assert_eq!(fts5_match_query("  "), None);
        assert_eq!(fts5_match_query("\"'\" \"\" \t"), None);
        assert_eq!(
            fts5_match_query("a\"b c"),
            Some("\"a\"\"b\"* AND \"c\"*".to_string())
        );
    }

    #[test]
    fn fts_search_matches_partial_word_prefixes() {
        let db = db();
        db.save_clip("searchable content").unwrap();
        db.save_clip(r"C:\Users\romio\test.dart").unwrap();

        let (clips, total) = db.get_clips("search", None, None).unwrap();
        assert_eq!(total, 1);
        assert_eq!(clips.len(), 1);
        assert_eq!(clips[0].content, "searchable content");

        let (path_clips, path_total) = db.get_clips("test.da", None, None).unwrap();
        assert_eq!(path_total, 1);
        assert_eq!(path_clips.len(), 1);
        assert!(path_clips[0].content.ends_with("test.dart"));
    }
}
