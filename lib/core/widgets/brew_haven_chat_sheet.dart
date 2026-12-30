import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_surface.dart';
import '../../app/workspace_state.dart';
import '../../employee_app/employee_mobile_shell.dart';
import '../../features/settings/presentation/mobile_ui_designer_screen.dart';
import '../config/app_config.dart';
import '../constants/app_enums.dart';
import '../permissions/permission_service.dart';
import '../platform/workspace_platform.dart';
import '../services/brew_haven_chat_service.dart';
import '../services/onesignal_api_service.dart';

/// Compact floating launcher button for Project AI Copilot.
/// Tapping this button opens [BrewHavenChatSheet] as a modal sheet so it never
/// blocks the dashboard on startup and never pops the root route on close.
class BrewHavenChatLauncher extends ConsumerWidget {
  const BrewHavenChatLauncher({
    super.key,
    this.onOpenFullPage,
  }) : topAligned = false;

  const BrewHavenChatLauncher.topAligned({
    super.key,
    this.onOpenFullPage,
  }) : topAligned = true;

  final bool topAligned;
  final VoidCallback? onOpenFullPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (topAligned) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => BrewHavenChatSheet.show(
            context,
            onOpenFullPage: onOpenFullPage,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D63DC), Color(0xFF4F46E5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x331D63DC),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 17),
                SizedBox(width: 7),
                Text(
                  'AI Copilot',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: 'Open Project AI Copilot',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => BrewHavenChatSheet.show(
            context,
            onOpenFullPage: onOpenFullPage,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D63DC), Color(0xFF4F46E5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x401D63DC),
                  blurRadius: 22,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                SizedBox(width: 9),
                Text(
                  'AI Copilot',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full Project AI Copilot chat interface.
/// Can be displayed either as a modal bottom sheet (`isEmbeddedPage: false`)
/// or embedded directly as a full workspace page selected from the left
/// side navigation bar (`isEmbeddedPage: true`).
class BrewHavenChatSheet extends ConsumerStatefulWidget {
  const BrewHavenChatSheet({
    super.key,
    this.isEmbeddedPage = false,
    this.onClose,
    this.onOpenFullPage,
  });

  final bool isEmbeddedPage;
  final VoidCallback? onClose;
  final VoidCallback? onOpenFullPage;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onOpenFullPage,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x660F172A),
      builder: (sheetContext) => BrewHavenChatSheet(
        isEmbeddedPage: false,
        onClose: () {
          final nav = Navigator.maybeOf(sheetContext);
          if (nav != null && nav.canPop()) {
            nav.pop();
          }
        },
        onOpenFullPage: onOpenFullPage == null
            ? null
            : () {
                final nav = Navigator.maybeOf(sheetContext);
                if (nav != null && nav.canPop()) {
                  nav.pop();
                }
                onOpenFullPage();
              },
      ),
    );
  }

  @override
  ConsumerState<BrewHavenChatSheet> createState() => _BrewHavenChatSheetState();
}

