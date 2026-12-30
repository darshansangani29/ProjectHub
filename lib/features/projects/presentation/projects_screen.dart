import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_surface.dart';
import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/mobile_ui_config.dart';
import '../../../data/models/project.dart';
import 'project_details_screen.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  ProjectStatus? _statusFilter;
  String _sortBy = 'name'; // name, progress, dueDate

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workspaceProvider);
    final useMobileSdui = ref.watch(useMobileServerDrivenUiProvider);
    final currentMember = state.currentMember;
    final canCreate = PermissionService.canManageProjects(currentMember);
    final canEdit = PermissionService.canEditProject(currentMember);

    final allProjects = state.visibleProjects;
    final activeCount =
        allProjects.where((p) => p.status == ProjectStatus.active).length;
    final completedCount =
        allProjects.where((p) => p.status == ProjectStatus.completed).length;

    final projects =
        _filterAndSortProjects(allProjects, state, _query, _statusFilter, _sortBy);
    final hasActiveFilters = _query.isNotEmpty || _statusFilter != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: 'Projects',
            subtitle:
                'Searchable project portfolio with live task progress, stage controls, status filters, and quick details access.',
            trailing: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: '$activeCount active',
                  color: AppTheme.blue,
                ),
                StatusBadge(
                  label: '$completedCount completed',
                  color: AppTheme.success,
                ),
                StatusBadge(
                  label: '${allProjects.length} total',
                  color: AppTheme.muted,
                ),
                FilledButton.icon(
                  onPressed:
                      canCreate ? () => _showProjectDialog(context, ref) : null,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Project'),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProjectSearchBar(
                  controller: _searchController,
                  resultCount: projects.length,
                  totalCount: allProjects.length,
                  sortBy: _sortBy,
                  hasActiveFilters: hasActiveFilters,
                  onChanged: (value) => setState(() => _query = value.trim()),
                  onSortChanged: (value) =>
                      setState(() => _sortBy = value ?? 'name'),
                  onClear: () => setState(() {
                    _searchController.clear();
                    _query = '';
                    _statusFilter = null;
                  }),
                ),
                const SizedBox(height: 12),
                _StatusFilterPillBar(
                  allProjects: allProjects,
                  selectedStatus: _statusFilter,
                  onSelected: (status) =>
                      setState(() => _statusFilter = status),
                ),
                const SizedBox(height: 18),
                if (projects.isEmpty)
                  _EmptyProjectsCard(
                    hasActiveFilters: hasActiveFilters,
                    onClear: () => setState(() {
                      _searchController.clear();
                      _query = '';
                      _statusFilter = null;
                    }),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 16.0;
                      final cardWidth =
                          _cardWidthForWidth(constraints.maxWidth, gap);
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: projects.map((project) {
                          final metrics = _projectMetrics(project, state);
                          return SizedBox(
                            width: cardWidth,
                            child: _ProjectGridCard(
                              project: project,
                              metrics: metrics,
                              projectCardFields: useMobileSdui
                                  ? state.mobileUiConfig.projectCardFields
                                  : MobileUiConfig.allowedProjectCardFields,
                              compactMode: useMobileSdui &&
                                  state.mobileUiConfig.compactMode,
                              canEdit: canEdit,
                              canArchive: canCreate,
                              onOpen: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ProjectDetailsScreen(
                                    projectId: project.projectId,
                                  ),
                                ),
                              ),
                              onStatus: (status) => ref
                                  .read(workspaceProvider.notifier)
                                  .updateProjectStatus(
                                      project.projectId, status),
                              onArchive: () => ref
                                  .read(workspaceProvider.notifier)
                                  .archiveProject(project.projectId),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static double _cardWidthForWidth(double width, double gap) {
    if (width >= 1120) return (width - (gap * 2)) / 3;
    if (width >= 720) return (width - gap) / 2;
    return width;
  }

  static List<Project> _filterAndSortProjects(
    List<Project> projects,
    WorkspaceState state,
    String query,
    ProjectStatus? statusFilter,
    String sortBy,
  ) {
    final normalized = query.toLowerCase();
    final filtered = projects.where((project) {
      if (statusFilter != null && project.status != statusFilter) return false;
      if (normalized.isEmpty) return true;
      final teamNames = state.teams
          .where((team) => project.teamIds.contains(team.teamId))
          .map((team) => team.name)
          .join(' ');
      final managerNames = state.members
          .where((member) => project.managerIds.contains(member.uid))
          .map((member) => member.displayName)
          .join(' ');
      final searchable = [
        project.name,
        project.description,
        project.status.label,
        project.priority.label,
        teamNames,
        managerNames,
      ].join(' ').toLowerCase();
      return searchable.contains(normalized);
    }).toList();

    switch (sortBy) {
      case 'progress':
        filtered.sort((a, b) => _projectMetrics(b, state)
            .progress
            .compareTo(_projectMetrics(a, state).progress));
        break;
      case 'dueDate':
        filtered.sort((a, b) => a.dueDate.compareTo(b.dueDate));
        break;
      default:
        filtered.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
    }

    return filtered;
  }

  static _ProjectMetrics _projectMetrics(Project project, WorkspaceState state) {
    final tasks = state.visibleTasks
        .where((task) => task.projectId == project.projectId)
        .toList();
    final completedTasks =
        tasks.where((task) => task.status == TaskStatus.completed).length;
    final overdueTasks = tasks.where((task) => task.isOverdue).length;
    final progress = tasks.isEmpty
        ? project.progress.clamp(0, 100)
        : ((completedTasks / tasks.length) * 100).round().clamp(0, 100);

    final teamMemberIds = <String>{};
    for (final team in state.teams
        .where((team) => project.teamIds.contains(team.teamId))) {
      teamMemberIds.addAll(team.memberIds);
    }
    teamMemberIds.addAll(project.managerIds);
    for (final task in tasks) {
      teamMemberIds.addAll(task.assignedToIds);
    }

    return _ProjectMetrics(
      taskCount: tasks.length,
      completedTasks: completedTasks,
      overdueTasks: overdueTasks,
      memberCount: teamMemberIds.length,
      progress: progress,
    );
  }

  Future<void> _showProjectDialog(BuildContext context, WidgetRef ref) async {
    final state = ref.read(workspaceProvider);
    final name = TextEditingController();
    final description = TextEditingController();
    final budget = TextEditingController(text: '250000');
    TaskPriority priority = TaskPriority.medium;
    DateTime dueDate = DateTime.now().add(const Duration(days: 30));
    final selectedTeamIds = <String>{};
    final selectedManagerIds = <String>{state.user.uid};
    final managerOptions = state.activePortalMembers
        .where((member) => [
              UserRole.admin,
              UserRole.itAdmin,
              UserRole.projectManager,
              UserRole.teamLead
            ].contains(member.role))
        .toList();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          final formContent = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Project name',
                  hintText: 'Example: Mobile Banking App v2',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: budget,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Budget'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TaskPriority>(
                      initialValue: priority,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: TaskPriority.values
                          .map((item) => DropdownMenuItem(
                              value: item, child: Text(item.label)))
                          .toList(),
                      onChanged: (value) =>
                          setState(() => priority = value ?? priority),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Assign teams',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: state.teams.map((team) {
                  final selected = selectedTeamIds.contains(team.teamId);
                  return FilterChip(
                    selected: selected,
                    label: Text(team.name),
                    onSelected: (value) => setState(() => value
                        ? selectedTeamIds.add(team.teamId)
                        : selectedTeamIds.remove(team.teamId)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text('Project managers / leads',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: managerOptions.map((member) {
                  final selected = selectedManagerIds.contains(member.uid);
                  return FilterChip(
                    selected: selected,
                    label: Text(
                        '${member.displayName} • ${member.role.shortLabel}'),
                    onSelected: (value) => setState(() => value
                        ? selectedManagerIds.add(member.uid)
                        : selectedManagerIds.remove(member.uid)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Due date'),
                subtitle: Text(DateText.compact(dueDate)),
                trailing: const Icon(Icons.calendar_month_rounded),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 900)),
                    initialDate: dueDate,
                  );
                  if (picked != null) setState(() => dueDate = picked);
                },
              ),
            ],
          );

          final livePreview = _ProjectLivePreview(
            name: name.text.trim(),
            description: description.text.trim(),
            budget: num.tryParse(budget.text.trim()) ?? 0,
            priority: priority,
            dueDate: dueDate,
            teamCount: selectedTeamIds.length,
            managerCount: selectedManagerIds.length,
          );

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.folder_copy_rounded, color: AppTheme.blue),
                SizedBox(width: 10),
                Text('Create project'),
              ],
            ),
            content: SizedBox(
              width: 960,
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 760) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: formContent),
                          const SizedBox(width: 22),
                          Expanded(flex: 4, child: livePreview),
                        ],
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        formContent,
                        const SizedBox(height: 18),
                        livePreview,
                      ],
                    );
                  },
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  if (name.text.trim().isEmpty) return;
                  ref.read(workspaceProvider.notifier).createProject(
                        name: name.text,
                        description: description.text.isEmpty
                            ? 'No description provided.'
                            : description.text,
                        dueDate: dueDate,
                        priority: priority,
                        budget: num.tryParse(budget.text) ?? 0,
                        teamIds: selectedTeamIds.toList(),
                        managerIds: selectedManagerIds.toList(),
                      );
                  Navigator.of(dialogContext).pop();
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create project'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusFilterPillBar extends StatelessWidget {
  const _StatusFilterPillBar({
    required this.allProjects,
    required this.selectedStatus,
    required this.onSelected,
  });

  final List<Project> allProjects;
  final ProjectStatus? selectedStatus;
  final ValueChanged<ProjectStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusFilterPill(
          label: 'All',
          count: allProjects.length,
          color: AppTheme.blue,
          selected: selectedStatus == null,
          onTap: () => onSelected(null),
        ),
        ...ProjectStatus.values.map((status) {
          final count = allProjects.where((p) => p.status == status).length;
          return _StatusFilterPill(
            label: status.label,
            count: count,
            color: status.color,
            selected: selectedStatus == status,
            onTap: () => onSelected(status),
          );
        }),
      ],
    );
  }
}

