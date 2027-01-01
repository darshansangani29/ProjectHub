import 'package:intl/intl.dart';

class LeaveDateUtils {
  static int workingDays(DateTime start, DateTime end) {
    final first = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    if (last.isBefore(first)) return 0;

    var days = 0;
    for (var day = first;
        !day.isAfter(last);
        day = day.add(const Duration(days: 1))) {
      if (day.weekday != DateTime.saturday && day.weekday != DateTime.sunday) {
        days++;
      }
    }
    return days;
  }

  static String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static DateTime? parseDate(dynamic value) {
    if (value is DateTime) return DateTime(value.year, value.month, value.day);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
