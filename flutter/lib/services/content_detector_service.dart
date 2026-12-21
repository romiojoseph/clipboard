import 'dart:convert';
import 'dart:math' as math;

class ContentDetectorService {
  ContentDetectorService._();

  static final RegExp _urlRegex1 = RegExp(r'^(?:https?|ftp)://\S+', caseSensitive: false);
  static final RegExp _urlRegex2 = RegExp(r'^www\.\S+', caseSensitive: false);
  static final RegExp _filePathRegex1 = RegExp(r'^[a-zA-Z]:[\\/]');
  static final RegExp _filePathRegex2 = RegExp(r'^\\\\[^\\]+\\[^\\]+');
  static final RegExp _hexColorRegex = RegExp(r'^#(?:[0-9a-f]{3,4}){1,2}$', caseSensitive: false);
  static final RegExp _rgbColorRegex = RegExp(r'^rgba?\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*(?:,\s*[\d.]+\s*)?\)$', caseSensitive: false);
  static final RegExp _hslColorRegex = RegExp(r'^hsla?\(\s*\d+\s*,\s*\d+%\s*,\s*\d+%\s*(?:,\s*[\d.]+\s*)?\)$', caseSensitive: false);

  static final RegExp _apiKeyRegex = RegExp(
    r'(?:ghp_[a-zA-Z0-9]{36}|sk-[a-zA-Z0-9]{20,}|AWS[A-Z0-9]{16,}|rk_[a-z0-9]{24,}|sq0idp-[a-zA-Z0-9_-]{22,})',
    caseSensitive: false,
  );
  static final RegExp _whitespaceRegex = RegExp(r'\s');
  static final RegExp _upperRegex = RegExp(r'[A-Z]');
  static final RegExp _lowerRegex = RegExp(r'[a-z]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _specialRegex = RegExp(r'[^A-Za-z0-9]');
  static final RegExp _sensitiveKeysRegex = RegExp(
    r"""(?:password|passwd|secret|passphrase|api_key|apikey|private_key|token|credentials)\b\s*[:=]\s*['"]?[a-zA-Z0-9_.-]{4,}""",
    caseSensitive: false,
  );
  static final RegExp _passphraseRegex = RegExp(r'^[a-zA-Z]+[-_][a-zA-Z]+[-_][a-zA-Z]+[-_][a-zA-Z]+$');

  static final RegExp _indentRegex = RegExp(r'^[ \t]+\S');
  static final RegExp _codeKeywordsRegex = RegExp(
    r'^(import|export|const|let|var|function|class|interface|type|def|if|for|while|return|#include|using|namespace|package)\b',
    multiLine: true,
    caseSensitive: false,
  );
  static final RegExp _semicolonEndRegex = RegExp(r';\s*$', multiLine: true);
  static final RegExp _commentRegex = RegExp(r'//|/\*|#\s');
  static final RegExp _codeOperatorsRegex = RegExp(
    r'=>|::|->|!==|===|&&|\|\||\+=|-=|\*=|</?[a-zA-Z][a-zA-Z0-9]*>',
    caseSensitive: false,
  );

  static final RegExp _sqlRegex = RegExp(
    r'\b(SELECT\s+.+\s+FROM|INSERT\s+INTO|UPDATE\s+.+\s+SET|DELETE\s+FROM|CREATE\s+TABLE|ALTER\s+TABLE|DROP\s+TABLE|CREATE\s+INDEX|WHERE\s+\S+\s*=)\b',
    caseSensitive: false,
    dotAll: true,
  );
  static final RegExp _xmlHtmlRegex = RegExp(
    r'(?:<!DOCTYPE\s+html|<html|<div|<span|<p\b|<body|<head|<\?xml|<table|<svg)',
    caseSensitive: false,
  );
  static final RegExp _cssRegex = RegExp(
    r'(?:@media\b|@keyframes\b|@import\s+url|(?:\.[a-zA-Z0-9_-]+|#[a-zA-Z0-9_-]+|[a-zA-Z0-9_-]+)\s*\{[^}]*\b(?:margin|padding|display|background|color|border-radius)\s*:)',
    caseSensitive: false,
  );
  static final RegExp _dartRegex = RegExp(
    r"""\b(void\s+main|Widget\s+build|BuildContext|StatefulWidget|StatelessWidget|final\s+[A-Z]|@override|Future<|Stream<|import\s+['"]package:)\b""",
  );
  static final RegExp _rustRegex = RegExp(
    r'\b(fn\s+[a-z_][a-z0-9_]*\s*\(|pub\s+(?:fn|struct|enum|trait|impl)|impl\s+[A-Z]|use\s+std::|println!|match\s+[a-z_]|Result<.+,\s*.+>)\b',
  );
  static final RegExp _pythonRegex = RegExp(
    r"""^[ \t]*(?:def\s+[a-z_][a-z0-9_]*\s*\(|class\s+[A-Za-z_][A-Za-z0-9_]*(?:\([^)\n]*\))?[ \t]*:|if\s+__name__\s*==\s*['"]__main__['"]|import\s+[a-z_][a-z0-9_.]*(?:[ \t]+as[ \t]+[A-Za-z_][A-Za-z0-9_]*)?[ \t]*(?:#.*)?$|from\s+[a-z_][a-z0-9_.]*[ \t]+import[ \t]+|print\(|self\.)""",
    multiLine: true,
  );
  static final RegExp _jsTsRegex = RegExp(
    r"""\b(const\s+[a-zA-Z0-9_]+\s*=|let\s+[a-zA-Z0-9_]+\s*=|function\s+[a-zA-Z0-9_]*\s*\(|console\.(?:log|error|warn)|export\s+(?:default|const)|import\s+.+\s+from\s+['"]|interface\s+[A-Z])\b""",
  );
  static final RegExp _yamlRegex = RegExp(
    r'(?:^---\s*$|^\s*[a-zA-Z0-9_-]+:\s*(?:[^\n]+)?$)',
    multiLine: true,
  );
  static final RegExp _markdownHeadingRegex = RegExp(
    r'^#{1,6}\s+\S',
    multiLine: true,
  );
  static final RegExp _markdownBulletRegex = RegExp(
    r'^\s*(?:[-*+]|\d+\.)\s+\S',
    multiLine: true,
  );
  static final RegExp _markdownBoldRegex = RegExp(
    r'\*\*[^*\n]+\*\*|__[^_\n]+__',
  );
  static final RegExp _markdownLinkRegex = RegExp(
    r'\[[^\]\n]+\]\([^)\n]+\)',
  );

  static const List<String> _unixPrefixes = [
    'ls ', 'cd ', 'pwd', 'echo ', 'cat ', 'grep ', 'find ', 'rm ',
    'mv ', 'cp ', 'mkdir ', 'chmod ', 'chown ', 'curl ', 'wget ', 'ssh ',
    'git ', 'npm ', 'yarn ', 'pnpm ', 'cargo ', 'docker ', 'kubectl ',
    'sudo ', 'apt ', 'brew ', 'pip ', 'python ', 'python3 ', 'node ',
    'make ', 'cmake ', 'go ', 'rustc ', 'gcc ', 'clang ', 'tar ', 'zip ',
    'unzip ', 'kill ', 'ps ', 'top ', 'htop ', 'export ', 'source ',
    'bash ', 'sh ', 'zsh ', 'fish ', 'sed ', 'awk ', 'xargs ',
  ];

  static const List<String> _winPrefixes = [
    'dir ', 'del ', 'copy ', 'move ', 'type ', 'set ', 'cls', 'ipconfig',
    'ping ', 'tracert ', 'netstat', 'tasklist', 'taskkill ', 'reg ',
    'sc ', 'net ', 'runas ', 'powershell ', 'pwsh ', 'choco ',
    'winget ', 'get-', 'set-', 'new-', 'remove-', 'invoke-', 'start-',
    'stop-', 'write-', 'read-', 'select-', 'where-', 'foreach-',
    '.\\ ', './ ',
  ];

  static const List<String> _shellOps = [' | ', ' > ', ' >> ', ' 2>&1', ' && ', ' || '];

  static const List<String> _bareCommands = [
    'git', 'npm', 'yarn', 'cargo', 'docker', 'kubectl', 'make',
    'pip', 'go', 'python', 'python3', 'node', 'bash', 'sh',
    'pwsh', 'powershell',
  ];

  static bool isUrl(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty || trimmed.length > 2048) return false;
    return _urlRegex1.hasMatch(trimmed) || _urlRegex2.hasMatch(trimmed);
  }

