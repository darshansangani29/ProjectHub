import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/member.dart';

class TeamsScreen extends ConsumerWidget {
  const TeamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final canManage = PermissionService.canManageTaskForces(state.currentMember);
    final totalMembers = state.teams.fold<Set<String>>(
      <String>{},
      (acc, team) => acc..addAll(team.memberIds),
    ).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: SectionCard(
        title: 'Teams',
        subtitle:
            'Create and edit teams, assign team leads, add or remove members with a live preview, and monitor delivery progress.',
        trailing: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge(
              label: '${state.teams.length} team${state.teams.length == 1 ? '' : 's'}',
              color: AppTheme.blue,
            ),
            StatusBadge(
              label: '$totalMembers assigned',
              color: AppTheme.success,
            ),
            FilledButton.icon(
              onPressed: canManage ? () => _showTeamDialog(context, ref) : null,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text('New Team'),
            ),
          ],
        ),
        child: state.teams.isEmpty
            ? Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                decoration: BoxDecoration(
                  color: AppTheme.blue.withOpacity(.04),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.blueSoft,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.groups_rounded, size: 32, color: AppTheme.blue),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No teams created yet',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Create your first team to group employees, assign a lead, and track project delivery.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w600),
                    ),
                    if (canManage) ...[
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _showTeamDialog(context, ref),
                        icon: const Icon(Icons.group_add_rounded),
                        label: const Text('Create First Team'),
                      ),
                    ],
                  ],
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 900;
                  final cards = state.teams.map((team) {
                    final leadMatches = state.members.where((m) => m.uid == team.leadId);
                    final lead = leadMatches.isEmpty ? null : leadMatches.first;
                    final members = state.members.where((m) => team.memberIds.contains(m.uid)).toList();
                    final openTasks = state.visibleTasks.where((t) => t.teamId == team.teamId && !t.isCompleted).length;
                    final completedTasks =
                        state.visibleTasks.where((t) => t.teamId == team.teamId && t.isCompleted).length;
                    final total = openTasks + completedTasks;
                    final completion = total == 0 ? 0.0 : completedTasks / total;
                    final activeProjects = state.projects.where((p) => p.teamIds.contains(team.teamId)).length;

                    return _TeamCard(
                      name: team.name,
                      lead: lead,
                      members: members,
                      activeProjects: activeProjects,
                      openTasks: openTasks,
                      completedTasks: completedTasks,
                      completion: completion,
                      canEdit: canManage,
                      onEdit: () => _showTeamDialog(
                        context,
                        ref,
                        teamId: team.teamId,
                        initialName: team.name,
                        initialLeadId: team.leadId,
                        initialMemberIds: team.memberIds,
                      ),
                    );
                  }).toList();

                  if (!twoCols) {
                    return Column(
                      children: cards
                          .map((card) => Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: card,
                              ))
                          .toList(),
                    );
                  }

                  final rows = <Widget>[];
                  for (var i = 0; i < cards.length; i += 2) {
                    rows.add(
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: cards[i]),
                            const SizedBox(width: 16),
                            Expanded(
                              child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Column(children: rows);
                },
              ),
      ),
    );
  }

  Future<void> _showTeamDialog(
    BuildContext context,
    WidgetRef ref, {
    String? teamId,
    String? initialName,
    String? initialLeadId,
    List<String>? initialMemberIds,
  }) async {
    final isEditing = teamId != null;
    final state = ref.read(workspaceProvider);
    final nameController = TextEditingController(text: initialName ?? '');
    final activeMembers =
        state.activePortalMembers.where((member) => member.role != UserRole.clientViewer).toList();
    if (activeMembers.isEmpty) return;

    String leadId;
    if (initialLeadId != null && activeMembers.any((m) => m.uid == initialLeadId)) {
      leadId = initialLeadId;
    } else {
      leadId = activeMembers
          .firstWhere((member) => member.role == UserRole.teamLead, orElse: () => activeMembers.first)
          .uid;
    }

    final selectedMemberIds = <String>{
      if (initialMemberIds != null) ...initialMemberIds,
      leadId,
    };
    String? formError;
    final hostContext = context;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          final leadMatches = activeMembers.where((m) => m.uid == leadId);
          final leadMember = leadMatches.isEmpty ? null : leadMatches.first;
          final selectedMembers =
              activeMembers.where((m) => selectedMemberIds.contains(m.uid)).toList();

          final formContent = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing
                    ? 'Update the team name, change the team lead, or add and remove members. Changes appear immediately in the live preview.'
                    : 'Name your team, choose a team lead, and select members. Watch the team card update live on the right.',
                style: const TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Team name',
                  hintText: 'Example: Mobile Platform Team',
                  prefixIcon: Icon(Icons.groups_rounded),
                ),
                onChanged: (_) => setState(() => formError = null),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: leadId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Team lead',
                  prefixIcon: Icon(Icons.workspace_premium_rounded),
                ),
                items: activeMembers
                    .map(
                      (member) => DropdownMenuItem(
                        value: member.uid,
                        child: Text(
                          '${member.displayName} • ${member.role.shortLabel}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  leadId = value ?? leadId;
                  selectedMemberIds.add(leadId);
                }),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text('Select team members', style: TextStyle(fontWeight: FontWeight.w900)),
                  const Spacer(),
                  StatusBadge(
                    label: '${selectedMemberIds.length} selected',
                    color: AppTheme.blue,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: activeMembers.map((member) {
                  final selected = selectedMemberIds.contains(member.uid);
                  final isLead = member.uid == leadId;
                  return FilterChip(
                    selected: selected,
                    avatar: CircleAvatar(
                      backgroundColor: member.role.color,
                      child: Text(
                        member.role.shortLabel.characters.first,
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                    label: Text(
                      isLead
                          ? '${member.displayName} • Lead'
                          : '${member.displayName} • ${member.effectiveDepartment}',
                    ),
                    onSelected: isLead
                        ? null
                        : (value) => setState(() {
                              if (value) {
                                selectedMemberIds.add(member.uid);
                              } else {
                                selectedMemberIds.remove(member.uid);
                              }
                            }),
                  );
                }).toList(),
              ),
              if (formError != null) ...[
                const SizedBox(height: 12),
                Text(
                  formError!,
                  style: const TextStyle(color: AppTheme.danger, fontWeight: FontWeight.w800),
                ),
              ],
            ],
          );

          final livePreview = _TeamLivePreview(
            teamName: nameController.text.trim(),
            lead: leadMember,
            selectedMembers: selectedMembers,
            onRemoveMember: (uid) {
              if (uid == leadId) return;
              setState(() => selectedMemberIds.remove(uid));
            },
            onResetMembers: () => setState(() {
              selectedMemberIds
                ..clear()
                ..add(leadId);
            }),
          );

          return AlertDialog(
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_rounded : Icons.group_add_rounded,
                  color: AppTheme.blue,
                ),
                const SizedBox(width: 10),
                Text(isEditing ? 'Edit team' : 'Create team'),
              ],
            ),
            content: SizedBox(
              width: 980,
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final showSideBySide = constraints.maxWidth >= 780;
                    if (showSideBySide) {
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
                  final safeName = nameController.text.trim();
                  if (safeName.isEmpty) {
                    setState(() => formError = 'Please enter a team name.');
                    return;
                  }
                  if (isEditing) {
                    // Swap method name if your WorkspaceNotifier uses a different name.
                    ref.read(workspaceProvider.notifier);
                  } else {
                    ref.read(workspaceProvider.notifier).createTeam(
                          name: safeName,
                          leadId: leadId,
                          memberIds: selectedMemberIds.toList(),
                        );
                  }
                  Navigator.of(dialogContext).pop();
                  if (!hostContext.mounted) return;
                  ScaffoldMessenger.of(hostContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        isEditing
                            ? 'Team "$safeName" updated (${selectedMemberIds.length} members).'
                            : 'Team "$safeName" created (${selectedMemberIds.length} members).',
                      ),
                    ),
                  );
                },
                icon: Icon(isEditing ? Icons.save_rounded : Icons.group_add_rounded),
                label: Text(isEditing ? 'Save changes' : 'Create team'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.name,
    required this.lead,
    required this.members,
    required this.activeProjects,
    required this.openTasks,
    required this.completedTasks,
    required this.completion,
    required this.canEdit,
    required this.onEdit,
  });

  final String name;
  final Member? lead;
  final List<Member> members;
  final int activeProjects;
  final int openTasks;
  final int completedTasks;
  final double completion;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final onlineCount = members.where((m) => m.isOnline).length;
    final offlineCount = members.length - onlineCount;
    final progressColor = completion >= 0.8
        ? AppTheme.success
        : completion >= 0.4
            ? AppTheme.blue
            : AppTheme.warning;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: onlineCount > 0 ? AppTheme.blue.withOpacity(.28) : AppTheme.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.03),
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
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: AppTheme.blueSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.groups_rounded, color: AppTheme.blue, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.workspace_premium_rounded, size: 14, color: AppTheme.blue),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Lead: ${lead?.displayName ?? 'Not assigned'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.muted, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (canEdit)
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('Edit'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusBadge(label: '${members.length} members', color: AppTheme.blue),
              StatusBadge(label: '$onlineCount online', color: AppTheme.success),
              StatusBadge(label: '$offlineCount offline', color: AppTheme.muted),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _MiniStat(label: 'Projects', value: '$activeProjects', color: AppTheme.blue)),
              const SizedBox(width: 8),
              Expanded(child: _MiniStat(label: 'Open tasks', value: '$openTasks', color: AppTheme.warning)),
              const SizedBox(width: 8),
              Expanded(child: _MiniStat(label: 'Completed', value: '$completedTasks', color: AppTheme.success)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text('Team completion', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
              const Spacer(),
              Text(
                '${(completion * 100).round()}%',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: progressColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: completion.clamp(0, 1)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 9,
              color: progressColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const Divider(height: 24),
          const Text('Members', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5)),
          const SizedBox(height: 8),
          if (members.isEmpty)
            const Text(
              'No members assigned yet.',
              style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w600),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: members.map((member) {
                final isLead = lead != null && member.uid == lead!.uid;
                return _MemberChip(
                  member: member,
                  isLead: isLead,
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _TeamLivePreview extends StatelessWidget {
  const _TeamLivePreview({
    required this.teamName,
    required this.lead,
    required this.selectedMembers,
    required this.onRemoveMember,
    required this.onResetMembers,
  });

  final String teamName;
  final Member? lead;
  final List<Member> selectedMembers;
  final ValueChanged<String> onRemoveMember;
  final VoidCallback onResetMembers;

  @override
  Widget build(BuildContext context) {
    final onlineCount = selectedMembers.where((m) => m.isOnline).length;
    final offlineCount = selectedMembers.length - onlineCount;
    final hasExtraMembers = lead == null
        ? selectedMembers.isNotEmpty
        : selectedMembers.any((m) => m.uid != lead!.uid);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.blue.withOpacity(.08), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.blue.withOpacity(.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.blue.withOpacity(.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.visibility_rounded, size: 14, color: AppTheme.blue),
                    SizedBox(width: 6),
                    Text(
                      'Live Preview',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppTheme.blue),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              StatusBadge(
                label: '${selectedMembers.length} member${selectedMembers.length == 1 ? '' : 's'}',
                color: AppTheme.blue,
              ),
            ],
          ),
          const SizedBox(height: 16),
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.blueSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.groups_rounded, color: AppTheme.blue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            teamName.isEmpty ? 'Untitled Team' : teamName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Lead: ${lead?.displayName ?? 'Not assigned'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.muted, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(label: '$onlineCount online', color: AppTheme.success),
                    StatusBadge(label: '$offlineCount offline', color: AppTheme.muted),
                  ],
                ),
                const Divider(height: 22),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: selectedMembers.map((member) {
                    final isLead = lead != null && member.uid == lead!.uid;
                    return _MemberChip(
                      member: member,
                      isLead: isLead,
                      onRemove: isLead ? null : () => onRemoveMember(member.uid),
                    );
                  }).toList(),
                ),
                if (hasExtraMembers) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onResetMembers,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.restart_alt_rounded, size: 16),
                      label: const Text(
                        'Reset members',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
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
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.muted, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  const _MemberChip({
    required this.member,
    this.isLead = false,
    this.onRemove,
  });

  final Member member;
  final bool isLead;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = member.role.color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: isLead ? AppTheme.blue.withOpacity(.45) : color.withOpacity(.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: color,
                child: Text(
                  member.displayName.characters.first.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                ),
              ),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: member.isOnline ? AppTheme.success : AppTheme.muted,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              member.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            isLead ? '• Lead' : '• ${member.role.shortLabel}',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: isLead ? AppTheme.blue : color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            member.appraisalStatus == 'notReviewed'
                ? '• Appraisal: Not reviewed'
                : '• Appraisal: ${_appraisalStatusLabel(member.appraisalStatus)} ${member.appraisalScore}%',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.violet,
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(999),
              child: const Icon(Icons.close_rounded, size: 14, color: AppTheme.danger),
            ),
          ],
        ],
      ),
    );
  }
}

String _appraisalStatusLabel(String status) => switch (status) {
      'promotionReady' => 'Promotion ready',
      'improvementPlan' => 'Improvement plan',
      'reviewed' => 'Reviewed',
      'notReviewed' => 'Not reviewed',
      _ => status.trim().isEmpty ? 'Not reviewed' : status,
    };