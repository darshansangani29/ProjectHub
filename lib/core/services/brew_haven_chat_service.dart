import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/ai_agent_config.dart' hide PmsAgentAction;

class BrewHavenChatMessage {
  const BrewHavenChatMessage({
    required this.role,
    required this.content,
  });

  final String role;
  final String content;

  Map<String, String> toJson() => {
        'role': role,
        'content': content,
      };
}

/// Represents a quick-action shortcut prompt for the Agentic PMS AI Copilot.
class PmsAgentShortcut {
  const PmsAgentShortcut({
    required this.id,
    required this.label,
    required this.prompt,
    required this.category,
    required this.iconKey,
    this.requiresElevatedRole = false,
    this.isHighlighted = false,
  });

  final String id;
  final String label;
  final String prompt;
  final String category;
  final String iconKey;
  final bool requiresElevatedRole;
  final bool isHighlighted;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'prompt': prompt,
        'category': category,
        'iconKey': iconKey,
        'requiresElevatedRole': requiresElevatedRole,
        'isHighlighted': isHighlighted,
      };
}

/// Represents a structured PMS action planned by the Agentic AI.
class PmsAgentAction {
  const PmsAgentAction({
    required this.type,
    this.params = const <String, dynamic>{},
    this.reason,
  });

  final String type;
  final Map<String, dynamic> params;
  final String? reason;

  factory PmsAgentAction.fromJson(Map<String, dynamic> json) {
    final rawParams = json['params'] ?? json['arguments'] ?? json['payload'];
    final extractedParams = rawParams is Map
        ? rawParams.map((key, value) => MapEntry(key.toString(), value))
        : <String, dynamic>{
            for (final entry in json.entries)
              if (entry.key != 'type' &&
                  entry.key != 'action' &&
                  entry.key != 'tool' &&
                  entry.key != 'reason')
                entry.key: entry.value,
          };

    final type = (json['type'] ?? json['action'] ?? json['tool'] ?? '')
        .toString()
        .trim();

    return PmsAgentAction(
      type: type,
      params: BrewHavenChatService.normalizeActionParams(type, extractedParams),
      reason: json['reason']?.toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'params': params,
        if (reason != null && reason!.isNotEmpty) 'reason': reason,
      };
}

/// Records the outcome of executing a [PmsAgentAction] against the live PMS state.
class AgentActionExecutionResult {
  const AgentActionExecutionResult({
    required this.actionType,
    required this.title,
    required this.detail,
    required this.success,
  });

  final String actionType;
  final String title;
  final String detail;
  final bool success;
}

class BrewHavenChatResponse {
  const BrewHavenChatResponse({
    required this.reply,
    this.source,
    this.model,
    this.error,
    this.actions = const <PmsAgentAction>[],
  });

  final String reply;
  final String? source;
  final String? model;
  final String? error;
  final List<PmsAgentAction> actions;

  BrewHavenChatResponse copyWith({
    String? reply,
    String? source,
    String? model,
    String? error,
    List<PmsAgentAction>? actions,
  }) {
    return BrewHavenChatResponse(
      reply: reply ?? this.reply,
      source: source ?? this.source,
      model: model ?? this.model,
      error: error ?? this.error,
      actions: actions ?? this.actions,
    );
  }

  factory BrewHavenChatResponse.fromJson(Map<String, dynamic> json) {
    final rawReply = (json['reply'] ?? '').toString().trim();
    final parsed = BrewHavenChatService.extractReplyAndActions(rawReply);
    final rawError = json['error'];
    final error = rawError is Map
        ? (rawError['message'] ?? rawError['error'] ?? '').toString().trim()
        : rawError?.toString().trim();

    final explicitActions = <PmsAgentAction>[];
    if (json['actions'] is List) {
      for (final item in json['actions'] as List) {
        if (item is Map) {
          final action = PmsAgentAction.fromJson(
            item.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (action.type.isNotEmpty &&
              BrewHavenChatService.supportedActionTypes.contains(action.type)) {
            explicitActions.add(action);
          }
        }
      }
    }

    return BrewHavenChatResponse(
      reply: parsed.cleanReply.isNotEmpty
          ? parsed.cleanReply
          : 'No response received from the assistant.',
      source: json['source']?.toString(),
      model: json['model']?.toString(),
      error: error,
      actions: explicitActions.isNotEmpty ? explicitActions : parsed.actions,
    );
  }
}

class _ParsedAgentOutput {
  const _ParsedAgentOutput({
    required this.cleanReply,
    required this.actions,
  });

  final String cleanReply;
  final List<PmsAgentAction> actions;
}

class BrewHavenChatService {
  BrewHavenChatService._();

  static const String defaultApiUrl = '';

  // Primary Model
  static const String primaryModel = 'openai/gpt-oss-120b';

  // Only the verified model is enabled for this Groq project.
  static const List<String> fallbackModels = [];

  static const String _chatUrlOverride = String.fromEnvironment(
    'BREW_HAVEN_CHAT_URL',
    defaultValue: '',
  );
  static const String _backendBaseUrl = String.fromEnvironment(
    'ONESIGNAL_BACKEND_URL',
    defaultValue: '',
  );

  static String get apiUrl {
    final override = _chatUrlOverride.trim();
    if (override.isNotEmpty) return override;
    final base = _backendBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    return base.isEmpty ? defaultApiUrl : '$base/api/groq';
  }

  static const int _maxHistoryMessages = 12;

  static const Set<String> supportedActionTypes = <String>{
    'create_task',
    'update_task_status',
    'assign_task',
    'add_task_comment',
    'start_work_timer',
    'stop_work_timer',
    'create_project',
    'update_project_status',
    'create_team',
    'schedule_meeting',
    'raise_support_ticket',
    'mark_notifications_read',
    'set_availability',
    'navigate_section',
  };

