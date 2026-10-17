import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/clip_model.dart';
import '../utils/constants.dart';
import 'content_detector_service.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal();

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
    final targetBin = Directory(p.join(current, isInsideFlutter ? '..' : '.', 'bin'));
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

    final dbPath = _resolveDatabasePath();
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
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS clips (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              content TEXT NOT NULL,
              pinned INTEGER NOT NULL DEFAULT 0,
              saved INTEGER NOT NULL DEFAULT 0,
              tags TEXT NOT NULL DEFAULT '',
              created_at TEXT DEFAULT (datetime('now'))
            )
          ''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_clips_pinned_created 
            ON clips(pinned DESC, created_at DESC)
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_clips_created_at 
            ON clips(created_at DESC)
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_clips_pinned 
            ON clips(pinned)
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_clips_saved 
            ON clips(saved)
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_clips_tags 
            ON clips(tags)
          ''');
        },
      ),
    );
  }

  Future<int> saveClip(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 0;

    final db = await database;
    // Skip expensive regex-based tag detection for very large pastes to
    // avoid blocking the UI thread. Clips above 100 KB are saved untagged.
    final tags = trimmed.length <= 100 * 1024
        ? ContentDetectorService.detectTags(content)
        : '';
    final nowIso = DateTime.now().toUtc().toIso8601String();

    return await db.insert('clips', {
      'content': content,
      'pinned': 0,
      'saved': 0,
      'tags': tags,
      'created_at': nowIso,
    });
  }

  Future<int> updateClipContent(int id, String content) async {
    final db = await database;
    final tags = content.trim().length <= 100 * 1024
        ? ContentDetectorService.detectTags(content)
        : '';
    return await db.update(
      'clips',
      {'content': content, 'tags': tags},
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
    final rows = await db.query('clips', columns: ['content'], where: 'id = ?', whereArgs: [id]);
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
        await txn.rawUpdate(
          'UPDATE clips SET tags = ? WHERE id = ?',
          [entry.value, entry.key],
        );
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

    if (trimmed.isNotEmpty) {
      final escaped = trimmed.replaceAll('/', '//').replaceAll('%', '/%').replaceAll('_', '/_');
      whereClauses.add("content LIKE ? ESCAPE '/'");
      whereArgs.add('%$escaped%');
    }

    if (tag != null && tag.isNotEmpty) {
      whereClauses.add("(tags = ? OR tags LIKE ? OR tags LIKE ? OR tags LIKE ?)");
      whereArgs.addAll([
        tag,
        '$tag,%',
        '%,$tag,%',
        '%,$tag',
      ]);
    }

    if (filterPinned) {
      whereClauses.add("pinned = 1");
    }

    if (filterSaved) {
      whereClauses.add("saved = 1");
    }

    final whereSql = whereClauses.isNotEmpty ? 'WHERE ${whereClauses.join(' AND ')}' : '';

    int total = 0;
    if (includeCount) {
      final countSql = 'SELECT COUNT(*) as total FROM clips $whereSql';
      final countRes = await db.rawQuery(countSql, whereArgs);
      total = (countRes.first['total'] as int?) ?? 0;
    }

    String orderSql;
    switch (sortBy) {
      case 'oldest':
        orderSql = 'ORDER BY created_at ASC';
        break;
      case 'alphabetical':
        orderSql = 'ORDER BY LOWER(content) ASC';
        break;
      case 'pinned':
        orderSql = 'ORDER BY pinned DESC, created_at DESC';
        break;
      case 'saved':
        orderSql = 'ORDER BY saved DESC, created_at DESC';
        break;
      case 'recent':
      default:
        orderSql = 'ORDER BY pinned DESC, created_at DESC';
        break;
    }

    final sql = '''
      SELECT id, content, pinned, saved, tags, created_at 
      FROM clips 
      $whereSql 
      $orderSql 
      LIMIT ? OFFSET ?
    ''';
    final selectArgs = [...whereArgs, limit, offset];

    final maps = await db.rawQuery(sql, selectArgs);
    final clips = maps
        .map((m) => ClipModel.fromMap(m))
        .where((clip) {
          if (clip.isImage) {
            return File(clip.imagePath).existsSync();
          }
          return true;
        })
        .toList();

    return (clips, total);
  }

  /// Calculates tag counts accurately across the entire database
  Future<Map<String, int>> getAllTagCounts() async {
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT tags FROM clips WHERE tags != ''",
    );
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
    final maps = await db.query('clips', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isNotEmpty) {
      return ClipModel.fromMap(maps.first);
    }
    return null;
  }

  Future<bool> clipExists(String content) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT 1 FROM clips WHERE content = ? LIMIT 1',
      [content],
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
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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
