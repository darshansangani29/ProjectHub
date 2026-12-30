import '../../../data/models/member.dart';
import '../../../data/models/project.dart';
import '../../../data/models/task.dart';

class AdvancedReportInsights {
  const AdvancedReportInsights({
    required this.budgetsByCurrency,
    required this.scheduleVariance,
    required this.risks,
    required this.memberWorkloads,
    required this.baselineTaskCount,
    required this.delayedBaselineTaskCount,
    required this.openTaskCount,
    required this.unassignedOpenTaskCount,
    required this.teamCapacityHoursPerWeek,
    required this.availableCapacityHoursPerWeek,
    required this.availableMemberCount,
  });

  factory AdvancedReportInsights.from({
    required List<Project> projects,
    required List<ProjectTask> tasks,
    required List<Member> members,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final projectNames = <String, String>{
      for (final project in projects) project.projectId: project.name,
    };
    final memberNames = <String, String>{
      for (final member in members) member.uid: member.displayName,
    };
    final budgetTotals = <String, num>{};
    final budgetProjectCounts = <String, int>{};
    for (final project in projects) {
      if (project.budget <= 0) continue;
      final currency = project.currency.trim().toUpperCase();
      if (currency.isEmpty) continue;
      budgetTotals[currency] = (budgetTotals[currency] ?? 0) + project.budget;
      budgetProjectCounts[currency] = (budgetProjectCounts[currency] ?? 0) + 1;
    }

    final scheduleVariance =
        tasks.where((task) => task.baselineDueDate != null).map((task) {
      final baselineDue = task.baselineDueDate!;
      final comparisonDate = task.completedAt ?? task.dueDate;
      return ScheduleVarianceInsight(
        taskTitle: task.title,
        projectName: projectNames[task.projectId] ?? 'Project',
        baselineDueDate: baselineDue,
        comparisonDate: comparisonDate,
        comparisonBasis:
            task.completedAt == null ? 'Current target' : 'Completed',
        varianceDays: comparisonDate.difference(baselineDue).inDays,
      );
    }).toList()
          ..sort((a, b) => b.varianceDays.compareTo(a.varianceDays));

    final risks = <ReportRiskInsight>[];
    for (final task in tasks) {
      if (task.isCompleted) continue;
      final reasons = <String>[];
      final priority = task.priority.name.toLowerCase();
      final riskLevel = task.riskLevel.trim().toLowerCase();
      final overdue = task.dueDate.isBefore(now);
      if (overdue) reasons.add('Overdue');
      if (priority == 'critical') reasons.add('Critical priority');
      if (priority == 'high') reasons.add('High priority');
      if (riskLevel == 'critical' || riskLevel == 'severe') {
        reasons.add('Critical risk level');
      } else if (riskLevel == 'high') {
        reasons.add('High risk level');
      } else if (riskLevel == 'medium') {
        reasons.add('Medium risk level');
      }
      if (reasons.isEmpty) continue;

      final highSeverity = overdue ||
          priority == 'critical' ||
          riskLevel == 'critical' ||
          riskLevel == 'severe';
      risks.add(
        ReportRiskInsight(
          severity: highSeverity ? 'High' : 'Elevated',
          taskTitle: task.title,
          projectName: projectNames[task.projectId] ?? 'Project',
          ownerNames: task.assignedToIds
              .map((id) => memberNames[id] ?? id)
              .where((name) => name.trim().isNotEmpty)
              .join(', '),
          dueDate: task.dueDate,
          reasons: reasons,
        ),
      );
    }
    risks.sort((a, b) {
      final severity = a.severity == b.severity
          ? 0
          : a.severity == 'High'
              ? -1
              : 1;
      return severity != 0 ? severity : a.dueDate.compareTo(b.dueDate);
    });

    final workloads = members.map((member) {
      final assignedTasks =
          tasks.where((task) => task.assignedToIds.contains(member.uid));
      final total = assignedTasks.length;
      final open = assignedTasks.where((task) => !task.isCompleted).length;
      return MemberWorkloadInsight(
        name: member.displayName,
        capacityHoursPerWeek: member.capacityHoursPerWeek,
        available: member.available,
        assignedTaskCount: total,
        openTaskCount: open,
      );
    }).toList()
      ..sort((a, b) {
        final byOpenTasks = b.openTaskCount.compareTo(a.openTaskCount);
        return byOpenTasks != 0
            ? byOpenTasks
            : b.capacityHoursPerWeek.compareTo(a.capacityHoursPerWeek);
      });

    return AdvancedReportInsights(
      budgetsByCurrency: budgetTotals.entries
          .map(
            (entry) => BudgetCurrencyInsight(
              currency: entry.key,
              projectCount: budgetProjectCounts[entry.key] ?? 0,
              totalBudget: entry.value,
            ),
          )
          .toList()
        ..sort((a, b) => a.currency.compareTo(b.currency)),
      scheduleVariance: scheduleVariance,
      risks: risks,
      memberWorkloads: workloads,
      baselineTaskCount: scheduleVariance.length,
      delayedBaselineTaskCount:
          scheduleVariance.where((item) => item.varianceDays > 0).length,
      openTaskCount: tasks.where((task) => !task.isCompleted).length,
      unassignedOpenTaskCount: tasks
          .where((task) => !task.isCompleted && task.assignedToIds.isEmpty)
          .length,
      teamCapacityHoursPerWeek: members.fold<num>(
          0, (sum, member) => sum + member.capacityHoursPerWeek),
      availableCapacityHoursPerWeek: members
          .where((member) => member.available)
          .fold<num>(0, (sum, member) => sum + member.capacityHoursPerWeek),
      availableMemberCount: members.where((member) => member.available).length,
    );
  }

  final List<BudgetCurrencyInsight> budgetsByCurrency;
  final List<ScheduleVarianceInsight> scheduleVariance;
  final List<ReportRiskInsight> risks;
  final List<MemberWorkloadInsight> memberWorkloads;
  final int baselineTaskCount;
  final int delayedBaselineTaskCount;
  final int openTaskCount;
  final int unassignedOpenTaskCount;
  final num teamCapacityHoursPerWeek;
  final num availableCapacityHoursPerWeek;
  final int availableMemberCount;
}

class BudgetCurrencyInsight {
  const BudgetCurrencyInsight({
    required this.currency,
    required this.projectCount,
    required this.totalBudget,
  });

  final String currency;
  final int projectCount;
  final num totalBudget;
}

class ScheduleVarianceInsight {
  const ScheduleVarianceInsight({
    required this.taskTitle,
    required this.projectName,
    required this.baselineDueDate,
    required this.comparisonDate,
    required this.comparisonBasis,
    required this.varianceDays,
  });

  final String taskTitle;
  final String projectName;
  final DateTime baselineDueDate;
  final DateTime comparisonDate;
  final String comparisonBasis;
  final int varianceDays;
}

class ReportRiskInsight {
  const ReportRiskInsight({
    required this.severity,
    required this.taskTitle,
    required this.projectName,
    required this.ownerNames,
    required this.dueDate,
    required this.reasons,
  });

  final String severity;
  final String taskTitle;
  final String projectName;
  final String ownerNames;
  final DateTime dueDate;
  final List<String> reasons;
}

class MemberWorkloadInsight {
  const MemberWorkloadInsight({
    required this.name,
    required this.capacityHoursPerWeek,
    required this.available,
    required this.assignedTaskCount,
    required this.openTaskCount,
  });

  final String name;
  final num capacityHoursPerWeek;
  final bool available;
  final int assignedTaskCount;
  final int openTaskCount;
}