  /// 31 Quick-Action Shortcuts: 17 Agentic AI Commands + 14 Highlighted Open Commands
  static const List<PmsAgentShortcut> quickShortcuts = <PmsAgentShortcut>[
    // --- Workspace Intelligence (1–4) ---
    PmsAgentShortcut(
      id: 'daily_standup',
      label: 'Daily Standup',
      prompt: 'Give me my daily standup briefing with my top 3 priorities today.',
      category: 'Briefing',
      iconKey: 'standup',
    ),
    PmsAgentShortcut(
      id: 'overdue_blockers',
      label: 'Overdue & Blockers',
      prompt: 'Show all overdue tasks, critical blockers, and deadline risks.',
      category: 'Briefing',
      iconKey: 'warning',
    ),
    PmsAgentShortcut(
      id: 'workspace_snapshot',
      label: 'Project Health',
      prompt: 'Summarize my active projects, progress, completion rate, and open queue.',
      category: 'Briefing',
      iconKey: 'insights',
    ),
    PmsAgentShortcut(
      id: 'team_workload',
      label: 'Team Workload',
      prompt: 'Show team availability, online status, and weekly capacity breakdown.',
      category: 'Team',
      iconKey: 'groups',
    ),

    // --- Task & Timer Execution (5–11) ---
    PmsAgentShortcut(
      id: 'create_task',
      label: 'Create Task',
      prompt: 'Create a high-priority task: Review sprint deliverables in 3 days',
      category: 'Tasks',
      iconKey: 'add_task',
    ),
    PmsAgentShortcut(
      id: 'start_timer',
      label: 'Start Next Timer',
      prompt: 'Start work timer on my next task',
      category: 'Tasks',
      iconKey: 'play_timer',
    ),
    PmsAgentShortcut(
      id: 'stop_timer',
      label: 'Stop Timer',
      prompt: 'Stop active work timer',
      category: 'Tasks',
      iconKey: 'stop_timer',
    ),
    PmsAgentShortcut(
      id: 'move_to_review',
      label: 'Move to Review',
      prompt: 'Move my active in-progress task to review',
      category: 'Tasks',
      iconKey: 'review',
    ),
    PmsAgentShortcut(
      id: 'complete_task',
      label: 'Complete Task',
      prompt: 'Complete my current active task',
      category: 'Tasks',
      iconKey: 'check_circle',
    ),
    PmsAgentShortcut(
      id: 'assign_task',
      label: 'Assign Task',
      prompt: 'Suggest the best available member and assign my top unassigned task',
      category: 'Tasks',
      iconKey: 'person_add',
      requiresElevatedRole: true,
    ),
    PmsAgentShortcut(
      id: 'add_comment',
      label: 'Post Task Update',
      prompt: 'Comment on my active task: Progress updated and on track for delivery',
      category: 'Tasks',
      iconKey: 'comment',
    ),

    // --- Projects, Teams, Meetings, Support, Inbox & Status (12–17) ---
    PmsAgentShortcut(
      id: 'create_project',
      label: 'New Project',
      prompt: 'Create a new project: Q4 Enterprise Release',
      category: 'Projects',
      iconKey: 'create_folder',
      requiresElevatedRole: true,
    ),
    PmsAgentShortcut(
      id: 'create_team',
      label: 'New Team',
      prompt: 'Create a new team: Core Delivery Squad',
      category: 'Team',
      iconKey: 'group_add',
      requiresElevatedRole: true,
    ),
    PmsAgentShortcut(
      id: 'schedule_meeting',
      label: 'Schedule Meeting',
      prompt: 'Schedule a meeting: Weekly Project Sync',
      category: 'Meetings',
      iconKey: 'video_call',
    ),
    PmsAgentShortcut(
      id: 'raise_ticket',
      label: 'Raise Ticket',
      prompt: 'Raise a QA / Bug Report ticket: Investigate workspace sync delay',
      category: 'Support',
      iconKey: 'ticket',
    ),
    PmsAgentShortcut(
      id: 'mark_inbox_read',
      label: 'Clear Inbox',
      prompt: 'Mark all notifications as read',
      category: 'Inbox',
      iconKey: 'mark_read',
    ),
    PmsAgentShortcut(
      id: 'set_available',
      label: 'Set Available',
      prompt: 'Set my availability to available',
      category: 'Status',
      iconKey: 'availability',
    ),

    // --- 14 Highlighted Open / Navigate Section Commands (18–31) ---
    PmsAgentShortcut(
      id: 'open_kanban',
      label: 'Open Kanban',
      prompt: 'Open kanban',
      category: 'Navigate',
      iconKey: 'kanban',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_projects',
      label: 'Open Projects',
      prompt: 'Open projects',
      category: 'Navigate',
      iconKey: 'projects',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_tasks',
      label: 'Open Tasks',
      prompt: 'Open tasks',
      category: 'Navigate',
      iconKey: 'tasks',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_timeline',
      label: 'Open Timeline',
      prompt: 'Open timeline',
      category: 'Navigate',
      iconKey: 'timeline',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_tickets',
      label: 'Open Tickets',
      prompt: 'Open tickets',
      category: 'Navigate',
      iconKey: 'support_tickets',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_meetings',
      label: 'Open Meetings',
      prompt: 'Open meetings',
      category: 'Navigate',
      iconKey: 'meetings',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_teams',
      label: 'Open Teams',
      prompt: 'Open teams',
      category: 'Navigate',
      iconKey: 'teams',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_employees',
      label: 'Open Employees',
      prompt: 'Open employees',
      category: 'Navigate',
      iconKey: 'employees',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_reports',
      label: 'Open Reports',
      prompt: 'Open reports',
      category: 'Navigate',
      iconKey: 'reports',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_notifications',
      label: 'Open Inbox',
      prompt: 'Open notifications',
      category: 'Navigate',
      iconKey: 'notifications',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_appraisals',
      label: 'Open Appraisals',
      prompt: 'Open appraisals',
      category: 'Navigate',
      iconKey: 'appraisals',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_settings',
      label: 'Open Settings',
      prompt: 'Open settings',
      category: 'Navigate',
      iconKey: 'settings',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_mobile_ui_designer',
      label: 'Open Mobile UI Designer',
      prompt: 'Open mobile ui designer',
      category: 'Navigate',
      iconKey: 'mobile_ui_designer',
      isHighlighted: true,
    ),
    PmsAgentShortcut(
      id: 'open_profile',
      label: 'Open Profile',
      prompt: 'Open profile',
      category: 'Navigate',
      iconKey: 'profile',
      isHighlighted: true,
    ),
  ];

  /// Returns only the 14 highlighted Open navigation commands
  static List<PmsAgentShortcut> get highlightedOpenShortcuts =>
      quickShortcuts.where((shortcut) => shortcut.isHighlighted).toList();

  /// Returns all 31 shortcuts, or filters out admin/lead shortcuts for standard roles
  static List<PmsAgentShortcut> shortcutsForRole({
    bool includeElevated = true,
  }) {
    if (includeElevated) return quickShortcuts;
    return quickShortcuts
        .where((shortcut) => !shortcut.requiresElevatedRole)
        .toList();
  }

