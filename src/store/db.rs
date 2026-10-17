use rusqlite::{params, Connection, Result};

pub struct DB {
    conn: Connection,
}

impl DB {
    pub fn new(path: &str) -> Result<Self> {
        let conn = Connection::open(path)?;
        conn.execute_batch("
            PRAGMA foreign_keys = ON;
            PRAGMA journal_mode = WAL;
            PRAGMA synchronous = NORMAL;
            PRAGMA busy_timeout = 3000;
        ")?;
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
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );",
        )?;
        // Add `saved` column if it doesn't exist (migration for existing databases)
        let _ = conn.execute("ALTER TABLE clips ADD COLUMN saved INTEGER NOT NULL DEFAULT 0", []);
        // Performance indexes
        let _ = conn.execute("CREATE INDEX IF NOT EXISTS idx_clips_pinned_created ON clips(pinned DESC, created_at DESC)", []);
        let _ = conn.execute("CREATE INDEX IF NOT EXISTS idx_clips_created_at ON clips(created_at DESC)", []);
        let _ = conn.execute("CREATE INDEX IF NOT EXISTS idx_clips_pinned ON clips(pinned)", []);
        let _ = conn.execute("CREATE INDEX IF NOT EXISTS idx_clips_saved ON clips(saved)", []);
        let _ = conn.execute("CREATE INDEX IF NOT EXISTS idx_clips_tags ON clips(tags)", []);
        Ok(())
    }

    fn init_app_token(&self) -> Result<()> {
        let token = self.get_setting("app_token")?;
        if token.is_none() || token.as_deref() == Some("") {
            // Use OS-provided cryptographically secure random bytes (getrandom).
            // This replaces the previous hash-map-seed approach which was seeded
            // from observable values (timestamp + PID) and was not CSPRNG-backed.
            let mut buf = [0u8; 32];
            getrandom::getrandom(&mut buf)
                .expect("getrandom failed — OS RNG unavailable");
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
        let _ = self.conn.execute_batch("
            PRAGMA wal_checkpoint(TRUNCATE);
            PRAGMA journal_mode = DELETE;
        ");
    }
}