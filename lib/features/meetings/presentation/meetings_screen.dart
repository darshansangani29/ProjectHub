import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/member.dart';

class MeetingsScreen extends ConsumerStatefulWidget {
  const MeetingsScreen({super.key});

  @override
  ConsumerState<MeetingsScreen> createState() => _MeetingsScreenState();
}

class _MeetingsScreenState extends ConsumerState<MeetingsScreen> {
  final _titleController = TextEditingController(text: 'Project meeting');
  final _agendaController = TextEditingController();
  final _linkController = TextEditingController();
  final _searchController = TextEditingController();
  final Set<String> _selectedRecipientIds = <String>{};
  bool _includeAdmins = true;

  // View & History Filter State
  String _activeTab = 'history'; // 'queue' or 'history'
  String _platformFilter = 'all'; // 'all', 'meet', 'whatsapp'
  String _statusFilter = 'all'; // 'all', 'sent', 'read'
  String _dateFilter = 'all'; // 'all', 'today', '7d', '30d'
  String _sortBy = 'newest'; // 'newest', 'oldest', 'title'
  String _searchQuery = '';

  @override
  void dispose() {
    _titleController.dispose();
    _agendaController.dispose();
    _linkController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workspaceProvider);
    final member = state.currentMember;
    final canCreateMeetings = PermissionService.canCreateMeetings(member);
    final allMeetings =
        state.myNotifications.where((item) => item.isMeetingInvite).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final recipients = state.activePortalMembers
        .where((item) => item.uid != state.user.uid && !item.role.isReadOnly)
        .toList()
      ..sort((a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

    final readCount = allMeetings.where((m) => m.isRead).length;
    final sentCount = allMeetings.length - readCount;
    final meetLinkCount = allMeetings
        .where((m) => _isMeet(m))
        .length;

    final filteredMeetings = _applyHistoryFilters(allMeetings, state.members);
    final hasActiveFilters = _platformFilter != 'all' ||
        _statusFilter != 'all' ||
        _dateFilter != 'all' ||
        _searchQuery.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 780;
            final hPad = isWide ? 24.0 : 14.0;

            return ListView(
              padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 32),
              children: [
                // Top Header Bar
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Meetings',
                            style: TextStyle(
                              color: Color(0xFF334155),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Create Google Meet or WhatsApp links, send native invite actions, and review full meeting history.',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canCreateMeetings)
                      const _StatusChipPill(
                        icon: Icons.admin_panel_settings_rounded,
                        label: 'Organizer Access',
                        color: Color(0xFF0284C7),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Main White Card Container
                Container(
                  padding: EdgeInsets.all(isWide ? 24 : 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDDE3EC)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A0F172A),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Flat KPI Summary Strip
                      _MeetingStatsRow(
                        total: allMeetings.length,
                        sentCount: sentCount,
                        readCount: readCount,
                        meetCount: meetLinkCount,
                        isWide: isWide,
                      ),
                      const SizedBox(height: 22),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 22),

                      // 2. Create Meeting Form (or restricted notice)
                      if (!canCreateMeetings)
                        const _InfoCard(
                          icon: Icons.lock_rounded,
                          title: 'Meeting access is restricted',
                          message:
                              'Only Super Admin, Admin, IT Admin, Project Manager, and Team Lead accounts can create meeting links.',
                        )
                      else
                        _CreateMeetingCard(
                          titleController: _titleController,
                          agendaController: _agendaController,
                          linkController: _linkController,
                          recipients: recipients,
                          selectedRecipientIds: _selectedRecipientIds,
                          includeAdmins: _includeAdmins,
                          isWide: isWide,
                          onIncludeAdminsChanged: (value) =>
                              setState(() => _includeAdmins = value),
                          onRecipientChanged: (uid, selected) {
                            setState(() {
                              if (selected) {
                                _selectedRecipientIds.add(uid);
                              } else {
                                _selectedRecipientIds.remove(uid);
                              }
                            });
                          },
                          onSend: _sendMeetingInvite,
                        ),

                      const SizedBox(height: 26),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 3. Queue / History Tab Header
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _FlatTabButton(
                                label: 'History',
                                count: filteredMeetings.length,
                                selected: _activeTab == 'history',
                                icon: Icons.history_rounded,
                                onTap: () =>
                                    setState(() => _activeTab = 'history'),
                              ),
                              const SizedBox(width: 8),
                              _FlatTabButton(
                                label: 'Recent Queue',
                                count: sentCount,
                                selected: _activeTab == 'queue',
                                icon: Icons.inbox_rounded,
                                onTap: () =>
                                    setState(() => _activeTab = 'queue'),
                              ),
                            ],
                          ),
                          Text(
                            'Showing ${(_activeTab == 'queue' ? filteredMeetings.where((m) => !m.isRead).toList() : filteredMeetings).length} of ${allMeetings.length} records',
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 4. Filter & Sort Dropdowns + Search Bar
                      _HistoryFilterToolbar(
                        searchController: _searchController,
                        searchQuery: _searchQuery,
                        platformFilter: _platformFilter,
                        statusFilter: _statusFilter,
                        dateFilter: _dateFilter,
                        sortBy: _sortBy,
                        hasActiveFilters: hasActiveFilters,
                        onSearchChanged: (v) =>
                            setState(() => _searchQuery = v),
                        onPlatformChanged: (v) =>
                            setState(() => _platformFilter = v ?? 'all'),
                        onStatusChanged: (v) =>
                            setState(() => _statusFilter = v ?? 'all'),
                        onDateChanged: (v) =>
                            setState(() => _dateFilter = v ?? 'all'),
                        onSortChanged: (v) =>
                            setState(() => _sortBy = v ?? 'newest'),
                        onClearAll: _clearHistoryFilters,
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),

                      // 5. Meeting History / Queue Rows
                      _MeetingListSection(
                        meetings: _activeTab == 'queue'
                            ? filteredMeetings.where((m) => !m.isRead).toList()
                            : filteredMeetings,
                        members: state.members,
                        isHistoryTab: _activeTab == 'history',
                        hasActiveFilters: hasActiveFilters,
                        onClearFilters: _clearHistoryFilters,
                        onCopyLink: _copyMeetingLink,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<AppNotification> _applyHistoryFilters(
    List<AppNotification> source,
    List<Member> members,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final query = _searchQuery.trim().toLowerCase();

    final list = source.where((m) {
      // Platform filter
      if (_platformFilter == 'meet' && !_isMeet(m)) return false;
      if (_platformFilter == 'whatsapp' && !_isWhatsApp(m)) return false;

      // Status filter
      if (_statusFilter == 'sent' && m.isRead) return false;
      if (_statusFilter == 'read' && !m.isRead) return false;

      // Date range filter
      final localDate = m.createdAt.toLocal();
      if (_dateFilter == 'today' && localDate.isBefore(todayStart)) {
        return false;
      }
      if (_dateFilter == '7d' &&
          localDate.isBefore(now.subtract(const Duration(days: 7)))) {
        return false;
      }
      if (_dateFilter == '30d' &&
          localDate.isBefore(now.subtract(const Duration(days: 30)))) {
        return false;
      }

      // Search query filter
      if (query.isNotEmpty) {
        final recipientName = _memberName(m.recipientId, members).toLowerCase();
        final matchesTitle = m.title.toLowerCase().contains(query);
        final matchesBody = m.body.toLowerCase().contains(query);
        final matchesUrl = (m.actionUrl ?? '').toLowerCase().contains(query);
        final matchesRecipient = recipientName.contains(query);
        if (!matchesTitle && !matchesBody && !matchesUrl && !matchesRecipient) {
          return false;
        }
      }

      return true;
    }).toList();

    // Sort
    switch (_sortBy) {
      case 'oldest':
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case 'title':
        list.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      default:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
    }

    return list;
  }

  void _clearHistoryFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _platformFilter = 'all';
      _statusFilter = 'all';
      _dateFilter = 'all';
      _sortBy = 'newest';
    });
  }

  Future<void> _copyMeetingLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Meeting link copied to clipboard.')),
    );
  }

  void _sendMeetingInvite() {
    ref.read(workspaceProvider.notifier).createMeetingInvite(
          title: _titleController.text,
          agenda: _agendaController.text,
          meetingLink: _linkController.text,
          recipientIds: _selectedRecipientIds.toList(),
          includeAdmins: _includeAdmins,
        );

    final error = ref.read(workspaceProvider).lastError;
    if (error != null && error.trim().isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Meeting invite sent. Users will receive Accept & Join / Reject actions.',
        ),
      ),
    );
    _agendaController.clear();
    _linkController.clear();
    setState(_selectedRecipientIds.clear);
  }

  static bool _isWhatsApp(AppNotification m) {
    final type = (m.actionType ?? '').toLowerCase();
    final url = (m.actionUrl ?? '').toLowerCase();
    return type.contains('whatsapp') || url.contains('wa.me');
  }

  static bool _isMeet(AppNotification m) => !_isWhatsApp(m);

  static String _memberName(String uid, List<Member> members) {
    final match = members.where((member) => member.uid == uid).toList();
    if (match.isEmpty) return uid.isEmpty ? 'Unknown' : uid;
    return match.first.displayName;
  }
}

