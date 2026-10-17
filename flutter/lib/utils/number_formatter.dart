import 'package:intl/intl.dart';

class NumberFormatter {
  NumberFormatter._();

  static final NumberFormat _formatter = NumberFormat('#,##0');

  /// Formats an integer with thousands separator: e.g. 1625 -> "1,625"
  static String format(int number) {
    return _formatter.format(number);
  }

  /// Formats count with label: e.g. "1,625 clips captured" or "1 clip captured"
  static String formatClipsCaptured(int count) {
    final noun = count == 1 ? 'clip' : 'clips';
    return '${format(count)} $noun captured';
  }
}
