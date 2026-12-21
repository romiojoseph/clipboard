import '../services/content_detector_service.dart';
import '../utils/date_formatter.dart';

class ClipFlags {
  final bool isUrl;
  final bool isFilePath;
  final bool isJson;
  final bool isCode;
  final bool isColor;
  final bool isSensitive;
  final String detectedLanguage;

  const ClipFlags({
    required this.isUrl,
    required this.isFilePath,
    required this.isJson,
    required this.isCode,
    required this.isColor,
    required this.isSensitive,
    required this.detectedLanguage,
  });
}

class ClipModel {
  static final Map<int, ClipFlags> _flagsCache = {};

  static void invalidateCache(int id) {
    _flagsCache.remove(id);
  }

  static void clearCache() {
    _flagsCache.clear();
  }

  final int id;
  final String content;
  final bool pinned;
  final bool saved;
  final String tags;
  final DateTime createdAt;

  final List<String> tagList;
  final bool isImage;
  final String imagePath;
  final bool isUrl;
  final bool isFilePath;
  final bool isJson;
  final bool isCode;
  final bool isColor;
  final bool isSensitive;
  final String detectedLanguage;

  ClipModel({
    required this.id,
    required this.content,
    required this.pinned,
    required this.saved,
    required this.tags,
    required this.createdAt,
    List<String>? tagList,
    bool? isImage,
    String? imagePath,
    bool? isUrl,
    bool? isFilePath,
    bool? isJson,
    bool? isCode,
    bool? isColor,
    bool? isSensitive,
    String? detectedLanguage,
  })  : tagList = tagList ?? _parseTags(tags),
        isImage = isImage ?? content.startsWith('[FILE]:'),
        imagePath = imagePath ?? (content.startsWith('[FILE]:') ? content.substring(7) : ''),
        isUrl = isUrl ?? ContentDetectorService.isUrl(content),
        isFilePath = isFilePath ?? ContentDetectorService.isFilePath(content),
        isJson = isJson ?? ContentDetectorService.isJson(content),
        isCode = isCode ?? ContentDetectorService.isCode(content),
        isColor = isColor ?? ContentDetectorService.isColor(content),
        isSensitive = isSensitive ?? (tags.contains('Passwords') || ContentDetectorService.isSensitive(content)),
        detectedLanguage = detectedLanguage ?? ContentDetectorService.detectLanguage(content);

  static List<String> _parseTags(String tags) {
    if (tags.isEmpty) return const [];
    return tags
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  ClipModel copyWith({
    int? id,
    String? content,
    bool? pinned,
    bool? saved,
    String? tags,
    DateTime? createdAt,
  }) {
    return ClipModel(
      id: id ?? this.id,
      content: content ?? this.content,
      pinned: pinned ?? this.pinned,
      saved: saved ?? this.saved,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content': content,
      'pinned': pinned ? 1 : 0,
      'saved': saved ? 1 : 0,
      'tags': tags,
      'created_at': DateFormatter.utcIso8601Millis(createdAt),
    };
  }

  factory ClipModel.fromMap(Map<String, dynamic> map) {
    final rawDate = map['created_at'];
    DateTime parsedDate;
    if (rawDate is String) {
      final normalized = rawDate.contains('T')
          ? (rawDate.endsWith('Z') ? rawDate : '${rawDate}Z')
          : '${rawDate.replaceAll(' ', 'T')}Z';
      parsedDate = DateTime.tryParse(normalized)?.toLocal() ??
          DateTime.tryParse(rawDate)?.toLocal() ??
          DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final id = map['id'] as int? ?? 0;
    final content = map['content'] as String? ?? '';
    final tags = map['tags'] as String? ?? '';

    ClipFlags? flags = id > 0 ? _flagsCache[id] : null;
    if (flags == null) {
      final isSensitive = tags.contains('Passwords') || ContentDetectorService.isSensitive(content);
      final isUrl = ContentDetectorService.isUrl(content);
      final isFilePath = ContentDetectorService.isFilePath(content);
      final isJson = ContentDetectorService.isJson(content);
      final isCode = ContentDetectorService.isCode(content);
      final isColor = ContentDetectorService.isColor(content);
      final detectedLanguage = ContentDetectorService.detectLanguage(content);

      flags = ClipFlags(
        isUrl: isUrl,
        isFilePath: isFilePath,
        isJson: isJson,
        isCode: isCode,
        isColor: isColor,
        isSensitive: isSensitive,
        detectedLanguage: detectedLanguage,
      );
      if (id > 0) {
        // LRU-style eviction: remove 20% of entries (oldest-inserted keys)
        // rather than clearing the entire cache at once, which would cause a
        // thundering-herd of recomputation on the next render pass.
        if (_flagsCache.length >= 2000) {
          final evictCount = (_flagsCache.length * 0.2).ceil();
          final keysToEvict = _flagsCache.keys.take(evictCount).toList();
          for (final k in keysToEvict) {
            _flagsCache.remove(k);
          }
        }
        _flagsCache[id] = flags;
      }
    }

    return ClipModel(
      id: id,
      content: content,
      pinned: (map['pinned'] as int? ?? 0) == 1,
      saved: (map['saved'] as int? ?? 0) == 1,
      tags: tags,
      createdAt: parsedDate,
      isUrl: flags.isUrl,
      isFilePath: flags.isFilePath,
      isJson: flags.isJson,
      isCode: flags.isCode,
      isColor: flags.isColor,
      isSensitive: flags.isSensitive,
      detectedLanguage: flags.detectedLanguage,
    );
  }
}
