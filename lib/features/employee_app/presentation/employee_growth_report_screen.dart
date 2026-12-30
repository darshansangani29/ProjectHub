import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../data/models/member.dart';
import '../../appraisals/data/appraisal_template_catalog.dart';
import '../../reports/presentation/pdf_preview_screen.dart';
import '../data/employee_growth_report_data.dart';
import '../pdf/employee_growth_report_pdf_builder.dart';

const Color _reportBackground = Color(0xFFF4F7FC);
const Color _reportInk = Color(0xFF0F172A);
const Color _reportMuted = Color(0xFF64748B);
const Color _reportBorder = Color(0xFFE2E8F0);

class EmployeeGrowthReportScreen extends ConsumerWidget {
  const EmployeeGrowthReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final employee = state.currentMember;
    if (employee.role == UserRole.clientViewer) {
      return const ColoredBox(
        color: _reportBackground,
        child: Center(
          child: Text(
            'Growth reports are not available for client accounts.',
            style: TextStyle(color: _reportMuted, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    final report = EmployeeGrowthReportData.build(
      employee: employee,
      tasks: state.tasks,
    );
    final template = AppraisalTemplateCatalog.forMember(employee);
    final asOf = DateFormat('d MMM yyyy').format(DateTime.now());

    return ColoredBox(
      color: _reportBackground,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth < 600 ? 16.0 : 28.0;
          final width = constraints.maxWidth - padding * 2;
          final metricWidth = width < 480
              ? width
              : width < 900
                  ? (width - 14) / 2
                  : (width - 42) / 4;

          return ListView(
            padding: EdgeInsets.all(padding),
            children: [
              _ReportHeader(
                companyName: state.company.name,
                asOf: asOf,
                onExport: () => _openA4Preview(
                  context: context,
                  companyName: state.company.name,
                  employee: employee,
                  report: report,
                  template: template,
                ),
              ),
              const SizedBox(height: 18),
              _EmployeeIdentityCard(
                employee: employee,
                appraisalStatus: _appraisalStatus(employee.appraisalStatus),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: metricWidth,
                    child: _ReportMetricCard(
                      label: 'Appraisal score',
                      value: employee.appraisalScore > 0
                          ? '${employee.appraisalScore}%'
                          : 'Not rated',
                      caption: _scoreCaption(report.appraisalChange),
                      icon: Icons.workspace_premium_outlined,
                      color: const Color(0xFF7C3AED),
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _ReportMetricCard(
                      label: 'Task completion',
                      value: report.completionRate == null
                          ? 'No tasks'
                          : '${report.completionRate}%',
                      caption:
                          '${report.completedTasks.length} of ${report.assignedTasks.length} assigned tasks complete',
                      icon: Icons.task_alt_rounded,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _ReportMetricCard(
                      label: 'Quarter-to-date',
                      value: '${report.quarterComparison.currentCount}',
                      caption: _comparisonCaption(
                        report.quarterComparison,
                        'completed tasks vs prior-quarter period',
                      ),
                      icon: Icons.calendar_view_month_rounded,
                      color: const Color(0xFF0F766E),
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _ReportMetricCard(
                      label: 'Year-to-date',
                      value: '${report.yearComparison.currentCount}',
                      caption: _comparisonCaption(
                        report.yearComparison,
                        'completed tasks vs prior-year period',
                      ),
                      icon: Icons.trending_up_rounded,
                      color: const Color(0xFFEA580C),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _CompletionTrendCard(
                months: report.monthlyCompletions,
                nextMonthEstimate: report.nextMonthEstimate,
              ),
              const SizedBox(height: 16),
              _DeliverySummaryCard(report: report),
              const SizedBox(height: 16),
              _CompetencyCard(employee: employee, template: template),
              const SizedBox(height: 16),
              _ReviewFeedbackCard(employee: employee),
              const SizedBox(height: 14),
              const _DataScopeNotice(),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _openA4Preview({
  required BuildContext context,
  required String companyName,
  required Member employee,
  required EmployeeGrowthReportData report,
  required AppraisalTemplate template,
}) async {
  final bytes = await const EmployeeGrowthReportPdfBuilder().build(
    companyName: companyName,
    employee: employee,
    report: report,
    template: template,
  );
  if (!context.mounted) return;
  final title = 'Employee Growth Report - ${employee.displayName}';
  if (kIsWeb) {
    final opened = await Printing.layoutPdf(
      name: _safePdfFileName(title),
      format: PdfPageFormat.a4,
      onLayout: (_) async => bytes,
    );
    if (!context.mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The print preview could not be opened.')),
      );
    }
    return;
  }
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) => PdfPreviewScreen(title: title, pdfBytes: bytes),
    ),
  );
}

String _safePdfFileName(String title) {
  final clean = title.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
  return '${clean.isEmpty ? 'employee_growth_report' : clean}.pdf';
}

class _ReportHeader extends StatefulWidget {
  const _ReportHeader({
    required this.companyName,
    required this.asOf,
    required this.onExport,
  });

  final String companyName;
  final String asOf;
  final Future<void> Function() onExport;

  @override
  State<_ReportHeader> createState() => _ReportHeaderState();
}

class _ReportHeaderState extends State<_ReportHeader> {
  bool _exporting = false;

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await widget.onExport();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF generation failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.companyName.trim().isEmpty
              ? 'Employee Portal'
              : widget.companyName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _reportMuted,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Your growth report',
          style: TextStyle(
            color: _reportInk,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Personal performance and delivery indicators · Updated ${widget.asOf}',
          style: const TextStyle(color: _reportMuted, fontSize: 13),
        ),
      ],
    );
    final pdfButton = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF1D4ED8),
        foregroundColor: Colors.white,
        minimumSize: const Size(176, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
      onPressed: _exporting ? null : _export,
      icon: _exporting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.picture_as_pdf_rounded),
      label: Text(
        _exporting
            ? 'Preparing PDF…'
            : kIsWeb
                ? 'Print / Save PDF'
                : 'Preview PDF',
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        final identity = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFDBEAFE),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.insights_rounded,
                color: Color(0xFF1D4ED8),
                size: 25,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: titleBlock),
          ],
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              identity,
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: pdfButton),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: identity),
            const SizedBox(width: 16),
            pdfButton,
          ],
        );
      },
    );
  }
}

