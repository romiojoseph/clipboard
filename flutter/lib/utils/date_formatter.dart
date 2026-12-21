import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  /// Formats date into: "01 Jan, 2026 • 09:41 PM"
  static String format(DateTime date) {
    return DateFormat('dd MMM, yyyy • hh:mm a').format(date.toLocal());
  }

  /// UTC ISO-8601 with exactly millisecond precision, e.g.
  /// `2026-12-20T13:57:07.146Z`. Matches the Rust daemon's timestamp format
  /// byte-for-byte so lexical sorting and `MAX(created_at)` stay consistent.
  static String utcIso8601Millis([DateTime? timestamp]) {
    final utc = (timestamp ?? DateTime.now()).toUtc();
    String pad(int value, int width) => value.toString().padLeft(width, '0');
    return '${pad(utc.year, 4)}-${pad(utc.month, 2)}-${pad(utc.day, 2)}'
        'T${pad(utc.hour, 2)}:${pad(utc.minute, 2)}:${pad(utc.second, 2)}'
        '.${pad(utc.millisecond, 3)}Z';
  }
}
