use chrono::{DateTime, Utc};
use rusqlite::{params, Connection, OptionalExtension, Result};
use sha2::{Digest, Sha256};

pub struct DB {
    conn: Connection,
}

/// Lowercase SHA-256 hex digest used for clip deduplication.
///
/// This must stay byte-for-byte compatible with the Dart implementation in
/// `flutter/lib/services/database_service.dart`.
pub fn sha256_hex(value: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(value.as_bytes());
    hasher
        .finalize()
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// UTC ISO-8601 with exactly millisecond precision, e.g.
/// `2026-12-20T13:57:07.146Z`.
pub fn format_utc_iso(timestamp: DateTime<Utc>) -> String {
    timestamp.format("%Y-%m-%dT%H:%M:%S%.3fZ").to_string()
}

pub fn utc_now_iso() -> String {
    format_utc_iso(Utc::now())
}

impl DB {
    pub fn new(path: &str) -> Result<Self> {
        let conn = Connection::open(path)?;
        conn.execute_batch(
            "
            PRAGMA foreign_keys = ON;
            PRAGMA journal_mode = WAL;
            PRAGMA synchronous = NORMAL;
            PRAGMA busy_timeout = 3000;
        ",
        )?;
        Self::migrate(&conn)?;
        let db = DB { conn };
        db.init_app_token()?;
        Ok(db)
    }

    fn migrate(conn: &Connection) -> Result<()> {
        conn.execute_batch(
            "CREATE TABLE IF NOT EXISTS clips (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                content TEXT NOT NULL,
                pinned INTEGER NOT NULL DEFAULT 0,
                saved INTEGER NOT NULL DEFAULT 0,
                tags TEXT NOT NULL DEFAULT '',
                created_at DATETIME NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            );
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );",
        )?;

        // Columns added after the original schema. Each check is idempotent so
        // this migration can run on every daemon/app start (and on a database
        // that the other process has already migrated).
        if !Self::has_column(conn, "clips", "saved")? {
            conn.execute(
                "ALTER TABLE clips ADD COLUMN saved INTEGER NOT NULL DEFAULT 0",
                [],
            )?;
        }
        if !Self::has_column(conn, "clips", "content_hash")? {
            conn.execute("ALTER TABLE clips ADD COLUMN content_hash TEXT", [])?;
        }

        conn.execute(
            "CREATE INDEX IF NOT EXISTS idx_clips_content_hash ON clips (content_hash)",
            [],
        )?;
        Self::backfill_content_hashes(conn)?;

        // Legacy rows written with SQLite's `CURRENT_TIMESTAMP` use a space
        // instead of `T`. Normalise them so lexical sorting and MAX() polling
        // stay consistent with Dart's ISO-8601 output.
        conn.execute(
            "UPDATE clips SET created_at = replace(created_at, ' ', 'T') || '.000Z' \
             WHERE created_at IS NOT NULL AND created_at NOT LIKE '%T%'",
            [],
        )?;

        // Clean up redundant indexes. Only rebuild the composite sort index if
        // it is missing or does not already have the required descending order.
        conn.execute_batch(
            "DROP INDEX IF EXISTS idx_clips_pinned;
             DROP INDEX IF EXISTS idx_clips_tags;
             DROP INDEX IF EXISTS idx_clips_pinned_created;
             CREATE INDEX IF NOT EXISTS idx_clips_created_at
                 ON clips (created_at DESC);
             CREATE INDEX IF NOT EXISTS idx_clips_saved
                 ON clips (saved);",
        )?;

        let pinned_index_sql: Option<String> = conn
            .query_row(
                "SELECT sql FROM sqlite_master WHERE type = 'index' \
                 AND name = 'idx_clips_pinned_created_at'",
                [],
                |row| row.get(0),
            )
            .optional()?;
        let needs_pinned_index_rebuild = match pinned_index_sql.as_deref() {
            Some(sql) => {
                let lower = sql.to_ascii_lowercase();
                !lower.contains("pinned desc") || !lower.contains("created_at desc")
            }
            None => true,
        };
        if needs_pinned_index_rebuild {
            conn.execute_batch(
                "DROP INDEX IF EXISTS idx_clips_pinned_created_at;
                 CREATE INDEX idx_clips_pinned_created_at
                     ON clips (pinned DESC, created_at DESC);",
            )?;
        }

        Self::migrate_fts(conn)?;
        Ok(())
    }

    fn has_column(conn: &Connection, table: &str, column: &str) -> Result<bool> {
        let mut stmt = conn.prepare(&format!("PRAGMA table_info({})", table))?;
        let mut rows = stmt.query_map([], |row| row.get::<_, String>(1))?;
        while let Some(name) = rows.next() {
            if name? == column {
                return Ok(true);
            }
        }
        Ok(false)
    }

    fn backfill_content_hashes(conn: &Connection) -> Result<()> {
        let rows: Vec<(i64, String)> = {
            let mut stmt =
                conn.prepare("SELECT id, content FROM clips WHERE content_hash IS NULL")?;
            let mapped = stmt.query_map([], |row| {
                Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?))
            })?;
            mapped.collect::<Result<Vec<_>>>()?
        };
        if rows.is_empty() {
            return Ok(());
        }
        let tx = conn.unchecked_transaction()?;
        for (id, content) in rows {
            tx.execute(
                "UPDATE clips SET content_hash = ?1 WHERE id = ?2",
                params![sha256_hex(&content), id],
            )?;
        }
        tx.commit()?;
        Ok(())
    }

    fn migrate_fts(conn: &Connection) -> Result<()> {
        let mut stmt = conn.prepare(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'clips_fts' LIMIT 1",
        )?;
        let existed = stmt.exists([])?;

        conn.execute_batch(
            "CREATE VIRTUAL TABLE IF NOT EXISTS clips_fts USING fts5(
                content,
                content='clips',
                content_rowid='id'
            );",
        )?;

        conn.execute_batch(
            "CREATE TRIGGER IF NOT EXISTS clips_fts_ai AFTER INSERT ON clips BEGIN
                INSERT INTO clips_fts(rowid, content) VALUES (new.id, new.content);
             END;
             CREATE TRIGGER IF NOT EXISTS clips_fts_ad AFTER DELETE ON clips BEGIN
                INSERT INTO clips_fts(clips_fts, rowid, content)
                    VALUES ('delete', old.id, old.content);
             END;
             CREATE TRIGGER IF NOT EXISTS clips_fts_au AFTER UPDATE OF content ON clips BEGIN
                INSERT INTO clips_fts(clips_fts, rowid, content)
                    VALUES ('delete', old.id, old.content);
                INSERT INTO clips_fts(rowid, content) VALUES (new.id, new.content);
             END;",
        )?;

        if !existed {
            conn.execute("INSERT INTO clips_fts(clips_fts) VALUES('rebuild')", [])?;
        }
        Ok(())
    }

    fn init_app_token(&self) -> Result<()> {
        let token = self.get_setting("app_token")?;
        if token.is_none() || token.as_deref() == Some("") {
            // Use OS-provided cryptographically secure random bytes (getrandom).
            // This replaces the previous hash-map-seed approach which was seeded
            // from observable values (timestamp + PID) and was not CSPRNG-backed.
            let mut buf = [0u8; 32];
            getrandom::fill(&mut buf).expect("getrandom failed — OS RNG unavailable");
            let generated: String = buf.iter().map(|b| format!("{:02x}", b)).collect();
            self.set_setting("app_token", &generated)?;
        }
        Ok(())
    }

    pub fn cleanup_unpinned_images(&self) -> Result<()> {
        self.conn.execute(
            "DELETE FROM clips WHERE pinned = 0 AND saved = 0 AND content LIKE '[FILE]:%'",
            [],
        )?;
        let _ = self.conn.execute("VACUUM", []);
        Ok(())
    }

    pub fn get_setting(&self, key: &str) -> Result<Option<String>> {
        let mut stmt = self
            .conn
            .prepare("SELECT value FROM settings WHERE key = ?1")?;
        let mut rows = stmt.query_map(params![key], |row| row.get(0))?;
        match rows.next() {
            Some(row) => Ok(Some(row?)),
            None => Ok(None),
        }
    }

    pub fn set_setting(&self, key: &str, value: &str) -> Result<()> {
        self.conn.execute(
            "INSERT OR REPLACE INTO settings (key, value) VALUES (?1, ?2)",
            params![key, value],
        )?;
        Ok(())
    }

    pub fn conn(&self) -> &Connection {
        &self.conn
    }

    /// Cleanly shut down WAL mode before process exit.
    /// Switching journal_mode back to DELETE causes SQLite to checkpoint all
    /// pending WAL frames and then physically delete both the .wal and .shm
    /// files. This is necessary because process::exit() skips Drop, so the
    /// normal connection-close cleanup never runs.
    pub fn checkpoint(&self) {
        let _ = self.conn.execute_batch(
            "
            PRAGMA wal_checkpoint(TRUNCATE);
            PRAGMA journal_mode = DELETE;
        ",
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use rusqlite::OptionalExtension;

    fn setup() -> Connection {
        let conn = Connection::open_in_memory().unwrap();
        DB::migrate(&conn).unwrap();
        conn
    }

    #[test]
    fn sha256_hex_matches_known_digest() {
        assert_eq!(
            sha256_hex("hello"),
            "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
        );
    }

    #[test]
    fn migration_is_idempotent_and_creates_expected_schema() {
        let conn = setup();
        // Running again on an already migrated database must be a no-op.
        DB::migrate(&conn).unwrap();
        DB::migrate(&conn).unwrap();

        let hash_col: Option<String> = conn
            .query_row(
                "SELECT name FROM pragma_table_info('clips') WHERE name = 'content_hash'",
                [],
                |row| row.get(0),
            )
            .optional()
            .unwrap();
        assert_eq!(hash_col.as_deref(), Some("content_hash"));

        let indexes: Vec<String> = {
            let mut stmt = conn
                .prepare(
                    "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'clips'",
                )
                .unwrap();
            stmt.query_map([], |row| row.get(0))
                .unwrap()
                .collect::<Result<Vec<_>>>()
                .unwrap()
        };
        assert!(indexes.iter().any(|i| i == "idx_clips_content_hash"));
        assert!(indexes.iter().any(|i| i == "idx_clips_pinned_created_at"));
        assert!(indexes.iter().any(|i| i == "idx_clips_created_at"));
        assert!(indexes.iter().any(|i| i == "idx_clips_saved"));
        assert!(!indexes.iter().any(|i| i == "idx_clips_pinned"));
        assert!(!indexes.iter().any(|i| i == "idx_clips_tags"));
        assert!(!indexes.iter().any(|i| i == "idx_clips_pinned_created"));

        let fts: Option<String> = conn
            .query_row(
                "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'clips_fts'",
                [],
                |row| row.get(0),
            )
            .optional()
            .unwrap();
        assert_eq!(fts.as_deref(), Some("clips_fts"));

        let triggers: Vec<String> = {
            let mut stmt = conn
                .prepare(
                    "SELECT name FROM sqlite_master WHERE type = 'trigger' AND tbl_name = 'clips'",
                )
                .unwrap();
            stmt.query_map([], |row| row.get(0))
                .unwrap()
                .collect::<Result<Vec<_>>>()
                .unwrap()
        };
        for name in ["clips_fts_ai", "clips_fts_ad", "clips_fts_au"] {
            assert!(triggers.iter().any(|t| t == name), "missing trigger {name}");
        }
    }

    #[test]
    fn migration_backfills_hash_and_normalises_legacy_timestamp() {
        let conn = Connection::open_in_memory().unwrap();
        conn.execute_batch(
            "CREATE TABLE clips (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                content TEXT NOT NULL,
                pinned INTEGER NOT NULL DEFAULT 0,
                saved INTEGER NOT NULL DEFAULT 0,
                tags TEXT NOT NULL DEFAULT '',
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP
            );
            INSERT INTO clips (content, created_at) VALUES ('legacy', '2024-01-02 03:04:05');",
        )
        .unwrap();

        DB::migrate(&conn).unwrap();
        DB::migrate(&conn).unwrap();

        let (hash, created_at): (String, String) = conn
            .query_row(
                "SELECT content_hash, created_at FROM clips WHERE content = 'legacy'",
                [],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .unwrap();
        assert_eq!(hash, sha256_hex("legacy"));
        assert_eq!(created_at, "2024-01-02T03:04:05.000Z");

        let fts_count: i64 = conn
            .query_row("SELECT COUNT(*) FROM clips_fts", [], |row| row.get(0))
            .unwrap();
        assert_eq!(fts_count, 1);
    }

    #[test]
    fn timestamp_formatter_matches_millisecond_utc_format() {
        let stamp = DateTime::parse_from_rfc3339("2026-12-20T13:57:07.146700Z")
            .unwrap()
            .with_timezone(&Utc);
        assert_eq!(format_utc_iso(stamp), "2026-12-20T13:57:07.146Z");
        assert_eq!(utc_now_iso().len(), 24);
        assert!(utc_now_iso().ends_with('Z'));
    }
}
