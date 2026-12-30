import '../../../data/models/member.dart';
import '../../../data/models/task.dart';

class EmployeeGrowthReportData {
  const EmployeeGrowthReportData({
    required this.assignedTasks,
    required this.completedTasks,
    required this.activeTaskCount,
    required this.overdueTaskCount,
    required this.completionRate,
    required this.onTimeCompletionRate,
    required this.loggedHours,
    required this.estimatedHours,
    required this.quarterComparison,
    required this.yearComparison,
    required this.monthlyCompletions,
    required this.nextMonthEstimate,
    required this.appraisalChange,
  });

  factory EmployeeGrowthReportData.build({
    required Member employee,
    required Iterable<ProjectTask> tasks,
    DateTime? asOf,
  }) {
    final today = asOf ?? DateTime.now();
    final assigned = tasks
        .where((task) => task.assignedToIds.contains(employee.uid))
        .toList(growable: false);
    final completed =
        assigned.where((task) => task.isCompleted).toList(growable: false);
    final active = assigned.where((task) => !task.isCompleted).toList();
    final completedWithDates = completed
        .where((task) => task.completedAt != null)
        .toList(growable: false);
    final quarterStart = _quarterStart(today);
    final previousQuarterStart =
        DateTime(quarterStart.year, quarterStart.month - 3, 1);
    final quarterElapsed = today.difference(quarterStart);
    final previousQuarterEnd = _earlier(
      previousQuarterStart.add(quarterElapsed + const Duration(days: 1)),
      quarterStart,
    );
    final yearStart = DateTime(today.year, 1, 1);
    final previousYearStart = DateTime(today.year - 1, 1, 1);
    final previousYearEnd = _earlier(
      previousYearStart
          .add(today.difference(yearStart) + const Duration(days: 1)),
      yearStart,
    );

    final monthlyCompletions = _monthlyCompletions(
      completedWithDates,
      today,
    );
    final recentHistoryStart = DateTime(today.year, today.month - 2, 1);
    final hasThreeMonthHistory = assigned.any((task) {
      final date = task.createdAt ?? task.startDate;
      return date != null && !date.isAfter(recentHistoryStart);
    });
    final latestMonths = monthlyCompletions.skip(9).toList();
    final nextMonthEstimate = hasThreeMonthHistory &&
            latestMonths.any((month) => month.completedCount > 0)
        ? _projectNextMonth(latestMonths)
        : null;

    final previousScore = employee.previousAppraisalScore;
    final currentScore = employee.appraisalScore;

    return EmployeeGrowthReportData(
      assignedTasks: assigned,
      completedTasks: completed,
      activeTaskCount: active.length,
      overdueTaskCount:
          active.where((task) => task.dueDate.isBefore(today)).length,
      completionRate: assigned.isEmpty
          ? null
          : (completed.length * 100 / assigned.length).round(),
      onTimeCompletionRate: completedWithDates.isEmpty
          ? null
          : (completedWithDates
                      .where((task) => !task.completedAt!.isAfter(task.dueDate))
                      .length *
                  100 /
                  completedWithDates.length)
              .round(),
      loggedHours:
          assigned.fold<num>(0, (total, task) => total + task.loggedHours),
      estimatedHours:
          assigned.fold<num>(0, (total, task) => total + task.estimatedHours),
      quarterComparison: _comparison(
        completedWithDates,
        quarterStart,
        today,
        previousQuarterStart,
        previousQuarterEnd,
      ),
      yearComparison: _comparison(
        completedWithDates,
        yearStart,
        today,
        previousYearStart,
        previousYearEnd,
      ),
      monthlyCompletions: monthlyCompletions,
      nextMonthEstimate: nextMonthEstimate,
      appraisalChange: currentScore > 0 && previousScore > 0
          ? currentScore - previousScore
          : null,
    );
  }

  final List<ProjectTask> assignedTasks;
  final List<ProjectTask> completedTasks;
  final int activeTaskCount;
  final int overdueTaskCount;
  final int? completionRate;
  final int? onTimeCompletionRate;
  final num loggedHours;
  final num estimatedHours;
  final EmployeeReportPeriodComparison quarterComparison;
  final EmployeeReportPeriodComparison yearComparison;
  final List<EmployeeReportMonth> monthlyCompletions;
  final int? nextMonthEstimate;
  final int? appraisalChange;

  static EmployeeReportPeriodComparison _comparison(
    List<ProjectTask> completedTasks,
    DateTime currentStart,
    DateTime currentEnd,
    DateTime previousStart,
    DateTime previousEnd,
  ) {
    int countBetween(DateTime start, DateTime end) => completedTasks
        .where((task) =>
            !task.completedAt!.isBefore(start) &&
            task.completedAt!.isBefore(end))
        .length;

    return EmployeeReportPeriodComparison(
      currentCount: countBetween(currentStart, currentEnd),
      previousCount: countBetween(previousStart, previousEnd),
    );
  }

  static List<EmployeeReportMonth> _monthlyCompletions(
    List<ProjectTask> completedTasks,
    DateTime today,
  ) {
    final firstMonth = DateTime(today.year, today.month - 11, 1);
    return List<EmployeeReportMonth>.generate(12, (index) {
      final start = DateTime(firstMonth.year, firstMonth.month + index, 1);
      final end = DateTime(start.year, start.month + 1, 1);
      final count = completedTasks
          .where((task) =>
              !task.completedAt!.isBefore(start) &&
              task.completedAt!.isBefore(end))
          .length;
      return EmployeeReportMonth(
        year: start.year,
        month: start.month,
        completedCount: count,
      );
    }, growable: false);
  }

  static int _projectNextMonth(List<EmployeeReportMonth> months) {
    final first = months[0].completedCount;
    final last = months[2].completedCount;
    final threeMonthAverage =
        months.fold<int>(0, (total, month) => total + month.completedCount) / 3;
    final trendStep = (last - first) / 2;
    return (threeMonthAverage + trendStep).round().clamp(0, 100000).toInt();
  }

  static DateTime _quarterStart(DateTime date) {
    final firstMonth = ((date.month - 1) ~/ 3) * 3 + 1;
    return DateTime(date.year, firstMonth, 1);
  }

  static DateTime _earlier(DateTime first, DateTime second) =>
      first.isBefore(second) ? first : second;
}

class EmployeeReportMonth {
  const EmployeeReportMonth({
    required this.year,
    required this.month,
    required this.completedCount,
  });

  final int year;
  final int month;
  final int completedCount;
}

class EmployeeReportPeriodComparison {
  const EmployeeReportPeriodComparison({
    required this.currentCount,
    required this.previousCount,
  });

  final int currentCount;
  final int previousCount;

  int get difference => currentCount - previousCount;

  double? get percentChange =>
      previousCount == 0 ? null : difference * 100 / previousCount;
}
