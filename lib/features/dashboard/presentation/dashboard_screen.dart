import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/dashboard_charts.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/file_attachment.dart';
import '../../../data/models/member.dart';
import '../../../data/models/task.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, this.onNavigate});

  final ValueChanged<MainSection>? onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    if (state.currentMember.role == UserRole.hrManager) {
      return _buildHrDashboard(context, ref, onNavigate);
    }
    if (state.currentMember.role == UserRole.projectManager) {
      return _buildManagerDashboard(context, ref, onNavigate);
    }
    if (state.currentMember.role == UserRole.teamLead) {
      return _buildTeamLeadDashboard(context, ref, onNavigate);
    }
    if (state.currentMember.role == UserRole.itAdmin) {
      return _buildItAdminDashboard(context, ref, onNavigate);
    }
    if (state.currentMember.role == UserRole.itSupport) {
      return _buildItSupportDashboard(context, ref, onNavigate);
    }
    final showAdminOverview =
        kIsWeb || defaultTargetPlatform == TargetPlatform.windows;
    final showAdminShortcuts =
        state.currentMember.role.isAdminLike && showAdminOverview;
    final stats = state.stats;
    final tasks = state.visibleTasks;
    final totalTasks = tasks.length;
    final completedTasks = stats.completedTasks;
    final activeTasks =
        tasks.where((task) => task.status != TaskStatus.completed).length;
    final reviewQueue = tasks
        .where((task) =>
            task.status == TaskStatus.review ||
            task.status == TaskStatus.testing)
        .length;
    final completionRate =
        totalTasks == 0 ? 0 : ((completedTasks / totalTasks) * 100).round();
    final upcoming = tasks
        .where((task) => task.status != TaskStatus.completed)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final statusSegments = _statusSegments(tasks);
    final completionTrend = _completionTrend(tasks);
    final projectProgress = _projectProgress(state);
    final employeeWorkload = _employeeWorkload(state);

    // Dynamic company name from workspace state (avoids touching users collection)
    final companyName = state.company.name.isNotEmpty &&
            state.company.name != 'Company Workspace'
        ? state.company.name
        : (state.company.companyId != 'platform'
            ? state.company.name
            : 'Company Workspace');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DashboardHeader(
            completionRate: completionRate,
            companyName: companyName,
            roleDescription: state.user.role.description,
          ),
          const SizedBox(height: 20),
          _MyPresencePanel(
              member: state.currentMember,
              onlineCount: state.onlineMembers.length,
              offlineCount: state.offlineMembers.length),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              if (showAdminShortcuts) ...[
                _AdminShortcutCard(
                  title: 'Users active now',
                  value: '${state.onlineMembers.length}',
                  subtitle: 'Online users in this workspace',
                  icon: Icons.wifi_tethering_rounded,
                  color: AppTheme.success,
                  onTap: () => onNavigate?.call(MainSection.employees),
                ),
                _AdminShortcutCard(
                  title: 'Teams',
                  value: '${state.teams.length}',
                  subtitle: 'View team members and workload',
                  icon: Icons.groups_rounded,
                  color: AppTheme.blue,
                  onTap: () => onNavigate?.call(MainSection.teams),
                ),
                _AdminShortcutCard(
                  title: 'Working projects',
                  value:
                      '${state.activeProjects.where((project) => project.isOpenWork).length}',
                  subtitle: 'Open projects across teams',
                  icon: Icons.workspaces_rounded,
                  color: AppTheme.violet,
                  onTap: () => onNavigate?.call(MainSection.projects),
                ),
                if (state.currentMember.role == UserRole.admin)
                  _AdminShortcutCard(
                    title: 'Financial Accounts',
                    value: 'Ledger',
                    subtitle:
                        'Chart of accounts, balances, payroll, expenses, and ledger.',
                    icon: Icons.account_balance_wallet_rounded,
                    color: AppTheme.success,
                    onTap: () =>
                        onNavigate?.call(MainSection.financialAccounts),
                  ),
                if (state.currentMember.role == UserRole.admin ||
                    state.currentMember.role == UserRole.itAdmin)
                  _AdminShortcutCard(
                    title: 'Resignation',
                    value: 'Requests',
                    subtitle: 'Review employee resignation requests.',
                    icon: Icons.exit_to_app_rounded,
                    color: AppTheme.danger,
                    onTap: () => onNavigate?.call(MainSection.resignation),
                  ),
              ],
              StatCard(
                title: 'Total Tasks',
                value: '$totalTasks',
                subtitle: 'Across active workspaces',
                trendLabel: '+${completedTasks.clamp(0, 99)} done',
                icon: Icons.checklist_rounded,
                color: AppTheme.blue,
              ),
              StatCard(
                title: 'Completion Rate',
                value: '$completionRate%',
                subtitle: 'Calculated from completed tasks',
                trendLabel: completionRate >= 60 ? 'Healthy' : 'Needs focus',
                trendUp: completionRate >= 60,
                icon: Icons.speed_rounded,
                color: AppTheme.success,
              ),
              StatCard(
                title: 'Open Tasks',
                value: '$activeTasks',
                subtitle: 'Backlog to testing',
                trendLabel: '${stats.overdueTasks} overdue',
                trendUp: stats.overdueTasks == 0,
                icon: Icons.pending_actions_rounded,
                color: AppTheme.warning,
              ),
              StatCard(
                title: 'Review Queue',
                value: '$reviewQueue',
                subtitle: 'Review + testing stages',
                trendLabel: reviewQueue <= 5 ? 'Controlled' : 'Heavy',
                trendUp: reviewQueue <= 5,
                icon: Icons.rate_review_rounded,
                color: AppTheme.violet,
              ),
              _SupportTicketStatCard(state: state),
            ],
          ),
          if (showAdminShortcuts) ...[
            const SizedBox(height: 20),
            _AdminDashboardOverview(
              state: state,
              onNavigate: onNavigate,
            ),
          ],
          const SizedBox(height: 20),
          _ExecutiveOverview(
            completedTasks: completedTasks,
            totalTasks: totalTasks,
            activeProjects: stats.activeProjects,
            delayedProjects: stats.delayedProjects,
            overdueTasks: stats.overdueTasks,
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth > 980;
              final left = SectionCard(
                title: 'Task Completion Trend',
                subtitle: 'This line updates when tasks move into Completed.',
                trailing:
                    const StatusBadge(label: 'Live', color: AppTheme.success),
                child: TrendLineChart(points: completionTrend),
              );
              final right = SectionCard(
                title: 'Task Status Distribution',
                subtitle: 'Realtime count by Kanban stage.',
                child: StatusDonutChart(segments: statusSegments),
              );
              if (!twoColumns)
                return Column(
                    children: [left, const SizedBox(height: 20), right]);
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: left),
                    const SizedBox(width: 20),
                    Expanded(flex: 5, child: right)
                  ]);
            },
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth > 980;
              final projectCard = SectionCard(
                title: 'Project Progress',
                subtitle:
                    'Progress is recalculated from completed tasks per project.',
                child: ProfessionalBarChart(
                    items: projectProgress, showPercentOfTotal: true),
              );
              final workloadCard = SectionCard(
                title: 'Employee Workload',
                subtitle: 'Open assigned tasks by employee.',
                child: ProfessionalBarChart(items: employeeWorkload),
              );
              if (!twoColumns)
                return Column(children: [
                  projectCard,
                  const SizedBox(height: 20),
                  workloadCard
                ]);
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: projectCard),
                    const SizedBox(width: 20),
                    Expanded(child: workloadCard)
                  ]);
            },
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth > 980;
              final deadlines = SectionCard(
                title: 'Upcoming Deadlines',
                subtitle: 'Sorted by nearest due date.',
                child: Column(
                  children: upcoming
                      .take(6)
                      .map((task) => _DeadlineRow(task: task))
                      .toList(),
                ),
              );
              final stages = SectionCard(
                title: 'Project Stage Health',
                subtitle:
                    'Counts by planning, active, hold, review, completed, and cancelled stages.',
                child: ProfessionalBarChart(items: _projectStageHealth(state)),
              );
              if (!twoColumns)
                return Column(
                    children: [deadlines, const SizedBox(height: 20), stages]);
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: deadlines),
                    const SizedBox(width: 20),
                    Expanded(child: stages)
                  ]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHrDashboard(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<MainSection>? onNavigate,
  ) {
    final state = ref.watch(workspaceProvider);
    final employeeMembers = state.members
        .where((member) =>
            member.status.toLowerCase() == 'active' &&
            ![
              UserRole.superAdmin,
              UserRole.admin,
              UserRole.itAdmin,
              UserRole.hrManager,
            ].contains(member.role))
        .toList();
    final pendingAppraisals = employeeMembers
        .where((member) => member.appraisalStatus == 'notReviewed')
        .length;
    final reviewedAppraisals = employeeMembers
        .where((member) => member.appraisalStatus != 'notReviewed')
        .length;
    final departments = employeeMembers
        .map((member) => member.effectiveDepartment)
        .where((department) => department.trim().isNotEmpty)
        .toSet();
    final onlineEmployees =
        employeeMembers.where((member) => member.isOnline).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoleDashboardHeader(
            companyName: state.company.name,
            roleName: state.currentMember.role.label,
            title: 'People Operations',
            subtitle:
                'Employee records, appraisals, attendance, leave, and workforce reporting.',
            icon: Icons.people_alt_rounded,
            color: AppTheme.violet,
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              StatCard(
                title: 'Active Employees',
                value: '${employeeMembers.length}',
                subtitle: 'Active people operations records',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
              ),
              StatCard(
                title: 'Online Now',
                value: '$onlineEmployees',
                subtitle: 'Employees currently online',
                icon: Icons.wifi_tethering_rounded,
                color: AppTheme.success,
              ),
              StatCard(
                title: 'Pending Appraisals',
                value: '$pendingAppraisals',
                subtitle: 'Employees not yet reviewed',
                icon: Icons.pending_actions_rounded,
                color: AppTheme.warning,
              ),
              StatCard(
                title: 'Reviewed Appraisals',
                value: '$reviewedAppraisals',
                subtitle: 'Completed appraisal records',
                icon: Icons.workspace_premium_rounded,
                color: AppTheme.violet,
              ),
              StatCard(
                title: 'Departments',
                value: '${departments.length}',
                subtitle: 'People operations departments',
                icon: Icons.apartment_rounded,
                color: AppTheme.cyan,
              ),
              StatCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Teams available to HR',
                icon: Icons.groups_rounded,
                color: AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'HR Workspaces',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            minTileWidth: 240,
            children: [
              _AdminShortcutCard(
                title: 'Employees',
                value: '${employeeMembers.length}',
                subtitle: 'People directory, roles, departments, and status.',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.employees),
              ),
              _AdminShortcutCard(
                title: 'Appraisals',
                value: '$pendingAppraisals pending',
                subtitle: 'Performance reviews and career actions.',
                icon: Icons.workspace_premium_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.appraisals),
              ),
              _AdminShortcutCard(
                title: 'Attendance',
                value: '$onlineEmployees online',
                subtitle: 'Attendance records and fingerprint enrollment.',
                icon: Icons.fingerprint_rounded,
                color: AppTheme.success,
                onTap: () => onNavigate?.call(MainSection.attendance),
              ),
              _AdminShortcutCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Team structure and people assignments.',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
                onTap: () => onNavigate?.call(MainSection.teams),
              ),
              _AdminShortcutCard(
                title: 'Reports',
                value: 'People reports',
                subtitle: 'Employee, appraisal, and workforce reporting.',
                icon: Icons.insert_chart_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.reports),
              ),
              _AdminShortcutCard(
                title: 'Notifications',
                value: '${state.myNotifications.length}',
                subtitle: 'Private HR inbox and work alerts.',
                icon: Icons.notifications_rounded,
                color: AppTheme.danger,
                onTap: () => onNavigate?.call(MainSection.notifications),
              ),
              _LeaveApprovalShortcutCard(
                state: state,
                hrQueue: true,
                onNavigate: onNavigate,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildManagerDashboard(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<MainSection>? onNavigate,
  ) {
    final state = ref.watch(workspaceProvider);
    final activeProjects =
        state.visibleProjects.where((project) => !project.isArchived).toList();
    final openTasks = state.visibleTasks
        .where((task) => task.status != TaskStatus.completed)
        .toList();
    final overdueTasks = openTasks.where((task) => task.isOverdue).toList();
    final reviewQueue = openTasks
        .where((task) =>
            task.status == TaskStatus.review ||
            task.status == TaskStatus.testing)
        .toList();
    final employeeCount = state.activePortalMembers
        .where((member) =>
            member.role != UserRole.superAdmin &&
            member.role != UserRole.admin &&
            member.role != UserRole.projectManager)
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoleDashboardHeader(
            companyName: state.company.name,
            roleName: state.currentMember.role.label,
            title: 'Delivery Management',
            subtitle:
                'Projects, tasks, teams, timeline, reports, and team leave approvals.',
            icon: Icons.workspaces_rounded,
            color: AppTheme.blue,
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              StatCard(
                title: 'Active Projects',
                value: '${activeProjects.length}',
                subtitle: 'Visible delivery projects',
                icon: Icons.folder_copy_rounded,
                color: AppTheme.blue,
              ),
              StatCard(
                title: 'Open Tasks',
                value: '${openTasks.length}',
                subtitle: 'Backlog to testing',
                icon: Icons.task_alt_rounded,
                color: AppTheme.violet,
              ),
              StatCard(
                title: 'Overdue Tasks',
                value: '${overdueTasks.length}',
                subtitle: 'Tasks past due date',
                icon: Icons.warning_amber_rounded,
                color: AppTheme.danger,
              ),
              StatCard(
                title: 'Review Queue',
                value: '${reviewQueue.length}',
                subtitle: 'Review and testing work',
                icon: Icons.rate_review_rounded,
                color: AppTheme.warning,
              ),
              StatCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Delivery teams',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
              ),
              StatCard(
                title: 'People',
                value: '$employeeCount',
                subtitle: 'Active workforce members',
                icon: Icons.badge_rounded,
                color: AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Manager Workspaces',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            minTileWidth: 240,
            children: [
              _AdminShortcutCard(
                title: 'Projects',
                value: '${activeProjects.length}',
                subtitle: 'Plan, edit, and monitor delivery projects.',
                icon: Icons.folder_copy_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.projects),
              ),
              _AdminShortcutCard(
                title: 'Tasks',
                value: '${openTasks.length} open',
                subtitle: 'Create, assign, update, and track tasks.',
                icon: Icons.task_alt_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.tasks),
              ),
              _AdminShortcutCard(
                title: 'Kanban',
                value: '${reviewQueue.length} review',
                subtitle: 'Move work through delivery stages.',
                icon: Icons.view_kanban_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.kanban),
              ),
              _AdminShortcutCard(
                title: 'Timeline',
                value: '${overdueTasks.length} overdue',
                subtitle: 'Delivery timeline and dependency view.',
                icon: Icons.timeline_rounded,
                color: AppTheme.danger,
                onTap: () => onNavigate?.call(MainSection.timeline),
              ),
              _AdminShortcutCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Team leads, members, and workload.',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
                onTap: () => onNavigate?.call(MainSection.teams),
              ),
              _AdminShortcutCard(
                title: 'Employees',
                value: '$employeeCount',
                subtitle: 'Workforce directory and role visibility.',
                icon: Icons.badge_rounded,
                color: AppTheme.success,
                onTap: () => onNavigate?.call(MainSection.employees),
              ),
              _AdminShortcutCard(
                title: 'Meetings',
                value: 'Schedule',
                subtitle: 'Create and manage delivery meetings.',
                icon: Icons.video_call_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.meetings),
              ),
              _AdminShortcutCard(
                title: 'Reports',
                value: 'Delivery reports',
                subtitle: 'Project, task, and workforce reporting.',
                icon: Icons.insert_chart_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.reports),
              ),
              _AdminShortcutCard(
                title: 'Appraisals',
                value: 'Performance',
                subtitle: 'Review employee delivery performance.',
                icon: Icons.workspace_premium_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.appraisals),
              ),
              _LeaveApprovalShortcutCard(
                state: state,
                hrQueue: false,
                onNavigate: onNavigate,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTeamLeadDashboard(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<MainSection>? onNavigate,
  ) {
    final state = ref.watch(workspaceProvider);
    final current = state.currentMember;
    final teamIds = <String>{
      ...current.teamIds,
      ...state.teams
          .where((team) =>
              team.leadId == current.uid ||
              team.memberIds.contains(current.uid))
          .map((team) => team.teamId),
    };
    final teamTasks = state.visibleTasks
        .where((task) => teamIds.contains(task.teamId))
        .toList();
    final openTasks =
        teamTasks.where((task) => task.status != TaskStatus.completed).toList();
    final overdueTasks = openTasks.where((task) => task.isOverdue).toList();
    final reviewQueue = openTasks
        .where((task) =>
            task.status == TaskStatus.review ||
            task.status == TaskStatus.testing)
        .toList();
    final teamMembers = state.activePortalMembers
        .where((member) =>
            member.teamIds.any(teamIds.contains) ||
            state.teams.any((team) =>
                teamIds.contains(team.teamId) &&
                team.memberIds.contains(member.uid)))
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoleDashboardHeader(
            companyName: state.company.name,
            roleName: current.role.label,
            title: 'Team Lead',
            subtitle:
                'Team execution, reviews, workload, timeline, and leave approvals.',
            icon: Icons.groups_rounded,
            color: AppTheme.cyan,
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              StatCard(
                title: 'My Teams',
                value: '${teamIds.length}',
                subtitle: 'Teams assigned to you',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
              ),
              StatCard(
                title: 'Open Tasks',
                value: '${openTasks.length}',
                subtitle: 'Current team work',
                icon: Icons.task_alt_rounded,
                color: AppTheme.violet,
              ),
              StatCard(
                title: 'Overdue',
                value: '${overdueTasks.length}',
                subtitle: 'Team tasks past due',
                icon: Icons.warning_amber_rounded,
                color: AppTheme.danger,
              ),
              StatCard(
                title: 'Review Queue',
                value: '${reviewQueue.length}',
                subtitle: 'Review and testing',
                icon: Icons.rate_review_rounded,
                color: AppTheme.warning,
              ),
              StatCard(
                title: 'Team People',
                value: '$teamMembers',
                subtitle: 'Active team members',
                icon: Icons.badge_rounded,
                color: AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Team Lead Workspaces',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            minTileWidth: 240,
            children: [
              _AdminShortcutCard(
                title: 'Tasks',
                value: '${openTasks.length} open',
                subtitle: 'Assign, update, and track team tasks.',
                icon: Icons.task_alt_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.tasks),
              ),
              _AdminShortcutCard(
                title: 'Kanban',
                value: '${reviewQueue.length} review',
                subtitle: 'Move team work through stages.',
                icon: Icons.view_kanban_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.kanban),
              ),
              _AdminShortcutCard(
                title: 'Timeline',
                value: '${overdueTasks.length} overdue',
                subtitle: 'Team timeline and dependencies.',
                icon: Icons.timeline_rounded,
                color: AppTheme.danger,
                onTap: () => onNavigate?.call(MainSection.timeline),
              ),
              _AdminShortcutCard(
                title: 'Teams',
                value: '${teamIds.length}',
                subtitle: 'Team leads and members.',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
                onTap: () => onNavigate?.call(MainSection.teams),
              ),
              _AdminShortcutCard(
                title: 'Employees',
                value: '$teamMembers',
                subtitle: 'Team workforce directory.',
                icon: Icons.badge_rounded,
                color: AppTheme.success,
                onTap: () => onNavigate?.call(MainSection.employees),
              ),
              _AdminShortcutCard(
                title: 'Meetings',
                value: 'Schedule',
                subtitle: 'Team planning and delivery meetings.',
                icon: Icons.video_call_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.meetings),
              ),
              _AdminShortcutCard(
                title: 'Appraisals',
                value: 'Performance',
                subtitle: 'Team performance and career actions.',
                icon: Icons.workspace_premium_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.appraisals),
              ),
              _AdminShortcutCard(
                title: 'Reports',
                value: 'Team reports',
                subtitle: 'Team delivery and workload reporting.',
                icon: Icons.insert_chart_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.reports),
              ),
              _LeaveApprovalShortcutCard(
                state: state,
                hrQueue: false,
                onNavigate: onNavigate,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildItAdminDashboard(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<MainSection>? onNavigate,
  ) {
    final state = ref.watch(workspaceProvider);
    final activeEmployees = state.activePortalMembers
        .where((member) =>
            member.role != UserRole.superAdmin &&
            member.role != UserRole.admin &&
            member.role != UserRole.itAdmin &&
            member.role != UserRole.itSupport)
        .length;
    final onlineEmployees = state.onlineMembers
        .where((member) => member.role != UserRole.itAdmin)
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoleDashboardHeader(
            companyName: state.company.name,
            roleName: state.currentMember.role.label,
            title: 'IT Administration',
            subtitle:
                'Infrastructure, attendance, support, company tools, and personal leave.',
            icon: Icons.admin_panel_settings_rounded,
            color: AppTheme.blue,
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              StatCard(
                title: 'Employees',
                value: '$activeEmployees',
                subtitle: 'Active workforce records',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
              ),
              StatCard(
                title: 'Online Now',
                value: '$onlineEmployees',
                subtitle: 'People currently online',
                icon: Icons.wifi_tethering_rounded,
                color: AppTheme.success,
              ),
              StatCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Company teams',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
              ),
              _SupportTicketStatCard(state: state),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'IT Admin Workspaces',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            minTileWidth: 240,
            children: [
              _AdminShortcutCard(
                title: 'Employees',
                value: '$activeEmployees',
                subtitle: 'Employee directory and role visibility.',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.employees),
              ),
              _AdminShortcutCard(
                title: 'Attendance',
                value: '$onlineEmployees online',
                subtitle: 'Attendance and fingerprint control.',
                icon: Icons.fingerprint_rounded,
                color: AppTheme.success,
                onTap: () => onNavigate?.call(MainSection.attendance),
              ),
              _AdminShortcutCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Team structure and people assignments.',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
                onTap: () => onNavigate?.call(MainSection.teams),
              ),
              _AdminShortcutCard(
                title: 'Support Tickets',
                value: 'Queue',
                subtitle: 'Internal support and IT requests.',
                icon: Icons.support_agent_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.tickets),
              ),
              _AdminShortcutCard(
                title: 'Reports',
                value: 'IT reports',
                subtitle: 'Company and workforce reporting.',
                icon: Icons.insert_chart_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.reports),
              ),
              _AdminShortcutCard(
                title: 'Settings',
                value: 'Controls',
                subtitle: 'Security, portal posts, integrations, and settings.',
                icon: Icons.settings_rounded,
                color: AppTheme.danger,
                onTap: () => onNavigate?.call(MainSection.settings),
              ),
              _AdminShortcutCard(
                title: 'Notifications',
                value: '${state.myNotifications.length}',
                subtitle: 'Private IT inbox and alerts.',
                icon: Icons.notifications_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.notifications),
              ),
              _AdminShortcutCard(
                title: 'Leave Management',
                value: 'My leave',
                subtitle:
                    'Submit a leave request and track its approval status.',
                icon: Icons.event_available_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.leaveManagement),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildItSupportDashboard(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<MainSection>? onNavigate,
  ) {
    final state = ref.watch(workspaceProvider);
    final employeeCount = state.activePortalMembers
        .where((member) =>
            member.role != UserRole.superAdmin &&
            member.role != UserRole.admin &&
            member.role != UserRole.itAdmin &&
            member.role != UserRole.itSupport)
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoleDashboardHeader(
            companyName: state.company.name,
            roleName: state.currentMember.role.label,
            title: 'IT Support',
            subtitle:
                'Ticket triage, employee lookup, team context, and your leave requests.',
            icon: Icons.support_agent_rounded,
            color: AppTheme.warning,
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minTileWidth: 220,
            children: [
              _SupportTicketStatCard(state: state),
              StatCard(
                title: 'Employees',
                value: '$employeeCount',
                subtitle: 'Employee lookup records',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
              ),
              StatCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Team context',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
              ),
              StatCard(
                title: 'Notifications',
                value: '${state.myNotifications.length}',
                subtitle: 'Private support inbox',
                icon: Icons.notifications_rounded,
                color: AppTheme.warning,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'IT Support Workspaces',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            minTileWidth: 240,
            children: [
              _AdminShortcutCard(
                title: 'Support Tickets',
                value: 'Queue',
                subtitle: 'Resolve internal support requests.',
                icon: Icons.support_agent_rounded,
                color: AppTheme.warning,
                onTap: () => onNavigate?.call(MainSection.tickets),
              ),
              _AdminShortcutCard(
                title: 'Employees',
                value: '$employeeCount',
                subtitle: 'Employee lookup and support context.',
                icon: Icons.badge_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.employees),
              ),
              _AdminShortcutCard(
                title: 'Teams',
                value: '${state.teams.length}',
                subtitle: 'Team and member context.',
                icon: Icons.groups_rounded,
                color: AppTheme.cyan,
                onTap: () => onNavigate?.call(MainSection.teams),
              ),
              _AdminShortcutCard(
                title: 'Notifications',
                value: '${state.myNotifications.length}',
                subtitle: 'Private support inbox.',
                icon: Icons.notifications_rounded,
                color: AppTheme.danger,
                onTap: () => onNavigate?.call(MainSection.notifications),
              ),
              _AdminShortcutCard(
                title: 'AI Copilot',
                value: 'Support',
                subtitle: 'Workspace assistance and support actions.',
                icon: Icons.auto_awesome_rounded,
                color: AppTheme.violet,
                onTap: () => onNavigate?.call(MainSection.aiCopilot),
              ),
              _AdminShortcutCard(
                title: 'Leave Management',
                value: 'My leave',
                subtitle:
                    'Submit a leave request and track its approval status.',
                icon: Icons.event_available_rounded,
                color: AppTheme.blue,
                onTap: () => onNavigate?.call(MainSection.leaveManagement),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static List<StatusSegment> _statusSegments(List<ProjectTask> tasks) {
    return TaskStatus.values.map((status) {
      final count = tasks.where((task) => task.status == status).length;
      return StatusSegment(
          label: status.label, value: count, color: status.color);
    }).toList();
  }

  static List<TrendPoint> _completionTrend(List<ProjectTask> tasks) {
    final now = DateTime.now();
    final months =
        List.generate(6, (index) => DateTime(now.year, now.month - 5 + index));
    return months.map((month) {
      final completed = tasks.where((task) {
        if (task.status != TaskStatus.completed) return false;
        final completedAt = task.completedAt ?? task.updatedAt;
        return completedAt != null && _sameMonth(completedAt, month);
      }).length;
      return TrendPoint(label: _monthLabel(month), value: completed.toDouble());
    }).toList();
  }

  static List<BarMetric> _projectProgress(WorkspaceState state) {
    return state.visibleProjects.map((project) {
      final projectTasks = state.visibleTasks
          .where((task) => task.projectId == project.projectId)
          .toList();
      final total = projectTasks.length;
      final completed = projectTasks
          .where((task) => task.status == TaskStatus.completed)
          .length;
      final percent = total == 0 ? 0.0 : (completed / total) * 100;
      return BarMetric(
          label: project.name,
          value: percent,
          total: 100,
          color: project.status.color);
    }).toList();
  }

  static List<BarMetric> _employeeWorkload(WorkspaceState state) {
    final bars = state.activePortalMembers
        .map((member) {
          final activeCount = state.visibleTasks
              .where((task) =>
                  task.assignedToIds.contains(member.uid) &&
                  task.status != TaskStatus.completed)
              .length;
          return BarMetric(
              label: member.displayName,
              value: activeCount.toDouble(),
              color: AppTheme.cyan);
        })
        .where((bar) => bar.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return bars.take(6).toList();
  }

  static List<BarMetric> _projectStageHealth(WorkspaceState state) {
    return ProjectStatus.values.map((status) {
      final count = state.visibleProjects
          .where((project) => project.status == status)
          .length;
      return BarMetric(
          label: status.label, value: count.toDouble(), color: status.color);
    }).toList();
  }

  static bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static String _monthLabel(DateTime date) {
    const labels = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return labels[date.month - 1];
  }
}

class _AdminDashboardOverview extends StatelessWidget {
  const _AdminDashboardOverview({
    required this.state,
    required this.onNavigate,
  });

  final WorkspaceState state;
  final ValueChanged<MainSection>? onNavigate;

  void _navigate(MainSection section) => onNavigate?.call(section);

  @override
  Widget build(BuildContext context) {
    final recentUploads = state.attachments.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final teams = state.teams;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionCard(
          title: 'Current teams & working projects',
          subtitle: 'Teams and the projects currently in progress.',
          trailing: TextButton.icon(
            onPressed: () => _navigate(MainSection.teams),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text('All teams'),
          ),
          child: teams.isEmpty
              ? const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.groups_outlined),
                  title: Text('No teams yet'),
                )
              : Column(
                  children: teams.take(6).map((team) {
                    final projects = state.projects.where((project) {
                      return project.isOpenWork &&
                          (project.teamIds.contains(team.teamId) ||
                              team.activeProjectIds
                                  .contains(project.projectId));
                    }).toList();
                    final projectNames = projects.isEmpty
                        ? 'No current working projects'
                        : projects
                            .take(3)
                            .map((project) => project.name)
                            .join(' • ');
                    final extraCount = projects.length - 3;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        child: Icon(Icons.groups_rounded),
                      ),
                      title: Text(team.name,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        extraCount > 0
                            ? '$projectNames • +$extraCount more'
                            : projectNames,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text('${projects.length} projects'),
                      onTap: () => _navigate(MainSection.teams),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 20),
        SectionCard(
          title: 'Recent file uploads',
          subtitle: 'See who uploaded each file in this workspace.',
          trailing: TextButton.icon(
            onPressed: recentUploads.isEmpty
                ? null
                : () => _showAllUploads(context, recentUploads),
            icon: const Icon(Icons.open_in_full_rounded, size: 18),
            label: const Text('View all'),
          ),
          child: recentUploads.isEmpty
              ? const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.folder_off_rounded),
                  title: Text('No files uploaded yet'),
                )
              : Column(
                  children: recentUploads.take(4).map((file) {
                    return _AdminFileUploadTile(state: state, file: file);
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Future<void> _showAllUploads(
    BuildContext context,
    List<FileAttachment> uploads,
  ) {
    final size = MediaQuery.sizeOf(context);
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('All file uploads'),
        content: SizedBox(
          width: size.width > 760 ? 680 : size.width * .82,
          height: size.height > 700 ? 560 : size.height * .62,
          child: ListView.separated(
            itemCount: uploads.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) => _AdminFileUploadTile(
              state: state,
              file: uploads[index],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _AdminFileUploadTile extends StatelessWidget {
  const _AdminFileUploadTile({required this.state, required this.file});

  final WorkspaceState state;
  final FileAttachment file;

  @override
  Widget build(BuildContext context) {
    final uploaderMatches =
        state.members.where((member) => member.uid == file.uploadedBy);
    final uploader = uploaderMatches.isEmpty
        ? 'Unknown user'
        : uploaderMatches.first.displayName;
    final projectMatches =
        state.projects.where((project) => project.projectId == file.projectId);
    final projectName = projectMatches.isEmpty
        ? 'Project unavailable'
        : projectMatches.first.name;
    final taskMatches = state.tasks.where((task) => task.taskId == file.taskId);
    final taskName = taskMatches.isEmpty ? '' : taskMatches.first.title;
    final fileType = file.fileExtension.isEmpty
        ? file.fileType
        : file.fileExtension.toUpperCase();

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.insert_drive_file_rounded),
      title: Text(file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        'Uploaded by $uploader\n'
        '$projectName${taskName.isEmpty ? '' : ' • $taskName'}'
        ' • $fileType • ${file.formattedSize}'
        ' • ${DateText.compact(file.createdAt)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _AdminShortcutCard extends StatelessWidget {
  const _AdminShortcutCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 46,
                    width: 46,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: color),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward_rounded,
                      size: 19, color: Theme.of(context).colorScheme.outline),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleDashboardHeader extends StatelessWidget {
  const _RoleDashboardHeader({
    required this.companyName,
    required this.roleName,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String companyName;
  final String roleName;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final workspaceName =
        companyName.trim().isEmpty ? 'Company workspace' : companyName.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        border: Border.all(color: color.withValues(alpha: .18)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$workspaceName  •  $roleName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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

class _LeaveApprovalShortcutCard extends StatelessWidget {
  const _LeaveApprovalShortcutCard({
    required this.state,
    required this.hrQueue,
    required this.onNavigate,
  });

  final WorkspaceState state;
  final bool hrQueue;
  final ValueChanged<MainSection>? onNavigate;

  @override
  Widget build(BuildContext context) {
    final companyId = state.company.companyId.trim();
    Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
    if (AppConfig.useFirebase &&
        companyId.isNotEmpty &&
        companyId != 'platform') {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('leaveRequests');
      if (!hrQueue) {
        query = query.where(
          'managerApproverId',
          isEqualTo: state.currentMember.uid,
        );
      }
      stream = query.snapshots();
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs;
        final pendingCount = docs
                ?.where(
                  (doc) =>
                      doc.data()['status'] ==
                      (hrQueue ? 'hr_pending' : 'manager_pending'),
                )
                .length ??
            0;
        final value = snapshot.hasError
            ? '!'
            : stream == null
                ? '—'
                : docs == null
                    ? '…'
                    : '$pendingCount';
        final subtitle = snapshot.hasError
            ? 'Could not load leave requests'
            : stream == null
                ? 'Leave request service unavailable'
                : docs == null
                    ? 'Loading approvals…'
                    : hrQueue
                        ? 'Awaiting HR/Admin review'
                        : 'Assigned to you for review';

        return _AdminShortcutCard(
          title: 'Leave approvals',
          value: value,
          subtitle: subtitle,
          icon: Icons.event_available_rounded,
          color: AppTheme.violet,
          onTap: () => onNavigate?.call(MainSection.leaveManagement),
        );
      },
    );
  }
}

class _SupportTicketStatCard extends StatelessWidget {
  const _SupportTicketStatCard({required this.state});

  final WorkspaceState state;

  static const _queueViewerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
    UserRole.projectManager,
    UserRole.teamLead,
    UserRole.qaTester,
  };

  @override
  Widget build(BuildContext context) {
    final companyId = state.company.companyId.trim();
    Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
    if (AppConfig.useFirebase &&
        companyId.isNotEmpty &&
        companyId != 'platform') {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('tickets');
      if (!_queueViewerRoles.contains(state.currentMember.role)) {
        query = query.where('createdBy', isEqualTo: state.user.uid);
      }
      stream = query.snapshots();
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs;
        final activeCount = docs?.where((doc) {
              final status =
                  (doc.data()['status'] ?? 'open').toString().toLowerCase();
              return status != 'resolved' && status != 'closed';
            }).length ??
            0;
        final value = snapshot.hasError
            ? '!'
            : stream == null
                ? '—'
                : docs == null
                    ? '…'
                    : '${docs.length}';
        final subtitle = snapshot.hasError
            ? 'Could not load support tickets'
            : stream == null
                ? 'Firebase is unavailable'
                : docs == null
                    ? 'Loading support tickets…'
                    : '$activeCount active';

        return StatCard(
          title: 'Support Tickets',
          value: value,
          subtitle: subtitle,
          icon: Icons.support_agent_rounded,
          color: AppTheme.cyan,
        );
      },
    );
  }
}

class _MyPresencePanel extends ConsumerWidget {
  const _MyPresencePanel(
      {required this.member,
      required this.onlineCount,
      required this.offlineCount});

  final Member member;
  final int onlineCount;
  final int offlineCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastSeenText = member.lastSeenAt == null
        ? 'Not recorded yet'
        : DateText.compact(member.lastSeenAt!);
    return SectionCard(
      title: 'My private dashboard status',
      subtitle:
          'Control whether you are shown as online or offline to the company workspace.',
      trailing: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StatusBadge(label: '$onlineCount online', color: AppTheme.success),
          StatusBadge(label: '$offlineCount offline', color: AppTheme.muted),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 760;
          final statusCard = Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: member.isOnline
                  ? AppTheme.success.withOpacity(.06)
                  : AppTheme.cardAlt,
              border: Border.all(
                  color: member.isOnline
                      ? AppTheme.success.withOpacity(.20)
                      : AppTheme.border),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  height: 42,
                  width: 42,
                  decoration: BoxDecoration(
                      color: member.isOnline
                          ? AppTheme.success.withOpacity(.14)
                          : AppTheme.slate200,
                      shape: BoxShape.circle),
                  child: Icon(
                      member.isOnline
                          ? Icons.wifi_tethering_rounded
                          : Icons.wifi_tethering_off_rounded,
                      color:
                          member.isOnline ? AppTheme.success : AppTheme.muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          member.isOnline
                              ? 'You are online'
                              : 'You are offline',
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(
                          member.isOnline
                              ? '${member.effectiveJobTitle} • ${member.effectiveDepartment}'
                              : 'Last seen: $lastSeenText',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                StatusBadge(
                    label: member.available ? 'Available' : 'Busy',
                    color:
                        member.available ? AppTheme.success : AppTheme.warning),
              ],
            ),
          );
          final controls = Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: member.isOnline,
                title: const Text('Show me online'),
                subtitle: const Text(
                    'Turn off when you do not want to appear active in employee/private dashboards.'),
                onChanged: (value) => ref
                    .read(workspaceProvider.notifier)
                    .setMyOnlineStatus(value),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: member.available,
                title: const Text('Available for work'),
                subtitle: const Text(
                    'Online means active; available means ready to take work.'),
                onChanged: (value) => ref
                    .read(workspaceProvider.notifier)
                    .setMyAvailability(value),
              ),
            ],
          );
          if (compact)
            return Column(
                children: [statusCard, const SizedBox(height: 12), controls]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: statusCard),
            const SizedBox(width: 18),
            Expanded(child: controls)
          ]);
        },
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader(
      {required this.completionRate,
      required this.companyName,
      required this.roleDescription});
  final int completionRate;
  final String companyName;
  final String roleDescription;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.navy,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
              color: AppTheme.navy.withOpacity(.08),
              blurRadius: 24,
              offset: const Offset(0, 14)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 760;
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.10),
                    borderRadius: BorderRadius.circular(999)),
                child: const Text('Enterprise Project Control Center',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
              const SizedBox(height: 14),
              Text('Dashboard • $companyName',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 32,
                      letterSpacing: -0.8)),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Power by ',
                      style: TextStyle(color: Colors.white.withOpacity(.76)),
                    ),
                    const TextSpan(
                      text: 'Sync Pro',
                      style: TextStyle(
                        color: Color(0xFFD4C0FF),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                roleDescription,
                style: TextStyle(
                    color: Colors.white.withOpacity(.76), height: 1.45),
              ),
            ],
          );
          final badge = Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(.08),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withOpacity(.12))),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_graph_rounded, color: Colors.white),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$completionRate%',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 24)),
                    Text('Live completion',
                        style: TextStyle(
                            color: Colors.white.withOpacity(.70),
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          );
          if (compact)
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [content, const SizedBox(height: 18), badge]);
          return Row(children: [
            Expanded(child: content),
            const SizedBox(width: 20),
            badge
          ]);
        },
      ),
    );
  }
}

