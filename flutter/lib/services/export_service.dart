import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import '../models/clip_model.dart';

class ExportService {
  ExportService._();

  static Future<bool> exportClips({
    required List<ClipModel> clips,
    bool isMarkdown = false,
  }) async {
    if (clips.isEmpty) return false;

    final fileName = isMarkdown ? 'selected_clips.md' : 'selected_clips.txt';
    final output = isMarkdown
        ? clips.map((c) {
            final prefix = c.pinned ? '**[PINNED]** ' : '';
            return '- $prefix${c.content}';
          }).join('\n')
        : clips.map((c) {
            final prefix = c.pinned ? '[PINNED] ' : '';
            return '$prefix${c.content}';
          }).join('\n---\n');

    final resultUri = await FilePicker.saveFile(
      dialogTitle: 'Export Clips',
      fileName: fileName,
      bytes: utf8.encode(output),
    );

    return resultUri != null;
  }
}
