import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/firebase/auth_service.dart';
import '../../../data/models/member.dart';

class EmployeesScreen extends ConsumerWidget {
  const EmployeesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final currentMember = state.currentMember;
    final canInvite = PermissionService.canInviteMembers(currentMember);
    final canChangeRoles = PermissionService.canManagePeople(currentMember);
    final onlineCount = state.onlineMembers.length;
    final offlineCount = state.offlineMembers.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: SectionCard(
        title: 'Employees',
        subtitle: 'Manage employee profiles, workload, availability, roles, and working projects from the admin web panel.',
        trailing: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge(label: '$onlineCount online', color: AppTheme.success),
            StatusBadge(label: '$offlineCount offline', color: AppTheme.muted),
            if (canChangeRoles) StatusBadge(label: 'Role upgrade enabled', color: AppTheme.blue),
            FilledButton.icon(
              onPressed: canInvite ? () => _showInviteDialog(context, ref) : null,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Invite Employee'),
            ),
          ],
        ),
        child: Column(
          children: state.members.map((member) {
            final roleActive = state.isPortalPostActive(member.role);
            final assignedTasks = state.tasks.where((task) => task.assignedToIds.contains(member.uid)).toList();
            final completed = assignedTasks.where((task) => task.status == TaskStatus.completed).length;
            final openTasks = assignedTasks.length - completed;
            final completion = assignedTasks.isEmpty ? 0.0 : completed / assignedTasks.length;
            final workingProjects = state.projects
                .where((project) => member.projectIds.contains(project.projectId) || assignedTasks.any((task) => task.projectId == project.projectId))
                .toList();
            final memberTeams = state.teams.where((team) => team.memberIds.contains(member.uid)).toList();
            final capacityUsed = (openTasks * 8 / member.capacityHoursPerWeek).clamp(0, 1).toDouble();
            final canEditThisRole = canChangeRoles && member.uid != state.user.uid;
            return _EmployeeCard(
              member: member,
              roleActive: roleActive,
              openTasks: openTasks,
              assignedTasks: assignedTasks.length,
              completedTasks: completed,
              completion: completion,
              capacityUsed: capacityUsed,
              projects: workingProjects.map((p) => p.name).toList(),
              teams: memberTeams.map((t) => t.name).toList(),
              lastSeenText: _presenceDetail(member),
              canChangeRole: canEditThisRole,
              onChangeRole: () => _showRoleDialog(context, ref, member),
            );
          }).toList(),
        ),
      ),
    );
  }

  static String _presenceDetail(Member member) {
    if (member.isOnline) return member.available ? 'Online • Available' : 'Online • Busy';
    if (member.lastSeenAt == null) return 'Offline';
    return 'Offline • Last seen ${DateText.compact(member.lastSeenAt!)}';
  }

  Future<void> _showRoleDialog(BuildContext context, WidgetRef ref, Member member) async {
    final state = ref.read(workspaceProvider);
    var roleOptions = state.activePortalRoles.toList();
    if (roleOptions.isEmpty) roleOptions = UserRole.values.toList();
    if (state.currentMember.role != UserRole.superAdmin) {
      roleOptions = roleOptions.where((role) => role != UserRole.superAdmin).toList();
    }
    if (!roleOptions.contains(member.role) && state.isPortalPostActive(member.role)) {
      roleOptions = [member.role, ...roleOptions];
    }
    if (roleOptions.isEmpty) roleOptions = [member.role];
    var selectedRole = roleOptions.contains(member.role) ? member.role : roleOptions.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Upgrade / downgrade role'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(member.displayName, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(member.email, style: const TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                DropdownButtonFormField<UserRole>(
                  value: selectedRole,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'New role / post'),
                  items: roleOptions
                      .map(
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(
                            '${role.label} • ${role.department}',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setDialogState(() => selectedRole = value ?? selectedRole),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selectedRole.color.withOpacity(.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selectedRole.color.withOpacity(.22)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.admin_panel_settings_rounded, color: selectedRole.color),
                      const SizedBox(width: 10),
                      Expanded(child: Text(selectedRole.description, style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            FilledButton.icon(
              onPressed: selectedRole == member.role ? null : () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.swap_vert_rounded),
              label: const Text('Apply role'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !context.mounted) return;
    ref.read(workspaceProvider.notifier).updateMemberRole(uid: member.uid, role: selectedRole);
    final error = ref.read(workspaceProvider).lastError;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error ?? '${member.displayName} role updated to ${selectedRole.label}.')));
  }

  Future<void> _showInviteDialog(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    final department = TextEditingController();
    final jobTitle = TextEditingController();
    const locationOptions = <String>['Remote', 'On-site'];
    String location = locationOptions.first;
    final capacity = TextEditingController(text: '40');
    final taskForceName = TextEditingController();
    final state = ref.read(workspaceProvider);
    var activeRoles = state.activePortalRoles
        .where((role) =>
            !role.isCorePortalPost ||
            role == UserRole.admin ||
            role == UserRole.accountant)
        .toList();
    if (!activeRoles.contains(UserRole.accountant)) {
      activeRoles = <UserRole>[
        ...activeRoles,
        UserRole.accountant,
      ];
    }
    if (activeRoles.isEmpty) activeRoles = <UserRole>[UserRole.employee];
    UserRole role = activeRoles.contains(UserRole.developer) ? UserRole.developer : activeRoles.first;
    bool createTaskForce = false;
    bool obscurePassword = true;
    bool generatingUid = false;
    bool saving = false;
    String? generatedUid;
    String? formError;
    final selectedMemberIds = <String>{};
    final auth = AuthService();
    final hostContext = context;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          final selectedTaskForceMembers = state.activePortalMembers
              .where((member) => selectedMemberIds.contains(member.uid))
              .toList();

          final formContent = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'HR can add a new employee, choose the post/role, set a sign-in password, generate a real Firebase UID, and optionally create a company task force in the same flow.',
                style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth > 500;
                  final locked = generatedUid != null;
                  final first = Column(
                    children: [
                      TextField(
                        controller: name,
                        enabled: !locked && !generatingUid,
                        decoration: const InputDecoration(labelText: 'Full name'),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: email,
                        enabled: !locked && !generatingUid,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                        onChanged: (_) => setState(() {
                          if (generatedUid != null) generatedUid = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: password,
                        enabled: !locked && !generatingUid,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          helperText: 'Employee signs in with this password. At least 6 characters.',
                          helperMaxLines: 2,
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => obscurePassword = !obscurePassword),
                            icon: Icon(obscurePassword ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                          ),
                        ),
                        onChanged: (_) => setState(() {
                          if (generatedUid != null) generatedUid = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<UserRole>(
                        value: role,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Role / Post'),
                        items: activeRoles
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(
                                  '${item.label} • ${item.department}',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: generatingUid ? null : (value) => setState(() => role = value ?? role),
                      ),
                    ],
                  );
                  final second = Column(
                    children: [
                      TextField(
                        controller: department,
                        decoration: InputDecoration(labelText: 'Department', hintText: role.department),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: jobTitle,
                        decoration: InputDecoration(labelText: 'Job title', hintText: role.label),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: location,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Location'),
                        items: locationOptions
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => location = value ?? location),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: capacity,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Capacity hours / week'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  );
                  if (!twoCols) return Column(children: [first, const SizedBox(height: 12), second]);
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: first), const SizedBox(width: 14), Expanded(child: second)]);
                },
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.blue.withOpacity(.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.blue.withOpacity(.22)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          generatedUid != null ? Icons.verified_rounded : Icons.fingerprint_rounded,
                          color: generatedUid != null ? AppTheme.success : AppTheme.blue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text('Firebase UID', style: TextStyle(fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      generatedUid == null
                          ? 'Generate a real Firebase user id for this email and password. That id is saved on the company member document and users/{uid}, so sign-in can find this employee.'
                          : 'This UID is paired with the employee record when you add them. Share the email and password with the employee.',
                      style: const TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w700),
                    ),
                    if (generatedUid != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.success.withOpacity(.35)),
                        ),
                        child: SelectableText(
                          generatedUid!,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: generatedUid!));
                              if (!hostContext.mounted) return;
                              ScaffoldMessenger.of(hostContext).showSnackBar(const SnackBar(content: Text('Firebase UID copied.')));
                            },
                            icon: const Icon(Icons.copy_rounded),
                            label: const Text('Copy UID'),
                          ),
                          TextButton(
                            onPressed: generatingUid || saving
                                ? null
                                : () => setState(() {
                                      generatedUid = null;
                                      formError = null;
                                    }),
                            child: const Text('Change email or password'),
                          ),
                        ],
                      ),
                    ],
                    if (formError != null) ...[
                      const SizedBox(height: 10),
                      Text(formError!, style: const TextStyle(color: AppTheme.danger, fontWeight: FontWeight.w800)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: EdgeInsets.all(createTaskForce ? 14 : 10),
                decoration: BoxDecoration(
                  color: createTaskForce ? AppTheme.blue.withOpacity(.05) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: createTaskForce ? AppTheme.blue.withOpacity(.30) : AppTheme.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: createTaskForce,
                      title: const Text('Create company task force now', style: TextStyle(fontWeight: FontWeight.w900)),
                      subtitle: const Text('Turn on to configure a team and preview it live on the right.'),
                      onChanged: (value) => setState(() => createTaskForce = value),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: !createTaskForce
                          ? const SizedBox.shrink()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                TextField(
                                  controller: taskForceName,
                                  decoration: const InputDecoration(
                                    labelText: 'Task force name',
                                    hintText: 'Example: Mobile Delivery Task Force',
                                    prefixIcon: Icon(Icons.groups_rounded),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    const Text(
                                      'Add existing members',
                                      style: TextStyle(fontWeight: FontWeight.w900),
                                    ),
                                    const Spacer(),
                                    StatusBadge(
                                      label: '${selectedMemberIds.length} selected',
                                      color: selectedMemberIds.isEmpty ? AppTheme.muted : AppTheme.blue,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (state.activePortalMembers.isEmpty)
                                  const Text(
                                    'No existing active members available to add.',
                                    style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w600),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: state.activePortalMembers.map((member) {
                                      final selected = selectedMemberIds.contains(member.uid);
                                      return FilterChip(
                                        selected: selected,
                                        label: Text('${member.displayName} • ${member.role.shortLabel}'),
                                        avatar: CircleAvatar(
                                          backgroundColor: member.role.color,
                                          child: Text(
                                            member.role.shortLabel.characters.first,
                                            style: const TextStyle(color: Colors.white, fontSize: 10),
                                          ),
                                        ),
                                        onSelected: (value) => setState(() {
                                          if (value) {
                                            selectedMemberIds.add(member.uid);
                                          } else {
                                            selectedMemberIds.remove(member.uid);
                                          }
                                        }),
                                      );
                                    }).toList(),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final livePreview = _EmployeeLivePreview(
            name: name.text.trim(),
            email: email.text.trim(),
            role: role,
            department: department.text.trim(),
            jobTitle: jobTitle.text.trim(),
            location: location,
            capacityHours: num.tryParse(capacity.text.trim()) ?? 40,
            firebaseUid: generatedUid,
            createTaskForce: createTaskForce,
            taskForceName: taskForceName.text.trim(),
            selectedTaskForceMembers: selectedTaskForceMembers,
            onClearTaskForceMembers: () => setState(() => selectedMemberIds.clear()),
          );

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.person_add_alt_1_rounded, color: AppTheme.blue),
                SizedBox(width: 10),
                Text('Add employee / task force'),
              ],
            ),
            content: SizedBox(
              width: 1040,
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final showSideBySide = constraints.maxWidth >= 820;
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
                onPressed: saving || generatingUid ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              _CreativeGenerateUidButton(
                isGenerating: generatingUid,
                isGenerated: generatedUid != null,
                onPressed: generatingUid || saving || generatedUid != null
                    ? null
                    : () async {
                        final safeName = name.text.trim();
                        final safeEmail = email.text.trim();
                        final safePassword = password.text;
                        if (safeName.isEmpty || safeEmail.isEmpty) {
                          setState(() => formError = 'Enter the employee name and email first.');
                          return;
                        }
                        if (!AppConfig.useFirebase) {
                          setState(() => formError = 'Firebase is turned off, so a real UID cannot be created.');
                          return;
                        }
                        setState(() {
                          generatingUid = true;
                          formError = null;
                        });
                        try {
                          final uid = await auth.provisionEmployeeAccount(
                            email: safeEmail,
                            password: safePassword,
                            displayName: safeName,
                          );
                          if (!dialogContext.mounted) return;
                          setState(() {
                            generatedUid = uid;
                            generatingUid = false;
                          });
                        } catch (error) {
                          if (!dialogContext.mounted) return;
                          setState(() {
                            generatingUid = false;
                            formError = AuthService.friendlyAuthError(error);
                          });
                        }
                      },
              ),
              FilledButton.icon(
                onPressed: saving || generatingUid || generatedUid == null
                    ? null
                    : () async {
                        setState(() {
                          saving = true;
                          formError = null;
                        });
                        final error = await ref.read(workspaceProvider.notifier).addEmployeeWithTaskForce(
                              name: name.text,
                              email: email.text,
                              role: role,
                              department: department.text,
                              jobTitle: jobTitle.text,
                              location: location,
                              capacityHoursPerWeek: num.tryParse(capacity.text) ?? 40,
                              taskForceName: createTaskForce ? taskForceName.text : null,
                              taskForceMemberIds: selectedMemberIds.toList(),
                              firebaseUid: generatedUid,
                            );
                        if (!dialogContext.mounted) return;
                        if (error != null) {
                          setState(() {
                            saving = false;
                            formError = error;
                          });
                          return;
                        }
                        final uid = generatedUid!;
                        Navigator.of(dialogContext).pop();
                        if (!hostContext.mounted) return;
                        ScaffoldMessenger.of(hostContext).showSnackBar(
                          SnackBar(content: Text(createTaskForce ? 'Employee and task force added. Firebase UID: $uid' : 'Employee added. Firebase UID: $uid')),
                        );
                      },
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(saving ? 'Saving…' : 'Add employee'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CreativeGenerateUidButton extends StatefulWidget {
  const _CreativeGenerateUidButton({
    required this.isGenerating,
    required this.isGenerated,
    required this.onPressed,
  });

  final bool isGenerating;
  final bool isGenerated;
  final VoidCallback? onPressed;

  @override
  State<_CreativeGenerateUidButton> createState() => _CreativeGenerateUidButtonState();
}

class _CreativeGenerateUidButtonState extends State<_CreativeGenerateUidButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isGenerating && !widget.isGenerated;

    final List<Color> gradientColors;
    if (widget.isGenerated) {
      gradientColors = [AppTheme.success, const Color(0xFF10B981)];
    } else if (enabled) {
      gradientColors = [const Color(0xFF2563EB), const Color(0xFF7C3AED)];
    } else {
      gradientColors = [AppTheme.blue.withOpacity(0.55), const Color(0xFF7C3AED).withOpacity(0.55)];
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && enabled ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: (widget.isGenerated ? AppTheme.success : const Color(0xFF6366F1)).withOpacity(_hovered && enabled ? 0.38 : 0.22),
                blurRadius: _hovered && enabled ? 16 : 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: widget.isGenerating
                          ? const SizedBox(
                              key: ValueKey('loading'),
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : widget.isGenerated
                              ? const Icon(
                                  Icons.verified_rounded,
                                  key: ValueKey('done'),
                                  size: 18,
                                  color: Colors.white,
                                )
                              : const Icon(
                                  Icons.auto_awesome_rounded,
                                  key: ValueKey('idle'),
                                  size: 18,
                                  color: Colors.white,
                                ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.isGenerating
                          ? 'Forging UID…'
                          : widget.isGenerated
                              ? 'UID Generated'
                              : 'Generate UID',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeeLivePreview extends StatelessWidget {
  const _EmployeeLivePreview({
    required this.name,
    required this.email,
    required this.role,
    required this.department,
    required this.jobTitle,
    required this.location,
    required this.capacityHours,
    required this.firebaseUid,
    required this.createTaskForce,
    required this.taskForceName,
    required this.selectedTaskForceMembers,
    required this.onClearTaskForceMembers,
  });

  final String name;
  final String email;
  final UserRole role;
  final String department;
  final String jobTitle;
  final String location;
  final num capacityHours;
  final String? firebaseUid;
  final bool createTaskForce;
  final String taskForceName;
  final List<Member> selectedTaskForceMembers;
  final VoidCallback onClearTaskForceMembers;

  @override
  Widget build(BuildContext context) {
    final displayName = name.isEmpty ? 'New Employee' : name;
    final displayEmail = email.isEmpty ? 'employee@company.com' : email;
    final displayDepartment = department.isEmpty ? role.department : department;
    final displayTitle = jobTitle.isEmpty ? role.label : jobTitle;
    final initial = displayName.characters.first.toUpperCase();
    final totalTaskForceCount = selectedTaskForceMembers.length + 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            role.color.withOpacity(.07),
            Colors.white,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: role.color.withOpacity(.22)),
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
                label: firebaseUid != null ? 'UID Ready' : 'Draft',
                color: firebaseUid != null ? AppTheme.success : AppTheme.warning,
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
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: role.color.withOpacity(.14),
                      foregroundColor: role.color,
                      child: Text(initial, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w600, fontSize: 13),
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
                    StatusBadge(label: role.label, color: role.color),
                    StatusBadge(
                      label: location,
                      color: location == 'Remote' ? AppTheme.blue : AppTheme.success,
                    ),
                  ],
                ),
                const Divider(height: 24),
                _PreviewRow(icon: Icons.badge_rounded, label: 'Job title', value: displayTitle),
                _PreviewRow(icon: Icons.apartment_rounded, label: 'Department', value: displayDepartment),
                _PreviewRow(icon: Icons.schedule_rounded, label: 'Capacity', value: '${capacityHours}h / week'),
                _PreviewRow(
                  icon: Icons.fingerprint_rounded,
                  label: 'Firebase UID',
                  value: firebaseUid ?? 'Not generated yet',
                  highlight: firebaseUid != null,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !createTaskForce
                ? const SizedBox.shrink()
                : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.blue.withOpacity(.30)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.blue.withOpacity(.10),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.groups_rounded, size: 18, color: AppTheme.blue),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Task Force Preview',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.blue),
                                  ),
                                  Text(
                                    taskForceName.isEmpty ? 'Untitled Task Force' : taskForceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label: '$totalTaskForceCount member${totalTaskForceCount == 1 ? '' : 's'}',
                              color: AppTheme.blue,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MemberPreviewChip(
                              name: displayName,
                              roleLabel: 'New',
                              color: role.color,
                            ),
                            ...selectedTaskForceMembers.map(
                              (member) => _MemberPreviewChip(
                                name: member.displayName,
                                roleLabel: member.role.shortLabel,
                                color: member.role.color,
                              ),
                            ),
                          ],
                        ),
                        if (selectedTaskForceMembers.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: onClearTaskForceMembers,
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
          ),
        ],
      ),
    );
  }
}

class _MemberPreviewChip extends StatelessWidget {
  const _MemberPreviewChip({
    required this.name,
    required this.roleLabel,
    required this.color,
  });

  final String name;
  final String roleLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 9,
            backgroundColor: color,
            child: Text(
              name.characters.first.toUpperCase(),
              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '• $roleLabel',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: highlight ? AppTheme.success : AppTheme.muted),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppTheme.muted, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: highlight ? AppTheme.success : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    required this.member,
    required this.roleActive,
    required this.openTasks,
    required this.assignedTasks,
    required this.completedTasks,
    required this.completion,
    required this.capacityUsed,
    required this.projects,
    required this.teams,
    required this.lastSeenText,
    required this.canChangeRole,
    required this.onChangeRole,
  });

  final Member member;
  final bool roleActive;
  final int openTasks;
  final int assignedTasks;
  final int completedTasks;
  final double completion;
  final double capacityUsed;
  final List<String> projects;
  final List<String> teams;
  final String lastSeenText;
  final bool canChangeRole;
  final VoidCallback onChangeRole;

  @override
  Widget build(BuildContext context) {
    final presenceColor = member.isOnline ? AppTheme.success : AppTheme.muted;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: member.isOnline ? AppTheme.success.withOpacity(.28) : AppTheme.border,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: member.role.color.withOpacity(.10),
                        foregroundColor: member.role.color,
                        child: Text(
                          member.displayName.characters.first.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      Positioned(
                        right: 1,
                        bottom: 1,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: presenceColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                member.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _PresencePill(isOnline: member.isOnline),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(member.email),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          StatusBadge(label: member.role.label, color: roleActive ? member.role.color : Colors.grey),
                          StatusBadge(label: roleActive ? 'Post active' : 'Post off', color: roleActive ? AppTheme.success : AppTheme.danger),
                          StatusBadge(label: member.available ? 'Available' : 'Busy', color: member.available ? AppTheme.success : AppTheme.warning),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
              if (canChangeRole) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onChangeRole,
                  icon: const Icon(Icons.swap_vert_rounded),
                  label: const Text('Upgrade / downgrade role'),
                ),
              ],
            ],
          );

          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoLine(label: 'Firebase UID', value: member.uid),
              _InfoLine(label: 'Job title', value: member.effectiveJobTitle),
              _InfoLine(label: 'Department', value: member.effectiveDepartment),
              _InfoLine(label: 'Location', value: member.location),
              _InfoLine(label: 'Presence', value: lastSeenText),
              _InfoLine(label: 'Teams', value: teams.isEmpty ? 'No team assigned' : teams.join(', ')),
              _InfoLine(label: 'Working projects', value: projects.isEmpty ? 'No active project' : projects.join(', ')),
            ],
          );

          final metrics = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProgressLine(label: 'Task completion', value: completion, text: '$completedTasks/$assignedTasks completed', color: AppTheme.success),
              const SizedBox(height: 12),
              _ProgressLine(label: 'Capacity used', value: capacityUsed, text: '$openTasks open tasks • ${member.capacityHoursPerWeek}h/week', color: capacityUsed > .85 ? AppTheme.danger : AppTheme.blue),
            ],
          );

          if (compact) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, const SizedBox(height: 16), info, const SizedBox(height: 16), metrics]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 5, child: header), const SizedBox(width: 18), Expanded(flex: 5, child: info), const SizedBox(width: 18), Expanded(flex: 4, child: metrics)]);
        },
      ),
    );
  }
}

class _PresencePill extends StatelessWidget {
  const _PresencePill({required this.isOnline});

  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final color = isOnline ? AppTheme.success : AppTheme.muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(isOnline ? .14 : .10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: color.withOpacity(isOnline ? .40 : .25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isOnline ? 'Online' : 'Offline',
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 112, child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w900))),
        Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.label, required this.value, required this.text, required this.color});
  final String label;
  final double value;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900))), Text(text, style: Theme.of(context).textTheme.bodySmall)]),
      const SizedBox(height: 8),
      TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) => LinearProgressIndicator(value: animated, minHeight: 9, color: color, borderRadius: BorderRadius.circular(999)),
      ),
    ]);
  }
}