class _ExecutiveOverview extends StatelessWidget {
  const _ExecutiveOverview({
    required this.completedTasks,
    required this.totalTasks,
    required this.activeProjects,
    required this.delayedProjects,
    required this.overdueTasks,
  });

  final int completedTasks;
  final int totalTasks;
  final int activeProjects;
  final int delayedProjects;
  final int overdueTasks;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Execution Health',
      subtitle:
          'All values below are calculated from the current task and project state.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 840;
          final chart = Center(
              child: CompletionDonutChart(
                  completed: completedTasks, total: totalTasks));
          final metrics = Column(
            children: [
              MetricPill(
                  label: 'Active projects',
                  value: '$activeProjects',
                  icon: Icons.folder_open_rounded,
                  color: AppTheme.blue),
              const SizedBox(height: 10),
              MetricPill(
                  label: 'Delayed projects',
                  value: '$delayedProjects',
                  icon: Icons.warning_amber_rounded,
                  color: AppTheme.warning),
              const SizedBox(height: 10),
              MetricPill(
                  label: 'Overdue tasks',
                  value: '$overdueTasks',
                  icon: Icons.timer_off_rounded,
                  color: AppTheme.danger),
            ],
          );
          if (compact)
            return Column(
                children: [chart, const SizedBox(height: 18), metrics]);
          return Row(children: [
            chart,
            const SizedBox(width: 26),
            Expanded(child: metrics)
          ]);
        },
      ),
    );
  }
}

class _DeadlineRow extends StatelessWidget {
  const _DeadlineRow({required this.task});
  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: task.isOverdue
            ? AppTheme.danger.withOpacity(.06)
            : AppTheme.cardAlt,
        border: Border.all(
            color: task.isOverdue
                ? AppTheme.danger.withOpacity(.14)
                : AppTheme.border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
                color: task.priority.color.withOpacity(.10),
                borderRadius: BorderRadius.circular(14)),
            child:
                Icon(Icons.flag_rounded, color: task.priority.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title,
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('Due ${DateText.compact(task.dueDate)}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Wrap(spacing: 8, children: [
            StatusBadge(label: task.status.label, color: task.status.color),
            StatusBadge(label: task.priority.label, color: task.priority.color),
          ]),
        ],
      ),
    );
  }
}
