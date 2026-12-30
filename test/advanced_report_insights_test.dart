import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/core/constants/app_enums.dart';
import 'package:project_management_dashboard/data/models/member.dart';
import 'package:project_management_dashboard/data/models/project.dart';
import 'package:project_management_dashboard/data/models/task.dart';
import 'package:project_management_dashboard/features/reports/data/advanced_report_insights.dart';

void main() {
  final asOf = DateTime(2025, 1, 10);

  Project project(String id, num budget, String currency) => Project(
        projectId: id,
        companyId: 'company',
        name: id,
        description: '',
        status: ProjectStatus.active,
        priority: TaskPriority.medium,
        startDate: DateTime(2025, 1, 1),
        dueDate: DateTime(2025, 3, 1),
        progress: 10,
        totalTasks: 2,
        completedTasks: 0,
        managerIds: const [],
        teamIds: const [],
        budget: budget,
        currency: currency,
      );

  ProjectTask task({
    required String id,
    required DateTime dueDate,
    required String assignedTo,
    DateTime? baselineDueDate,
    String riskLevel = 'normal',
    TaskPriority priority = TaskPriority.low,
  }) =>
      ProjectTask(
        taskId: id,
        companyId: 'company',
        projectId: 'p1',
        teamId: '',
        title: id,
        description: '',
        status: TaskStatus.todo,
        priority: priority,
        assignedToIds: assignedTo.isEmpty ? const [] : <String>[assignedTo],
        createdBy: 'manager',
        dueDate: dueDate,
        kanbanRank: '',
        baselineDueDate: baselineDueDate,
        riskLevel: riskLevel,
      );

  test('summarizes currencies, baseline variance, risks, and team capacity',
      () {
    final insights = AdvancedReportInsights.from(
      projects: <Project>[
        project('p1', 1000, 'inr'),
        project('p2', 2500, 'INR'),
        project('p3', 200, 'USD'),
      ],
      tasks: <ProjectTask>[
        task(
          id: 'on-track',
          dueDate: DateTime(2025, 1, 25),
          baselineDueDate: DateTime(2025, 1, 20),
          assignedTo: 'm1',
        ),
        task(
          id: 'late-risk',
          dueDate: DateTime(2025, 1, 1),
          baselineDueDate: DateTime(2025, 1, 5),
          assignedTo: 'm2',
          riskLevel: 'high',
          priority: TaskPriority.high,
        ),
        task(
          id: 'unassigned',
          dueDate: DateTime(2025, 1, 30),
          assignedTo: '',
        ),
      ],
      members: const <Member>[
        Member(
          uid: 'm1',
          displayName: 'Alex',
          email: '',
          role: UserRole.employee,
          status: 'active',
          capacityHoursPerWeek: 40,
        ),
        Member(
          uid: 'm2',
          displayName: 'Bea',
          email: '',
          role: UserRole.employee,
          status: 'active',
          capacityHoursPerWeek: 20,
          available: false,
        ),
      ],
      asOf: asOf,
    );

    expect(
      insights.budgetsByCurrency
          .map((budget) => (budget.currency, budget.totalBudget))
          .toList(),
      <(String, num)>[('INR', 3500), ('USD', 200)],
    );
    expect(insights.baselineTaskCount, 2);
    expect(insights.delayedBaselineTaskCount, 1);
    expect(insights.scheduleVariance.first.varianceDays, 5);
    expect(insights.risks.single.severity, 'High');
    expect(insights.risks.single.reasons, contains('Overdue'));
    expect(insights.teamCapacityHoursPerWeek, 60);
    expect(insights.availableCapacityHoursPerWeek, 40);
    expect(insights.unassignedOpenTaskCount, 1);
  });
}
