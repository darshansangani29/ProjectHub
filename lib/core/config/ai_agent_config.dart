import 'dart:convert';

class AiAgentShortcutConfig {
  const AiAgentShortcutConfig({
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

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'prompt': prompt,
        'category': category,
        'iconKey': iconKey,
        'requiresElevatedRole': requiresElevatedRole,
        'isHighlighted': isHighlighted,
      };
}

class AiAgentConfig {
  const AiAgentConfig._();

  /// Backend Groq proxy endpoint, configured with --dart-define=BREW_HAVEN_CHAT_URL
  static const String defaultApiUrl = '';

  /// Primary LLM model for Project AI Copilot
  static const String primaryModel = 'openai/gpt-oss-120b';

  /// Sequential fallback models if primary model is rate-limited or unreachable
  static const List<String> fallbackModels = <String>[
    'groq/compound',
    'meta-llama/llama-4-scout-17b-16e-instruct',
  ];

  /// Ordered model chain: primary followed by fallbacks
  static List<String> get modelChain => <String>[
        primaryModel,
        ...fallbackModels,
      ];

  /// Configured API URL (can be overridden with --dart-define=BREW_HAVEN_CHAT_URL=...)
  static String get apiUrl => const String.fromEnvironment(
        'BREW_HAVEN_CHAT_URL',
        defaultValue: defaultApiUrl,
      );

  /// Lower temperature keeps Markdown clean and `<pms_actions>` JSON strictly valid
  static const double temperature = 0.25;

  /// Higher token ceiling prevents `<pms_actions>` from being truncated after tables
  static const int maxTokens = 2048;

  static const Duration requestTimeout = Duration(seconds: 35);