class _StatusFilterPill extends StatelessWidget {
  const _StatusFilterPill({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? color : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : const Color(0xFF334155),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: .22)
                    : color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectSearchBar extends StatelessWidget {
  const _ProjectSearchBar({
    required this.controller,
    required this.resultCount,
    required this.totalCount,
    required this.sortBy,
    required this.hasActiveFilters,
    required this.onChanged,
    required this.onSortChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final int resultCount;
  final int totalCount;
  final String sortBy;
  final bool hasActiveFilters;
  final ValueChanged<String> onChanged;
  final ValueChanged<String?> onSortChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardAlt,
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 260, maxWidth: 520),
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: onClear,
                      ),
                hintText: 'Search project name, status, priority, team, or manager',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<String>(
              value: sortBy,
              isExpanded: true,
              isDense: true,
              decoration: InputDecoration(
                labelText: 'Sort by',
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppTheme.border),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'name', child: Text('Name (A–Z)')),
                DropdownMenuItem(
                    value: 'progress', child: Text('Highest Progress')),
                DropdownMenuItem(value: 'dueDate', child: Text('Due Date')),
              ],
              onChanged: onSortChanged,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Text(
              '$resultCount / $totalCount projects',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          if (hasActiveFilters)
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Clear'),
            ),
        ],
      ),
    );
  }
}

