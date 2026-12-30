import '../../../data/models/report.dart';

class ReportGrowthAnalysis {
  const ReportGrowthAnalysis({
    required this.currentMonthId,
    required this.currentMetrics,
    required this.currentBudgetByCurrency,
    required this.lastReport,
    required this.quarterAgo,
    required this.yearAgo,
  });

  static const List<({String key, String label, bool isRate})> indicators =
      <({String key, String label, bool isRate})>[
    (key: 'projectCount', label: 'Projects', isRate: false),
    (key: 'activeProjectCount', label: 'Active projects', isRate: false),
    (key: 'taskCount', label: 'Tasks in period', isRate: false),
    (key: 'tasksCompleted', label: 'Completed tasks', isRate: false),
    (key: 'tasksOverdue', label: 'Overdue tasks', isRate: false),
    (key: 'memberCount', label: 'Team members', isRate: false),
    (key: 'completionRate', label: 'Task completion', isRate: true),
  ];

  final String currentMonthId;
  final Map<String, num> currentMetrics;
  final Map<String, num> currentBudgetByCurrency;
  final ReportGrowthReference? lastReport;
  final ReportGrowthReference? quarterAgo;
  final ReportGrowthReference? yearAgo;

  factory ReportGrowthAnalysis.fromReports({
    required String monthId,
    required String? projectId,
    required Map<String, dynamic> currentMetrics,
    required List<ReportModel> reports,
  }) {
    final normalizedProjectId = (projectId ?? '').trim();
    final matchingReports = reports.where((report) {
      if ((report.projectId ?? '').trim() != normalizedProjectId) return false;
      final reportMonth = report.monthId.trim().isNotEmpty
          ? report.monthId.trim()
          : report.period.trim();
      return _monthIndex(reportMonth) != null &&
          reportMonth.compareTo(monthId) <= 0;
    }).toList()
      ..sort((a, b) {
        final aMonth =
            a.monthId.trim().isNotEmpty ? a.monthId.trim() : a.period.trim();
        final bMonth =
            b.monthId.trim().isNotEmpty ? b.monthId.trim() : b.period.trim();
        final byMonth = bMonth.compareTo(aMonth);
        return byMonth != 0 ? byMonth : b.createdAt.compareTo(a.createdAt);
      });

    final monthIndex = _monthIndex(monthId);
    ReportGrowthReference? referenceFor(int offset) {
      if (monthIndex == null) return null;
      final targetMonthId = _monthId(monthIndex - offset);
      for (final report in matchingReports) {
        final reportMonth = report.monthId.trim().isNotEmpty
            ? report.monthId.trim()
            : report.period.trim();
        if (reportMonth == targetMonthId) {
          return ReportGrowthReference.fromReport(report);
        }
      }
      return null;
    }

    return ReportGrowthAnalysis(
      currentMonthId: monthId,
      currentMetrics: _numericMetrics(currentMetrics),
      currentBudgetByCurrency: _budgetMap(currentMetrics['budgetByCurrency']),
      lastReport: matchingReports.isEmpty
          ? null
          : ReportGrowthReference.fromReport(matchingReports.first),
      quarterAgo: referenceFor(3),
      yearAgo: referenceFor(12),
    );
  }

