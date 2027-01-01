import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/core/utils/calendar_period_utils.dart';

void main() {
  group('calendarPeriodRange', () {
    test('returns the full Monday-to-Sunday week across a year boundary', () {
      final range = calendarPeriodRange(
        'This Week',
        DateTime(2027, 1, 1, 14),
      );

      expect(range.start, DateTime(2026, 12, 28));
      expect(range.end, DateTime(2027, 1, 3));
    });

    test('returns complete month, quarter, and year ranges', () {
      final reference = DateTime(2027, 2, 14, 14);

      expect(calendarPeriodRange('This Month', reference).start,
          DateTime(2027, 2, 1));
      expect(calendarPeriodRange('This Month', reference).end,
          DateTime(2027, 2, 28));
      expect(calendarPeriodRange('This Quarter', reference).start,
          DateTime(2027, 1, 1));
      expect(calendarPeriodRange('This Quarter', reference).end,
          DateTime(2027, 3, 31));
      expect(calendarPeriodRange('This Year', reference).start,
          DateTime(2027, 1, 1));
      expect(calendarPeriodRange('This Year', reference).end,
          DateTime(2027, 12, 31));
    });
  });
}