class _EmployeeIdentityCard extends StatelessWidget {
  const _EmployeeIdentityCard({
    required this.employee,
    required this.appraisalStatus,
  });

  final Member employee;
  final String appraisalStatus;

  @override
  Widget build(BuildContext context) => _ReportPanel(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final identityWidth =
                constraints.maxWidth < 340 ? constraints.maxWidth : 340.0;
            return Wrap(
              spacing: 24,
              runSpacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: identityWidth,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFDBEAFE),
                        child: Text(
                          employee.displayName.trim().isEmpty
                              ? 'E'
                              : employee.displayName.trim()[0].toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF1D4ED8),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee.displayName.trim().isEmpty
                                  ? 'Employee'
                                  : employee.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _reportInk,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${employee.effectiveJobTitle} · ${employee.effectiveDepartment}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _reportMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _IdentityValue(
                    label: 'Grade', value: _valueOrDash(employee.grade)),
                _IdentityValue(
                  label: 'Employment level',
                  value: _valueOrDash(employee.employmentLevel),
                ),
                _IdentityValue(label: 'Review status', value: appraisalStatus),
                if (employee.appraisalPeriod.trim().isNotEmpty)
                  _IdentityValue(
                      label: 'Review period', value: employee.appraisalPeriod),
              ],
            );
          },
        ),
      );
}

class _IdentityValue extends StatelessWidget {
  const _IdentityValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(color: _reportMuted, fontSize: 11)),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _reportInk,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _ReportMetricCard extends StatelessWidget {
  const _ReportMetricCard({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 146),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: _reportBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: _reportMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              value,
              style: const TextStyle(
                color: _reportInk,
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _reportMuted, fontSize: 11.5),
            ),
          ],
        ),
      );
}