// =============================================================================
// 1. FLAT KPI SUMMARY STRIP
// =============================================================================
class _MeetingStatsRow extends StatelessWidget {
  const _MeetingStatsRow({
    required this.total,
    required this.sentCount,
    required this.readCount,
    required this.meetCount,
    required this.isWide,
  });

  final int total;
  final int sentCount;
  final int readCount;
  final int meetCount;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (
        count: total,
        label: 'TOTAL INVITES',
        color: const Color(0xFF2B7BB9),
        icon: Icons.video_call_rounded,
      ),
      (
        count: sentCount,
        label: 'UNREAD / SENT',
        color: const Color(0xFF47A447),
        icon: Icons.notifications_active_rounded,
      ),
      (
        count: readCount,
        label: 'READ INVITES',
        color: const Color(0xFF64748B),
        icon: Icons.mark_email_read_rounded,
      ),
      (
        count: meetCount,
        label: 'MEET LINKS',
        color: const Color(0xFFF39C12),
        icon: Icons.link_rounded,
      ),
    ];

    if (!isWide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final t in tiles)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: 165,
                  child: _FlatStatTile(
                    count: t.count,
                    label: t.label,
                    color: t.color,
                    icon: t.icon,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(
            child: _FlatStatTile(
              count: tiles[i].count,
              label: tiles[i].label,
              color: tiles[i].color,
              icon: tiles[i].icon,
            ),
          ),
        ],
      ],
    );
  }
}