class _ProjectGridCard extends StatelessWidget {
  const _ProjectGridCard({
    required this.project,
    required this.metrics,
    required this.projectCardFields,
    required this.compactMode,
    required this.canEdit,
    required this.canArchive,
    required this.onOpen,
    required this.onStatus,
    required this.onArchive,
  });

  final Project project;
  final _ProjectMetrics metrics;
  final List<String> projectCardFields;
  final bool compactMode;
  final bool canEdit;
  final bool canArchive;
  final VoidCallback onOpen;
  final ValueChanged<ProjectStatus> onStatus;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final status = project.status;
    final progress = metrics.progress.clamp(0, 100) / 100;
    final initial = project.name.trim().isEmpty
        ? 'P'
        : project.name.trim().substring(0, 1).toUpperCase();
    final showProjectName = projectCardFields.contains('projectName');
    final showTaskCount = projectCardFields.contains('taskCount');
    final showProgress = projectCardFields.contains('progress');
    final showDeadline = projectCardFields.contains('deadline');
    final showStatus = projectCardFields.contains('status');
    final showTeam = projectCardFields.contains('team');

    final progressColor = metrics.progress >= 80
        ? AppTheme.success
        : metrics.progress >= 40
            ? AppTheme.blue
            : status.color;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onOpen,
        child: Container(
          padding: EdgeInsets.all(compactMode ? 16 : 20),
          decoration: BoxDecoration(
            border: Border.all(
              color: project.isDelayed
                  ? AppTheme.danger.withValues(alpha: .35)
                  : status == ProjectStatus.active
                      ? AppTheme.blue.withValues(alpha: .28)
                      : AppTheme.border,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 46,
                    width: 46,
                    decoration: BoxDecoration(
                      color: status.color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: status.color,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: showProjectName
                        ? Text(
                            project.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  height: 1.15,
                                ),
                          )
                        : const Text(
                            'Project',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Project actions',
                    onSelected: (value) {
                      if (value == 'open') onOpen();
                      if (value == 'planning') onStatus(ProjectStatus.planning);
                      if (value == 'active') onStatus(ProjectStatus.active);
                      if (value == 'hold') onStatus(ProjectStatus.onHold);
                      if (value == 'review') onStatus(ProjectStatus.review);
                      if (value == 'completed') {
                        onStatus(ProjectStatus.completed);
                      }
                      if (value == 'archive') onArchive();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'open',
                        child: Text('Open details'),
                      ),
                      if (canEdit) const PopupMenuDivider(),
                      if (canEdit)
                        const PopupMenuItem(
                          value: 'planning',
                          child: Text('Move to Planning'),
                        ),
                      if (canEdit)
                        const PopupMenuItem(
                          value: 'active',
                          child: Text('Move to Active'),
                        ),
                      if (canEdit)
                        const PopupMenuItem(
                          value: 'hold',
                          child: Text('Move to On Hold'),
                        ),
                      if (canEdit)
                        const PopupMenuItem(
                          value: 'review',
                          child: Text('Move to Review'),
                        ),
                      if (canEdit)
                        const PopupMenuItem(
                          value: 'completed',
                          child: Text('Mark Completed'),
                        ),
                      if (canArchive) const PopupMenuDivider(),
                      if (canArchive)
                        const PopupMenuItem(
                          value: 'archive',
                          child: Text('Archive'),
                        ),
                    ],
                  ),
                ],
              ),
              if (showStatus || showTeam) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (showStatus)
                      StatusBadge(label: status.label, color: status.color),
                    if (showStatus)
                      StatusBadge(
                        label: project.priority.label,
                        color: project.priority.color,
                      ),
                    if (metrics.overdueTasks > 0)
                      StatusBadge(
                        label: '${metrics.overdueTasks} overdue',
                        color: AppTheme.danger,
                      ),
                  ],
                ),
              ],
              if (showTaskCount || showTeam) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (showTaskCount)
                      Expanded(
                        child: _MiniStat(
                          label: 'Tasks',
                          value: '${metrics.taskCount}',
                          color: AppTheme.blue,
                        ),
                      ),
                    if (showTaskCount) const SizedBox(width: 8),
                    if (showTaskCount)
                      Expanded(
                        child: _MiniStat(
                          label: 'Done',
                          value: '${metrics.completedTasks}',
                          color: AppTheme.success,
                        ),
                      ),
                    if (showTaskCount && showTeam) const SizedBox(width: 8),
                    if (showTeam)
                      Expanded(
                        child: _MiniStat(
                          label: 'Members',
                          value: '${metrics.memberCount}',
                          color: AppTheme.warning,
                        ),
                      ),
                  ],
                ),
              ],
              if (showProgress) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text(
                      'Completion',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${metrics.progress}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: progressColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: compactMode ? 8 : 9,
                    borderRadius: BorderRadius.circular(999),
                    color: progressColor,
                    backgroundColor: progressColor.withValues(alpha: .12),
                  ),
                ),
              ],
              if (showDeadline) ...[
                const Divider(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Due ${DateText.compact(project.dueDate)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: project.isDelayed
                                  ? AppTheme.danger
                                  : AppTheme.muted,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: AppTheme.blue,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectLivePreview extends StatelessWidget {
  const _ProjectLivePreview({
    required this.name,
    required this.description,
    required this.budget,
    required this.priority,
    required this.dueDate,
    required this.teamCount,
    required this.managerCount,
  });

  final String name;
  final String description;
  final num budget;
  final TaskPriority priority;
  final DateTime dueDate;
  final int teamCount;
  final int managerCount;

  @override
  Widget build(BuildContext context) {
    final displayName = name.isEmpty ? 'Untitled Project' : name;
    final initial = displayName.characters.first.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.blue.withValues(alpha: .05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.blue.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_rounded,
                  size: 15, color: AppTheme.blue),
              const SizedBox(width: 6),
              const Text(
                'Live Preview',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.blue,
                ),
              ),
              const Spacer(),
              StatusBadge(
                label: name.isEmpty ? 'Draft' : 'Ready',
                color: name.isEmpty ? AppTheme.warning : AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.blueSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: AppTheme.blue,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  description.isEmpty
                      ? 'Project description will appear here as you type...'
                      : description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    const StatusBadge(
                      label: 'Planning',
                      color: AppTheme.blue,
                    ),
                    StatusBadge(
                      label: priority.label,
                      color: priority.color,
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        label: 'Teams',
                        value: '$teamCount',
                        color: AppTheme.blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniStat(
                        label: 'Managers',
                        value: '$managerCount',
                        color: AppTheme.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Budget: $budget • Due ${DateText.compact(dueDate)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.muted,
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: color,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyProjectsCard extends StatelessWidget {
  const _EmptyProjectsCard({
    required this.hasActiveFilters,
    required this.onClear,
  });

  final bool hasActiveFilters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppTheme.blue.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.folder_off_rounded,
              size: 42, color: AppTheme.muted),
          const SizedBox(height: 10),
          const Text(
            'No matching projects',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'Try clearing your search or status filter.'
                : 'Create a project to get started.',
            style: const TextStyle(color: AppTheme.muted),
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Clear filters'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProjectMetrics {
  const _ProjectMetrics({
    required this.taskCount,
    required this.completedTasks,
    required this.overdueTasks,
    required this.memberCount,
    required this.progress,
  });

  final int taskCount;
  final int completedTasks;
  final int overdueTasks;
  final int memberCount;
  final int progress;
}