  static bool isFilePath(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty || trimmed.length > 1024) return false;
    return _filePathRegex1.hasMatch(trimmed) || _filePathRegex2.hasMatch(trimmed);
  }

  static bool isJson(String content) {
    final trimmed = content.trim();
    if (trimmed.length < 2 || trimmed.length > 50000) return false;
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      return false;
    }
    try {
      jsonDecode(trimmed);
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool isColor(String content) {
    final trimmed = content.trim().toLowerCase();
    if (trimmed.length > 40) return false;
    return _hexColorRegex.hasMatch(trimmed) ||
        _rgbColorRegex.hasMatch(trimmed) ||
        _hslColorRegex.hasMatch(trimmed);
  }

  static bool isSensitive(String content) {
    if (content.isEmpty) return false;
    if (isUrl(content) || isFilePath(content)) return false;

    final sample = content.substring(0, math.min(content.length, 1024));

    // 1. Common API token patterns
    if (_apiKeyRegex.hasMatch(sample)) return true;

    // 2. High-entropy single words (passwords, hashes)
    final singleWord = content.trim();
    if (!singleWord.contains(_whitespaceRegex) &&
        singleWord.length >= 12 &&
        singleWord.length <= 128) {
      final hasUpper = singleWord.contains(_upperRegex);
      final hasLower = singleWord.contains(_lowerRegex);
      final hasDigit = singleWord.contains(_digitRegex);
      final hasSpecial = singleWord.contains(_specialRegex);
      final categories = [hasUpper, hasLower, hasDigit, hasSpecial].where((c) => c).length;
      if (categories >= 3) return true;
    }

    // 3. Sensitive keys in config lines
    if (_sensitiveKeysRegex.hasMatch(sample)) return true;

    // 4. Passphrases
    if (_passphraseRegex.hasMatch(singleWord)) return true;

    // 5. Private Key blocks
    if (sample.contains('BEGIN PRIVATE KEY') || sample.contains('BEGIN RSA PRIVATE KEY')) {
      return true;
    }

    return false;
  }

  static String detectLanguage(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 'plaintext';

    if (isJson(trimmed)) return 'json';
    // A fenced block is a strong prose/markdown signal. Check it before code
    // detectors so pasted documentation containing snippets is not classified
    // as the language of the first snippet.
    if (trimmed.contains('```')) return 'markdown';
    final markdownScore = _markdownScore(trimmed);
    if (markdownScore >= 3) return 'markdown';
    if (_dartRegex.hasMatch(trimmed)) return 'dart';
    if (_jsTsRegex.hasMatch(trimmed)) return 'javascript';
    if (_pythonRegex.hasMatch(trimmed)) return 'python';
    if (_rustRegex.hasMatch(trimmed)) return 'rust';
    if (_sqlRegex.hasMatch(trimmed)) return 'sql';
    if (_xmlHtmlRegex.hasMatch(trimmed)) return 'xml';
    if (_cssRegex.hasMatch(trimmed)) return 'css';
    if (isCommand(trimmed) || trimmed.startsWith('#!/') || trimmed.startsWith(r'$ ')) return 'bash';
    if (markdownScore >= 2) return 'markdown';
    if (trimmed.startsWith('---') || _yamlRegex.hasMatch(trimmed)) return 'yaml';

    if (_heuristicCodeScore(trimmed) >= 3) return 'auto';

    return 'plaintext';
  }

  static int _markdownScore(String content) {
    if (content.contains('```')) return 4;
    int score = 0;
    if (_markdownHeadingRegex.hasMatch(content)) score += 2;
    final bulletLines = _markdownBulletRegex.allMatches(content).length;
    if (bulletLines >= 2) {
      score += 2;
    } else if (bulletLines == 1) {
      score += 1;
    }
    if (_markdownBoldRegex.hasMatch(content)) score += 1;
    if (_markdownLinkRegex.hasMatch(content)) score += 1;
    return score;
  }

  static int _heuristicCodeScore(String trimmed) {
    final sample = trimmed.substring(0, math.min(trimmed.length, 8192));
    final lines = sample.split('\n');
    if (lines.length < 2) return 0;

    int score = 0;
    if (lines.any((l) => _indentRegex.hasMatch(l))) score++;
    if (_codeKeywordsRegex.hasMatch(sample)) score++;
    if (_semicolonEndRegex.hasMatch(sample)) score++;
    if (_commentRegex.hasMatch(sample)) score++;
    if (_codeOperatorsRegex.hasMatch(sample)) score++;
    if (sample.contains('{') && sample.contains('}')) score++;
    return score;
  }

  static bool isCode(String content) {
    final trimmed = content.trim();
    if (trimmed.length < 15) return false;

    final lang = detectLanguage(trimmed);
    // Markdown responses are prose; the detail modal shows them wrapped as
    // text by default while keeping an explicit Markdown code-view tab.
    if (lang == 'markdown') return false;
    if (lang != 'plaintext') return true;

    return _heuristicCodeScore(trimmed) >= 3;
  }

  static String? formatJson(String content) {
    final trimmed = content.trim();
    try {
      final decoded = jsonDecode(trimmed);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return null;
    }
  }

  static bool isCommand(String content) {
    if (content.startsWith('[FILE]:') || isUrl(content) || isFilePath(content)) {
      return false;
    }
    final firstLine = content.split('\n').first.trim().toLowerCase();
    if (_unixPrefixes.any((p) => firstLine.startsWith(p)) ||
        _winPrefixes.any((p) => firstLine.startsWith(p)) ||
        _shellOps.any((op) => content.contains(op))) {
      return true;
    }

    return _bareCommands.contains(firstLine);
  }

  static String detectTags(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return '';

    final tags = <String>[];

    if (isUrl(trimmed)) tags.add('Links');
    if (trimmed.startsWith('[FILE]:')) tags.add('Media');
    if (isSensitive(trimmed)) tags.add('Passwords');
    if (isFilePath(trimmed)) tags.add('Paths');
    if (isColor(trimmed)) tags.add('Design');
    if (isCode(trimmed) && !tags.contains('Code')) tags.add('Code');
    if (isCommand(trimmed) && !tags.contains('Code')) tags.add('Commands');

    return tags.join(',');
  }
}