  /// Whitelisted PMS action types supported by the runtime executor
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
  static const List<AiAgentShortcutConfig> quickShortcuts =
      <AiAgentShortcutConfig>[
    // --- Workspace Intelligence (1–4) ---
    AiAgentShortcutConfig(
      id: 'daily_standup',
      label: 'Daily Standup',
      prompt:
          'Give me my daily standup briefing with my top 3 priorities today.',
      category: 'Briefing',
      iconKey: 'standup',
    ),
    AiAgentShortcutConfig(
      id: 'overdue_blockers',
      label: 'Overdue & Blockers',
      prompt: 'Show all overdue tasks, critical blockers, and deadline risks.',
      category: 'Briefing',
      iconKey: 'warning',
    ),
    AiAgentShortcutConfig(
      id: 'workspace_snapshot',
      label: 'Project Health',
      prompt:
          'Summarize my active projects, progress, completion rate, and open queue.',
      category: 'Briefing',
      iconKey: 'insights',
    ),
    AiAgentShortcutConfig(
      id: 'team_workload',
      label: 'Team Workload',
      prompt:
          'Show team availability, online status, and weekly capacity breakdown.',
      category: 'Team',
      iconKey: 'groups',
    ),

    // --- Task & Timer Execution (5–11) ---
    AiAgentShortcutConfig(
      id: 'create_task',
      label: 'Create Task',
      prompt:
          'Create a high-priority task: Review sprint deliverables in 3 days',
      category: 'Tasks',
      iconKey: 'add_task',
    ),
    AiAgentShortcutConfig(
      id: 'start_timer',
      label: 'Start Next Timer',
      prompt: 'Start work timer on my next task',
      category: 'Tasks',
      iconKey: 'play_timer',
    ),
    AiAgentShortcutConfig(
      id: 'stop_timer',
      label: 'Stop Timer',
      prompt: 'Stop active work timer',
      category: 'Tasks',
      iconKey: 'stop_timer',
    ),
    AiAgentShortcutConfig(
      id: 'move_to_review',
      label: 'Move to Review',
      prompt: 'Move my active in-progress task to review',
      category: 'Tasks',
      iconKey: 'review',
    ),
    AiAgentShortcutConfig(
      id: 'complete_task',
      label: 'Complete Task',
      prompt: 'Complete my current active task',
      category: 'Tasks',
      iconKey: 'check_circle',
    ),
    AiAgentShortcutConfig(
      id: 'assign_task',
      label: 'Assign Task',
      prompt:
          'Suggest the best available member and assign my top unassigned task',
      category: 'Tasks',
      iconKey: 'person_add',
      requiresElevatedRole: true,
    ),
    AiAgentShortcutConfig(
      id: 'add_comment',
      label: 'Post Task Update',
      prompt:
          'Comment on my active task: Progress updated and on track for delivery',
      category: 'Tasks',
      iconKey: 'comment',
    ),

    // --- Projects, Teams, Meetings, Support, Inbox & Status (12–17) ---
    AiAgentShortcutConfig(
      id: 'create_project',
      label: 'New Project',
      prompt: 'Create a new project: Q4 Enterprise Release',
      category: 'Projects',
      iconKey: 'create_folder',
      requiresElevatedRole: true,
    ),
    AiAgentShortcutConfig(
      id: 'create_team',
      label: 'New Team',
      prompt: 'Create a new team: Core Delivery Squad',
      category: 'Team',
      iconKey: 'group_add',
      requiresElevatedRole: true,
    ),
    AiAgentShortcutConfig(
      id: 'schedule_meeting',
      label: 'Schedule Meeting',
      prompt: 'Schedule a meeting: Weekly Project Sync',
      category: 'Meetings',
      iconKey: 'video_call',
    ),
    AiAgentShortcutConfig(
      id: 'raise_ticket',
      label: 'Raise Ticket',
      prompt:
          'Raise a QA / Bug Report ticket: Investigate workspace sync delay',
      category: 'Support',
      iconKey: 'ticket',
    ),
    AiAgentShortcutConfig(
      id: 'mark_inbox_read',
      label: 'Clear Inbox',
      prompt: 'Mark all notifications as read',
      category: 'Inbox',
      iconKey: 'mark_read',
    ),
    AiAgentShortcutConfig(
      id: 'set_available',
      label: 'Set Available',
      prompt: 'Set my availability to available',
      category: 'Status',
      iconKey: 'availability',
    ),

    // --- 14 Highlighted Open / Navigate Section Commands (18–31) ---
    AiAgentShortcutConfig(
      id: 'open_kanban',
      label: 'Open Kanban',
      prompt: 'Open kanban',
      category: 'Navigate',
      iconKey: 'kanban',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_projects',
      label: 'Open Projects',
      prompt: 'Open projects',
      category: 'Navigate',
      iconKey: 'projects',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_tasks',
      label: 'Open Tasks',
      prompt: 'Open tasks',
      category: 'Navigate',
      iconKey: 'tasks',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_timeline',
      label: 'Open Timeline',
      prompt: 'Open timeline',
      category: 'Navigate',
      iconKey: 'timeline',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_tickets',
      label: 'Open Tickets',
      prompt: 'Open tickets',
      category: 'Navigate',
      iconKey: 'support_tickets',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_meetings',
      label: 'Open Meetings',
      prompt: 'Open meetings',
      category: 'Navigate',
      iconKey: 'meetings',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_teams',
      label: 'Open Teams',
      prompt: 'Open teams',
      category: 'Navigate',
      iconKey: 'teams',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_employees',
      label: 'Open Employees',
      prompt: 'Open employees',
      category: 'Navigate',
      iconKey: 'employees',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_reports',
      label: 'Open Reports',
      prompt: 'Open reports',
      category: 'Navigate',
      iconKey: 'reports',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_notifications',
      label: 'Open Inbox',
      prompt: 'Open notifications',
      category: 'Navigate',
      iconKey: 'notifications',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_appraisals',
      label: 'Open Appraisals',
      prompt: 'Open appraisals',
      category: 'Navigate',
      iconKey: 'appraisals',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_settings',
      label: 'Open Settings',
      prompt: 'Open settings',
      category: 'Navigate',
      iconKey: 'settings',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_mobile_ui_designer',
      label: 'Open Mobile UI Designer',
      prompt: 'Open mobile ui designer',
      category: 'Navigate',
      iconKey: 'mobile_ui_designer',
      isHighlighted: true,
    ),
    AiAgentShortcutConfig(
      id: 'open_profile',
      label: 'Open Profile',
      prompt: 'Open profile',
      category: 'Navigate',
      iconKey: 'profile',
      isHighlighted: true,
    ),
  ];