class _CompletionTrendCard extends StatelessWidget {
  const _CompletionTrendCard({
    required this.months,
    required this.nextMonthEstimate,
  });

  final List<EmployeeReportMonth> months;
  final int? nextMonthEstimate;

  @override
  Widget build(BuildContext context) => _ReportPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const _PanelHeading(
                  title: 'Monthly delivery trend',
                  subtitle:
                      'Completed tasks by completion date, last 12 months',
                ),
                if (nextMonthEstimate != null)
                  _ProjectionBadge(value: nextMonthEstimate!),
              ],
            ),
            const SizedBox(height: 16),
            if (months.every((month) => month.completedCount == 0))
              const _EmptyReportMessage(
                message:
                    'No dated task completions are available yet to draw a trend.',
              )
            else ...[
              SizedBox(
                height: 170,
                width: double.infinity,
                child: CustomPaint(
                  painter: _CompletionTrendPainter(
                    values: months
                        .map((month) => month.completedCount.toDouble())
                        .toList(),
                    color: const Color(0xFF2563EB),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  for (final month in months)
                    Expanded(
                      child: Text(
                        DateFormat.MMM()
                            .format(DateTime(month.year, month.month)),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _reportMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (nextMonthEstimate != null) ...[
              const SizedBox(height: 12),
              const Text(
                'Projection uses the recent three-month completion trend; it is a planning estimate, not a career or promotion forecast.',
                style: TextStyle(color: _reportMuted, fontSize: 11),
              ),
            ],
          ],
        ),
      );
}

class _ProjectionBadge extends StatelessWidget {
  const _ProjectionBadge({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: Text(
          'Next month est.  $value tasks',
          style: const TextStyle(
            color: Color(0xFF047857),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

class _CompletionTrendPainter extends CustomPainter {
  const _CompletionTrendPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const horizontalInset = 12.0;
    const verticalInset = 12.0;
    final chartWidth = size.width - horizontalInset * 2;
    final chartHeight = size.height - verticalInset * 2;
    final maximum = values.fold<double>(
        1, (current, value) => value > current ? value : current);
    final gridPaint = Paint()
      ..color = _reportBorder
      ..strokeWidth = 1;
    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (var row = 0; row < 4; row++) {
      final y = verticalInset + chartHeight * row / 3;
      canvas.drawLine(
        Offset(horizontalInset, y),
        Offset(size.width - horizontalInset, y),
        gridPaint,
      );
    }

    final points = <Offset>[];
    for (var index = 0; index < values.length; index++) {
      final x = horizontalInset +
          chartWidth * index / (values.length > 1 ? values.length - 1 : 1);
      final y = verticalInset + chartHeight * (1 - values[index] / maximum);
      points.add(Offset(x, y));
    }
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, linePaint);
    }
    for (final point in points) {
      canvas.drawCircle(point, 3.5, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CompletionTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _DeliverySummaryCard extends StatelessWidget {
  const _DeliverySummaryCard({required this.report});

  final EmployeeGrowthReportData report;

  @override
  Widget build(BuildContext context) => _ReportPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _PanelHeading(
              title: 'Delivery indicators',
              subtitle: 'Your assigned work and recorded effort',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 24,
              runSpacing: 14,
              children: [
                _DeliveryValue(
                  label: 'Active tasks',
                  value: '${report.activeTaskCount}',
                  color: const Color(0xFF2563EB),
                ),
                _DeliveryValue(
                  label: 'Overdue tasks',
                  value: '${report.overdueTaskCount}',
                  color: report.overdueTaskCount > 0
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF16A34A),
                ),
                _DeliveryValue(
                  label: 'On-time completion',
                  value: report.onTimeCompletionRate == null
                      ? 'Not available'
                      : '${report.onTimeCompletionRate}%',
                  color: const Color(0xFF0F766E),
                ),
                _DeliveryValue(
                  label: 'Logged / estimated hours',
                  value:
                      '${report.loggedHours.toStringAsFixed(1)} / ${report.estimatedHours.toStringAsFixed(1)} h',
                  color: const Color(0xFF7C3AED),
                ),
              ],
            ),
          ],
        ),
      );
}

class _DeliveryValue extends StatelessWidget {
  const _DeliveryValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(color: _reportMuted, fontSize: 11)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}

class _CompetencyCard extends StatelessWidget {
  const _CompetencyCard({required this.employee, required this.template});

  final Member employee;
  final AppraisalTemplate template;

  @override
  Widget build(BuildContext context) {
    final scores = employee.appraisalCompetencyScores;
    final competencies = template.competencies
        .where((competency) => scores.containsKey(competency.id))
        .toList();

    return _ReportPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PanelHeading(
            title: 'Growth competencies',
            subtitle: template.name,
          ),
          const SizedBox(height: 14),
          if (competencies.isEmpty)
            const _EmptyReportMessage(
              message:
                  'Competency ratings will appear after your appraisal is completed.',
            )
          else
            for (final competency in competencies)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        competency.label,
                        style: const TextStyle(
                          color: _reportInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (scores[competency.id] ?? 0) / 100,
                          minHeight: 8,
                          color: const Color(0xFF2563EB),
                          backgroundColor: const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 38,
                      child: Text(
                        '${scores[competency.id]}%',
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: _reportInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _ReviewFeedbackCard extends StatelessWidget {
  const _ReviewFeedbackCard({required this.employee});

  final Member employee;

  @override
  Widget build(BuildContext context) {
    final feedback = <(String, String)>[
      ('Manager feedback', employee.appraisalManagerReview),
      ('Peer feedback', employee.appraisalPeerReview),
      ('Your self-review', employee.appraisalSelfReview),
      ('Appraisal notes', employee.appraisalNotes),
    ].where((item) => item.$2.trim().isNotEmpty).toList();

    return _ReportPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeading(
            title: 'Review & development notes',
            subtitle: 'Feedback saved to your appraisal record',
          ),
          const SizedBox(height: 14),
          if (feedback.isEmpty)
            const _EmptyReportMessage(
              message: 'No review feedback has been saved yet.',
            )
          else
            for (final item in feedback)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.$1,
                      style: const TextStyle(
                        color: _reportInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.$2,
                      style: const TextStyle(
                        color: _reportMuted,
                        height: 1.4,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _reportInk,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(subtitle,
              style: const TextStyle(color: _reportMuted, fontSize: 11)),
        ],
      );
}

class _ReportPanel extends StatelessWidget {
  const _ReportPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _reportBorder),
        ),
        child: child,
      );
}

class _EmptyReportMessage extends StatelessWidget {
  const _EmptyReportMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(
          message,
          style: const TextStyle(color: _reportMuted, fontSize: 12),
        ),
      );
}

class _DataScopeNotice extends StatelessWidget {
  const _DataScopeNotice();

  @override
  Widget build(BuildContext context) => const Text(
        'This private report uses only your assigned tasks and your own appraisal fields. QoQ and YoY counts compare matching periods to date. Trend estimates are directional and are not forecasts of promotion, compensation, or employment outcomes.',
        style: TextStyle(color: _reportMuted, height: 1.4, fontSize: 11),
      );
}

String _scoreCaption(int? change) {
  if (change == null) return 'Previous appraisal score not available';
  return '${change >= 0 ? '+' : ''}$change points vs previous appraisal';
}

String _comparisonCaption(
  EmployeeReportPeriodComparison comparison,
  String label,
) {
  final difference = comparison.difference;
  final change = comparison.percentChange;
  final changeText = change == null
      ? '${difference >= 0 ? '+' : ''}$difference tasks'
      : '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}%';
  return '$changeText $label';
}

String _appraisalStatus(String status) => switch (status) {
      'promotionReady' => 'Promotion ready',
      'improvementPlan' => 'Improvement plan',
      'reviewed' => 'Reviewed',
      'underReview' => 'Under review',
      _ => 'Not reviewed',
    };

String _valueOrDash(String value) => value.trim().isEmpty ? '—' : value.trim();