  /// Comprehensive PMS Scenario-Trained System Prompt
  static const String _pmsScenarioPlaybook = r'''
PMS SCENARIO PLAYBOOK (HANDLE EVERY WORKSPACE SCENARIO WITH PRECISION):

1. DAILY STANDUP / MORNING BRIEFING / "WHAT SHOULD I WORK ON?":
  - Summarize active tasks, overdue items, running timers, today's meetings, and unread notifications.
  - Rank top 3 immediate priorities in order: (1) Critical/Overdue blockers, (2) Active `In Progress` tasks with nearest due date, (3) High-priority `To Do` tasks.
  - Offer one actionable next step (e.g., starting the work timer on the #1 task).

2. TASK CREATION & SPRINT DECOMPOSITION:
- When asked to create a task or break a feature/goal into subtasks, resolve `project`, `team`, and `assignee` from VISIBLE WORKSPACE DATA.
  - Emit one or multiple `create_task` entries inside `<pms_actions>[...]</pms_actions>` with realistic `priority`, `dueDaysFromNow` (integer), and `estimatedHours` (number).

3. TASK LIFECYCLE, KANBAN & TIME TRACKING:
- For status changes (`backlog`, `todo`, `inProgress`, `review`, `testing`, `completed`), reassignments (`assign_task`), comments (`add_task_comment`), or timers (`start_work_timer`, `stop_work_timer`), match the exact task ID or exact title from VISIBLE WORKSPACE DATA.
  - If the user says "start timer on my next task", pick their highest-priority non-completed task from VISIBLE WORKSPACE DATA.

4. OVERDUE RISKS, BOTTLENECKS & ESCALATION:
- Highlight overdue tasks, tasks stuck in `Review` or `Testing`, and critical-priority unstarted tasks in a Markdown table.
  - Compute exact counts strictly from VISIBLE WORKSPACE DATA. Suggest escalation or raising a `Project / Delivery Blocker` ticket when blocked.

5. PROJECT HEALTH, BUDGET & EXECUTIVE REPORTING:
- Compare projects using a Markdown table: `| Project | Status | Progress | Tasks | Due Date |` (include Budget if present in workspace data).
  - Flag projects with low progress near deadlines or in `On Hold` status using a `> **Insight:**` callout.

6. TEAM WORKLOAD, CAPACITY & AVAILABILITY:
- Analyze member availability (`available`, `isOnline`), role, `capacityHoursPerWeek`, and open task distribution.
  - When asked who can take a task, recommend available online members with matching roles and lower open workload.

7. MSP SUPPORT TICKETS & INCIDENT TRIAGE:
- Categorize tickets accurately into one of the 8 supported categories: `IT Support`, `QA / Bug Report`, `Project / Delivery Blocker`, `Access / Permission`, `Infrastructure / DevOps`, `Production Incident`, `Security / Compliance`, or `Data / Reporting`.
  - Use `urgent` for production outages/critical blockers, `high` for broken workflows, `medium` for standard bugs/requests, `low` for minor enhancements.

8. MEETINGS, CAMPAIGNS, APPRAISALS & NOTIFICATIONS:
- Summarize upcoming meetings, active campaigns, appraisals, or unread inbox alerts strictly from VISIBLE WORKSPACE DATA.
  - Execute `schedule_meeting`, `mark_notifications_read`, or `set_availability` immediately when asked.

9. RBAC & PERMISSION GUARDRAILS:
- Always verify `permissions` and `role` in VISIBLE WORKSPACE DATA before emitting administrative actions (`create_project`, `update_project_status`, `create_team`, `assign_task`).
  - If the signed-in user lacks permission, clearly explain which permission/role is required, DO NOT emit the restricted action, and suggest an allowed alternative (e.g., raising an `Access / Permission` ticket).

10. MULTI-STEP COMPOUND WORKFLOWS & NAVIGATION:
- If the user combines multiple intents (e.g., "Create a critical task for login fix, start the timer, and open Kanban"), emit all actions in logical sequence inside ONE `<pms_actions>[...]</pms_actions>` JSON array.
- Supported `navigate_section` targets include: `dashboard`, `projects`, `tasks`, `kanban`, `timeline`, `appraisals`, `meetings`, `teams`, `employees`, `tickets`, `reports`, `notifications`, `campaigns`, `settings`, `mobile_ui_designer`, and `profile`.

11. AMBIGUITY & OUT-OF-SCOPE HANDLING:
- If a required target entity (task/project/member) is ambiguous across multiple matches and cannot be resolved from context, list the matching options briefly and ask one clarifying question without emitting `<pms_actions>`.
  - If a query is unrelated to PMS or workspace work, give a brief polite redirect and list 3 concrete PMS tasks you can run right now.
''';

  /// Compacts large workspace payloads so Groq receives high-signal data
  /// without exceeding model context or TPM limits.
  static Map<String, dynamic> _compactWorkspaceContext(
    Map<String, dynamic> raw,
  ) {
    final compacted = Map<String, dynamic>.from(raw);

    if (compacted['tasks'] is List) {
      final allTasks = (compacted['tasks'] as List).whereType().toList();
      if (allTasks.length > 25) {
        allTasks.sort((a, b) {
          int score(Map t) {
            final overdue = t['isOverdue'] == true ? 100 : 0;
            final status = (t['status'] ?? '').toString().toLowerCase();
            final active = status == 'completed' ? -50 : 30;
            final prio = switch ((t['priority'] ?? '').toString().toLowerCase()) {
              'critical' => 40,
              'high' => 25,
              'medium' => 10,
              _ => 0,
            };
            return overdue + active + prio;
          }

          return score(b).compareTo(score(a));
        });
        compacted['tasks'] = allTasks.take(25).toList();
        compacted['tasksTruncatedFrom'] = allTasks.length;
      }
    }

    if (compacted['notifications'] is List) {
      final list = compacted['notifications'] as List;
      if (list.length > 8) {
        compacted['notifications'] = list.take(8).toList();
      }
    }

    if (compacted['tickets'] is List) {
      final list = compacted['tickets'] as List;
      if (list.length > 10) {
        compacted['tickets'] = list.take(10).toList();
      }
    }

    if (compacted['members'] is List) {
      final list = compacted['members'] as List;
      if (list.length > 20) {
        compacted['members'] = list.take(20).toList();
      }
    }

    if (compacted['projects'] is List) {
      final list = compacted['projects'] as List;
      if (list.length > 15) {
        compacted['projects'] = list.take(15).toList();
      }
    }

    return compacted;
  }

  static Map<String, dynamic> buildGroqRequestBody({
    required String message,
    List<BrewHavenChatMessage>? history,
    Map<String, dynamic>? projectContext,
    required String model,
  }) {
    final compactedContext = projectContext == null || projectContext.isEmpty
        ? null
        : _compactWorkspaceContext(projectContext);

    final contextText = compactedContext == null
        ? ''
        : '\n\nVISIBLE WORKSPACE DATA (the single source of truth; never fabricate entities or numbers):\n${jsonEncode(compactedContext)}';

    final rawHistory = history ?? const <BrewHavenChatMessage>[];
    final trimmedHistory = rawHistory.length > _maxHistoryMessages
        ? rawHistory.sublist(rawHistory.length - _maxHistoryMessages)
        : rawHistory;

    final messages = [
      {
        'role': 'system',
        'content':
            '${AiAgentConfig.geminiAgentSystemPrompt}\n\n$_pmsScenarioPlaybook$contextText',
      },
      ...trimmedHistory
          .where((item) => item.content.trim().isNotEmpty)
          .map((item) => <String, String>{
                'role': item.role,
                'content': item.content.trim(),
              }),
      {
        'role': 'user',
        'content': message.trim(),
      },
    ];

    return {
      'model': model,
      'messages': messages,
      'temperature': AiAgentConfig.temperature,
      'max_tokens': AiAgentConfig.maxTokens,
    };
  }

  /// Normalizes enum casing and primitive types from LLM tool calls so the
  /// PMS runtime executor always receives clean, strongly typed parameters.
  static Map<String, dynamic> normalizeActionParams(
    String actionType,
    Map<String, dynamic> rawParams,
  ) {
    final params = Map<String, dynamic>.from(rawParams);

    int? toInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.round();
      if (value is String) return int.tryParse(value.trim());
      return null;
    }

    num? toNum(dynamic value) {
      if (value is num) return value;
      if (value is String) {
        return num.tryParse(value.replaceAll(RegExp(r'[^0-9.\-]'), ''));
      }
      return null;
    }

    bool? toBool(dynamic value) {
      if (value is bool) return value;
      if (value is String) {
        final v = value.trim().toLowerCase();
        if (v == 'true' || v == '1' || v == 'yes') return true;
        if (v == 'false' || v == '0' || v == 'no') return false;
      }
      return null;
    }