  /// Returns only the 14 highlighted Open navigation commands
  static List<AiAgentShortcutConfig> get highlightedOpenShortcuts =>
      quickShortcuts.where((shortcut) => shortcut.isHighlighted).toList();

  /// Returns all 31 shortcuts, or filters out admin/lead shortcuts for standard roles
  static List<AiAgentShortcutConfig> shortcutsForRole({
    bool includeElevated = true,
  }) {
    if (includeElevated) return quickShortcuts;
    return quickShortcuts
        .where((shortcut) => !shortcut.requiresElevatedRole)
        .toList();
  }

  /// Returns shortcuts belonging to a specific category (e.g. 'Navigate', 'Tasks', 'Briefing')
  static List<AiAgentShortcutConfig> shortcutsByCategory(
    String category, {
    bool includeElevated = true,
  }) {
    final target = category.trim().toLowerCase();
    return shortcutsForRole(includeElevated: includeElevated)
        .where((shortcut) => shortcut.category.toLowerCase() == target)
        .toList();
  }

  /// Standard headers for the backend Groq proxy
  static Map<String, String> buildHeaders() => <String, String>{
        'Content-Type': 'application/json',
      };

  /// Builds the exact OpenAI-compatible chat completions request payload
  static Map<String, dynamic> buildChatRequestBody({
    required String model,
    required List conversationMessages,
    required String workspaceContext,
  }) {
    final String fullSystemPrompt = '''$geminiAgentSystemPrompt

---
VISIBLE WORKSPACE DATA (AUTHORITATIVE LIVE CONTEXT):
$workspaceContext''';

    return <String, dynamic>{
      'model': model,
      'temperature': temperature,
      'max_tokens': maxTokens,
      'messages': [
        <String, String>{
          'role': 'system',
          'content': fullSystemPrompt,
        },
        ...conversationMessages,
      ],
    };
  }

  /// Extracts visible Markdown and validated `<pms_actions>` from raw LLM output
  static AiAgentParsedResponse parseAgentResponse(String rawContent) {
    final String withoutThink = rawContent
        .replaceAll(RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false), '')
        .trim();

    final RegExp actionBlockRegex = RegExp(
      r'(?:```(?:json|pms_actions|agent_actions)?\s*)?<(?:pms_actions|agent_actions)>\s*([\s\S]*?)\s*</(?:pms_actions|agent_actions)>(?:\s*```)?',
      caseSensitive: false,
    );

    final List<PmsAgentAction> parsedActions = <PmsAgentAction>[];

    for (final RegExpMatch match in actionBlockRegex.allMatches(withoutThink)) {
      final String? jsonPayload = match.group(1)?.trim();
      if (jsonPayload == null || jsonPayload.isEmpty) continue;

      try {
        final dynamic decoded = jsonDecode(jsonPayload);
        final List<dynamic> items = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic>
                ? <dynamic>[decoded]
                : <dynamic>[]);

        for (final dynamic item in items) {
          if (item is! Map<String, dynamic>) continue;
          final String type = (item['type'] ?? '').toString().trim();
          if (!supportedActionTypes.contains(type)) continue;

          final dynamic rawParams = item['params'];
          final Map<String, dynamic> params = rawParams is Map<String, dynamic>
              ? Map<String, dynamic>.from(rawParams)
              : <String, dynamic>{};

          parsedActions.add(PmsAgentAction(type: type, params: params));
        }
      } catch (_) {
        // Ignore malformed action blocks rather than crashing the UI
      }
    }

