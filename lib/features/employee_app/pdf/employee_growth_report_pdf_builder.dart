import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/constants/app_enums.dart';
import '../../../data/models/member.dart';
import '../../appraisals/data/appraisal_template_catalog.dart';
import '../data/employee_growth_report_data.dart';

class EmployeeGrowthReportPdfBuilder {
  const EmployeeGrowthReportPdfBuilder();

  Future<Uint8List> build({
    required String companyName,
    required Member employee,
    required EmployeeGrowthReportData report,
    required AppraisalTemplate template,
    DateTime? generatedAt,
  }) async {
    final date = generatedAt ?? DateTime.now();
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(38, 42, 38, 42),
        header: (context) => _header(companyName, date),
        footer: _footer,
        build: (context) => <pw.Widget>[
          pw.SizedBox(height: 12),
          pw.Text(
            'Employee Growth Report',
            style: pw.TextStyle(
              color: PdfColors.blue900,
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Personal performance and delivery indicators',
            style:
                const pw.TextStyle(color: PdfColors.blueGrey700, fontSize: 10),
          ),
          pw.SizedBox(height: 18),
          _section('Employee profile'),
          pw.SizedBox(height: 8),
          _profileTable(employee),
          pw.SizedBox(height: 16),
          _section('Performance snapshot'),
          pw.SizedBox(height: 8),
          _metrics(employee, report),
          pw.SizedBox(height: 15),
          _section('QoQ and YoY task comparisons'),
          pw.SizedBox(height: 7),
          _comparisonTable(report),
          pw.SizedBox(height: 15),
          _section('Monthly completion trend'),
          pw.SizedBox(height: 7),
          _completionChart(report),
          pw.SizedBox(height: 15),
          _section('Delivery indicators'),
          pw.SizedBox(height: 7),
          _deliveryTable(report),
          pw.SizedBox(height: 15),
          _section('Growth competencies - ${template.name}'),
          pw.SizedBox(height: 7),
          _competencies(employee, template),
          pw.SizedBox(height: 15),
          _section('Review and development notes'),
          pw.SizedBox(height: 7),
          _feedback(employee),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.circular(5),
              border: pw.Border.all(color: PdfColors.blue100),
            ),
            child: pw.Text(
              'Private report for ${employee.displayName}. QoQ and YoY compare matching periods to date. The next-month task estimate is directional and is not a forecast of promotion, compensation, or employment outcomes.',
              style: const pw.TextStyle(
                color: PdfColors.blueGrey700,
                fontSize: 8,
                lineSpacing: 2,
              ),
            ),
          ),
        ],
      ),
    );
    return document.save();
  }

  pw.Widget _header(String companyName, DateTime generatedAt) {
    final name = companyName.trim().isEmpty ? 'Employee Portal' : companyName;
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.blue100, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Expanded(
            child: pw.Text(
              name,
              maxLines: 1,
              style: pw.TextStyle(
                color: PdfColors.blue900,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            'Generated ${DateFormat('d MMM yyyy').format(generatedAt)}',
            style:
                const pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 8),
          ),
        ],
      ),
    );
  }

  pw.Widget _footer(pw.Context context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 7),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.blue100, width: 1),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              'Confidential - personal performance report',
              style: pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 7),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(
                color: PdfColors.blueGrey600,
                fontSize: 7,
              ),
            ),
          ],
        ),
      );

  pw.Widget _section(String title) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(bottom: 5),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.blue200, width: 1),
          ),
        ),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            color: PdfColors.blue900,
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  pw.Widget _profileTable(Member employee) => pw.Table(
        columnWidths: const <int, pw.TableColumnWidth>{
          0: pw.FlexColumnWidth(1),
          1: pw.FlexColumnWidth(1),
        },
        children: <pw.TableRow>[
          pw.TableRow(
            children: <pw.Widget>[
              _profileCell('Employee', _valueOrDash(employee.displayName)),
              _profileCell('Role', employee.role.label),
            ],
          ),
          pw.TableRow(
            children: <pw.Widget>[
              _profileCell('Job title', employee.effectiveJobTitle),
              _profileCell('Department', employee.effectiveDepartment),
            ],
          ),
          pw.TableRow(
            children: <pw.Widget>[
              _profileCell('Grade', _valueOrDash(employee.grade)),
              _profileCell(
                'Employment level',
                _valueOrDash(employee.employmentLevel),
              ),
            ],
          ),
          pw.TableRow(
            children: <pw.Widget>[
              _profileCell(
                  'Review status', _appraisalStatus(employee.appraisalStatus)),
              _profileCell(
                'Review period',
                _valueOrDash(employee.appraisalPeriod),
              ),
            ],
          ),
        ],
      );

  pw.Widget _profileCell(String label, String value) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        margin: const pw.EdgeInsets.all(2),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey50,
          border: pw.Border.all(color: PdfColors.grey300, width: .5),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Text(
              label,
              style:
                  const pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 7),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                color: PdfColors.blueGrey900,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  pw.Widget _metrics(Member employee, EmployeeGrowthReportData report) {
    final cards = <(String, String, String)>[
      (
        'Appraisal score',
        employee.appraisalScore > 0
            ? '${employee.appraisalScore}%'
            : 'Not rated',
        _scoreChange(report.appraisalChange),
      ),
      (
        'Task completion',
        report.completionRate == null
            ? 'No tasks'
            : '${report.completionRate}%',
        '${report.completedTasks.length} of ${report.assignedTasks.length} tasks',
      ),
      (
        'Quarter to date',
        '${report.quarterComparison.currentCount}',
        _comparisonText(report.quarterComparison),
      ),
      (
        'Year to date',
        '${report.yearComparison.currentCount}',
        _comparisonText(report.yearComparison),
      ),
    ];
    pw.Widget card((String, String, String) item) => pw.Container(
          constraints: const pw.BoxConstraints(minHeight: 55),
          margin: const pw.EdgeInsets.all(3),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: PdfColors.blue50,
            border: pw.Border.all(color: PdfColors.blue100),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                item.$1,
                style: const pw.TextStyle(
                    color: PdfColors.blueGrey600, fontSize: 7),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                item.$2,
                style: pw.TextStyle(
                  color: PdfColors.blue900,
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                item.$3,
                style: const pw.TextStyle(
                    color: PdfColors.blueGrey700, fontSize: 7),
              ),
            ],
          ),
        );
    return pw.Table(
      columnWidths: const <int, pw.TableColumnWidth>{
        0: pw.FlexColumnWidth(1),
        1: pw.FlexColumnWidth(1),
      },
      children: <pw.TableRow>[
        pw.TableRow(children: <pw.Widget>[card(cards[0]), card(cards[1])]),
        pw.TableRow(children: <pw.Widget>[card(cards[2]), card(cards[3])]),
      ],
    );
  }

  pw.Widget _comparisonTable(EmployeeGrowthReportData report) {
    return _table(
      const <String>['Period', 'Current', 'Comparable prior', 'Change'],
      <List<String>>[
        <String>[
          'QoQ to date',
          '${report.quarterComparison.currentCount}',
          '${report.quarterComparison.previousCount}',
          _comparisonText(report.quarterComparison),
        ],
        <String>[
          'YoY to date',
          '${report.yearComparison.currentCount}',
          '${report.yearComparison.previousCount}',
          _comparisonText(report.yearComparison),
        ],
      ],
    );
  }

  pw.Widget _table(List<String> headers, List<List<String>> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: .5),
      columnWidths: <int, pw.TableColumnWidth>{
        for (var index = 0; index < headers.length; index++)
          index: pw.FlexColumnWidth(index == 0 ? 1.4 : 1),
      },
      children: <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.blue50),
          children: headers
              .map((value) => _tableCell(value, isHeader: true))
              .toList(),
        ),
        ...rows.map(
          (row) => pw.TableRow(
            children: row.map((value) => _tableCell(value)).toList(),
          ),
        ),
      ],
    );
  }

  pw.Widget _tableCell(String value, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      child: pw.Text(
        value,
        style: pw.TextStyle(
          color: isHeader ? PdfColors.blue900 : PdfColors.blueGrey800,
          fontSize: isHeader ? 7 : 8,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  pw.Widget _completionChart(EmployeeGrowthReportData report) {
    final months = report.monthlyCompletions;
    final maximum = months.fold<int>(
      1,
      (current, month) =>
          month.completedCount > current ? month.completedCount : current,
    );
    if (months.every((month) => month.completedCount == 0)) {
      return pw.Text(
        'No dated task completions are available for this trend.',
        style: const pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 8),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        if (report.nextMonthEstimate != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(
              'Next month planning estimate: ${report.nextMonthEstimate} completed tasks',
              style: pw.TextStyle(
                color: PdfColors.teal800,
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        pw.Container(
          height: 96,
          padding: const pw.EdgeInsets.fromLTRB(5, 5, 5, 0),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300, width: .5),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: months.map((month) {
              final barHeight = math.max(
                2.0,
                month.completedCount * 52 / maximum,
              );
              return pw.Expanded(
                child: pw.Column(
                  children: <pw.Widget>[
                    pw.SizedBox(
                      height: 12,
                      child: pw.Center(
                        child: pw.Text(
                          '${month.completedCount}',
                          style: const pw.TextStyle(
                            color: PdfColors.blueGrey600,
                            fontSize: 6,
                          ),
                        ),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Align(
                        alignment: pw.Alignment.bottomCenter,
                        child: pw.Container(
                          width: 11,
                          height: barHeight,
                          decoration: pw.BoxDecoration(
                            color: PdfColors.blue600,
                            borderRadius: pw.BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      DateFormat.MMM()
                          .format(DateTime(month.year, month.month)),
                      style: const pw.TextStyle(
                        color: PdfColors.blueGrey600,
                        fontSize: 5.5,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(growable: false),
          ),
        ),
      ],
    );
  }

  pw.Widget _deliveryTable(EmployeeGrowthReportData report) => _table(
        const <String>['Indicator', 'Value'],
        <List<String>>[
          <String>['Active tasks', '${report.activeTaskCount}'],
          <String>['Overdue tasks', '${report.overdueTaskCount}'],
          <String>[
            'On-time completion',
            report.onTimeCompletionRate == null
                ? 'Not available'
                : '${report.onTimeCompletionRate}%',
          ],
          <String>[
            'Logged / estimated hours',
            '${report.loggedHours.toStringAsFixed(1)} / ${report.estimatedHours.toStringAsFixed(1)} h',
          ],
        ],
      );

  pw.Widget _competencies(
    Member employee,
    AppraisalTemplate template,
  ) {
    final scored = template.competencies
        .where((competency) =>
            employee.appraisalCompetencyScores.containsKey(competency.id))
        .toList(growable: false);
    if (scored.isEmpty) {
      return pw.Text(
        'Competency ratings will appear after an appraisal is completed.',
        style: const pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 8),
      );
    }
    return pw.Column(
      children: scored.map((competency) {
        final score = employee.appraisalCompetencyScores[competency.id] ?? 0;
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(
            children: <pw.Widget>[
              pw.SizedBox(
                width: 145,
                child: pw.Text(
                  competency.label,
                  style: const pw.TextStyle(
                    color: PdfColors.blueGrey800,
                    fontSize: 8,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Container(
                  height: 7,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Row(
                    children: <pw.Widget>[
                      if (score > 0)
                        pw.Expanded(
                          flex: score.clamp(1, 100),
                          child: pw.Container(
                            decoration: pw.BoxDecoration(
                              color: PdfColors.blue600,
                              borderRadius: pw.BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      if (score < 100)
                        pw.Expanded(
                          flex: (100 - score).clamp(1, 100),
                          child: pw.SizedBox(),
                        ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.SizedBox(
                width: 28,
                child: pw.Text(
                  '$score%',
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    color: PdfColors.blue900,
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }

  pw.Widget _feedback(Member employee) {
    final entries = <(String, String)>[
      ('Manager feedback', employee.appraisalManagerReview),
      ('Peer feedback', employee.appraisalPeerReview),
      ('Self-review', employee.appraisalSelfReview),
      ('Appraisal notes', employee.appraisalNotes),
    ].where((entry) => entry.$2.trim().isNotEmpty).toList(growable: false);
    if (entries.isEmpty) {
      return pw.Text(
        'No review notes have been saved yet.',
        style: const pw.TextStyle(color: PdfColors.blueGrey600, fontSize: 8),
      );
    }
    final children = <pw.Widget>[];
    for (final entry in entries) {
      children
        ..add(
          pw.Text(
            entry.$1,
            style: pw.TextStyle(
              color: PdfColors.blue900,
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        )
        ..add(pw.SizedBox(height: 3));
      for (final paragraph in _splitFeedback(entry.$2)) {
        children
          ..add(
            pw.Text(
              paragraph,
              style: const pw.TextStyle(
                color: PdfColors.blueGrey800,
                fontSize: 8,
                lineSpacing: 2,
              ),
            ),
          )
          ..add(pw.SizedBox(height: 2));
      }
      children.add(pw.SizedBox(height: 6));
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: children,
    );
  }

  List<String> _splitFeedback(String text) {
    final chunks = <String>[];
    var start = 0;
    final trimmed = text.trim();
    while (start < trimmed.length) {
      var end = math.min(start + 500, trimmed.length);
      if (end < trimmed.length) {
        final whitespace = trimmed.lastIndexOf(RegExp(r'\s'), end);
        if (whitespace > start) end = whitespace;
      }
      chunks.add(trimmed.substring(start, end).trim());
      start = end;
      while (start < trimmed.length && trimmed[start].trim().isEmpty) {
        start++;
      }
    }
    return chunks;
  }

  String _comparisonText(EmployeeReportPeriodComparison comparison) {
    final change = comparison.percentChange;
    final prefix = comparison.difference >= 0 ? '+' : '';
    final delta = change == null
        ? '$prefix${comparison.difference} tasks'
        : '$prefix${change.toStringAsFixed(1)}%';
    return '$delta vs prior period';
  }

  String _scoreChange(int? change) {
    if (change == null) return 'Previous score unavailable';
    return '${change >= 0 ? '+' : ''}$change points vs previous review';
  }

  String _appraisalStatus(String status) => switch (status) {
        'promotionReady' => 'Promotion ready',
        'improvementPlan' => 'Improvement plan',
        'reviewed' => 'Reviewed',
        'underReview' => 'Under review',
        _ => 'Not reviewed',
      };

  String _valueOrDash(String value) =>
      value.trim().isEmpty ? 'Not available' : value.trim();
}
