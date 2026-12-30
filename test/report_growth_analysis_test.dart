import 'package:project_management_dashboard/core/constants/app_enums.dart';
import 'package:project_management_dashboard/data/models/member.dart';
import 'package:project_management_dashboard/data/models/project.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/data/models/report.dart';
import 'package:project_management_dashboard/data/models/task.dart';
import 'package:project_management_dashboard/features/reports/data/report_growth_analysis.dart';
import 'package:project_management_dashboard/features/reports/html/dynamic_report_html_builder.dart';
import 'package:project_management_dashboard/features/reports/pdf/dynamic_report_pdf_builder.dart';

void main() {
  ReportModel report(String monthId, Map<String, dynamic> metrics) =>
      ReportModel(
        reportId: monthId,
        reportType: 'Monthly Company Report',
        period: monthId,
        status: 'generated',
        createdAt: DateTime.parse('$monthId-28T10:00:00'),
        monthId: monthId,
        metrics: metrics,
      );

  test('matches last report, quarter and year baselines within report scope',
      () {
    final analysis = ReportGrowthAnalysis.fromReports(
      monthId: '2025-07',
      projectId: null,
      currentMetrics: const <String, dynamic>{
        'projectCount': 12,
        'completionRate': 65,
        'budgetByCurrency': <String, num>{'INR': 120000},
      },
      reports: <ReportModel>[
        report('2025-06', const <String, dynamic>{
          'projectCount': 10,
          'completionRate': 60,
          'budgetByCurrency': <String, num>{'INR': 100000},
        }),
        report('2025-04',
            const <String, dynamic>{'projectCount': 9, 'completionRate': 55}),
        report('2024-07',
            const <String, dynamic>{'projectCount': 6, 'completionRate': 45}),
        report('2025-06', const <String, dynamic>{
          'projectCount': 100,
          'completionRate': 100
        }).copyWith(projectId: 'other'),
      ],
    );

    expect(analysis.lastReport?.monthId, '2025-06');
    expect(analysis.quarterAgo?.monthId, '2025-04');
    expect(analysis.yearAgo?.monthId, '2024-07');
    expect(analysis.changePercent('projectCount', analysis.lastReport), 20);
    expect(analysis.changePoints('completionRate', analysis.quarterAgo), 10);
    expect(analysis.projectedValue('projectCount'), 36);
    expect(analysis.currentBudgetByCurrency['INR'], 120000);
    expect(analysis.budgetChangePercent('INR', analysis.lastReport), 20);
    expect(analysis.projectedBudget('INR'), 360000);
  });

  test('does not fabricate missing comparisons or divide by a zero baseline',
      () {
    final analysis = ReportGrowthAnalysis.fromReports(
      monthId: '2025-07',
      projectId: null,
      currentMetrics: const <String, dynamic>{'projectCount': 3},
      reports: <ReportModel>[
        report('2025-06', const <String, dynamic>{'projectCount': 0}),
      ],
    );

    expect(analysis.quarterAgo, isNull);
    expect(analysis.yearAgo, isNull);
    expect(analysis.changePercent('projectCount', analysis.lastReport), isNull);
    expect(analysis.projectedValue('projectCount'), 39);
  });

  test('company report includes branded growth comparisons and renders PDF',
      () async {
    final previous = report('2025-06', const <String, dynamic>{
      'projectCount': 10,
      'completionRate': 60,
      'budgetByCurrency': <String, num>{'INR': 100000},
    });
    final growth = ReportGrowthAnalysis.fromReports(
      monthId: '2025-07',
      projectId: null,
      currentMetrics: const <String, dynamic>{
        'projectCount': 12,
        'activeProjectCount': 8,
        'taskCount': 50,
        'tasksCompleted': 35,
        'tasksOverdue': 2,
        'memberCount': 20,
        'completionRate': 70,
        'budgetByCurrency': <String, num>{'INR': 120000},
      },
      reports: <ReportModel>[previous],
    );
    final current = ReportModel(
      reportId: 'current',
      reportType: 'Monthly Company Report',
      period: '2025-07',
      status: 'generated',
      createdAt: DateTime.parse('2025-07-28T10:00:00'),
      monthId: '2025-07',
      metrics: <String, dynamic>{
        'companyName': 'Northwind Projects',
        'growthAnalysis': growth.toJson(),
      },
    );
    final project = Project(
      projectId: 'project-1',
      companyId: 'company-1',
      name: 'Enterprise Platform Modernization',
      description: '',
      status: ProjectStatus.active,
      priority: TaskPriority.high,
      startDate: DateTime(2025, 6, 1),
      dueDate: DateTime(2025, 9, 1),
      progress: 35,
      totalTasks: 1,
      completedTasks: 0,
      managerIds: const <String>[],
      teamIds: const <String>[],
      budget: 120000,
      currency: 'INR',
    );
    final task = ProjectTask(
      taskId: 'task-1',
      companyId: 'company-1',
      projectId: project.projectId,
      teamId: 'team-1',
      title: 'Complete enterprise customer migration and acceptance review',
      description: '',
      status: TaskStatus.todo,
      priority: TaskPriority.critical,
      assignedToIds: const <String>['member-1'],
      createdBy: 'manager-1',
      dueDate: DateTime(2025, 7, 10),
      baselineDueDate: DateTime(2025, 7, 5),
      kanbanRank: 'a1',
      riskLevel: 'high',
    );
    const member = Member(
      uid: 'member-1',
      displayName: 'Alexandria Morgan-Rodriguez',
      email: 'alex@example.com',
      role: UserRole.developer,
      status: 'active',
      capacityHoursPerWeek: 40,
    );
    final html = const DynamicReportHtmlBuilder().build(
      report: current,
      projects: <Project>[project],
      tasks: <ProjectTask>[task],
      members: const <Member>[member],
    );

    expect(html.split('class="report-page').length - 1, 10);
    expect(html, contains('Northwind Projects'));
    expect(html, contains('Company Growth'));
    expect(html, contains('20.0%'));
    expect(html, contains('Budget allocation (INR)'));
    expect(html, contains('INR 120000'));
    expect(html, contains('Project portfolio'));
    expect(html, contains('.page-10 .report-table td'));
    expect(html, contains('schedule-insight-table'));
    expect(html, contains('risk-insight-table'));

    final pdf = await const DynamicReportPdfBuilder().build(
      report: current,
      projects: <Project>[project],
      tasks: <ProjectTask>[task],
      members: const <Member>[member],
    );
    expect(pdf, isNotEmpty);
  });
}
