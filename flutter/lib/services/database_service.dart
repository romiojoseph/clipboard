import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/clip_model.dart';
import '../utils/constants.dart';
import '../utils/date_formatter.dart';
import 'content_detector_service.dart';

/// Lowercase SHA-256 hex digest, byte-for-byte compatible with the Rust
/// daemon's `sha256_hex` implementation.
String sha256Hex(String value) => sha256.convert(utf8.encode(value)).toString();

/// Builds a safe FTS5 MATCH expression from arbitrary user input.
///
/// Each whitespace-separated term is wrapped in a quoted phrase with embedded
/// double quotes doubled, so URLs, Windows paths, punctuation and code symbols
/// cannot be interpreted as FTS5 operators.
String? buildFtsMatchQuery(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final terms = trimmed
      .split(RegExp(r'\s+'))
      .where((term) => term.runes.any(_isAlphanumericRune))
      .map((term) => '"${term.replaceAll('"', '""')}"*')
      .toList();

  if (terms.isEmpty) return null;
  return terms.join(' AND ');
}

bool _isAlphanumericRune(int rune) {
  // ASCII letters/digits plus any non-ASCII character (non-Latin scripts).
  return (rune >= 0x30 && rune <= 0x39) ||
      (rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A) ||
      rune > 0x7F;
}

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal({String? databasePath})
    : _dbPathOverride = databasePath;

  /// Creates an isolated service pointed at [databasePath]. Intended for tests
  /// so they never open the live `clipboard.db`.
  @visibleForTesting
  factory DatabaseService.forTesting(String databasePath) =>
      DatabaseService._internal(databasePath: databasePath);

  final String? _dbPathOverride;

  Database? _db;
  String? _dbPath;

  String? get currentDbPath => _dbPath;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  String _resolveDatabasePath() {
    final current = Directory.current.path;
    final exeDir = File(Platform.resolvedExecutable).parent.path;

    // 1. Walk up from executable directory, skipping intermediate build/runner folders
    Directory? dir = File(Platform.resolvedExecutable).parent;
    while (dir != null) {
      final dirLower = dir.path.toLowerCase();
      final isInsideBuild =
          dirLower.contains('build') || dirLower.contains('runner');
      if (!isInsideBuild) {
        final binDb = File(p.join(dir.path, 'bin', 'clipboard.db'));
        if (binDb.existsSync()) {
          return p.canonicalize(binDb.path);
        }
        final directDb = File(p.join(dir.path, 'clipboard.db'));
        if (directDb.existsSync() && p.basename(dir.path) == 'bin') {
          return p.canonicalize(directDb.path);
        }
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }

    // 2. Walk up from current working directory
    dir = Directory(current);
    while (dir != null) {
      final dirLower = dir.path.toLowerCase();
      final isInsideBuild =
          dirLower.contains('build') || dirLower.contains('runner');
      if (!isInsideBuild) {
        final binDb = File(p.join(dir.path, 'bin', 'clipboard.db'));
        if (binDb.existsSync()) {
          return p.canonicalize(binDb.path);
        }
        final directDb = File(p.join(dir.path, 'clipboard.db'));
        if (directDb.existsSync() && p.basename(dir.path) == 'bin') {
          return p.canonicalize(directDb.path);
        }
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }

    // 3. Fallback direct candidates (e.g. standalone production install)
    final directCandidates = [
      p.join(current, 'bin', 'clipboard.db'),
      p.join(current, '..', 'bin', 'clipboard.db'),
      p.join(exeDir, 'clipboard.db'),
      p.join(exeDir, 'bin', 'clipboard.db'),
    ];

    for (final candidate in directCandidates) {
      final file = File(candidate);
      if (file.existsSync()) {
        return p.canonicalize(file.path);
      }
    }

    // Fallback: Ensure bin directory exists at project root and point to it
    final isInsideFlutter = p.basename(current) == 'flutter';
    final targetBin = Directory(
      p.join(current, isInsideFlutter ? '..' : '.', 'bin'),
    );
    if (!targetBin.existsSync()) {
      try {
        targetBin.createSync(recursive: true);
      } catch (e) {
        debugPrint('Could not create bin directory: $e');
      }
    }
    return p.canonicalize(p.join(targetBin.path, 'clipboard.db'));
  }

  Future<Database> _initDatabase() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dbPath = _dbPathOverride ?? _resolveDatabasePath();
    _dbPath = dbPath;

    return await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onOpen: (db) async {
          await db.execute('PRAGMA foreign_keys = ON;');
          await db.execute('PRAGMA journal_mode = WAL;');
          await db.execute('PRAGMA busy_timeout = 5000;');
          await db.execute('PRAGMA synchronous = NORMAL;');
          await _runMigrations(db);
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS clips (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              content TEXT NOT NULL,
              pinned INTEGER NOT NULL DEFAULT 0,
              saved INTEGER NOT NULL DEFAULT 0,
              tags TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            )
          ''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );
  }

  /// Idempotent startup migrations shared in shape with the Rust daemon so it
  /// is safe if either process (or both) runs them against the same database.
  static Future<void> _runMigrations(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS clips (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        pinned INTEGER NOT NULL DEFAULT 0,
        saved INTEGER NOT NULL DEFAULT 0,
        tags TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    final columns = await db.rawQuery('PRAGMA table_info(clips)');
    final columnNames = columns.map((row) => row['name'] as String?).toSet();
    if (!columnNames.contains('saved')) {
      await db.execute(
        'ALTER TABLE clips ADD COLUMN saved INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columnNames.contains('content_hash')) {
      await db.execute('ALTER TABLE clips ADD COLUMN content_hash TEXT');
    }

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_clips_content_hash ON clips (content_hash)',
    );

    // Backfill hashes for legacy rows.
    final missingHashes = await db.query(
      'clips',
      columns: ['id', 'content'],
      where: 'content_hash IS NULL',
    );
    if (missingHashes.isNotEmpty) {
      final batch = db.batch();
      for (final row in missingHashes) {
        batch.update(
          'clips',
          {'content_hash': sha256Hex(row['content'] as String? ?? '')},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      await batch.commit(noResult: true);
    }

    // Normalise legacy SQLite `CURRENT_TIMESTAMP` values (space separator) to
    // the same UTC ISO-8601 format written by both apps.
    await db.execute(
      "UPDATE clips SET created_at = replace(created_at, ' ', 'T') || '.000Z' "
      "WHERE created_at IS NOT NULL AND created_at NOT LIKE '%T%'",
    );

    // Remove redundant indexes. Only rebuild the composite sort index if it is
    // missing or does not already have the required descending order.
    await db.execute('DROP INDEX IF EXISTS idx_clips_pinned');
    await db.execute('DROP INDEX IF EXISTS idx_clips_tags');
    await db.execute('DROP INDEX IF EXISTS idx_clips_pinned_created');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_clips_created_at
      ON clips (created_at DESC)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_clips_saved
      ON clips (saved)
    ''');

    final pinnedIndexRows = await db.rawQuery(
      "SELECT sql FROM sqlite_master WHERE type = 'index' "
      "AND name = 'idx_clips_pinned_created_at' LIMIT 1",
    );
    final pinnedIndexSql = pinnedIndexRows.isEmpty
        ? null
        : pinnedIndexRows.first['sql'] as String?;
    final needsPinnedIndexRebuild =
        pinnedIndexSql == null ||
        !pinnedIndexSql.toLowerCase().contains('pinned desc') ||
        !pinnedIndexSql.toLowerCase().contains('created_at desc');
    if (needsPinnedIndexRebuild) {
      await db.execute('DROP INDEX IF EXISTS idx_clips_pinned_created_at');
      await db.execute('''
        CREATE INDEX idx_clips_pinned_created_at
        ON clips (pinned DESC, created_at DESC)
      ''');
    }

    // External-content FTS5 index kept in sync by triggers.
    final ftsExists = await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'clips_fts' LIMIT 1",
    );
    await db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS clips_fts USING fts5(
        content,
        content='clips',
        content_rowid='id'
      )
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS clips_fts_ai AFTER INSERT ON clips BEGIN
        INSERT INTO clips_fts(rowid, content) VALUES (new.id, new.content);
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS clips_fts_ad AFTER DELETE ON clips BEGIN
        INSERT INTO clips_fts(clips_fts, rowid, content)
          VALUES ('delete', old.id, old.content);
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS clips_fts_au AFTER UPDATE OF content ON clips BEGIN
        INSERT INTO clips_fts(clips_fts, rowid, content)
          VALUES ('delete', old.id, old.content);
        INSERT INTO clips_fts(rowid, content) VALUES (new.id, new.content);
      END
    ''');
    if (ftsExists.isEmpty) {
      await db.execute("INSERT INTO clips_fts(clips_fts) VALUES('rebuild')");
    }
  }

  Future<int> saveClip(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 0;

    final db = await database;
    final hash = sha256Hex(content);
    final nowIso = DateFormatter.utcIso8601Millis();

    // Deduplicate by content hash. An existing clip keeps pinned/saved/tags;
    // only its created_at is bumped so it moves to the top of the timeline.
    final existing = await db.query(
      'clips',
      columns: ['id'],
      where: 'content_hash = ?',
      whereArgs: [hash],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await db.update(
        'clips',
        {'created_at': nowIso},
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    }

    // Skip expensive regex-based tag detection for very large pastes to
    // avoid blocking the UI thread. Clips above 100 KB are saved untagged.
    final tags = trimmed.length <= 100 * 1024
        ? ContentDetectorService.detectTags(content)
        : '';

    return await db.insert('clips', {
      'content': content,
      'pinned': 0,
      'saved': 0,
      'tags': tags,
      'created_at': nowIso,
      'content_hash': hash,
    });
  }

  Future<int> updateClipContent(int id, String content) async {
    final db = await database;
    final tags = content.trim().length <= 100 * 1024
        ? ContentDetectorService.detectTags(content)
        : '';
    return await db.update(
      'clips',
      {'content': content, 'tags': tags, 'content_hash': sha256Hex(content)},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateClipTags(int id, String tags) async {
    final db = await database;
    return await db.update(
      'clips',
      {'tags': tags},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> togglePin(int id, bool pinned) async {
    final db = await database;
    return await db.update(
      'clips',
      {'pinned': pinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> toggleSave(int id, bool saved) async {
    final db = await database;
    return await db.update(
      'clips',
      {'saved': saved ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  bool _isSafeScreenshotPath(String filePath) {
    try {
      final ext = p.extension(filePath).toLowerCase();
      if (ext != '.png' && ext != '.jpg' && ext != '.jpeg') return false;
      final canonical = p.canonicalize(filePath);
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null) {
        final canonicalProfile = p.canonicalize(userProfile);
        return p.isWithin(canonicalProfile, canonical);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<int> deleteClip(int id) async {
    final db = await database;
    final rows = await db.query(
      'clips',
      columns: ['content'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isNotEmpty) {
      final content = rows.first['content'] as String? ?? '';
      if (content.startsWith('[FILE]:')) {
        final filePath = content.substring(7);
        if (_isSafeScreenshotPath(filePath)) {
          final file = File(filePath);
          if (await file.exists()) {
            try {
              await file.delete();
            } catch (e) {
              debugPrint('Error deleting clip file: $e');
            }
          }
        }
      }
    }
    return await db.delete('clips', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearUnpinnedClips() async {
    final db = await database;
    final count = await db.delete('clips', where: 'pinned = 0 AND saved = 0');
    try {
      await db.execute('VACUUM');
    } catch (e) {
      debugPrint('VACUUM note: $e');
    }
    return count;
  }

  Future<void> bulkDeleteClips(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final end = (i + 500 < ids.length) ? i + 500 : ids.length;
        final chunk = ids.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        final rows = await txn.rawQuery(
          'SELECT content FROM clips WHERE id IN ($placeholders) AND content LIKE \'[FILE]:%\'',
          chunk,
        );
        for (final row in rows) {
          final content = row['content'] as String? ?? '';
          if (content.startsWith('[FILE]:')) {
            final filePath = content.substring(7);
            if (_isSafeScreenshotPath(filePath)) {
              try {
                final file = File(filePath);
                if (file.existsSync()) file.deleteSync();
              } catch (e) {
                debugPrint('Error deleting bulk clip file: $e');
              }
            }
          }
        }
        await txn.rawDelete(
          'DELETE FROM clips WHERE id IN ($placeholders)',
          chunk,
        );
      }
    });
  }

  Future<void> bulkTogglePin(List<int> ids, bool pinned) async {
    if (ids.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final end = (i + 500 < ids.length) ? i + 500 : ids.length;
        final chunk = ids.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        await txn.rawUpdate(
          'UPDATE clips SET pinned = ? WHERE id IN ($placeholders)',
          [pinned ? 1 : 0, ...chunk],
        );
      }
    });
  }

  Future<void> bulkToggleSave(List<int> ids, bool saved) async {
    if (ids.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final end = (i + 500 < ids.length) ? i + 500 : ids.length;
        final chunk = ids.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        await txn.rawUpdate(
          'UPDATE clips SET saved = ? WHERE id IN ($placeholders)',
          [saved ? 1 : 0, ...chunk],
        );
      }
    });
  }

  Future<void> bulkUpdateClipTags(Map<int, String> tagUpdates) async {
    if (tagUpdates.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final entry in tagUpdates.entries) {
        await txn.rawUpdate('UPDATE clips SET tags = ? WHERE id = ?', [
          entry.value,
          entry.key,
        ]);
      }
    });
  }

  Future<(List<ClipModel>, int)> getClips({
    String query = '',
    String? tag,
    String sortBy = 'recent',
    bool filterPinned = false,
    bool filterSaved = false,
    int limit = 50,
    int offset = 0,
    bool includeCount = true,
  }) async {
    final db = await database;
    final trimmed = query.trim();

    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];
    final joins = <String>[];

    final ftsQuery = buildFtsMatchQuery(trimmed);
    if (ftsQuery != null) {
      joins.add('JOIN clips_fts ON clips.id = clips_fts.rowid');
      whereClauses.add('clips_fts MATCH ?');
      whereArgs.add(ftsQuery);
    }

    if (tag != null && tag.isNotEmpty) {
      whereClauses.add(
        "(clips.tags = ? OR clips.tags LIKE ? OR clips.tags LIKE ? OR clips.tags LIKE ?)",
      );
      whereArgs.addAll([tag, '$tag,%', '%,$tag,%', '%,$tag']);
    }

    if (filterPinned) {
      whereClauses.add("clips.pinned = 1");
    }

    if (filterSaved) {
      whereClauses.add("clips.saved = 1");
    }

    final whereSql = whereClauses.isNotEmpty
        ? 'WHERE ${whereClauses.join(' AND ')}'
        : '';
    final joinSql = joins.isNotEmpty ? ' ${joins.join(' ')}' : '';

    int total = 0;
    if (includeCount) {
      final countSql = 'SELECT COUNT(*) as total FROM clips$joinSql $whereSql';
      final countRes = await db.rawQuery(countSql, whereArgs);
      total = (countRes.first['total'] as int?) ?? 0;
    }

    String orderSql;
    switch (sortBy) {
      case 'oldest':
        orderSql = 'ORDER BY clips.created_at ASC';
        break;
      case 'alphabetical':
        orderSql = 'ORDER BY LOWER(clips.content) ASC';
        break;
      case 'pinned':
        orderSql = 'ORDER BY clips.pinned DESC, clips.created_at DESC';
        break;
      case 'saved':
        orderSql = 'ORDER BY clips.saved DESC, clips.created_at DESC';
        break;
      case 'recent':
      default:
        orderSql = 'ORDER BY clips.created_at DESC';
        break;
    }

    final sql =
        '''
      SELECT clips.id, clips.content, clips.pinned, clips.saved, clips.tags, clips.created_at
      FROM clips$joinSql
      $whereSql
      $orderSql
      LIMIT ? OFFSET ?
    ''';
    final selectArgs = [...whereArgs, limit, offset];

    final maps = await db.rawQuery(sql, selectArgs);
    final clips = maps.map((m) => ClipModel.fromMap(m)).where((clip) {
      if (clip.isImage) {
        return File(clip.imagePath).existsSync();
      }
      return true;
    }).toList();

    return (clips, total);
  }

  /// Calculates tag counts accurately across the entire database
  Future<Map<String, int>> getAllTagCounts() async {
    final db = await database;
    final rows = await db.rawQuery("SELECT tags FROM clips WHERE tags != ''");
    final counts = <String, int>{};
    for (final tag in AppConstants.availableTags) {
      counts[tag] = 0;
    }
    for (final row in rows) {
      final tagsStr = row['tags'] as String? ?? '';
      if (tagsStr.isEmpty) continue;
      for (final t in tagsStr.split(',')) {
        final clean = t.trim();
        if (clean.isNotEmpty) {
          counts[clean] = (counts[clean] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  /// Returns a signature of the database state to detect external writes (e.g. from Rust daemon)
  Future<(int, String)> getDbSignature() async {
    final db = await database;
    final res = await db.rawQuery(
      "SELECT COUNT(*) as cnt, COALESCE(MAX(created_at), '') as latest FROM clips",
    );
    if (res.isNotEmpty) {
      final cnt = (res.first['cnt'] as int?) ?? 0;
      final latest = (res.first['latest'] as String?) ?? '';
      return (cnt, latest);
    }
    return (0, '');
  }

  /// Returns total count of all clips in the database
  Future<int> getTotalClipsCount() async {
    final db = await database;
    final res = await db.rawQuery('SELECT COUNT(*) as total FROM clips');
    return (res.first['total'] as int?) ?? 0;
  }

  Future<List<ClipModel>> getPinnedClips({int limit = 5}) async {
    final db = await database;
    final maps = await db.rawQuery(
      'SELECT id, content, pinned, saved, tags, created_at FROM clips WHERE pinned = 1 ORDER BY created_at DESC LIMIT ?',
      [limit],
    );
    return maps.map((m) => ClipModel.fromMap(m)).toList();
  }

  Future<ClipModel?> getClipById(int id) async {
    final db = await database;
    final maps = await db.query(
      'clips',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return ClipModel.fromMap(maps.first);
    }
    return null;
  }

  Future<bool> clipExists(String content) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT 1 FROM clips WHERE content_hash = ? LIMIT 1',
      [sha256Hex(content)],
    );
    return res.isNotEmpty;
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final res = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
    );
    if (res.isNotEmpty) {
      return res.first['value'] as String?;
    }
    return null;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> cleanupUnpinnedImages() async {
    final db = await database;
    await db.delete(
      'clips',
      where: "pinned = 0 AND saved = 0 AND content LIKE '[FILE]:%'",
    );
    try {
      await db.execute('VACUUM');
    } catch (e) {
      debugPrint('cleanup VACUUM note: $e');
    }
  }

  Future<void> close() async {
    if (_db != null) {
      try {
        await _db!.execute('PRAGMA wal_checkpoint(TRUNCATE);');
        await _db!.close();
      } catch (e) {
        debugPrint('DB close error: $e');
      }
      _db = null;
    }
  }
}