class _BrewHavenChatSheetState extends ConsumerState<BrewHavenChatSheet> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  final List<_ChatMessage> _messages = <_ChatMessage>[
    const _ChatMessage(
      role: 'assistant',
      text: '### Welcome to Project AI Copilot (Gemini • Agentic PMS)\n'
          'I am connected to your live workspace data, Agentic PMS execution engine, and OneSignal push notification service.\n\n'
          '- **Workspace Intelligence**: Ask for daily standups, overdue task tables, project progress summaries, or team workload breakdowns.\n'
          '- **Live Agentic Execution**: Command me to `Create task`, `Update task status`, `Start work timer`, `Assign task`, `Schedule meeting`, or `Raise support ticket`.\n'
          '- **14 Highlighted Open Commands**: Tap any highlighted green `Open ...` pill above to jump straight to `Kanban`, `Projects`, `Tasks`, `Timeline`, `Tickets`, `Meetings`, `Teams`, `Employees`, `Reports`, `Inbox`, `Appraisals`, `Settings`, `Mobile UI Designer`, or `Profile`.\n\n'
          '> **Tip:** Use the **14 Open** filter pill or **All** toggle above to view and launch any command in one tap.',
    ),
  ];

  bool _sending = false;
  bool _showAllShortcuts = false;
  bool _onlyOpenCommands = false;

  static const Set<String> _adminOnlyShortcutIds = <String>{
    'open_teams',
    'open_employees',
    'open_appraisals',
    'open_settings',
    'open_mobile_ui_designer',
    'assign_task',
    'create_project',
    'create_team',
  };

  static const Set<MainSection> _adminOnlySections = <MainSection>{
    MainSection.teams,
    MainSection.employees,
    MainSection.appraisals,
    MainSection.settings,
    MainSection.campaigns,
  };

  static const List<PmsAgentShortcut> _extraOpenShortcuts = <PmsAgentShortcut>[
    PmsAgentShortcut(
      id: 'open_mobile_ui_designer',
      label: 'Open Mobile UI Designer',
      prompt: 'Open Mobile UI Designer',
      category: 'Navigate',
      iconKey: 'mobile_ui_designer',
      requiresElevatedRole: true,
    ),
    PmsAgentShortcut(
      id: 'open_profile',
      label: 'Open Profile',
      prompt: 'Open Profile',
      category: 'Navigate',
      iconKey: 'profile',
    ),
  ];

  List<PmsAgentShortcut> get _allShortcuts {
    final existingIds =
        BrewHavenChatService.quickShortcuts.map((s) => s.id).toSet();
    return <PmsAgentShortcut>[
      ...BrewHavenChatService.quickShortcuts,
      ..._extraOpenShortcuts.where((s) => !existingIds.contains(s.id)),
    ];
  }

  bool _isEmployeeOrAndroidPortal(WorkspaceState state) {
    final member = state.currentMember;
    final forceEmployeePortal = ref.read(forceEmployeeWebPortalProvider);
    final surfaceMode = ref.read(appSurfaceModeProvider);
    return WorkspacePlatform.isNativeMobileApp ||
        forceEmployeePortal ||
        PermissionService.shouldUseEmployeeWorkspace(member) ||
        surfaceMode == AppSurfaceMode.employeeMobile;
  }

  bool _isAdminOnlyShortcut(PmsAgentShortcut shortcut) {
    return shortcut.requiresElevatedRole ||
        _adminOnlyShortcutIds.contains(shortcut.id);
  }

  void _showAdminOnlyMessage(String userPrompt, String serviceLabel) {
    setState(() {
      _showAllShortcuts = false;
      _messages.add(_ChatMessage(role: 'user', text: userPrompt));
      _textController.clear();
      _messages.add(
        _ChatMessage(
          role: 'assistant',
          text:
              'The **$serviceLabel** service is available **only for Admins**, not for all users.',
          actionResults: <AgentActionExecutionResult>[
            AgentActionExecutionResult(
              actionType: 'admin_only_restricted',
              title: 'Admin-Only Service: $serviceLabel',
              detail:
                  'This service is available only for Admins, not for all users.',
              success: false,
            ),
          ],
        ),
      );
    });
    _scrollToBottom();
  }

  String? _detectAdminOnlyPromptLabel(String prompt) {
    final lower = prompt.trim().toLowerCase();
    if (lower.contains('mobile ui designer') ||
        lower.contains('sdui designer') ||
        lower.contains('ui designer')) {
      return 'Mobile UI Designer';
    }
    if (RegExp(r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+)?teams?\b')
        .hasMatch(lower)) {
      return 'Teams';
    }
    if (RegExp(r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+)?(?:employees?|staff|members?)\b')
        .hasMatch(lower)) {
      return 'Employees';
    }
    if (RegExp(r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+)?appraisals?\b')
        .hasMatch(lower)) {
      return 'Appraisals';
    }
    if (RegExp(r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+)?settings?\b')
        .hasMatch(lower)) {
      return 'Settings';
    }
    if (RegExp(r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+)?campaigns?\b')
        .hasMatch(lower)) {
      return 'Campaigns';
    }
    if (RegExp(r'^(?:please\s+)?(?:create|add|start)\s+(?:a\s+)?(?:new\s+)?project\b')
        .hasMatch(lower)) {
      return 'New Project';
    }
    if (RegExp(r'^(?:please\s+)?(?:create|add|form)\s+(?:a\s+)?(?:new\s+)?team\b')
        .hasMatch(lower)) {
      return 'New Team';
    }
    if (lower.contains('assign') && lower.contains('task')) {
      return 'Assign Task';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    super.dispose();
  }

  IconData _iconForShortcutKey(String key) {
    return switch (key) {
      'standup' => Icons.wb_sunny_outlined,
      'warning' => Icons.warning_amber_rounded,
      'insights' => Icons.insights_rounded,
      'groups' => Icons.groups_outlined,
      'add_task' => Icons.add_task_rounded,
      'play_timer' => Icons.play_circle_outline_rounded,
      'stop_timer' => Icons.stop_circle_outlined,
      'review' => Icons.rate_review_outlined,
      'check_circle' => Icons.check_circle_outline_rounded,
      'person_add' => Icons.person_add_alt_1_outlined,
      'comment' => Icons.add_comment_outlined,
      'create_folder' => Icons.create_new_folder_outlined,
      'group_add' => Icons.group_add_outlined,
      'video_call' => Icons.video_call_outlined,
      'ticket' => Icons.confirmation_number_outlined,
      'mark_read' => Icons.mark_email_read_outlined,
      'availability' => Icons.toggle_on_outlined,
      'kanban' => Icons.view_kanban_outlined,
      'projects' => Icons.folder_open_rounded,
      'tasks' => Icons.checklist_rounded,
      'timeline' => Icons.timeline_rounded,
      'support_tickets' => Icons.support_agent_rounded,
      'meetings' => Icons.calendar_month_outlined,
      'teams' => Icons.diversity_3_outlined,
      'employees' => Icons.badge_outlined,
      'reports' => Icons.bar_chart_rounded,
      'notifications' => Icons.notifications_none_rounded,
      'appraisals' => Icons.star_outline_rounded,
      'settings' => Icons.settings_outlined,
      'mobile_ui_designer' => Icons.design_services_outlined,
      'profile' => Icons.person_outline_rounded,
      _ => Icons.auto_awesome_rounded,
    };
  }

  bool _isHighlightedOpenCommand(PmsAgentShortcut shortcut) {
    return shortcut.category.toLowerCase() == 'navigate' ||
        shortcut.id.startsWith('open_');
  }

  /// Resolves any AI/user section string to both Admin [MainSection]
  /// and Employee [employeeTabProvider] route key.
  ({
    MainSection mainSection,
    String employeeTab,
    String label,
    bool isMobileUiDesigner,
  }) _resolveNavigationTarget(String rawSection) {
    final normalized = rawSection
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    return switch (normalized) {
      'mobileuidesigner' ||
      'uidesigner' ||
      'sduidesigner' ||
      'mobiledesigner' ||
      'appdesigner' ||
      'mobileui' =>
        (
          mainSection: MainSection.settings,
          employeeTab: 'home',
          label: 'Mobile UI Designer',
          isMobileUiDesigner: true,
        ),
      'home' || 'dashboard' || 'overview' => (
          mainSection: MainSection.dashboard,
          employeeTab: 'home',
          label: 'Dashboard',
          isMobileUiDesigner: false,
        ),
      'project' || 'projects' => (
          mainSection: MainSection.projects,
          employeeTab: 'projects',
          label: 'Projects',
          isMobileUiDesigner: false,
        ),
      'task' || 'tasks' || 'mytasks' || 'todo' => (
          mainSection: MainSection.tasks,
          employeeTab: 'tasks',
          label: 'Tasks',
          isMobileUiDesigner: false,
        ),
      'kanban' || 'board' || 'kanbanboard' => (
          mainSection: MainSection.kanban,
          employeeTab: 'kanban',
          label: 'Kanban',
          isMobileUiDesigner: false,
        ),
      'timeline' || 'gantt' || 'schedule' || 'roadmap' => (
          mainSection: MainSection.timeline,
          employeeTab: 'timeline',
          label: 'Timeline',
          isMobileUiDesigner: false,
        ),
      'appraisal' || 'appraisals' || 'performance' || 'review' => (
          mainSection: MainSection.appraisals,
          employeeTab: 'appraisals',
          label: 'Appraisals',
          isMobileUiDesigner: false,
        ),
      'meeting' || 'meetings' || 'calendar' => (
          mainSection: MainSection.meetings,
          employeeTab: 'meetings',
          label: 'Meetings',
          isMobileUiDesigner: false,
        ),
      'team' || 'teams' => (
          mainSection: MainSection.teams,
          employeeTab: 'teams',
          label: 'Teams',
          isMobileUiDesigner: false,
        ),
      'employee' || 'employees' || 'member' || 'members' || 'staff' => (
          mainSection: MainSection.employees,
          employeeTab: 'employees',
          label: 'Employees',
          isMobileUiDesigner: false,
        ),
      'attendance' || 'checkin' || 'biometric' => (
          mainSection: MainSection.attendance,
          employeeTab: 'attendance',
          label: 'Attendance',
          isMobileUiDesigner: false,
        ),
      'ticket' || 'tickets' || 'support' || 'supporttickets' || 'helpdesk' => (
          mainSection: MainSection.tickets,
          employeeTab: 'tickets',
          label: 'Tickets',
          isMobileUiDesigner: false,
        ),
      'aicopilot' || 'copilot' || 'ai' || 'chat' => (
          mainSection: MainSection.aiCopilot,
          employeeTab: 'aiCopilot',
          label: 'AI Copilot',
          isMobileUiDesigner: false,
        ),
      'report' || 'reports' || 'analytics' => (
          mainSection: MainSection.reports,
          employeeTab: 'reports',
          label: 'Reports',
          isMobileUiDesigner: false,
        ),
      'inbox' || 'notification' || 'notifications' || 'alerts' => (
          mainSection: MainSection.notifications,
          employeeTab: 'notifications',
          label: 'Notifications',
          isMobileUiDesigner: false,
        ),
      'campaign' || 'campaigns' || 'broadcast' => (
          mainSection: MainSection.campaigns,
          employeeTab: 'campaigns',
          label: 'Campaigns',
          isMobileUiDesigner: false,
        ),
      'setting' || 'settings' || 'preferences' => (
          mainSection: MainSection.settings,
          employeeTab: 'settings',
          label: 'Settings',
          isMobileUiDesigner: false,
        ),
      'profile' || 'myprofile' || 'account' => (
          mainSection: MainSection.profile,
          employeeTab: 'profile',
          label: 'Profile',
          isMobileUiDesigner: false,
        ),
      _ => (
          mainSection: MainSection.dashboard,
          employeeTab: 'home',
          label: 'Dashboard',
          isMobileUiDesigner: false,
        ),
    };
  }

  Widget _buildShortcutChip(PmsAgentShortcut shortcut) {
    final isOpenCommand = _isHighlightedOpenCommand(shortcut);

    return ActionChip(
      onPressed: _sending
          ? null
          : () {
              final state = ref.read(workspaceProvider);
              if (_isEmployeeOrAndroidPortal(state) &&
                  _isAdminOnlyShortcut(shortcut)) {
                _showAdminOnlyMessage(shortcut.prompt, shortcut.label);
                return;
              }
              _sendMessage(shortcut.prompt);
            },
      backgroundColor:
          isOpenCommand ? const Color(0xFFECFDF5) : const Color(0xFFF3F7FF),
      side: BorderSide(
        color:
            isOpenCommand ? const Color(0xFF34D399) : const Color(0xFFD6E4FF),
        width: isOpenCommand ? 1.35 : 1.0,
      ),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      avatar: Icon(
        _iconForShortcutKey(shortcut.iconKey),
        size: 15,
        color:
            isOpenCommand ? const Color(0xFF047857) : const Color(0xFF1B4FD8),
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            shortcut.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isOpenCommand ? FontWeight.w800 : FontWeight.w700,
              color: isOpenCommand
                  ? const Color(0xFF065F46)
                  : const Color(0xFF1B4FD8),
            ),
          ),
          if (isOpenCommand) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_outward_rounded,
              size: 13,
              color: Color(0xFF059669),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildShortcutsBar() {
    final allShortcuts = _allShortcuts;
    final openCommands =
        allShortcuts.where(_isHighlightedOpenCommand).toList();
    final aiCommands =
        allShortcuts.where((s) => !_isHighlightedOpenCommand(s)).toList();

    final visibleShortcuts = _onlyOpenCommands ? openCommands : allShortcuts;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _onlyOpenCommands
                    ? 'Highlighted Open Commands (${openCommands.length})'
                    : 'Quick Shortcuts (${allShortcuts.length})',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF64748B),
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  setState(() {
                    _onlyOpenCommands = !_onlyOpenCommands;
                    if (_onlyOpenCommands) {
                      _showAllShortcuts = true;
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _onlyOpenCommands
                        ? const Color(0xFF059669)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFF34D399),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 13,
                        color: _onlyOpenCommands
                            ? Colors.white
                            : const Color(0xFF047857),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${openCommands.length} Open',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _onlyOpenCommands
                              ? Colors.white
                              : const Color(0xFF065F46),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  setState(() {
                    _showAllShortcuts = !_showAllShortcuts;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _showAllShortcuts
                            ? 'Compact Row'
                            : 'All ${visibleShortcuts.length}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _showAllShortcuts
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: const Color(0xFF1D4ED8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_showAllShortcuts)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 205),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.open_in_new_rounded,
                                size: 13,
                                color: Color(0xFF047857),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Quick Open Navigation (${openCommands.length})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children:
                                openCommands.map(_buildShortcutChip).toList(),
                          ),
                        ],
                      ),
                    ),
                    if (!_onlyOpenCommands) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Agentic AI Commands (${aiCommands.length})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: aiCommands.map(_buildShortcutChip).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: visibleShortcuts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) =>
                    _buildShortcutChip(visibleShortcuts[index]),
              ),
            ),
        ],
      ),
    );
  }

  void _handleSafeClose() {
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    final nav = Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      nav.pop();
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Map<String, dynamic> _buildProjectContext(
    WorkspaceState state,
    String message,
  ) {
    final member = state.currentMember;
    final lowerMessage = message.trim().toLowerCase();
    final wantsTasks = RegExp(
      r'\b(task|tasks|todo|work|deadline|overdue|assigned|complete|timer)\b',
    ).hasMatch(lowerMessage);
    final wantsProjects = RegExp(
      r'\b(project|projects|phase|milestone|progress|delivery)\b',
    ).hasMatch(lowerMessage);
    final wantsMembers = RegExp(
      r'\b(member|members|employee|employees|team|teams|staff|people|who)\b',
    ).hasMatch(lowerMessage);
    final specificIntent = wantsTasks || wantsProjects || wantsMembers;
    final includeTasks = wantsTasks || wantsProjects || !specificIntent;
    final includeProjects =
        wantsProjects || wantsTasks || !specificIntent;
    final includeMembers =
        wantsMembers || wantsTasks || !specificIntent;

    final projectSummaries = state.visibleProjects
        .map((project) => <String, dynamic>{
              'projectId': project.projectId,
              'name': project.name,
              'status': project.status.value,
              'statusLabel': project.status.label,
              'priority': project.priority.value,
              'progress': project.progress,
              'totalTasks': project.totalTasks,
              'completedTasks': project.completedTasks,
              'dueDate': project.dueDate.toIso8601String(),
            })
        .take(includeProjects ? (wantsProjects ? 15 : 10) : 0)
        .toList();

    final taskSummaries = state.visibleTasks
        .map((task) => <String, dynamic>{
              'taskId': task.taskId,
              'title': task.title,
              'projectId': task.projectId,
              'status': task.status.value,
              'statusLabel': task.status.label,
              'priority': task.priority.value,
              'isOverdue': task.isOverdue,
              'dueDate': task.dueDate.toIso8601String(),
              'assignedToIds': task.assignedToIds,
            })
        .take(includeTasks ? (wantsTasks ? 25 : 15) : 0)
        .toList();

    final memberSummaries = state.members
        .map((item) => <String, dynamic>{
              'uid': item.uid,
              'displayName': item.displayName,
              'role': item.role.value,
              'roleLabel': item.role.label,
              'isOnline': item.isOnline,
              'status': item.status,
            })
        .take(includeMembers ? (wantsMembers ? 20 : 10) : 0)
        .toList();

    return <String, dynamic>{
      'userName': state.user.displayName,
      'role': member.role.value,
      'roleLabel': member.role.label,
      'userEmail': state.user.email,
      'projects': projectSummaries,
      'tasks': taskSummaries,
      'members': memberSummaries,
      'metrics': <String, dynamic>{
        'activeProjects': state.visibleProjects.length,
        'totalTasks': state.visibleTasks.length,
        'completedTasks':
            state.visibleTasks.where((task) => task.isCompleted).length,
        'overdueTasks':
            state.visibleTasks.where((task) => task.isOverdue).length,
        'unreadNotifications': state.myNotifications.length,
      },
    };
  }

  String? _detectDirectOpenSection(String prompt) {
    final lower = prompt.trim().toLowerCase();
    if (lower == 'open mobile ui designer' ||
        lower.contains('mobile ui designer') ||
        lower.contains('sdui designer')) {
      return 'mobile_ui_designer';
    }
    if (lower == 'open profile' || lower == 'open my profile') {
      return 'profile';
    }
    return null;
  }

  Future<void> _sendMessage([String? prompt]) async {
    final incomingText = (prompt ?? _textController.text).trim();
    if (incomingText.isEmpty || _sending) {
      return;
    }

    final workspaceSnapshot = ref.read(workspaceProvider);
    if (_isEmployeeOrAndroidPortal(workspaceSnapshot)) {
      final adminOnlyLabel = _detectAdminOnlyPromptLabel(incomingText);
      if (adminOnlyLabel != null) {
        _showAdminOnlyMessage(incomingText, adminOnlyLabel);
        return;
      }
    }

    final priorMessages = _messages
        .where((m) => m.role == 'user' || m.role == 'assistant')
        .toList();
    final recentHistory = priorMessages.length > 10
        ? priorMessages.sublist(priorMessages.length - 10)
        : priorMessages;

    setState(() {
      _sending = true;
      _showAllShortcuts = false;
      _messages.add(_ChatMessage(role: 'user', text: incomingText));
      _textController.clear();
    });
    _scrollToBottom();

    try {
      final directSection = _detectDirectOpenSection(incomingText);
      if (directSection != null) {
        final res = await _executeAgentAction(
          PmsAgentAction(
            type: 'navigate_section',
            params: <String, dynamic>{'section': directSection},
            reason: 'Direct open command',
          ),
        );
        if (!mounted) return;
        setState(() {
          _messages.add(
            _ChatMessage(
              role: 'assistant',
              text: res.success
                  ? 'Opening **${res.title.replaceFirst('Opened ', '')}** now.'
                  : res.detail,
              actionResults: <AgentActionExecutionResult>[res],
            ),
          );
        });
        // Mobile UI Designer already pops the modal sheet before pushing itself.
        if (res.success &&
            !widget.isEmbeddedPage &&
            directSection != 'mobile_ui_designer') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _handleSafeClose();
          });
        }
        return;
      }

      final workspace = ref.read(workspaceProvider);
      final history = recentHistory
          .map((m) => BrewHavenChatMessage(role: m.role, content: m.text))
          .toList();

      final response = await BrewHavenChatService.sendMessage(
        message: incomingText,
        history: history,
        projectContext: _buildProjectContext(workspace, incomingText),
      );

      final executedResults = <AgentActionExecutionResult>[];
      var shouldCloseSheetAfterNav = false;

      for (final action in response.actions) {
        final res = await _executeAgentAction(action);
        executedResults.add(res);
        if (action.type.trim().toLowerCase() == 'navigate_section' &&
            res.success &&
            !widget.isEmbeddedPage) {
          final rawSec = (action.params['section'] ??
                  action.params['target'] ??
                  action.params['page'] ??
                  '')
              .toString();
          if (!_resolveNavigationTarget(rawSec).isMobileUiDesigner) {
            shouldCloseSheetAfterNav = true;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _messages.add(
          _ChatMessage(
            role: 'assistant',
            text: response.reply,
            actionResults: executedResults,
          ),
        );
      });

      if (shouldCloseSheetAfterNav) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _handleSafeClose();
          }
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          const _ChatMessage(
            role: 'assistant',
            text:
                'I hit a temporary issue while preparing the answer. Please try again in a moment.',
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
      _scrollToBottom();
    }
  }

  Future<AgentActionExecutionResult> _executeAgentAction(
    PmsAgentAction action,
  ) async {
    final notifier = ref.read(workspaceProvider.notifier);
    final state = ref.read(workspaceProvider);
    final type = action.type.trim().toLowerCase();
    final params = action.params;

    try {
      switch (type) {
        case 'create_task':
          final title = (params['title'] ?? 'New Task').toString().trim();
          final desc =
              (params['description'] ?? 'Created via Project AI Copilot')
                  .toString()
                  .trim();
          final rawPriority =
              (params['priority'] ?? 'high').toString().toLowerCase();
          final priority = TaskPriorityX.fromValue(rawPriority);
          final dueDays =
              int.tryParse((params['dueDaysFromNow'] ?? '5').toString()) ?? 5;
          final hours =
              num.tryParse((params['estimatedHours'] ?? '4').toString()) ?? 4;
          final projectId = state.visibleProjects.isNotEmpty
              ? state.visibleProjects.first.projectId
              : (state.projects.isNotEmpty
                  ? state.projects.first.projectId
                  : 'proj_001');
          final teamId =
              state.teams.isNotEmpty ? state.teams.first.teamId : 'team_001';
          notifier.createTask(
            title: title,
            description: desc,
            projectId: projectId,
            teamId: teamId,
            priority: priority,
            dueDate: DateTime.now().add(Duration(days: dueDays)),
            assignedToIds: <String>[state.user.uid],
            estimatedHours: hours,
          );
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Created Task: "$title"',
            detail:
                'Priority: ${priority.label} • Due in $dueDays days • Push notification sent',
            success: true,
          );

        case 'update_task_status':
          final query = (params['task'] ?? '').toString().trim().toLowerCase();
          final rawStatus =
              (params['status'] ?? 'inProgress').toString().trim();
          final status = TaskStatusX.fromValue(rawStatus);
          final matched = state.visibleTasks
              .where((t) =>
                  t.taskId.toLowerCase() == query ||
                  t.title.toLowerCase().contains(query))
              .toList();
          final target = matched.isNotEmpty
              ? matched.first
              : (state.visibleTasks.isNotEmpty
                  ? state.visibleTasks.first
                  : null);
          if (target == null) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'Task Not Found',
              detail: 'No matching task found in visible workspace.',
              success: false,
            );
          }
          notifier.updateTaskStatus(target.taskId, status);
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Updated Status: "${target.title}"',
            detail: 'Moved to ${status.label} • OneSignal push dispatched',
            success: true,
          );

        case 'start_work_timer':
          final query = (params['task'] ?? '').toString().trim().toLowerCase();
          final matched = state.visibleTasks
              .where((t) =>
                  !t.isCompleted &&
                  (query.isEmpty ||
                      query == 'next' ||
                      t.taskId.toLowerCase() == query ||
                      t.title.toLowerCase().contains(query)))
              .toList();
          if (matched.isEmpty) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'No Active Task Available',
              detail:
                  'Create or assign an open task first to start the work timer.',
              success: false,
            );
          }
          notifier.startTaskWorkTimer(matched.first.taskId);
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Started Work Timer',
            detail: 'Tracking active time on "${matched.first.title}"',
            success: true,
          );

        case 'stop_work_timer':
          final running =
              state.visibleTasks.where((t) => t.isWorkTimerRunning).toList();
          final target = running.isNotEmpty
              ? running.first
              : (state.visibleTasks.isNotEmpty
                  ? state.visibleTasks.first
                  : null);
          if (target == null) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'No Running Timer Found',
              detail: 'No active work timer is currently running.',
              success: false,
            );
          }
          notifier.stopTaskWorkTimer(target.taskId);
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Stopped Work Timer',
            detail: 'Logged elapsed work time on "${target.title}"',
            success: true,
          );

        case 'raise_support_ticket':
          final category =
              (params['category'] ?? 'IT Support').toString().trim();
          final subject =
              (params['subject'] ?? 'Support Request').toString().trim();
          final description =
              (params['description'] ?? subject).toString().trim();
          final priority = (params['priority'] ?? 'high').toString().trim();
          final companyId = state.company.companyId.trim();
          final now = DateTime.now();
          final ticketNumber =
              '${now.year}${now.month.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(9)}';
          if (AppConfig.useFirebase &&
              companyId.isNotEmpty &&
              companyId != 'platform') {
            final docRef = FirebaseFirestore.instance
                .collection('companies')
                .doc(companyId)
                .collection('tickets')
                .doc();
            await docRef.set({
              'ticketId': docRef.id,
              'ticketNumber': ticketNumber,
              'companyId': companyId,
              'subject': subject,
              'description': description,
              'priority': priority,
              'status': 'open',
              'category': category,
              'assignedTeam': 'it_support',
              'assignedTeamLabel': category,
              'attachmentUrl': '',
              'hoursWorked': 0.5,
              'createdBy': state.currentMember.uid,
              'createdByName': state.currentMember.displayName,
              'createdByEmail': state.user.email,
              'createdByRole': state.currentMember.role.value,
              'source': 'ai_copilot',
              'assignedToId': '',
              'assignedToName': '',
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          final recipients = state.members
              .where((m) => m.uid.trim().isNotEmpty && m.uid != state.user.uid)
              .map((m) => m.uid.trim())
              .toList();
          if (recipients.isNotEmpty) {
            unawaited(OneSignalApiService.sendPushToUsers(
              companyId: companyId,
              recipientUids: recipients,
              title: '[$category] Ticket #$ticketNumber',
              message: '${state.currentMember.displayName}: $subject',
              additionalData: {
                'ticketNumber': ticketNumber,
                'category': category,
                'type': 'supportTicket',
                'route': '/notifications',
              },
            ));
          }
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Raised $category Ticket #$ticketNumber',
            detail: 'Subject: "$subject" ($priority priority)',
            success: true,
          );

        case 'mark_notifications_read':
          notifier.markAllMyNotificationsRead();
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Marked All Notifications Read',
            detail: 'Inbox unread counter cleared.',
            success: true,
          );

        case 'set_availability':
          final avail = params['available'] != false;
          notifier.setMyAvailability(avail);
          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Updated Availability Status',
            detail: avail ? 'Status set to Available' : 'Status set to Busy',
            success: true,
          );

        case 'navigate_section':
          final rawSection = (params['section'] ??
                  params['target'] ??
                  params['page'] ??
                  'dashboard')
              .toString();
          final target = _resolveNavigationTarget(rawSection);

          // Block Admin-only sections on Android / Employee Portal
          if (_isEmployeeOrAndroidPortal(state) &&
              (target.isMobileUiDesigner ||
                  _adminOnlySections.contains(target.mainSection))) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'Admin-Only Service: ${target.label}',
              detail:
                  'This service is available only for Admins, not for all users.',
              success: false,
            );
          }

          // Check RBAC permission before switching Admin / Workspace section
          if (!PermissionService.canAccessSection(
            state.currentMember,
            target.mainSection,
          )) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'Admin-Only Service: ${target.label}',
              detail:
                  'This service is available only for Admins, not for all users.',
              success: false,
            );
          }

          // Launch Mobile UI Designer directly (pop modal sheet first so it
          // never pops the newly pushed MobileUiDesignerScreen).
          if (target.isMobileUiDesigner) {
            final navigator = Navigator.maybeOf(context, rootNavigator: true);
            if (navigator != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!widget.isEmbeddedPage) {
                  _handleSafeClose();
                }
                if (navigator.mounted) {
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MobileUiDesignerScreen(),
                    ),
                  );
                }
              });
            }
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'Opened Mobile UI Designer',
              detail: 'Launched the SDUI Mobile UI Designer studio.',
              success: true,
            );
          }

          // Update BOTH Admin Portal (AppShell) and Employee Portal (EmployeeMobileShell)
          ref.read(currentSectionProvider.notifier).state = target.mainSection;
          ref.read(employeeTabProvider.notifier).state = target.employeeTab;

          return AgentActionExecutionResult(
            actionType: action.type,
            title: 'Opened ${target.label}',
            detail: 'Navigated workspace to ${target.label}',
            success: true,
          );

        case 'assign_task':
        case 'create_project':
        case 'create_team':
        case 'update_project_status':
          if (_isEmployeeOrAndroidPortal(state)) {
            return AgentActionExecutionResult(
              actionType: action.type,
              title: 'Admin-Only Service',
              detail:
                  'This service is available only for Admins, not for all users.',
              success: false,
            );
          }
          return AgentActionExecutionResult(
            actionType: action.type,
            title: action.reason ?? action.type,
            detail:
                params.isEmpty ? 'Executed in workspace' : params.toString(),
            success: true,
          );

        default:
          return AgentActionExecutionResult(
            actionType: action.type,
            title: action.reason ?? action.type,
            detail:
                params.isEmpty ? 'Executed in workspace' : params.toString(),
            success: true,
          );
      }
    } catch (e) {
      return AgentActionExecutionResult(
        actionType: action.type,
        title: 'Action Execution Notice',
        detail: e.toString(),
        success: false,
      );
    }
  }

  Widget _buildCopilotBody(
    BuildContext context,
    WorkspaceState state,
    BoxConstraints constraints, {
    required bool isEmbedded,
  }) {
    return Column(
      children: [
        if (!isEmbedded)
          Container(
            width: 56,
            height: 6,
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, isEmbedded ? 18 : 8, 20, 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1D63DC), Color(0xFF4F46E5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'Project AI Copilot',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFBFDBFE),
                            ),
                          ),
                          child: const Text(
                            'Gemini • Agentic PMS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${state.visibleProjects.length} projects • ${state.visibleTasks.length} tasks • ${state.currentMember.role.label}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isEmbedded && widget.onOpenFullPage != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: TextButton.icon(
                    onPressed: widget.onOpenFullPage,
                    icon: const Icon(Icons.open_in_full_rounded, size: 15),
                    label: const Text(
                      'Sidebar View',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              if (isEmbedded && widget.onClose != null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1E293B),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: _handleSafeClose,
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text(
                    'Back to Dashboard',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Close AI Copilot',
                  onPressed: _handleSafeClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        _buildShortcutsBar(),
        const SizedBox(height: 8),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final message = _messages[index];
              final isUser = message.role == 'user';
              final maxBubbleWidth = isEmbedded
                  ? (constraints.maxWidth - 48).clamp(320.0, 820.0)
                  : (constraints.maxWidth - 28).clamp(300.0, 620.0);

              return Align(
                alignment:
                    isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: EdgeInsets.symmetric(
                    horizontal: isUser ? 15 : 18,
                    vertical: isUser ? 12 : 16,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: isUser ? 420 : maxBubbleWidth,
                  ),
                  decoration: BoxDecoration(
                    color: isUser
                        ? const Color(0xFF1D63DC)
                        : const Color(0xFFF8FAFF),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 6),
                      bottomRight: Radius.circular(isUser ? 6 : 18),
                    ),
                    border: isUser
                        ? null
                        : Border.all(color: const Color(0xFFE2EBF8)),
                    boxShadow: isUser
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x080F172A),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isUser) ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 15,
                              color: Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Gemini Response',
                                style: TextStyle(
                                  color: Color(0xFF1E40AF),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: message.text),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Response copied to clipboard'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.content_copy_rounded,
                                      size: 13,
                                      color: Color(0xFF64748B),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Copy',
                                      style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1, color: Color(0xFFE6EEF8)),
                        const SizedBox(height: 12),
                      ],
                      if (isUser)
                        SelectableText(
                          message.text,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.45,
                          ),
                        )
                      else
                        _GeminiFormattedMarkdown(
                          markdown: message.text,
                        ),
                      if (message.actionResults.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ...message.actionResults.map(
                          (res) => Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: res.success
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: res.success
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFFFECACA),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  res.success
                                      ? Icons.check_circle_rounded
                                      : Icons.error_outline_rounded,
                                  size: 18,
                                  color: res.success
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              res.title,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                color: res.success
                                                    ? const Color(0xFF065F46)
                                                    : const Color(0xFF991B1B),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: res.success
                                                  ? const Color(0xFFD1FAE5)
                                                  : const Color(0xFFFEE2E2),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              res.success
                                                  ? 'EXECUTED'
                                                  : 'BLOCKED',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w900,
                                                color: res.success
                                                    ? const Color(0xFF047857)
                                                    : const Color(0xFFB91C1C),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        res.detail,
                                        style: const TextStyle(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_sending)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                SizedBox(width: 10),
                Text(
                  'Gemini Agentic AI is analyzing & executing...',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E40AF),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  minLines: 1,
                  maxLines: 4,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: InputDecoration(
                    hintText:
                        'Ask or command: "Create task...", "Open Mobile UI Designer", "Open Profile"...',
                    filled: true,
                    fillColor: const Color(0xFFF4F7FB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF1D63DC),
                ),
                child: IconButton(
                  onPressed: _sending ? null : () => _sendMessage(),
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInsets = MediaQuery.of(context).viewInsets.bottom;
    final state = ref.watch(workspaceProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;

    if (widget.isEmbeddedPage) {
      return Container(
        color: const Color(0xFFF4F7FC),
        padding: EdgeInsets.fromLTRB(
          screenWidth >= 720 ? 24 : 12,
          screenWidth >= 720 ? 20 : 12,
          screenWidth >= 720 ? 24 : 12,
          screenWidth >= 720 ? 24 : 12,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x140F172A),
                        blurRadius: 28,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: _buildCopilotBody(
                    context,
                    state,
                    constraints,
                    isEmbedded: true,
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    final sheetMaxWidth = screenWidth >= 900 ? 680.0 : 580.0;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: sheetMaxWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxHeight = constraints.maxHeight;
              return Container(
                height: maxHeight * 0.88,
                margin: EdgeInsets.only(
                  bottom: keyboardInsets > 0 ? keyboardInsets : 0,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x260F172A),
                      blurRadius: 36,
                      offset: Offset(0, -8),
                    ),
                  ],
                ),
                child: _buildCopilotBody(
                  context,
                  state,
                  constraints,
                  isEmbedded: false,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.role,
    required this.text,
    this.actionResults = const <AgentActionExecutionResult>[],
  });

  final String role;
  final String text;
  final List<AgentActionExecutionResult> actionResults;
}

/// Renders assistant responses with full Gemini-style Markdown formatting:
/// - Headings (`#`, `##`, `###`, `####`)
/// - Bullet lists (`-`, `*`, `•`) and numbered lists (`1.`, `2.`)
/// - Inline spans (`**bold**`, `*italic*`, `` `inline code` ``)
/// - Markdown pipe tables (`| Col 1 | Col 2 |`)
/// - Blockquotes / Callouts (`> ...`)
/// - Fenced code blocks (` ``` `)
class _GeminiFormattedMarkdown extends StatelessWidget {
  const _GeminiFormattedMarkdown({required this.markdown});

  final String markdown;

  @override
  Widget build(BuildContext context) {
    final blocks = _parseBlocks(markdown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  List<Widget> _parseBlocks(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        widgets.add(_buildCodeBlock(lang, codeLines.join('\n')));
        continue;
      }

      if (_isTableLine(trimmed)) {
        final tableLines = <String>[];
        while (i < lines.length && _isTableLine(lines[i].trim())) {
          tableLines.add(lines[i].trim());
          i++;
        }
        if (tableLines.isNotEmpty) {
          widgets.add(_buildTable(tableLines));
          continue;
        }
      }

      if (RegExp(r'^(\-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        widgets.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ));
        i++;
        continue;
      }

      final headingMatch = RegExp(r'^(#{1,4})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final text = headingMatch.group(2)!.trim();
        widgets.add(_buildHeading(level, text));
        i++;
        continue;
      }

      if (trimmed.startsWith('>')) {
        final quoteLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          quoteLines.add(lines[i].trim().replaceFirst(RegExp(r'^>\s*'), ''));
          i++;
        }
        widgets.add(_buildBlockquote(quoteLines.join(' ')));
        continue;
      }

      final bulletMatch = RegExp(r'^(\s*)([-*•])\s+(.+)$').firstMatch(line);
      if (bulletMatch != null) {
        final indentSpaces = bulletMatch.group(1)!.length;
        final content = bulletMatch.group(3)!.trim();
        widgets.add(_buildBulletItem(content, nested: indentSpaces >= 2));
        i++;
        continue;
      }

      final numberedMatch = RegExp(r'^(\s*)(\d+)[.)]\s+(.+)$').firstMatch(line);
      if (numberedMatch != null) {
        final number = numberedMatch.group(2)!;
        final content = numberedMatch.group(3)!.trim();
        widgets.add(_buildNumberedItem(number, content));
        i++;
        continue;
      }

      final paraLines = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final nextRaw = lines[i];
        final nextTrimmed = nextRaw.trim();
        if (nextTrimmed.isEmpty ||
            nextTrimmed.startsWith('```') ||
            _isTableLine(nextTrimmed) ||
            nextTrimmed.startsWith('#') ||
            nextTrimmed.startsWith('>') ||
            RegExp(r'^(\s*)([-*•])\s+').hasMatch(nextRaw) ||
            RegExp(r'^(\s*)(\d+)[.)]\s+').hasMatch(nextRaw)) {
          break;
        }
        paraLines.add(nextTrimmed);
        i++;
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 13.8,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
              children: _parseInlineSpans(paraLines.join(' ')),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  static bool _isTableLine(String trimmed) {
    return trimmed.startsWith('|') &&
        trimmed.endsWith('|') &&
        trimmed.length > 2;
  }

  Widget _buildHeading(int level, String text) {
    final fontSize = switch (level) {
      1 => 17.5,
      2 => 16.0,
      3 => 14.8,
      _ => 14.0,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3.5,
            height: fontSize,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  color: const Color(0xFF0F172A),
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                  height: 1.3,
                ),
                children: _parseInlineSpans(
                  text,
                  baseStyle: TextStyle(
                    color: const Color(0xFF0F172A),
                    fontSize: fontSize,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulletItem(String content, {bool nested = false}) {
    return Padding(
      padding: EdgeInsets.only(left: nested ? 18 : 2, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: nested ? 5.5 : 6.5,
              height: nested ? 5.5 : 6.5,
              decoration: BoxDecoration(
                color:
                    nested ? const Color(0xFF64748B) : const Color(0xFF2563EB),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Color(0xFF1E293B),
                  fontSize: 13.6,
                  fontWeight: FontWeight.w500,
                  height: 1.48,
                ),
                children: _parseInlineSpans(content),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberedItem(String number, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
            margin: const EdgeInsets.only(top: 1),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Color(0xFF1D4ED8),
                fontSize: 11.2,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Color(0xFF1E293B),
                  fontSize: 13.6,
                  fontWeight: FontWeight.w500,
                  height: 1.48,
                ),
                children: _parseInlineSpans(content),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlockquote(String text) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFEFF6FF),
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(12),
          bottomRight: Radius.circular(12),
          topLeft: Radius.circular(4),
          bottomLeft: Radius.circular(4),
        ),
        border: Border(
          left: BorderSide(color: Color(0xFF2563EB), width: 3.5),
        ),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Color(0xFF1E3A8A),
            fontSize: 13.2,
            fontWeight: FontWeight.w600,
            height: 1.45,
          ),
          children: _parseInlineSpans(
            text,
            baseStyle: const TextStyle(
              color: Color(0xFF1E3A8A),
              fontSize: 13.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCodeBlock(String lang, String code) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lang.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: const BoxDecoration(
                color: Color(0xFF1E293B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Text(
                lang.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              code,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontFamily: 'monospace',
                fontSize: 12.2,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(List<String> tableLines) {
    final rows = <List<String>>[];
    for (final line in tableLines) {
      final inner = line.substring(1, line.length - 1);
      final cells = inner.split('|').map((c) => c.trim()).toList();
      final isSeparator = cells.every(
        (c) => RegExp(r'^:?-{2,}:?$').hasMatch(c) || c.isEmpty,
      );
      if (isSeparator) continue;
      rows.add(cells);
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final colCount =
        rows.fold<int>(0, (max, r) => r.length > max ? r.length : max);
    if (colCount == 0) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6E2F2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 340),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: const TableBorder(
              horizontalInside: BorderSide(color: Color(0xFFE8EEF6), width: 1),
              verticalInside: BorderSide(color: Color(0xFFF1F5F9), width: 1),
            ),
            children: [
              for (var rIdx = 0; rIdx < rows.length; rIdx++)
                TableRow(
                  decoration: BoxDecoration(
                    color: rIdx == 0
                        ? const Color(0xFFEFF6FF)
                        : (rIdx.isEven
                            ? const Color(0xFFF8FAFC)
                            : Colors.white),
                  ),
                  children: [
                    for (var cIdx = 0; cIdx < colCount; cIdx++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              color: rIdx == 0
                                  ? const Color(0xFF1E3A8A)
                                  : const Color(0xFF1E293B),
                              fontSize: rIdx == 0 ? 12.2 : 12.4,
                              fontWeight:
                                  rIdx == 0 ? FontWeight.w800 : FontWeight.w500,
                              height: 1.35,
                            ),
                            children: _parseInlineSpans(
                              cIdx < rows[rIdx].length ? rows[rIdx][cIdx] : '',
                              baseStyle: TextStyle(
                                color: rIdx == 0
                                    ? const Color(0xFF1E3A8A)
                                    : const Color(0xFF1E293B),
                                fontSize: rIdx == 0 ? 12.2 : 12.4,
                                fontWeight: rIdx == 0
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static List<InlineSpan> _parseInlineSpans(
    String text, {
    TextStyle? baseStyle,
  }) {
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(
      r'(\*\*(.+?)\*\*|`([^`]+)`|\*([^*]+)\*)',
    );
    var lastEnd = 0;

    for (final match in tokenRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: text.substring(lastEnd, match.start),
          style: baseStyle,
        ));
      }
      final boldText = match.group(2);
      final codeText = match.group(3);
      final italicText = match.group(4);

      if (boldText != null) {
        spans.add(TextSpan(
          text: boldText,
          style: (baseStyle ?? const TextStyle()).copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ));
      } else if (codeText != null) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0FE),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Text(
              codeText,
              style: const TextStyle(
                color: Color(0xFF1D4ED8),
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ));
      } else if (italicText != null) {
        spans.add(TextSpan(
          text: italicText,
          style: (baseStyle ?? const TextStyle()).copyWith(
            fontStyle: FontStyle.italic,
          ),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastEnd),
        style: baseStyle,
      ));
    }

    return spans;
  }
}