  factory ReportGrowthAnalysis.fromJson(Map<String, dynamic> json) {
    return ReportGrowthAnalysis(
      currentMonthId: json['currentMonthId']?.toString() ?? '',
      currentMetrics: _numericMetrics(_stringMap(json['currentMetrics'])),
      currentBudgetByCurrency: _budgetMap(json['currentBudgetByCurrency']),
      lastReport: ReportGrowthReference.fromJson(json['lastReport']),
      quarterAgo: ReportGrowthReference.fromJson(json['quarterAgo']),
      yearAgo: ReportGrowthReference.fromJson(json['yearAgo']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'currentMonthId': currentMonthId,
        'currentMetrics': currentMetrics,
        'currentBudgetByCurrency': currentBudgetByCurrency,
        'lastReport': lastReport?.toJson(),
        'quarterAgo': quarterAgo?.toJson(),
        'yearAgo': yearAgo?.toJson(),
      };

  List<ReportGrowthPoint> seriesFor(String metricKey) {
    final points = <String, num>{};
    for (final reference in <ReportGrowthReference?>[
      yearAgo,
      quarterAgo,
      lastReport
    ]) {
      final referenceValue = reference?.metrics[metricKey];
      if (reference != null &&
          reference.monthId != currentMonthId &&
          referenceValue != null) {
        points[reference.monthId] = referenceValue;
      }
    }
    final currentValue = currentMetrics[metricKey];
    if (currentValue != null) points[currentMonthId] = currentValue;
    final sortedMonths = points.keys.toList()..sort();
    return sortedMonths
        .map((month) => ReportGrowthPoint(month, points[month]!))
        .toList(growable: false);
  }

  List<ReportGrowthPoint> budgetSeriesFor(String currency) {
    final points = <String, num>{};
    for (final reference in <ReportGrowthReference?>[
      yearAgo,
      quarterAgo,
      lastReport
    ]) {
      final value = reference?.budgetByCurrency[currency];
      if (reference != null &&
          reference.monthId != currentMonthId &&
          value != null) {
        points[reference.monthId] = value;
      }
    }
    final current = currentBudgetByCurrency[currency];
    if (current != null) points[currentMonthId] = current;
    final sortedMonths = points.keys.toList()..sort();
    return sortedMonths
        .map((month) => ReportGrowthPoint(month, points[month]!))
        .toList(growable: false);
  }

  num? changePercent(String metricKey, ReportGrowthReference? reference) {
    final current = currentMetrics[metricKey];
    final previous = reference?.metrics[metricKey];
    if (current == null || previous == null) return null;
    if (previous == 0) return current == 0 ? 0 : null;
    return ((current - previous) / previous) * 100;
  }

  num? changePoints(String metricKey, ReportGrowthReference? reference) {
    final current = currentMetrics[metricKey];
    final previous = reference?.metrics[metricKey];
    if (current == null || previous == null) return null;
    return current - previous;
  }

  num? projectedValue(String metricKey) {
    final current = currentMetrics[metricKey];
    final previous = lastReport?.metrics[metricKey];
    final previousMonthIndex = _monthIndex(lastReport?.monthId ?? '');
    final currentMonthIndex = _monthIndex(currentMonthId);
    if (current == null ||
        previous == null ||
        previousMonthIndex == null ||
        currentMonthIndex == null) {
      return null;
    }
    final elapsedMonths = currentMonthIndex - previousMonthIndex;
    if (elapsedMonths <= 0) return null;
    final projection = current + ((current - previous) / elapsedMonths) * 12;
    if (metricKey == 'completionRate') return projection.clamp(0, 100);
    return projection < 0 ? 0 : projection;
  }

  List<String> get budgetCurrencies => <String>{
        ...currentBudgetByCurrency.keys,
        ...?lastReport?.budgetByCurrency.keys,
        ...?quarterAgo?.budgetByCurrency.keys,
        ...?yearAgo?.budgetByCurrency.keys,
      }.toList()
        ..sort();

  num currentBudget(String currency) => currentBudgetByCurrency[currency] ?? 0;

  num? budgetChangePercent(String currency, ReportGrowthReference? reference) {
    final previous = reference?.budgetByCurrency[currency];
    if (previous == null) return null;
    final current = currentBudget(currency);
    if (previous == 0) return current == 0 ? 0 : null;
    return ((current - previous) / previous) * 100;
  }

  num? projectedBudget(String currency) {
    final current = currentBudgetByCurrency[currency];
    final previous = lastReport?.budgetByCurrency[currency];
    final previousMonthIndex = _monthIndex(lastReport?.monthId ?? '');
    final currentMonthIndex = _monthIndex(currentMonthId);
    if (current == null ||
        previous == null ||
        previousMonthIndex == null ||
        currentMonthIndex == null) {
      return null;
    }
    final elapsedMonths = currentMonthIndex - previousMonthIndex;
    if (elapsedMonths <= 0) return null;
    final projection = current + ((current - previous) / elapsedMonths) * 12;
    return projection < 0 ? 0 : projection;
  }

  static Map<String, num> _numericMetrics(Map<String, dynamic> source) {
    final result = <String, num>{};
    for (final indicator in indicators) {
      final value = source[indicator.key];
      if (value is num) {
        result[indicator.key] = value;
      } else if (value != null) {
        final parsed = num.tryParse(value.toString());
        if (parsed != null) result[indicator.key] = parsed;
      }
    }
    return result;
  }

  static Map<String, num> _budgetMap(dynamic source) {
    if (source is! Map) return const <String, num>{};
    final result = <String, num>{};
    for (final entry in source.entries) {
      final currency = entry.key.toString().trim().toUpperCase();
      final value = entry.value;
      final amount = value is num ? value : num.tryParse(value.toString());
      if (currency.isNotEmpty && amount != null) {
        result[currency] = amount;
      }
    }
    return result;
  }

  static Map<String, dynamic> _stringMap(dynamic value) {
    if (value is! Map) return const <String, dynamic>{};
    return value.map((key, item) => MapEntry(key.toString(), item));
  }

  static int? _monthIndex(String monthId) {
    final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(monthId);
    if (match == null) return null;
    final year = int.tryParse(match.group(1) ?? '');
    final month = int.tryParse(match.group(2) ?? '');
    if (year == null || month == null || month < 1 || month > 12) return null;
    return year * 12 + month - 1;
  }

  static String _monthId(int monthIndex) {
    final year = monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    return '$year-${month.toString().padLeft(2, '0')}';
  }
}

class ReportGrowthReference {
  const ReportGrowthReference({
    required this.monthId,
    required this.generatedAt,
    required this.metrics,
    required this.budgetByCurrency,
  });

  final String monthId;
  final DateTime generatedAt;
  final Map<String, num> metrics;
  final Map<String, num> budgetByCurrency;

  factory ReportGrowthReference.fromReport(ReportModel report) {
    return ReportGrowthReference(
      monthId: report.monthId.trim().isNotEmpty
          ? report.monthId.trim()
          : report.period.trim(),
      generatedAt: report.createdAt,
      metrics: ReportGrowthAnalysis._numericMetrics(report.metrics),
      budgetByCurrency:
          ReportGrowthAnalysis._budgetMap(report.metrics['budgetByCurrency']),
    );
  }

  static ReportGrowthReference? fromJson(dynamic value) {
    if (value is! Map) return null;
    final json = value.map((key, item) => MapEntry(key.toString(), item));
    final monthId = json['monthId']?.toString() ?? '';
    final rawDate = json['generatedAt']?.toString();
    final generatedAt = DateTime.tryParse(rawDate ?? '');
    if (monthId.isEmpty || generatedAt == null) return null;
    return ReportGrowthReference(
      monthId: monthId,
      generatedAt: generatedAt,
      metrics: ReportGrowthAnalysis._numericMetrics(
        ReportGrowthAnalysis._stringMap(json['metrics']),
      ),
      budgetByCurrency:
          ReportGrowthAnalysis._budgetMap(json['budgetByCurrency']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'monthId': monthId,
        'generatedAt': generatedAt.toIso8601String(),
        'metrics': metrics,
        'budgetByCurrency': budgetByCurrency,
      };
}

class ReportGrowthPoint {
  const ReportGrowthPoint(this.monthId, this.value);

  final String monthId;
  final num value;
}