    if (params.containsKey('priority')) {
      final p = params['priority'].toString().trim().toLowerCase();
      if (actionType == 'raise_support_ticket') {
        params['priority'] = switch (p) {
          'low' => 'low',
          'medium' || 'normal' => 'medium',
          'high' => 'high',
          'urgent' || 'critical' => 'urgent',
          _ => 'medium',
        };
      } else {
        params['priority'] = switch (p) {
          'low' => 'low',
          'medium' || 'normal' => 'medium',
          'high' => 'high',
          'critical' || 'urgent' => 'critical',
          _ => 'medium',
        };
      }
    }

    if (actionType == 'update_task_status' && params.containsKey('status')) {
      final s = params['status']
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s_\-]'), '');
      params['status'] = switch (s) {
        'backlog' => 'backlog',
        'todo' => 'todo',
        'inprogress' || 'doing' || 'active' || 'wip' => 'inProgress',
        'review' || 'inreview' => 'review',
        'testing' || 'qa' => 'testing',
        'completed' || 'complete' || 'done' || 'closed' => 'completed',
        _ => 'inProgress',
      };
    }

    if (actionType == 'update_project_status' && params.containsKey('status')) {
      final s = params['status']
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s_\-]'), '');
      params['status'] = switch (s) {
        'planning' || 'planned' => 'planning',
        'active' || 'inprogress' => 'active',
        'onhold' || 'paused' || 'hold' => 'onHold',
        'review' || 'inreview' => 'review',
        'completed' || 'complete' || 'done' => 'completed',
        'cancelled' || 'canceled' => 'cancelled',
        _ => 'active',
      };
    }

    if (actionType == 'navigate_section' && params.containsKey('section')) {
      final sec = params['section']
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ');
      params['section'] = switch (sec) {
        'home' || 'overview' => 'dashboard',
        'board' => 'kanban',
        'support' || 'support tickets' || 'support_tickets' => 'tickets',
        'inbox' || 'alerts' => 'notifications',
        'people' || 'members' || 'staff' => 'employees',
        'mobile ui designer' ||
        'mobile_ui_designer' ||
        'mobileuidesigner' ||
        'ui designer' ||
        'ui_designer' ||
        'mobile designer' ||
        'app designer' ||
        'sdui designer' ||
        'sdui' =>
          'mobile_ui_designer',
        'profile' || 'my profile' || 'account' || 'my account' => 'profile',
        _ => sec,
      };
    }

    if (params.containsKey('dueDaysFromNow')) {
      final parsed = toInt(params['dueDaysFromNow']);
      if (parsed != null) params['dueDaysFromNow'] = parsed;
    }
    if (params.containsKey('estimatedHours')) {
      final parsed = toNum(params['estimatedHours']);
      if (parsed != null) params['estimatedHours'] = parsed;
    }
    if (params.containsKey('budget')) {
      final parsed = toNum(params['budget']);
      if (parsed != null) params['budget'] = parsed;
    }
    for (final boolKey in const <String>[
      'includeAdmins',
      'all',
      'available',
      'isOnline',
    ]) {
      if (params.containsKey(boolKey)) {
        final parsed = toBool(params[boolKey]);
        if (parsed != null) params[boolKey] = parsed;
      }
    }

