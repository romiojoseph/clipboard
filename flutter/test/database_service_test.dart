import 'package:flutter_test/flutter_test.dart';
import 'package:clipboard/services/database_service.dart';

void main() {
  test('DatabaseService resolves and reads from bin/clipboard.db', () async {
    final dbService = DatabaseService.instance;
    final db = await dbService.database;
    expect(db.isOpen, isTrue);

    final resolvedPath = dbService.currentDbPath;
    expect(resolvedPath, isNotNull);
    expect(resolvedPath!.replaceAll(r'\', '/'), endsWith('bin/clipboard.db'));

    final (clips, total) = await dbService.getClips();
    expect(total, greaterThanOrEqualTo(0));
    // Verify that clips can be retrieved
    expect(clips, isNotNull);

    await dbService.close();
  });
}