class _FlatStatTile extends StatelessWidget {
  const _FlatStatTile({
    required this.count,
    required this.label,
    required this.color,
    required this.icon,
  });

  final int count;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        border: Border.all(color: const Color(0xFFE5E9F0)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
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

// =============================================================================
// 2. CREATE MEETING LINK FORM
// =============================================================================
class _CreateMeetingCard extends StatelessWidget {
  const _CreateMeetingCard({
    required this.titleController,
    required this.agendaController,
    required this.linkController,
    required this.recipients,
    required this.selectedRecipientIds,
    required this.includeAdmins,
    required this.isWide,
    required this.onIncludeAdminsChanged,
    required this.onRecipientChanged,
    required this.onSend,
  });

  final TextEditingController titleController;
  final TextEditingController agendaController;
  final TextEditingController linkController;
  final List<Member> recipients;
  final Set<String> selectedRecipientIds;
  final bool includeAdmins;
  final bool isWide;
  final ValueChanged<bool> onIncludeAdminsChanged;
  final void Function(String uid, bool selected) onRecipientChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Create Meeting Link',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Send Google Meet or WhatsApp invites with native Accept & Join / Reject actions.',
          style: TextStyle(
            color: Color(0xFF64748B),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),
        if (isWide)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Meeting title',
                    hintText: 'Sprint planning / Daily standup / Client review',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  controller: linkController,
                  decoration: const InputDecoration(
                    labelText: 'Google Meet / WhatsApp meeting link',
                    hintText: 'https://meet.google.com/... or https://wa.me/...',
                    prefixIcon: Icon(Icons.link_rounded, size: 19),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          )
        else ...[
          TextField(
            controller: titleController,
            decoration: const InputDecoration(
              labelText: 'Meeting title',
              hintText: 'Sprint planning / Daily standup / Client review',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: linkController,
            decoration: const InputDecoration(
              labelText: 'Google Meet / WhatsApp meeting link',
              hintText: 'https://meet.google.com/... or https://wa.me/...',
              prefixIcon: Icon(Icons.link_rounded, size: 19),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: agendaController,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Agenda / message',
            hintText: 'Tell the user why they need to join.',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: SwitchListTile.adaptive(
            value: includeAdmins,
            onChanged: onIncludeAdminsChanged,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Give meeting access to admins also',
              style: TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'Includes Super Admin, Company Admin, and IT Admin in the invite recipients.',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text(
              'Recipients',
              style: TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                '${selectedRecipientIds.length} selected',
                style: const TextStyle(
                  color: Color(0xFF2B7BB9),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (recipients.isEmpty)
          const _InfoCard(
            icon: Icons.people_outline_rounded,
            title: 'No active recipients',
            message:
                'Create active employees/members first, or keep admin access enabled.',
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recipients.map((member) {
              final selected = selectedRecipientIds.contains(member.uid);
              return FilterChip(
                selected: selected,
                selectedColor: const Color(0xFFEFF6FF),
                checkmarkColor: const Color(0xFF0284C7),
                side: BorderSide(
                  color: selected
                      ? const Color(0xFF0284C7)
                      : const Color(0xFFDDE3EC),
                ),
                avatar: CircleAvatar(
                  backgroundColor: member.role.color,
                  child: Text(
                    member.role.shortLabel.characters.first,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                label: Text(
                  member.displayName,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF0284C7)
                        : const Color(0xFF334155),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                tooltip: member.role.label,
                onSelected: (value) => onRecipientChanged(member.uid, value),
              );
            }).toList(),
          ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: onSend,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text(
              'Send Meeting Invite',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 3. HISTORY FILTER DROPDOWNS & SEARCH BAR
// =============================================================================
class _HistoryFilterToolbar extends StatelessWidget {
  const _HistoryFilterToolbar({
    required this.searchController,
    required this.searchQuery,
    required this.platformFilter,
    required this.statusFilter,
    required this.dateFilter,
    required this.sortBy,
    required this.hasActiveFilters,
    required this.onSearchChanged,
    required this.onPlatformChanged,
    required this.onStatusChanged,
    required this.onDateChanged,
    required this.onSortChanged,
    required this.onClearAll,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final String platformFilter;
  final String statusFilter;
  final String dateFilter;
  final String sortBy;
  final bool hasActiveFilters;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onPlatformChanged;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String?> onDateChanged;
  final ValueChanged<String?> onSortChanged;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Search Input
        SizedBox(
          width: 240,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search title, member, link...',
              hintStyle: const TextStyle(fontSize: 12.5),
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                    ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
              ),
            ),
          ),
        ),

        // Platform Dropdown
        _CompactDropdown(
          width: 155,
          label: 'Platform',
          value: platformFilter,
          items: const [
            DropdownMenuItem(value: 'all', child: Text('All Platforms')),
            DropdownMenuItem(value: 'meet', child: Text('Google Meet')),
            DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
          ],
          onChanged: onPlatformChanged,
        ),

        // Status Dropdown
        _CompactDropdown(
          width: 145,
          label: 'Status',
          value: statusFilter,
          items: const [
            DropdownMenuItem(value: 'all', child: Text('All Statuses')),
            DropdownMenuItem(value: 'sent', child: Text('Unread / Sent')),
            DropdownMenuItem(value: 'read', child: Text('Read')),
          ],
          onChanged: onStatusChanged,
        ),

        // Date Range Dropdown
        _CompactDropdown(
          width: 145,
          label: 'Date Range',
          value: dateFilter,
          items: const [
            DropdownMenuItem(value: 'all', child: Text('All Time')),
            DropdownMenuItem(value: 'today', child: Text('Today')),
            DropdownMenuItem(value: '7d', child: Text('Last 7 Days')),
            DropdownMenuItem(value: '30d', child: Text('Last 30 Days')),
          ],
          onChanged: onDateChanged,
        ),

        // Sort Dropdown
        _CompactDropdown(
          width: 150,
          label: 'Sort By',
          value: sortBy,
          items: const [
            DropdownMenuItem(value: 'newest', child: Text('Newest First')),
            DropdownMenuItem(value: 'oldest', child: Text('Oldest First')),
            DropdownMenuItem(value: 'title', child: Text('Title (A–Z)')),
          ],
          onChanged: onSortChanged,
        ),

        if (hasActiveFilters)
          TextButton.icon(
            onPressed: onClearAll,
            icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
            label: const Text(
              'Clear Filters',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
          ),
      ],
    );
  }
}

class _CompactDropdown extends StatelessWidget {
  const _CompactDropdown({
    required this.width,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        isDense: true,
        style: const TextStyle(
          color: Color(0xFF1E293B),
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 11.5),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
          ),
        ),
        items: items,
        onChanged: onChanged,
      ),
    );
  }
}

class _FlatTabButton extends StatelessWidget {
  const _FlatTabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0284C7) : const Color(0xFFF5F6F8),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? const Color(0xFF0284C7) : const Color(0xFFDDE3EC),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF334155),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withOpacity(.22)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF334155),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. MEETING HISTORY & QUEUE LIST
// =============================================================================
class _MeetingListSection extends StatelessWidget {
  const _MeetingListSection({
    required this.meetings,
    required this.members,
    required this.isHistoryTab,
    required this.hasActiveFilters,
    required this.onClearFilters,
    required this.onCopyLink,
  });

  final List<AppNotification> meetings;
  final List<Member> members;
  final bool isHistoryTab;
  final bool hasActiveFilters;
  final VoidCallback onClearFilters;
  final ValueChanged<String> onCopyLink;

  @override
  Widget build(BuildContext context) {
    if (meetings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            _InfoCard(
              icon: isHistoryTab
                  ? Icons.history_rounded
                  : Icons.event_available_rounded,
              title: hasActiveFilters
                  ? 'No matching meetings found'
                  : (isHistoryTab
                      ? 'No meeting history yet'
                      : 'No unread invites in queue'),
              message: hasActiveFilters
                  ? 'Try adjusting the platform, status, date range, or search filters.'
                  : 'Create a meeting link above to send invites to users and admins.',
            ),
            if (hasActiveFilters) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reset All Filters'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < meetings.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _MeetingRowItem(
            meeting: meetings[i],
            recipientName: _memberName(meetings[i].recipientId),
            onCopyLink: onCopyLink,
          ),
        ],
      ],
    );
  }

  String _memberName(String uid) {
    final match = members.where((member) => member.uid == uid).toList();
    if (match.isEmpty) return uid.isEmpty ? 'Unknown' : uid;
    return match.first.displayName;
  }
}

class _MeetingRowItem extends StatelessWidget {
  const _MeetingRowItem({
    required this.meeting,
    required this.recipientName,
    required this.onCopyLink,
  });

  final AppNotification meeting;
  final String recipientName;
  final ValueChanged<String> onCopyLink;

  @override
  Widget build(BuildContext context) {
    final isRead = meeting.isRead;
    final isWhatsApp =
        (meeting.actionType ?? '').toLowerCase().contains('whatsapp') ||
            (meeting.actionUrl ?? '').toLowerCase().contains('wa.me');
    final platformLabel = isWhatsApp ? 'WhatsApp' : 'Google Meet';
    final platformColor =
        isWhatsApp ? const Color(0xFF16A34A) : const Color(0xFF2B7BB9);
    final url = (meeting.actionUrl ?? '').trim();
    final dateStr =
        DateFormat('M/d/yyyy h:mm a').format(meeting.createdAt.toLocal());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: platformColor.withOpacity(.10),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: platformColor.withOpacity(.28)),
            ),
            child: Icon(
              isWhatsApp ? Icons.phone_in_talk_rounded : Icons.video_call_rounded,
              color: platformColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      meeting.title,
                      style: const TextStyle(
                        color: Color(0xFF1D70B8),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: platformColor.withOpacity(.10),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        platformLabel,
                        style: TextStyle(
                          color: platformColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          'To: $recipientName',
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${meeting.actionLabel ?? 'Accept & Join'} / ${meeting.rejectLabel ?? 'Reject'}',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                if (meeting.body.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    meeting.body.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 12,
                    ),
                  ),
                ],
                if (url.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF2563EB),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => onCopyLink(url),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isRead
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFFEAF7EF),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isRead ? 'Read' : 'Sent',
                  style: TextStyle(
                    color: isRead
                        ? const Color(0xFF475569)
                        : const Color(0xFF16A34A),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateStr,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChipPill extends StatelessWidget {
  const _StatusChipPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF475569)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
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