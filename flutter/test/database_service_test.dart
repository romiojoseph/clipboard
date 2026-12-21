import 'dart:io';

import 'package:clipboard/services/database_service.dart';
import 'package:clipboard/utils/date_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('clipboard_db_test_');
  });

  tearDown(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {
      // Best-effort cleanup of temporary test databases.
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  test('migrations are idempotent and create expected schema', () async {
    final path = tempDbPath('migrate.db');
    final service1 = DatabaseService.forTesting(path);
    final db1 = await service1.database;
    expect(db1.isOpen, isTrue);
    await service1.close();

    // Re-running on the same database must be safe.
    final service2 = DatabaseService.forTesting(path);
    final db2 = await service2.database;

    final indexes = (await db2.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'clips'",
    )).map((r) => r['name'] as String).toSet();
    expect(indexes, contains('idx_clips_content_hash'));
    expect(indexes, contains('idx_clips_pinned_created_at'));
    expect(indexes, contains('idx_clips_created_at'));
    expect(indexes, contains('idx_clips_saved'));
    expect(indexes, isNot(contains('idx_clips_pinned')));
    expect(indexes, isNot(contains('idx_clips_tags')));
    expect(indexes, isNot(contains('idx_clips_pinned_created')));

    final triggers = (await db2.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'trigger' AND tbl_name = 'clips'",
    )).map((r) => r['name'] as String).toSet();
    expect(
      triggers,
      containsAll(['clips_fts_ai', 'clips_fts_ad', 'clips_fts_au']),
    );

    final fts = await db2.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'clips_fts'",
    );
    expect(fts, isNotEmpty);

    await service2.close();
  });

  test('legacy database is migrated: hash backfill, timestamp, FTS', () async {
    final path = tempDbPath('legacy.db');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final legacy = await databaseFactory.openDatabase(path);
    await legacy.execute('''
      CREATE TABLE clips (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        pinned INTEGER NOT NULL DEFAULT 0,
        saved INTEGER NOT NULL DEFAULT 0,
        tags TEXT NOT NULL DEFAULT '',
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');
    await legacy.execute('''
      CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)
    ''');
    await legacy.insert('clips', {
      'content': 'legacy searchable clip',
      'created_at': '2024-01-02 03:04:05',
    });
    await legacy.close();

    final service = DatabaseService.forTesting(path);
    final db = await service.database;
    final rows = await db.query(
      'clips',
      where: "content = 'legacy searchable clip'",
    );
    expect(rows, hasLength(1));
    expect(rows.first['content_hash'], sha256Hex('legacy searchable clip'));
    expect(rows.first['created_at'], '2024-01-02T03:04:05.000Z');

    // Rebuild populated the external-content FTS index from existing rows.
    final (found, total) = await service.getClips(query: 'searchable');
    expect(total, 1);
    expect(found, hasLength(1));
    expect(found.first.content, 'legacy searchable clip');

    await service.close();

    // Opening again must not error or duplicate FTS entries.
    final service2 = DatabaseService.forTesting(path);
    final db2 = await service2.database;
    final ftsCount = await db2.rawQuery('SELECT COUNT(*) AS c FROM clips_fts');
    expect(ftsCount.first['c'], 1);
    await service2.close();
  });

  test(
    'dedupe bumps created_at and preserves pinned, saved and tags',
    () async {
      final service = DatabaseService.forTesting(tempDbPath('dedupe.db'));
      final db = await service.database;

      final id = await service.saveClip('duplicate content');
      await service.togglePin(id, true);
      await service.toggleSave(id, true);
      await service.updateClipTags(id, 'Code,Work');

      final firstRows = await db.query(
        'clips',
        where: 'id = ?',
        whereArgs: [id],
      );
      final firstCreatedAt = firstRows.first['created_at'] as String;
      expect(
        RegExp(
          r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$',
        ).hasMatch(firstCreatedAt),
        isTrue,
      );
      expect(firstRows.first['content_hash'], sha256Hex('duplicate content'));

      await Future<void>.delayed(const Duration(milliseconds: 5));
      final secondId = await service.saveClip('duplicate content');
      expect(secondId, id);

      final rows = await db.query(
        'clips',
        where: 'content = ?',
        whereArgs: ['duplicate content'],
      );
      expect(rows, hasLength(1));
      final row = rows.first;
      expect(row['pinned'], 1);
      expect(row['saved'], 1);
      expect(row['tags'], 'Code,Work');
      expect(row['content_hash'], sha256Hex('duplicate content'));
      final bumped = row['created_at'] as String;
      expect(bumped.compareTo(firstCreatedAt), greaterThan(0));
      expect(
        RegExp(
          r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$',
        ).hasMatch(bumped),
        isTrue,
      );

      await service.close();
    },
  );

  test('timestamp formatter matches Rust millisecond UTC format', () {
    final stamp = DateTime.utc(2026, 12, 20, 13, 57, 7, 146, 700);
    expect(DateFormatter.utcIso8601Millis(stamp), '2026-12-20T13:57:07.146Z');
  });

  test('FTS5 search handles URLs, paths, quotes and updates', () async {
    final service = DatabaseService.forTesting(tempDbPath('search.db'));

    await service.saveClip('https://example.com/a?x=1&y="quoted"');
    await service.saveClip(r'C:\Users\romio\My File\test.dart');
    await service.saveClip('plain text clip');

    final (urlClips, urlTotal) = await service.getClips(
      query: 'https://example.com/a?x=1&y="quoted"',
    );
    expect(urlTotal, 1);
    expect(urlClips, hasLength(1));
    expect(urlClips.first.content, startsWith('https://'));

    final (pathClips, pathTotal) = await service.getClips(
      query: r'C:\Users\romio\My File\test.dart',
    );
    expect(pathTotal, 1);
    expect(pathClips, hasLength(1));
    expect(pathClips.first.content, contains('test.dart'));

    // Bare/unbalanced punctuation must never raise an FTS5 syntax error.
    final (_, punctuationTotal) = await service.getClips(query: '"');
    expect(punctuationTotal, 3);

    final (quotedClips, quotedTotal) = await service.getClips(query: 'quoted');
    expect(quotedTotal, 1);
    expect(quotedClips, hasLength(1));

    // FTS stays in sync when content is edited.
    final item = quotedClips.first;
    await service.updateClipContent(item.id, 'brand new searchable body');
    final db = await service.database;
    final updated = await db.query(
      'clips',
      where: 'id = ?',
      whereArgs: [item.id],
    );
    expect(
      updated.first['content_hash'],
      sha256Hex('brand new searchable body'),
    );

    final (_, oldTotal) = await service.getClips(query: 'quoted');
    expect(oldTotal, 0);
    final (newClips, newTotal) = await service.getClips(query: 'searchable');
    expect(newTotal, 1);
    expect(newClips.first.content, 'brand new searchable body');

    await service.close();
  });

  test('buildFtsMatchQuery sanitises terms safely', () {
    expect(buildFtsMatchQuery('   '), isNull);
    expect(buildFtsMatchQuery('" \'\''), isNull);
    expect(buildFtsMatchQuery('a"b c'), '"a""b"* AND "c"*');
  });

  test('FTS5 search matches partial word prefixes', () async {
    final service = DatabaseService.forTesting(tempDbPath('prefix.db'));
    await service.saveClip('searchable content');
    await service.saveClip(r'C:\Users\romio\test.dart');

    final (clips, total) = await service.getClips(query: 'search');
    expect(total, 1);
    expect(clips, hasLength(1));
    expect(clips.first.content, 'searchable content');

    final (pathClips, pathTotal) = await service.getClips(query: 'test.da');
    expect(pathTotal, 1);
    expect(pathClips, hasLength(1));
    expect(pathClips.first.content, endsWith('test.dart'));

    await service.close();
  });
}