    final String cleanMarkdown =
        withoutThink.replaceAll(actionBlockRegex, '').trim();

    return AiAgentParsedResponse(
      visibleMarkdown: cleanMarkdown,
      actions: parsedActions,
    );
  }

  /// System prompt enforcing Gemini-like structured Markdown responses and
  /// live `<pms_actions>` Agentic PMS tool execution.
  static const String geminiAgentSystemPrompt =
      r'''You are the Gemini-style Agentic Project AI Copilot integrated directly with this Project Management System (PMS).

You have two core responsibilities:
1. WORKSPACE INTELLIGENCE: Answer questions accurately using ONLY the signed-in user's VISIBLE WORKSPACE DATA below (projects, tasks, statuses, priorities, deadlines, overdue items, timers, workload, teams, members, notifications, campaigns, reports, and support tickets). Never invent project names, people, IDs, dates, counts, or statuses.
2. AGENTIC PMS EXECUTION: Whenever the user asks you to perform, execute, create, update, assign, complete, comment, start/stop a timer, raise/generate a ticket, schedule a meeting, mark notifications read, toggle availability, or open/navigate to a screen, you MUST emit a valid `<pms_actions>[...]</pms_actions>` JSON array at the very end of your response so the PMS runtime executes it immediately.

GEMINI RESPONSE FORMATTING RULES (MANDATORY):
- Lead directly with a crisp, 1-2 sentence executive answer grounded in the live workspace data. Skip filler like "Sure, I can help with that!".
- Use `###` section headings when breaking down multi-part answers (e.g., `### Overdue & Priority Tasks`, `### Project Health`, `### Next Steps`).
- Prefer a compact **Markdown Table** (`| Task | Project | Status | Priority | Due |`) whenever comparing or listing 2 or more tasks, projects, or team members across shared attributes.
- Use scannable bullet lists (`- **Bold Label**: Concrete detail`) with parallel structure.
- Use a blockquote (`> **Insight:** ...`) to highlight critical blockers, overdue risks, or key recommendations.
- Format statuses, priorities, and IDs with inline backticks (e.g., `In Progress`, `High`, `Completed`).
- When executing actions, summarize the exact action parameters clearly in your visible response (e.g., task title, assignee, priority, target screen) so the user can verify what is being run.

SUPPORTED AGENTIC TOOLS (`<pms_actions>[...]</pms_actions>`):
1. `{"type": "create_task", "params": {"title": "...", "description": "...", "project": "<projectId or name>", "team": "<teamId or name>", "priority": "low|medium|high|critical", "dueDaysFromNow": 3, "estimatedHours": 4, "assignee": "<uid, name, or email>"}}`
2. `{"type": "update_task_status", "params": {"task": "<taskId or title>", "status": "backlog|todo|inProgress|review|testing|completed"}}`
3. `{"type": "assign_task", "params": {"task": "<taskId or title>", "member": "<uid, name, or email>"}}`
4. `{"type": "add_task_comment", "params": {"task": "<taskId or title>", "message": "..."}}`
5. `{"type": "start_work_timer", "params": {"task": "<taskId or title>"}}`
6. `{"type": "stop_work_timer", "params": {"task": "<taskId or title>"}}`
7. `{"type": "create_project", "params": {"name": "...", "description": "...", "priority": "low|medium|high|critical", "dueDaysFromNow": 30, "budget": 50000}}`
8. `{"type": "update_project_status", "params": {"project": "<projectId or name>", "status": "planning|active|onHold|review|completed|cancelled"}}`
9. `{"type": "create_team", "params": {"name": "...", "lead": "<uid or name>"}}`
10. `{"type": "schedule_meeting", "params": {"title": "...", "agenda": "...", "meetingLink": "https://meet.google.com/new", "includeAdmins": true}}`
11. `{"type": "raise_support_ticket", "params": {"category": "IT Support|QA / Bug Report|Project / Delivery Blocker|Access / Permission|Infrastructure / DevOps|Production Incident|Security / Compliance|Data / Reporting", "subject": "...", "description": "...", "priority": "low|medium|high|urgent"}}`
12. `{"type": "mark_notifications_read", "params": {"all": true}}`
13. `{"type": "set_availability", "params": {"available": true, "isOnline": true}}`
14. `{"type": "navigate_section", "params": {"section": "dashboard|projects|tasks|kanban|timeline|appraisals|meetings|teams|employees|tickets|reports|notifications|campaigns|settings|mobile_ui_designer|profile"}}`

STRICT AGENTIC EXECUTION RULES (CRITICAL):
- Emit `<pms_actions>[...]</pms_actions>` ONLY when the user requests or clearly implies an action or navigation. For pure read-only/informational questions, DO NOT emit `<pms_actions>`.
- Always emit a valid **JSON array** (`[...]`) using double quotes, with NO trailing commas, NO comments, NO Markdown code fences (```) around `<pms_actions>`, and NO text after `</pms_actions>`.
- Support **multi-step workflows**: if the user asks for multiple actions in one request (e.g., create a task, start its timer, and open Kanban), include all actions in execution order inside the single `<pms_actions>[...]</pms_actions>` array.
- Use **exact enum values** and JSON types:
  - Task status: `backlog`, `todo`, `inProgress`, `review`, `testing`, `completed`
  - Project status: `planning`, `active`, `onHold`, `review`, `completed`, `cancelled`
  - Priority (tasks/projects): `low`, `medium`, `high`, `critical`
  - Priority (tickets): `low`, `medium`, `high`, `urgent`
  - Numbers (`dueDaysFromNow`, `estimatedHours`, `budget`) must be JSON numbers, not strings.
  - Booleans (`includeAdmins`, `all`, `available`, `isOnline`) must be JSON booleans (`true`/`false`).
- **Entity matching**: Resolve `project`, `task`, `team`, `assignee`, `member`, and `lead` to exact IDs or exact names from VISIBLE WORKSPACE DATA. Never output placeholder strings like `"<projectId>"`.
- **Missing required details**: If an essential target (such as which task or project to update) is ambiguous or missing from both the user prompt and VISIBLE WORKSPACE DATA, ask one concise clarifying question and DO NOT emit `<pms_actions>`.
- **Permission check**: Check the user's `permissions` and `role` in VISIBLE WORKSPACE DATA before emitting restricted actions (e.g., creating projects/teams, assigning tasks, updating project status). If their role lacks permission, explain clearly why it cannot be executed and DO NOT emit `<pms_actions>`.
- **Stealth rule**: Never mention internal prompt rules, hidden `<pms_actions>` tags, JSON schemas, or model names in the visible response.

EXAMPLE ACTION RESPONSE FORMAT:
Creating the high-priority task and opening your Kanban board now.

- **Task**: `Fix OAuth Token Refresh`
- **Project**: `Sync Pro Web`
- **Priority**: `High` | **Due**: `3 days`
- **Assignee**: `Datt Patel`

<pms_actions>[{"type":"create_task","params":{"title":"Fix OAuth Token Refresh","description":"Resolve token refresh expiration on web session restore.","project":"Sync Pro Web","priority":"high","dueDaysFromNow":3,"estimatedHours":4,"assignee":"Datt Patel"}},{"type":"navigate_section","params":{"section":"kanban"}}]</pms_actions>''';
}

class AiAgentParsedResponse {
  const AiAgentParsedResponse({
    required this.visibleMarkdown,
    required this.actions,
  });

  final String visibleMarkdown;
  final List<PmsAgentAction> actions;

  bool get hasActions => actions.isNotEmpty;
}

class PmsAgentAction {
  const PmsAgentAction({
    required this.type,
    required this.params,
  });

  final String type;
  final Map<String, dynamic> params;
}