import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  /// Formats date into: "01 Jan, 2026 • 09:41 PM"
  static String format(DateTime date) {
    return DateFormat('dd MMM, yyyy • hh:mm a').format(date.toLocal());
  }
}