    return params;
  }

  /// Extracts `<pms_actions>...</pms_actions>` or `<agent_actions>...</agent_actions>`
  /// from an LLM response and returns the clean user-facing text plus parsed actions.
  static _ParsedAgentOutput extractReplyAndActions(String rawContent) {
    var working = rawContent.trim();
    final actions = <PmsAgentAction>[];

    // Strip internal chain-of-thought blocks if emitted by reasoning models
    final thinkRegex = RegExp(
      r'<think>[\s\S]*?</think>',
      caseSensitive: false,
    );
    working = working.replaceAll(thinkRegex, '').trim();

    // Match <pms_actions> or <agent_actions>, including accidental code fences
    final tagRegex = RegExp(
      r'(?:```(?:json|pms_actions|agent_actions)?\s*)?<(?:pms_actions|agent_actions)>\s*([\s\S]*?)\s*</(?:pms_actions|agent_actions)>(?:\s*```)?',
      caseSensitive: false,
    );

    for (final match in tagRegex.allMatches(working)) {
      final payload = (match.group(1) ?? '').trim();
      _parseJsonActionsInto(payload, actions);
    }
    working = working.replaceAll(tagRegex, '').trim();

    // Also check for ```pms_actions ... ``` fenced blocks
    final fenceRegex = RegExp(
      r'```(?:pms_actions|agent_actions)\s*([\s\S]*?)```',
      caseSensitive: false,
    );
    for (final match in fenceRegex.allMatches(working)) {
      final payload = (match.group(1) ?? '').trim();
      _parseJsonActionsInto(payload, actions);
    }
    working = working.replaceAll(fenceRegex, '').trim();

    return _ParsedAgentOutput(
      cleanReply: working,
      actions: actions,
    );
  }

  static void _parseJsonActionsInto(
    String rawJson,
    List<PmsAgentAction> target,
  ) {
    final cleaned = rawJson
        .replaceAll(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*```$'), '')
        .trim();
    if (cleaned.isEmpty) return;

    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) {
            final action = PmsAgentAction.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            );
            if (action.type.isNotEmpty &&
                supportedActionTypes.contains(action.type)) {
              target.add(action);
            }
          }
        }
      } else if (decoded is Map) {
        final map = decoded.map((k, v) => MapEntry(k.toString(), v));
        if (map['actions'] is List) {
          for (final item in map['actions'] as List) {
            if (item is Map) {
              final action = PmsAgentAction.fromJson(
                item.map((k, v) => MapEntry(k.toString(), v)),
              );
              if (action.type.isNotEmpty &&
                  supportedActionTypes.contains(action.type)) {
                target.add(action);
              }
            }
          }
        } else {
          final action = PmsAgentAction.fromJson(map);
          if (action.type.isNotEmpty &&
              supportedActionTypes.contains(action.type)) {
            target.add(action);
          }
        }
      }
    } catch (_) {
      // Ignore malformed JSON action blocks cleanly.
    }
  }

  /// Deterministic local intent parser supporting all 14 PMS tools and compound
  /// commands when the LLM omits the action tag or in offline fallback mode.
  static List<PmsAgentAction> inferLocalActions({
    required String message,
    Map<String, dynamic>? projectContext,
  }) {
    final segments = message
        .trim()
        .split(RegExp(r'\s*(?:;|\band\s+then\b|\bthen\b)\s*', caseSensitive: false))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    final actions = <PmsAgentAction>[];
    for (final segment in segments) {
      actions.addAll(_inferSingleSegmentActions(
        text: segment.trim(),
        projectContext: projectContext,
      ));
    }
    return actions;
  }

  static List<PmsAgentAction> _inferSingleSegmentActions({
    required String text,
    Map<String, dynamic>? projectContext,
  }) {
    final lower = text.toLowerCase();
    final actions = <PmsAgentAction>[];

    // 1. Mark notifications read
    if ((lower.contains('mark') &&
            (lower.contains('notification') || lower.contains('inbox')) &&
            lower.contains('read')) ||
        lower == 'clear notifications' ||
        lower == 'read all notifications') {
      actions.add(const PmsAgentAction(
        type: 'mark_notifications_read',
        params: {'all': true},
        reason: 'Mark all visible notifications as read',
      ));
    }

    // 2. Start / stop work timer
    final startTimerMatch = RegExp(
      r'(?:start|begin|resume)\s+(?:the\s+)?(?:work\s+)?(?:timer|counter|tracking)\s*(?:on|for)?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (startTimerMatch != null) {
      final target = (startTimerMatch.group(1) ?? '')
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      actions.add(PmsAgentAction(
        type: 'start_work_timer',
        params: {'task': target.isEmpty ? 'next' : target},
        reason: 'Start work timer on task',
      ));
    }

    final stopTimerMatch = RegExp(
      r'(?:stop|pause|end)\s+(?:the\s+)?(?:work\s+)?(?:timer|counter|tracking)\s*(?:on|for)?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (stopTimerMatch != null) {
      final target = (stopTimerMatch.group(1) ?? '')
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      actions.add(PmsAgentAction(
        type: 'stop_work_timer',
        params: {'task': target.isEmpty ? 'active' : target},
        reason: 'Stop active work timer',
      ));
    }

    // 3. Raise support ticket
    final ticketMatch = RegExp(
      r'(?:raise|create|open|submit|generate)\s+(?:an?\s+)?(?:it\s+|support\s+|qa\s+|bug\s+|devops\s+|incident\s+|security\s+|access\s+|blocker\s+|data\s+)?ticket(?:\s+(?:for|about|on|:))?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (ticketMatch != null &&
        !lower.startsWith('open tickets') &&
        !lower.startsWith('go to tickets') &&
        !lower.startsWith('show tickets')) {
      final rawDetail = (ticketMatch.group(1) ?? '').trim();
      String category = 'IT Support';
      if (lower.contains('qa') || lower.contains('bug')) {
        category = 'QA / Bug Report';
      } else if (lower.contains('blocker') || lower.contains('delivery')) {
        category = 'Project / Delivery Blocker';
      } else if (lower.contains('access') || lower.contains('permission')) {
        category = 'Access / Permission';
      } else if (lower.contains('devops') || lower.contains('infra')) {
        category = 'Infrastructure / DevOps';
      } else if (lower.contains('incident') || lower.contains('outage')) {
        category = 'Production Incident';
      } else if (lower.contains('security') || lower.contains('compliance')) {
        category = 'Security / Compliance';
      } else if (lower.contains('data') || lower.contains('report')) {
        category = 'Data / Reporting';
      }
      final subject =
          rawDetail.isNotEmpty ? rawDetail : 'Support request from Project AI';
      actions.add(PmsAgentAction(
        type: 'raise_support_ticket',
        params: {
          'category': category,
          'subject': subject.length > 90 ? subject.substring(0, 90) : subject,
          'description': rawDetail.length >= 12
              ? rawDetail
              : 'Raised via Project AI Copilot: $subject',
          'priority': lower.contains('urgent') || lower.contains('critical')
              ? 'urgent'
              : lower.contains('high')
                  ? 'high'
                  : 'medium',
        },
        reason: 'Raise $category ticket',
      ));
    }

    // 4. Create task (with optional priority, due days, project, assignee)
    final createTaskMatch = RegExp(
      r'^(?:please\s+)?(?:create|add|make)\s+(?:a\s+)?(?:new\s+)?(?:(low|medium|high|critical)[\s\-]+priority\s+)?task(?:\s+(?:called|named|for|titled|:))?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (createTaskMatch != null) {
      final priority = (createTaskMatch.group(1) ?? 'high').toLowerCase();
      var title = (createTaskMatch.group(2) ?? '')
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');

      int dueDays = 5;
      final dueMatch = RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false)
          .firstMatch(title);
      if (dueMatch != null) {
        dueDays = int.tryParse(dueMatch.group(1) ?? '5') ?? 5;
        title = title.replaceFirst(dueMatch.group(0)!, '').trim();
      }

      String? assignee;
      final assigneeMatch = RegExp(
        r'\b(?:assign(?:ed)?\s+to|for)\s+([A-Za-z0-9_.@\s]+?)(?=\s+in\s+project\b|$)',
        caseSensitive: false,
      ).firstMatch(title);
      if (assigneeMatch != null) {
        assignee = assigneeMatch.group(1)?.trim();
        title = title.replaceFirst(assigneeMatch.group(0)!, '').trim();
      }

      String? project;
      final projectMatch = RegExp(
        r'\bin\s+project\s+["\x27]?(.+?)["\x27]?$',
        caseSensitive: false,
      ).firstMatch(title);
      if (projectMatch != null) {
        project = projectMatch.group(1)?.trim();
        title = title.replaceFirst(projectMatch.group(0)!, '').trim();
      }

      if (title.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'create_task',
          params: {
            'title': title,
            'description': 'Created via Project AI Agentic Copilot: $title',
            'priority': priority,
            'dueDaysFromNow': dueDays,
            'estimatedHours': 4,
            if (project != null && project.isNotEmpty) 'project': project,
            if (assignee != null && assignee.isNotEmpty) 'assignee': assignee,
          },
          reason: 'Create new task "$title"',
        ));
      }
    }

    // 5. Create project
    final createProjectMatch = RegExp(
      r'^(?:please\s+)?(?:create|add|start)\s+(?:a\s+)?(?:new\s+)?project(?:\s+(?:called|named|for|titled|:))?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (createProjectMatch != null) {
      final name = (createProjectMatch.group(1) ?? '')
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      if (name.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'create_project',
          params: {
            'name': name,
            'description': 'Created via Project AI Agentic Copilot: $name',
            'priority': 'high',
            'dueDaysFromNow': 30,
          },
          reason: 'Create new project "$name"',
        ));
      }
    }

    // 6. Update project status
    final projectStatusMatch = RegExp(
      r'(?:move|set|mark|update)\s+project\s+["\x27]?(.+?)["\x27]?\s+(?:to|as)\s+(planning|active|on\s*hold|onhold|review|completed|done|cancelled|canceled)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (projectStatusMatch != null) {
      final projectRef = (projectStatusMatch.group(1) ?? '').trim();
      final rawStatus = (projectStatusMatch.group(2) ?? '')
          .toLowerCase()
          .replaceAll(' ', '');
      final normalizedStatus = switch (rawStatus) {
        'planning' => 'planning',
        'active' => 'active',
        'onhold' => 'onHold',
        'review' => 'review',
        'completed' || 'done' => 'completed',
        'cancelled' || 'canceled' => 'cancelled',
        _ => 'active',
      };
      if (projectRef.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'update_project_status',
          params: {
            'project': projectRef,
            'status': normalizedStatus,
          },
          reason: 'Update project "$projectRef" status to $normalizedStatus',
        ));
      }
    }

    // 7. Move / update task status
    final statusMatch = RegExp(
      r'(?:move|set|mark|update)\s+(?:task\s+)?["\x27]?(.+?)["\x27]?\s+(?:to|as)\s+(backlog|todo|to\s*do|in\s*progress|inprogress|review|testing|completed|done)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (statusMatch != null &&
        projectStatusMatch == null &&
        !lower.contains('notification')) {
      final taskRef = (statusMatch.group(1) ?? '').trim();
      final rawStatus =
          (statusMatch.group(2) ?? '').toLowerCase().replaceAll(' ', '');
      final normalizedStatus = switch (rawStatus) {
        'backlog' => 'backlog',
        'todo' => 'todo',
        'inprogress' => 'inProgress',
        'review' => 'review',
        'testing' => 'testing',
        'completed' || 'done' => 'completed',
        _ => 'inProgress',
      };
      if (taskRef.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'update_task_status',
          params: {
            'task': taskRef,
            'status': normalizedStatus,
          },
          reason: 'Update task status to $normalizedStatus',
        ));
      }
    }

    // Complete task shorthand: "complete task X" or "finish task X"
    final completeMatch = RegExp(
      r'^(?:complete|finish)\s+(?:the\s+)?(?:task\s+)?["\x27]?(.+?)["\x27]?$',
      caseSensitive: false,
    ).firstMatch(text);
    if (completeMatch != null && statusMatch == null) {
      final taskRef = (completeMatch.group(1) ?? '').trim();
      if (taskRef.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'update_task_status',
          params: {
            'task': taskRef,
            'status': 'completed',
          },
          reason: 'Mark task "$taskRef" as completed',
        ));
      }
    }

    // 8. Assign task: "assign task X to Y"
    final assignMatch = RegExp(
      r'^assign\s+(?:task\s+)?["\x27]?(.+?)["\x27]?\s+to\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (assignMatch != null) {
      final taskRef = (assignMatch.group(1) ?? '').trim();
      final memberRef = (assignMatch.group(2) ?? '').trim();
      if (taskRef.isNotEmpty && memberRef.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'assign_task',
          params: {
            'task': taskRef,
            'member': memberRef,
          },
          reason: 'Assign "$taskRef" to $memberRef',
        ));
      }
    }

    // 9. Add task comment: "comment on task X: message"
    final commentMatch = RegExp(
      r'^(?:add\s+(?:a\s+)?)?comment\s+(?:on|to)\s+(?:task\s+)?["\x27]?(.+?)["\x27]?\s*[:\-]\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (commentMatch != null) {
      final taskRef = (commentMatch.group(1) ?? '').trim();
      final commentBody = (commentMatch.group(2) ?? '').trim();
      if (taskRef.isNotEmpty && commentBody.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'add_task_comment',
          params: {
            'task': taskRef,
            'message': commentBody,
          },
          reason: 'Add comment to "$taskRef"',
        ));
      }
    }

    // 10. Create team: "create team X"
    final createTeamMatch = RegExp(
      r'^(?:please\s+)?(?:create|add|form)\s+(?:a\s+)?(?:new\s+)?team(?:\s+(?:called|named|:))?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (createTeamMatch != null) {
      final teamName = (createTeamMatch.group(1) ?? '')
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      if (teamName.isNotEmpty) {
        actions.add(PmsAgentAction(
          type: 'create_team',
          params: {'name': teamName},
          reason: 'Create team "$teamName"',
        ));
      }
    }

    // 11. Schedule meeting: "schedule a meeting ..."
    final meetingMatch = RegExp(
      r'^(?:please\s+)?(?:schedule|set\s+up|book|create)\s+(?:a\s+)?(?:new\s+)?meeting(?:\s+(?:for|about|called|titled|:))?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (meetingMatch != null) {
      final title = (meetingMatch.group(1) ?? '').trim();
      final resolvedTitle = title.isNotEmpty ? title : 'Project Sync Meeting';
      actions.add(PmsAgentAction(
        type: 'schedule_meeting',
        params: {
          'title': resolvedTitle,
          'agenda': 'Scheduled via Project AI Copilot: $resolvedTitle',
          'meetingLink': 'https://meet.google.com/new',
          'includeAdmins': true,
        },
        reason: 'Schedule meeting "$resolvedTitle"',
      ));
    }

    // 12. Set availability: "set me available/busy/offline/online"
    final availMatch = RegExp(
      r'^(?:set|mark)\s+(?:me|my\s+status|my\s+availability|availability)\s+(?:as\s+|to\s+)?(available|online|busy|unavailable|away|offline)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (availMatch != null) {
      final state = (availMatch.group(1) ?? '').toLowerCase();
      final isAvailable = state == 'available' || state == 'online';
      final isOnline = state != 'offline';
      actions.add(PmsAgentAction(
        type: 'set_availability',
        params: {
          'available': isAvailable,
          'isOnline': isOnline,
        },
        reason: 'Set availability to $state',
      ));
    }

    // 13. Navigation commands
    final navMatch = RegExp(
      r'^(?:open|go\s+to|navigate\s+to|show\s+me|switch\s+to)\s+(?:the\s+|my\s+)?(dashboard|home|projects|tasks|kanban|board|timeline|appraisals|meetings|teams|employees|tickets|support\s+tickets|reports|notifications|inbox|campaigns|settings|mobile\s+ui\s+designer|mobile_ui_designer|ui\s+designer|mobile\s+designer|sdui\s+designer|sdui|profile|account)\s*(?:screen|page|tab|board|view)?$',
      caseSensitive: false,
    ).firstMatch(text);
    if (navMatch != null) {
      final rawSec = (navMatch.group(1) ?? '')
          .toLowerCase()
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ');
      final sec = switch (rawSec) {
        'board' => 'kanban',
        'support tickets' => 'tickets',
        'inbox' => 'notifications',
        'home' => 'dashboard',
        'mobile ui designer' ||
        'mobile_ui_designer' ||
        'ui designer' ||
        'mobile designer' ||
        'sdui designer' ||
        'sdui' =>
          'mobile_ui_designer',
        'account' => 'profile',
        _ => rawSec,
      };
      actions.add(PmsAgentAction(
        type: 'navigate_section',
        params: {'section': sec},
        reason: 'Navigate to $sec',
      ));
    }

    return actions;
  }

  /// Generates a Gemini-formatted grounded workspace intelligence response
  /// directly from [projectContext] covering all PMS scenarios when remote
  /// LLM endpoints are unreachable.
  static BrewHavenChatResponse buildLocalAgentFallback({
    required String message,
    Map<String, dynamic>? projectContext,
  }) {
    final actions = inferLocalActions(
      message: message,
      projectContext: projectContext,
    );
    final ctx = projectContext ?? const <String, dynamic>{};
    final userName = (ctx['userName'] ?? 'Team Member').toString();
    final role = (ctx['roleLabel'] ?? ctx['role'] ?? 'Member').toString();
    final metrics = ctx['metrics'] is Map
        ? (ctx['metrics'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final projects =
        ctx['projects'] is List ? ctx['projects'] as List : const [];
    final tasks = ctx['tasks'] is List ? ctx['tasks'] as List : const [];
    final members = ctx['members'] is List ? ctx['members'] as List : const [];
    final tickets = ctx['tickets'] is List ? ctx['tickets'] as List : const [];
    final meetings =
        ctx['meetings'] is List ? ctx['meetings'] as List : const [];
    final notifications =
        ctx['notifications'] is List ? ctx['notifications'] as List : const [];
    final lower = message.toLowerCase();

    // 1. Action execution confirmation
    if (actions.isNotEmpty) {
      final summaryList = actions.map((a) => a.reason ?? a.type).join(', ');
      final buf = StringBuffer();
      buf.writeln(
          'Executing your PMS request: **$summaryList**. Review the live execution status card below for workspace confirmation.');
      buf.writeln();
      buf.writeln('### Executed Action Summary');
      for (final a in actions) {
        buf.writeln(
            '- **Action Type**: `${a.type}` — ${a.reason ?? 'Dispatched to live PMS state'}');
      }
      return BrewHavenChatResponse(
        reply: buf.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
        actions: actions,
      );
    }

    // 2. Daily standup / morning briefing / my queue
    if (lower.contains('standup') ||
        lower.contains('briefing') ||
        lower.contains('today') ||
        lower.contains('my tasks') ||
        lower.contains('work on')) {
      final openTasks = tasks
          .where((t) {
            if (t is! Map) return false;
            final s = (t['status'] ?? '').toString().toLowerCase();
            return s != 'completed';
          })
          .whereType()
          .toList();

      final overdueCount = openTasks.where((t) => t['isOverdue'] == true).length;
      final unread = metrics['unreadNotifications'] ?? notifications.length;

      final buffer = StringBuffer();
      buffer.writeln(
          'Here is your daily standup briefing for **$userName** (`$role`). You have **${openTasks.length} open tasks** ($overdueCount overdue), **${meetings.length} scheduled meetings**, and **$unread unread notifications**.');
      buffer.writeln();
      if (openTasks.isNotEmpty) {
        buffer.writeln('### Recommended Focus Queue');
        buffer.writeln('| Task | Project | Status | Priority | Due Date |');
        buffer.writeln('| --- | --- | --- | --- | --- |');
        for (final t in openTasks.take(6)) {
          buffer.writeln(
              '| **${t['title']}** | ${t['projectName'] ?? t['projectId'] ?? 'Workspace'} | `${t['statusLabel'] ?? t['status']}` | `${t['priority']}` | ${t['dueDate'] ?? '—'} |');
        }
        buffer.writeln();
        final topTask = openTasks.first['title'];
        buffer.writeln(
            '> **Insight:** Start with **$topTask**. Say `"Start timer on $topTask"` to begin tracking time immediately.');
      } else {
        buffer.writeln(
            '> **Insight:** You have no open tasks in your queue. Ask me to `"Create task: ..."` or `"Open Projects"` to pick up new work.');
      }
      return BrewHavenChatResponse(
        reply: buffer.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
      );
    }

    // 3. Overdue / blockers / deadlines / priority risks
    if (lower.contains('overdue') ||
        lower.contains('blocker') ||
        lower.contains('deadline') ||
        lower.contains('risk') ||
        lower.contains('priority')) {
      final overdueItems =
          tasks.where((t) => t is Map && t['isOverdue'] == true).toList();
      final highPriority = tasks.where((t) {
        if (t is! Map) return false;
        final p = (t['priority'] ?? '').toString().toLowerCase();
        final s = (t['status'] ?? '').toString().toLowerCase();
        return (p == 'critical' || p == 'high') && s != 'completed';
      }).toList();

      final buffer = StringBuffer();
      buffer.writeln(
          'Here is your live deadline and blocker analysis for **$userName** (`$role`). You currently have **${overdueItems.length} overdue tasks** and **${highPriority.length} high/critical priority tasks** in your visible workspace.');
      buffer.writeln();

      if (overdueItems.isNotEmpty || highPriority.isNotEmpty) {
        buffer.writeln('### Priority & Overdue Task Breakdown');
        buffer.writeln('| Task | Project | Status | Priority | Due Date |');
        buffer.writeln('| --- | --- | --- | --- | --- |');
        final combined = [
          ...overdueItems.whereType(),
          ...highPriority.whereType(),
        ];
        final seenIds = <String>{};
        for (final m in combined) {
          final id = (m['taskId'] ?? m['title'] ?? '').toString();
          if (!seenIds.add(id)) continue;
          if (seenIds.length > 7) break;
          buffer.writeln(
              '| **${m['title']}** | ${m['projectName'] ?? m['projectId'] ?? 'Workspace'} | `${m['statusLabel'] ?? m['status']}` | `${m['priority']}` | ${m['dueDate'] ?? '—'} |');
        }
        buffer.writeln();
        buffer.writeln(
            '> **Insight:** Focus on resolving overdue items first or ask me to `"Raise a blocker ticket: Delivery blocker"` if any task is blocked by external dependencies.');
      } else {
        buffer.writeln('### Schedule Health');
        buffer.writeln(
            '- **Overdue Tasks**: `0` — All visible tasks are within their scheduled deadlines.');
        buffer.writeln(
            '- **Critical Blockers**: `0` — No high-risk bottlenecks detected.');
        buffer.writeln();
        buffer.writeln(
            '> **Insight:** Your queue is clean. Start a work timer on your next upcoming task by saying `"Start timer on my next task"`.');
      }

      return BrewHavenChatResponse(
        reply: buffer.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
      );
    }

    // 4. Support tickets & incidents
    if (lower.contains('ticket') ||
        lower.contains('incident') ||
        lower.contains('bug') ||
        lower.contains('support')) {
      final buffer = StringBuffer();
      buffer.writeln(
          'You currently have **${tickets.length} visible support tickets** in your workspace.');
      buffer.writeln();
      if (tickets.isNotEmpty) {
        buffer.writeln('### Active Support Tickets');
        buffer.writeln('| Ticket | Category | Priority | Status |');
        buffer.writeln('| --- | --- | --- | --- |');
        for (final t in tickets.take(8).whereType()) {
          buffer.writeln(
              '| **${t['subject'] ?? t['title'] ?? 'Ticket'}** | ${t['category'] ?? 'IT Support'} | `${t['priority'] ?? 'medium'}` | `${t['status'] ?? 'open'}` |');
        }
      } else {
        buffer.writeln(
            '- **Open Tickets**: `0` — No active IT, QA, or delivery blocker tickets found.');
      }
      buffer.writeln();
      buffer.writeln(
          '> **Tip:** Say `"Raise a QA bug ticket: Login redirect loop"` or `"Open Tickets"` to manage tickets.');
      return BrewHavenChatResponse(
        reply: buffer.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
      );
    }

    // 5. Meetings & schedule
    if (lower.contains('meeting') || lower.contains('calendar') || lower.contains('call')) {
      final buffer = StringBuffer();
      buffer.writeln(
          'There are **${meetings.length} visible meetings** in your PMS workspace.');
      buffer.writeln();
      if (meetings.isNotEmpty) {
        buffer.writeln('### Scheduled Meetings');
        for (final m in meetings.take(6).whereType()) {
          buffer.writeln(
              '- **${m['title'] ?? 'Sync Meeting'}**: ${m['scheduledAt'] ?? m['date'] ?? 'Scheduled'} — ${m['agenda'] ?? 'Workspace sync'}');
        }
      } else {
        buffer.writeln(
            '- **Upcoming Meetings**: `0` — Say `"Schedule a meeting: Sprint Review"` to create one.');
      }
      return BrewHavenChatResponse(
        reply: buffer.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
      );
    }

    // 6. Team workload, roster & capacity
    if (lower.contains('workload') ||
        lower.contains('team') ||
        lower.contains('capacity') ||
        lower.contains('member') ||
        lower.contains('employee')) {
      final buffer = StringBuffer();
      buffer.writeln(
          'Here is the current team availability and workload breakdown across **${members.length} visible workspace members**.');
      buffer.writeln();
      if (members.isNotEmpty) {
        buffer.writeln('### Team Roster & Availability');
        buffer.writeln('| Member | Role | Status | Weekly Capacity |');
        buffer.writeln('| --- | --- | --- | --- |');
        for (final item in members.take(8).whereType()) {
          final online = item['isOnline'] == true ? 'Online' : 'Offline';
          final avail = item['available'] == true ? 'Available' : 'Busy';
          buffer.writeln(
              '| **${item['displayName']}** | `${item['roleLabel'] ?? item['role']}` | `$avail • $online` | ${item['capacityHoursPerWeek'] ?? 40} hrs/wk |');
        }
      } else {
        buffer.writeln(
            '- **Active Member**: **$userName** (`$role`) is currently active in this workspace.');
      }
      return BrewHavenChatResponse(
        reply: buffer.toString().trim(),
        source: 'local-agentic-engine',
        model: 'pms-agent-v2',
      );
    }

    // 7. Default Executive Workspace Snapshot
    final activeProjects = metrics['activeProjects'] ?? projects.length;
    final totalTasks = metrics['totalTasks'] ?? tasks.length;
    final completedTasks = metrics['completedTasks'] ?? 0;
    final overdueTasks = metrics['overdueTasks'] ?? 0;
    final productivity = metrics['teamProductivity'] ?? 0;
    final unread = metrics['unreadNotifications'] ?? 0;

    final buffer = StringBuffer();
    buffer.writeln(
        'Here is the live PMS workspace snapshot for **$userName** (`$role`). You have **$activeProjects active projects**, **$totalTasks visible tasks** ($completedTasks completed, $overdueTasks overdue), and **$unread unread notifications**.');
    buffer.writeln();

    if (projects.isNotEmpty) {
      buffer.writeln('### Active Projects Overview');
      buffer.writeln('| Project | Status | Progress | Tasks | Due Date |');
      buffer.writeln('| --- | --- | --- | --- | --- |');
      for (final p in projects.take(5).whereType()) {
        buffer.writeln(
            '| **${p['name']}** | `${p['statusLabel'] ?? p['status']}` | **${p['progress'] ?? 0}%** | ${p['completedTasks'] ?? 0}/${p['totalTasks'] ?? 0} | ${p['dueDate'] ?? '—'} |');
      }
      buffer.writeln();
    }

    buffer.writeln('### Key Workspace Metrics');
    buffer.writeln(
        '- **Task Completion Rate**: **$productivity%** across visible assignments.');
    buffer.writeln(
        '- **Open Tasks**: **${(totalTasks is int && completedTasks is int) ? (totalTasks - completedTasks) : tasks.length}** tasks remaining in the active queue.');
    buffer.writeln(
        '- **Unread Inbox Alerts**: **$unread** notifications awaiting review.');
    buffer.writeln();
    buffer.writeln(
        '> **Tip:** Ask me for `"Daily standup"`, `"Create high-priority task: Finalize Q4 release notes"`, `"Start timer on my next task"`, `"Raise an IT Support ticket: VPN issue"`, or `"Open Kanban"`.');

    return BrewHavenChatResponse(
      reply: buffer.toString().trim(),
      source: 'local-agentic-engine',
      model: 'pms-agent-v2',
    );
  }

  static String _extractMessageContent(dynamic rawMessageContent) {
    if (rawMessageContent is String) {
      return rawMessageContent.trim();
    }
    if (rawMessageContent is List) {
      return rawMessageContent
          .whereType()
          .map((part) => (part['text'] ?? '').toString())
          .join()
          .trim();
    }
    return '';
  }

  // Internal helper to make the HTTP call for a specific model
  static Future<BrewHavenChatResponse> _executeRequest({
    required String resolvedUrl,
    required String model,
    required String message,
    List<BrewHavenChatMessage>? history,
    Map<String, dynamic>? projectContext,
  }) async {
    final requestBody = buildGroqRequestBody(
      message: message,
      history: history,
      projectContext: projectContext,
      model: model,
    );

    final response = await http
        .post(
          Uri.parse(resolvedUrl),
          headers: {
            'Content-Type': 'application/json',
          },
          body: jsonEncode(requestBody),
        )
        .timeout(AiAgentConfig.requestTimeout);

    final decoded = response.body.trim();
    if (decoded.isEmpty) {
      throw Exception('Empty response body (HTTP ${response.statusCode})');
    }

    final json = jsonDecode(decoded);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid JSON format response');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final choices = json['choices'] as List?;
      final firstChoice =
          choices != null && choices.isNotEmpty && choices.first is Map
              ? choices.first as Map
              : null;
      final content =
          _extractMessageContent(firstChoice?['message']?['content']);

      if (content.isNotEmpty) {
        final parsed = extractReplyAndActions(content);
        final inferred = parsed.actions.isNotEmpty
            ? parsed.actions
            : inferLocalActions(
                message: message,
                projectContext: projectContext,
              );
        return BrewHavenChatResponse(
          reply: parsed.cleanReply.isNotEmpty
              ? parsed.cleanReply
              : 'Executing your requested PMS action.',
          source: 'groq-$model',
          model: json['model']?.toString() ?? model,
          actions: inferred,
        );
      }
      throw Exception('Empty choice content returned');
    }

    final rawError = json['error'];
    final errorMessage = rawError is Map
        ? (rawError['message'] ??
            rawError['error'] ??
            'HTTP ${response.statusCode}')
        : rawError?.toString() ?? 'HTTP ${response.statusCode}';

    throw Exception('API Error (${response.statusCode}): $errorMessage');
  }

  static Future<BrewHavenChatResponse> sendMessage({
    required String message,
    List<BrewHavenChatMessage>? history,
    Map<String, dynamic>? projectContext,
    String? overrideUrl,
  }) async {
    final resolvedUrl = (overrideUrl ?? apiUrl).trim();
    if (resolvedUrl.isEmpty) {
      return buildLocalAgentFallback(
        message: message,
        projectContext: projectContext,
      );
    }

    // 1. Attempt primary model first
    try {
      return await _executeRequest(
        resolvedUrl: resolvedUrl,
        model: primaryModel,
        message: message,
        history: history,
        projectContext: projectContext,
      );
    } catch (primaryError) {
      print(
          'Primary model ($primaryModel) failed: $primaryError. Trying fallbacks...');
      // 2. Cycle through fallback models sequentially
      for (final backupModel in fallbackModels) {
        try {
          return await _executeRequest(
            resolvedUrl: resolvedUrl,
            model: backupModel,
            message: message,
            history: history,
            projectContext: projectContext,
          );
        } catch (backupError) {
          print('Fallback model ($backupModel) failed: $backupError');
        }
      }
      // 3. Always succeed with local grounded Agentic AI engine if network/rate-limits occur
      return buildLocalAgentFallback(
        message: message,
        projectContext: projectContext,
      );
    }
  }
}