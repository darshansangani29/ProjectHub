import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/core/constants/app_enums.dart';
import 'package:project_management_dashboard/data/models/member.dart';
import 'package:project_management_dashboard/data/models/task.dart';
import 'package:project_management_dashboard/features/appraisals/data/appraisal_template_catalog.dart';
import 'package:project_management_dashboard/features/employee_app/data/employee_growth_report_data.dart';
import 'package:project_management_dashboard/features/employee_app/pdf/employee_growth_report_pdf_builder.dart';

void main() {
  const employee = Member(
    uid: 'employee-1',
    displayName: 'Employee One',
    email: 'employee@example.com',
    role: UserRole.employee,
    status: 'active',
    appraisalScore: 82,
    previousAppraisalScore: 74,
  );
  final asOf = DateTime(2026, 12, 7);

  ProjectTask task({
    required String id,
    required List<String> assignees,
    required DateTime completedAt,
    DateTime? createdAt,
    DateTime? dueDate,
  }) =>
      ProjectTask(
        taskId: id,
        companyId: 'company-1',
        projectId: 'project-1',
        teamId: 'team-1',
        title: id,
        description: '',
        status: TaskStatus.completed,
        priority: TaskPriority.medium,
        assignedToIds: assignees,
        createdBy: 'manager-1',
        dueDate: dueDate ?? completedAt.add(const Duration(days: 1)),
        kanbanRank: id,
        completedAt: completedAt,
        createdAt: createdAt,
      );

  test('keeps task metrics scoped to the signed-in employee', () {
    final result = EmployeeGrowthReportData.build(
      employee: employee,
      asOf: asOf,
      tasks: [
        task(
          id: 'mine',
          assignees: const ['employee-1'],
          completedAt: DateTime(2026, 12, 2),
          createdAt: DateTime(2026, 8, 1),
        ),
        task(
          id: 'someone-elses',
          assignees: const ['employee-2'],
          completedAt: DateTime(2026, 12, 3),
        ),
      ],
    );

    expect(result.assignedTasks, hasLength(1));
    expect(result.completedTasks, hasLength(1));
    expect(result.completionRate, 100);
    expect(result.appraisalChange, 8);
    expect(result.yearComparison.currentCount, 1);
  });

  test(
      'compares matching QoQ and YoY periods and leaves zero baselines unpercented',
      () {
    final result = EmployeeGrowthReportData.build(
      employee: employee,
      asOf: asOf,
      tasks: [
        task(
          id: 'this-quarter',
          assignees: const ['employee-1'],
          completedAt: DateTime(2026, 12, 2),
        ),
        task(
          id: 'prior-quarter',
          assignees: const ['employee-1'],
          completedAt: DateTime(2026, 9, 2),
        ),
        task(
          id: 'prior-year',
          assignees: const ['employee-1'],
          completedAt: DateTime(2025, 12, 2),
        ),
      ],
    );

    expect(result.quarterComparison.currentCount, 1);
    expect(result.quarterComparison.previousCount, 1);
    expect(result.quarterComparison.percentChange, 0);
    expect(result.yearComparison.currentCount, 2);
    expect(result.yearComparison.previousCount, 1);
    expect(result.yearComparison.percentChange, 100);

    final noPriorPeriod = EmployeeGrowthReportData.build(
      employee: employee,
      asOf: asOf,
      tasks: [
        task(
          id: 'this-quarter',
          assignees: const ['employee-1'],
          completedAt: DateTime(2026, 12, 2),
        ),
      ],
    );
    expect(noPriorPeriod.quarterComparison.percentChange, isNull);
    expect(noPriorPeriod.yearComparison.percentChange, isNull);
  });

  test('builds an A4 PDF that can span long employee feedback', () async {
    final employeeWithFeedback = employee.copyWith(
      appraisalManagerReview: List<String>.filled(
        120,
        'The employee consistently demonstrates thoughtful ownership and delivery.',
      ).join(' '),
      appraisalCompetencyScores: const <String, int>{
        'code_quality': 88,
        'delivery': 82,
      },
    );
    final report = EmployeeGrowthReportData.build(
      employee: employeeWithFeedback,
      asOf: asOf,
      tasks: const <ProjectTask>[],
    );
    final pdf = await const EmployeeGrowthReportPdfBuilder().build(
      companyName: 'Northwind Projects',
      employee: employeeWithFeedback,
      report: report,
      template: AppraisalTemplateCatalog.forMember(employeeWithFeedback),
      generatedAt: asOf,
    );

    expect(pdf, isNotEmpty);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });
}
