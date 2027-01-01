({DateTime start, DateTime end}) calendarPeriodRange(
  String period,
  DateTime reference,
) {
  final day = DateTime(reference.year, reference.month, reference.day);
  final start = switch (period) {
    'Today' => day,
    'This Week' => day.subtract(Duration(days: day.weekday - DateTime.monday)),
    'This Month' => DateTime(day.year, day.month),
    'This Quarter' => DateTime(day.year, ((day.month - 1) ~/ 3) * 3 + 1),
    _ => DateTime(day.year),
  };
  final end = switch (period) {
    'Today' => start,
    'This Week' => start.add(const Duration(days: 6)),
    'This Month' => DateTime(start.year, start.month + 1, 0),
    'This Quarter' => DateTime(start.year, start.month + 3, 0),
    _ => DateTime(start.year, 12, 31),
  };
  return (start: start, end: end);
}
