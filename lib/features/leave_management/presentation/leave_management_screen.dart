import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/widgets/admin_portal_page_frame.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/utils/calendar_period_utils.dart';
import '../../../data/models/member.dart';
import '../leave_date_utils.dart';

const _pendingManager = 'manager_pending';
const _pendingHr = 'hr_pending';
const _approved = 'approved';
const _rejected = 'rejected';
const _cancelled = 'cancelled';

class LeaveManagementScreen extends ConsumerStatefulWidget {
  const LeaveManagementScreen({
    super.key,
    this.adminPortalLayout = false,
  });

  final bool adminPortalLayout;

  @override
  ConsumerState<LeaveManagementScreen> createState() =>
      _LeaveManagementScreenState();
}

class _LeaveManagementScreenState extends ConsumerState<LeaveManagementScreen> {
  static final _dateFormat = DateFormat('dd MMM yyyy');
  String _activeTab = 'MY LEAVE';
  String _statusFilter = 'all';
  String _searchQuery = '';
  String _statsPeriod = 'This Week';
  final _searchController = TextEditingController();

  static const _statsPeriods = <String>[
    'Today',
    'This Week',
    'This Month',
    'This Quarter',
    'This Year',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(workspaceProvider);
    final member = workspace.currentMember;
    final companyId = workspace.company.companyId.trim();
    if (companyId.isEmpty) {
      return const Center(child: Text('A company workspace is required.'));
    }

    final canManagePeople = PermissionService.canManagePeople(member);
    final canReviewManagerRequests = _canReviewAsManager(member);
    final tabs = <String>[
      'MY LEAVE',
      if (canReviewManagerRequests) 'TEAM APPROVALS',
      if (canManagePeople) 'ALL REQUESTS',
      if (canManagePeople) 'LEAVE POLICIES',
    ];
    if (!tabs.contains(_activeTab)) {
      _activeTab = tabs.first;
    }

    final content = _buildContent(
      companyId: companyId,
      member: member,
      tabs: tabs,
      canManagePeople: canManagePeople,
      canReviewManagerRequests: canReviewManagerRequests,
    );

    if (widget.adminPortalLayout) {
      return AdminPortalPageFrame(
        child: AdminDashboardPanel(
          title: 'Leave Management',
          subtitle:
              'Request time off, review multi-step approvals, track balances, and manage leave policies.',
          action: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => _showRequestDialog(companyId, member),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text(
              'Request Leave',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          contentBuilder: (context, isWide) => content,
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Leave Management',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Request time off, review approvals, and track annual leave balances.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _showRequestDialog(companyId, member),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text(
                  'Request Leave',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFDDE3EC)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildContent({
    required String companyId,
    required Member member,
    required List<String> tabs,
    required bool canManagePeople,
    required bool canReviewManagerRequests,
  }) {
    final requestCollection = FirebaseFirestore.instance
        .collection('companies/$companyId/leaveRequests');
    final uidFilter = canReviewManagerRequests
        ? Filter.or(
            Filter('employeeUid', isEqualTo: member.uid),
            Filter('employeeId', isEqualTo: member.uid),
            Filter('managerApproverUid', isEqualTo: member.uid),
            Filter('managerApproverId', isEqualTo: member.uid),
          )
        : Filter.or(
            Filter('employeeUid', isEqualTo: member.uid),
            Filter('employeeId', isEqualTo: member.uid),
          );
    final allRequestsStream = canManagePeople
        ? requestCollection.snapshots()
        : requestCollection.where(uidFilter).snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: allRequestsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorCard('Could not load leave data: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final allRequests = _sortedRequests(snapshot.data!.docs);
        final myRequests = allRequests
            .where((request) => _employeeUid(request) == member.uid)
            .toList();
        final pendingManagerCount = allRequests
            .where((r) =>
                r['status'] == _pendingManager &&
                _managerApproverUid(r) == member.uid)
            .length;
        final pendingHrCount =
            allRequests.where((r) => r['status'] == _pendingHr).length;

        final badgeCounts = <String, int>{
          'TEAM APPROVALS': pendingManagerCount,
          'ALL REQUESTS': pendingHrCount,
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LeaveFactoTabBar(
              tabs: tabs,
              activeTab: _activeTab,
              badgeCounts: badgeCounts,
              onSelect: (tab) => setState(() {
                _activeTab = tab;
                _statusFilter = 'all';
              }),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 18),
            if (_activeTab == 'MY LEAVE')
              _buildMyLeave(companyId, member, myRequests)
            else if (_activeTab == 'TEAM APPROVALS')
              _buildTeamApprovals(companyId, member)
            else if (_activeTab == 'ALL REQUESTS')
              _buildAllRequests(companyId, member, allRequests)
            else
              _buildPolicies(companyId, member.uid),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // 1. REUSABLE ACTIVITY DASHBOARD + KPI CARDS (Applied to ALL Request Tabs)
  // ==========================================================================

  Widget _buildLeaveActivityDashboard(
    List<Map<String, dynamic>> requests, {
    required String title,
  }) {
    final now = DateTime.now();
    final periodRange = calendarPeriodRange(_statsPeriod, now);
    final periodStart = periodRange.start;
    final bucketCount = _statsPeriod == 'Today' ? 6 : 7;
    final periodDays = periodRange.end.difference(periodStart).inDays + 1;
    final filedByPeriod = List<int>.filled(bucketCount, 0);
    final reviewedByPeriod = List<int>.filled(bucketCount, 0);

    var filedCount = 0;
    var reviewedCount = 0;
    var pendingManagerCount = 0;
    var pendingHrCount = 0;
    var approvedCount = 0;
    var rejectedCount = 0;
    var cancelledCount = 0;

    int bucketFor(DateTime date) {
      if (_statsPeriod == 'Today') {
        return (date.hour ~/ 4).clamp(0, bucketCount - 1).toInt();
      }
      final dateOnly = DateTime(date.year, date.month, date.day);
      if (_statsPeriod == 'This Week') {
        return dateOnly.difference(periodStart).inDays.clamp(0, 6).toInt();
      }
      final elapsedDays = dateOnly.difference(periodStart).inDays;
      return (elapsedDays * bucketCount ~/ periodDays)
          .clamp(0, bucketCount - 1)
          .toInt();
    }

    bool inPeriod(DateTime date) =>
        !date.isBefore(periodStart) && !date.isAfter(now);

    for (final req in requests) {
      final status = req['status']?.toString() ?? '';
      final createdAt = _parseTimestamp(req['createdAt']) ??
          LeaveDateUtils.parseDate(req['startDate']);
      final updatedAt = _parseTimestamp(req['hrDecisionAt']) ??
          _parseTimestamp(req['managerDecisionAt']) ??
          _parseTimestamp(req['updatedAt']);

      if (createdAt != null && inPeriod(createdAt)) {
        filedCount++;
        filedByPeriod[bucketFor(createdAt)]++;
      }
      if ((status == _approved || status == _rejected) &&
          updatedAt != null &&
          inPeriod(updatedAt)) {
        reviewedCount++;
        reviewedByPeriod[bucketFor(updatedAt)]++;
      }

      switch (status) {
        case _pendingManager:
          pendingManagerCount++;
        case _pendingHr:
          pendingHrCount++;
        case _approved:
          approvedCount++;
        case _rejected:
          rejectedCount++;
        case _cancelled:
          cancelledCount++;
      }
    }

    final kpis = <_LeaveKpi>[
      _LeaveKpi(
          'All requests', requests.length, 'all', const Color(0xFF2D8BCB)),
      _LeaveKpi('Manager review', pendingManagerCount, _pendingManager,
          const Color(0xFFF59E0B)),
      _LeaveKpi(
          'HR review', pendingHrCount, _pendingHr, const Color(0xFF7C3AED)),
      _LeaveKpi('Approved', approvedCount, _approved, const Color(0xFF43A047)),
      _LeaveKpi('Rejected', rejectedCount, _rejected, const Color(0xFFEF4444)),
      _LeaveKpi(
          'Cancelled', cancelledCount, _cancelled, const Color(0xFF64748B)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF334155),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_dateFormat.format(periodStart)} – ${_dateFormat.format(periodRange.end)}',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _statsPeriods
                  .map(
                    (period) => ChoiceChip(
                      label: Text(
                        period,
                        style: TextStyle(
                          color: _statsPeriod == period
                              ? Colors.white
                              : const Color(0xFF337FB8),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      selected: _statsPeriod == period,
                      selectedColor: const Color(0xFF2D8BCB),
                      onSelected: (_) => setState(() => _statsPeriod = period),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final metrics = Column(
              children: [
                _leaveMetric(
                  'REQUESTS FILED',
                  filedCount,
                  Icons.event_note_outlined,
                  const Color(0xFF2D8BCB),
                ),
                const SizedBox(height: 10),
                _leaveMetric(
                  'AWAITING REVIEW',
                  pendingManagerCount + pendingHrCount,
                  Icons.pending_actions_rounded,
                  const Color(0xFFF59E0B),
                ),
                const SizedBox(height: 10),
                _leaveMetric(
                  'DECISIONS RECORDED',
                  reviewedCount,
                  Icons.task_alt_rounded,
                  const Color(0xFF43A047),
                ),
              ],
            );
            final chart = _buildActivityChart(filedByPeriod, reviewedByPeriod);
            if (constraints.maxWidth >= 760) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 248, child: metrics),
                  const SizedBox(width: 22),
                  Expanded(child: chart),
                ],
              );
            }
            return Column(
              children: [
                metrics,
                const SizedBox(height: 18),
                chart,
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: kpis
              .map(
                (kpi) => _LeaveKpiCard(
                  label: kpi.label,
                  value: kpi.count,
                  accent: kpi.accent,
                  selected: _statusFilter == kpi.filterValue,
                  onTap: () => setState(() => _statusFilter = kpi.filterValue),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _leaveMetric(String label, int value, IconData icon, Color color) =>
      Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Text(
            '$value',
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );

  Widget _buildActivityChart(List<int> filed, List<int> reviewed) {
    var maxValue = 1;
    for (var i = 0; i < filed.length; i++) {
      if (filed[i] > maxValue) maxValue = filed[i];
      if (reviewed[i] > maxValue) maxValue = reviewed[i];
    }
    final labels = _statsPeriod == 'This Week'
        ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : _statsPeriod == 'Today'
            ? const ['00', '04', '08', '12', '16', '20']
            : List<String>.generate(7, (i) => 'P${i + 1}');

    double barHeight(int value) =>
        (value / maxValue * 94).clamp(2, 94).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Requests filed / reviewed',
                style: TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _chartLegend(const Color(0xFF2D8BCB), 'Filed'),
            const SizedBox(width: 12),
            _chartLegend(const Color(0xFF43A047), 'Reviewed'),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 140,
          child: Stack(
            children: [
              for (var line = 0; line < 4; line++)
                Positioned(
                  top: 12.0 + line * 28,
                  left: 0,
                  right: 0,
                  child: const Divider(height: 1, color: Color(0xFFE2E8F0)),
                ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List.generate(
                      labels.length,
                      (index) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: 9,
                                      height: barHeight(filed[index]),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF2D8BCB),
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(3),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Container(
                                      width: 9,
                                      height: barHeight(reviewed[index]),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF43A047),
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(3),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                labels[index],
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chartLegend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );

  // ==========================================================================
  // 2. TAB VIEWS (All share the same structured dashboard layout)
  // ==========================================================================

  Widget _buildMyLeave(
    String companyId,
    Member member,
    List<Map<String, dynamic>> ownRequests,
  ) {
    final policies = FirebaseFirestore.instance
        .collection('companies/$companyId/leavePolicies')
        .snapshots();
    final filtered = _applyFilters(ownRequests);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildLeaveActivityDashboard(ownRequests, title: 'My leave activity'),
        const SizedBox(height: 20),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: policies,
          builder: (context, policySnapshot) {
            if (policySnapshot.hasError) {
              return _errorCard(
                'Could not load leave policies: ${policySnapshot.error}',
              );
            }
            if (!policySnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _buildBalanceCards(policySnapshot.data!.docs, ownRequests);
          },
        ),
        const SizedBox(height: 20),
        _buildFilterToolbar(filtered.length),
        const SizedBox(height: 14),
        _buildRequestsTable(
          requests: filtered,
          member: member,
          companyId: companyId,
          allowCancel: true,
          emptyMessage: 'You have not submitted any leave requests.',
        ),
      ],
    );
  }

  Widget _buildTeamApprovals(String companyId, Member member) {
    final query = FirebaseFirestore.instance
        .collection('companies/$companyId/leaveRequests')
        .where(
          Filter.or(
            Filter('managerApproverUid', isEqualTo: member.uid),
            Filter('managerApproverId', isEqualTo: member.uid),
          ),
        )
        .snapshots();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorCard(
            'Could not load assigned approvals: ${snapshot.error}',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final assigned = _sortedRequests(snapshot.data!.docs)
            .where((request) => _managerApproverUid(request) == member.uid)
            .toList();
        final filtered = _applyFilters(assigned);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildLeaveActivityDashboard(
              assigned,
              title: 'Team approvals activity',
            ),
            const SizedBox(height: 20),
            _buildFilterToolbar(filtered.length),
            const SizedBox(height: 14),
            _buildRequestsTable(
              requests: filtered,
              member: member,
              companyId: companyId,
              allowManagerDecision: true,
              emptyMessage: 'No leave requests are waiting for your review.',
            ),
          ],
        );
      },
    );
  }

  Widget _buildAllRequests(
    String companyId,
    Member member,
    List<Map<String, dynamic>> requests,
  ) {
    final filtered = _applyFilters(requests);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildLeaveActivityDashboard(
          requests,
          title: 'Company leave activity',
        ),
        const SizedBox(height: 20),
        _buildFilterToolbar(filtered.length),
        const SizedBox(height: 14),
        _buildRequestsTable(
          requests: filtered,
          member: member,
          companyId: companyId,
          allowHrDecision: true,
          emptyMessage: 'No leave requests match this filter.',
        ),
      ],
    );
  }

  Widget _buildFilterToolbar(int count, {bool showStatusFilter = true}) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Showing $count ${count == 1 ? 'request' : 'requests'}',
          style: const TextStyle(
            color: Color(0xFF475569),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 260,
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search employee, type, or reason...',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        if (showStatusFilter)
          SizedBox(
            width: 175,
            child: DropdownButtonFormField<String>(
              initialValue: _statusFilter,
              isDense: true,
              decoration: const InputDecoration(
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'all',
                  child: Text('All Statuses', style: TextStyle(fontSize: 12.5)),
                ),
                DropdownMenuItem(
                  value: _pendingManager,
                  child:
                      Text('Manager Review', style: TextStyle(fontSize: 12.5)),
                ),
                DropdownMenuItem(
                  value: _pendingHr,
                  child: Text('HR Review', style: TextStyle(fontSize: 12.5)),
                ),
                DropdownMenuItem(
                  value: _approved,
                  child: Text('Approved', style: TextStyle(fontSize: 12.5)),
                ),
                DropdownMenuItem(
                  value: _rejected,
                  child: Text('Rejected', style: TextStyle(fontSize: 12.5)),
                ),
                DropdownMenuItem(
                  value: _cancelled,
                  child: Text('Cancelled', style: TextStyle(fontSize: 12.5)),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _statusFilter = v);
              },
            ),
          ),
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => setState(() {}),
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

  Widget _buildRequestsTable({
    required List<Map<String, dynamic>> requests,
    required Member member,
    required String companyId,
    required String emptyMessage,
    bool allowCancel = false,
    bool allowManagerDecision = false,
    bool allowHrDecision = false,
  }) {
    if (requests.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Center(
          child: Text(
            emptyMessage,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          dataRowMinHeight: 64,
          dataRowMaxHeight: 74,
          headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
          columns: const [
            DataColumn(label: Text('Employee')),
            DataColumn(label: Text('Leave Type')),
            DataColumn(label: Text('Dates / Days')),
            DataColumn(label: Text('Reason')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: requests.map((request) {
            final requestId = request['id']?.toString() ?? '';
            final start = LeaveDateUtils.parseDate(request['startDate']);
            final end = LeaveDateUtils.parseDate(request['endDate']);
            final status = request['status']?.toString() ?? 'unknown';
            final canCancel = allowCancel &&
                (status == _pendingManager || status == _pendingHr);
            final showHrActions = allowHrDecision && status == _pendingHr;
            final showManagerActions =
                allowManagerDecision && status == _pendingManager;

            final dateRange = start == null
                ? 'Date unavailable'
                : '${_dateFormat.format(start)}'
                    '${end == null || start == end ? '' : ' – ${_dateFormat.format(end)}'}';

            return DataRow(
              cells: [
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        request['employeeName']?.toString() ?? 'Employee',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        request['department']?.toString() ?? '-',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Text(
                    request['leaveTypeName']?.toString() ?? 'Leave',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(dateRange, style: const TextStyle(fontSize: 12)),
                      Text(
                        '${_dayCount(_number(request['days']))} working day(s)',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 200,
                    child: Text(
                      request['reason']?.toString() ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                DataCell(_statusBadge(status)),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (canCancel)
                        SizedBox(
                          height: 34,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.danger,
                              side: const BorderSide(color: AppTheme.danger),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _cancelRequest(
                              companyId,
                              requestId,
                              member.uid,
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (showManagerActions) ...[
                        SizedBox(
                          height: 34,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _decideManager(
                              companyId,
                              requestId,
                              member.uid,
                              approve: false,
                            ),
                            child: const Text(
                              'Decline',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 34,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _decideManager(
                              companyId,
                              requestId,
                              member.uid,
                              approve: true,
                            ),
                            child: const Text(
                              'Approve to HR',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (showHrActions) ...[
                        SizedBox(
                          height: 34,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _decideHr(
                              companyId,
                              requestId,
                              member.uid,
                              approve: false,
                            ),
                            child: const Text(
                              'Reject',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 34,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _decideHr(
                              companyId,
                              requestId,
                              member.uid,
                              approve: true,
                            ),
                            child: const Text(
                              'Approve',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (!canCancel && !showManagerActions && !showHrActions)
                        const Text(
                          '—',
                          style: TextStyle(color: AppTheme.muted),
                        ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBalanceCards(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> policyDocs,
    List<Map<String, dynamic>> ownRequests,
  ) {
    final year = DateTime.now().year;
    final policies = policyDocs.map((doc) => {'id': doc.id, ...doc.data()});
    final cards = policies.where((policy) {
      return policy['active'] != false && policy['paid'] == true;
    }).map((policy) {
      final typeId = policy['id']?.toString() ?? '';
      final allowance = _number(policy['annualDays']);
      final relevant = ownRequests.where((request) {
        return request['leaveTypeId'] == typeId &&
            _requestYear(request) == year &&
            request['status'] != _rejected &&
            request['status'] != _cancelled;
      });
      final used = relevant
          .where((request) => request['status'] == _approved)
          .fold<double>(
              0, (total, request) => total + _number(request['days']));
      final pending = relevant
          .where((request) =>
              request['status'] == _pendingManager ||
              request['status'] == _pendingHr)
          .fold<double>(
              0, (total, request) => total + _number(request['days']));
      return _BalanceSummary(
        name: policy['name']?.toString() ?? 'Leave',
        used: used,
        pending: pending,
        allowance: allowance,
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$year Leave Balances',
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          if (cards.isEmpty)
            const Text(
              'Ask HR to add leave types and annual entitlements. Unpaid leave can be requested once a policy is set up.',
              style: TextStyle(color: AppTheme.muted),
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: cards.map(_balanceCard).toList(),
            ),
          const SizedBox(height: 10),
          const Text(
            'Balances use the calendar year. Working days count Monday–Friday; '
            'company holidays, carry-forward, and monthly accrual are not included.',
            style: TextStyle(color: AppTheme.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _balanceCard(_BalanceSummary balance) {
    final remaining = (balance.allowance - balance.used - balance.pending)
        .clamp(0, double.infinity)
        .toDouble();
    return Container(
      width: 210,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            balance.name,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            balance.allowance <= 0
                ? 'Entitlement not set'
                : '${_dayCount(remaining)} / ${_dayCount(balance.allowance)} left',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_dayCount(balance.used)} used • ${_dayCount(balance.pending)} pending',
            style: const TextStyle(color: AppTheme.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicies(String companyId, String updatedBy) {
    final policies = FirebaseFirestore.instance
        .collection('companies/$companyId/leavePolicies')
        .snapshots();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: policies,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorCard('Could not load leave policies: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        final paidCount = docs.where((d) => d.data()['paid'] == true).length;
        final unpaidCount = docs.length - paidCount;
        final activeCount =
            docs.where((d) => d.data()['active'] != false).length;

        final policyKpis = <_LeaveKpi>[
          _LeaveKpi(
              'All policies', docs.length, 'all', const Color(0xFF2D8BCB)),
          _LeaveKpi('Paid types', paidCount, 'all', const Color(0xFF43A047)),
          _LeaveKpi(
              'Unpaid types', unpaidCount, 'all', const Color(0xFFF59E0B)),
          _LeaveKpi(
              'Active types', activeCount, 'all', const Color(0xFF7C3AED)),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: policyKpis
                  .map(
                    (kpi) => _LeaveKpiCard(
                      label: kpi.label,
                      value: kpi.count,
                      accent: kpi.accent,
                      selected: false,
                      onTap: () {},
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Leave Policies',
                      style: TextStyle(
                        color: Color(0xFF2563EB),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Configure paid leave entitlements per employee for the calendar year.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (docs.isEmpty)
                      OutlinedButton.icon(
                        onPressed: () =>
                            _seedDefaultPolicies(companyId, updatedBy),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                        label: const Text('Add common leave types'),
                      ),
                    FilledButton.icon(
                      onPressed: () => _showPolicyDialog(
                        companyId: companyId,
                        updatedBy: updatedBy,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add leave type'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (docs.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Center(
                  child: Text('No leave types configured yet.'),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFDDE3EC)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    dataRowMinHeight: 58,
                    dataRowMaxHeight: 64,
                    headingRowColor:
                        const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
                    columns: const [
                      DataColumn(label: Text('Leave Type')),
                      DataColumn(label: Text('Type')),
                      DataColumn(label: Text('Annual Allowance')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Action')),
                    ],
                    rows: docs.map((doc) {
                      final d = doc.data();
                      final isPaid = d['paid'] == true;
                      final isActive = d['active'] != false;
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              d['name']?.toString() ?? 'Leave type',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          DataCell(Text(isPaid ? 'Paid' : 'Unpaid')),
                          DataCell(
                            Text(
                                '${_dayCount(_number(d['annualDays']))} days/yr'),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: (isActive
                                        ? AppTheme.success
                                        : AppTheme.muted)
                                    .withValues(alpha: .1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isActive ? 'ACTIVE' : 'INACTIVE',
                                style: TextStyle(
                                  color: isActive
                                      ? AppTheme.success
                                      : AppTheme.muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            SizedBox(
                              height: 34,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () => _showPolicyDialog(
                                  companyId: companyId,
                                  updatedBy: updatedBy,
                                  policyId: doc.id,
                                  existing: d,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 15),
                                label: const Text(
                                  'Edit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _statusBadge(String status) {
    final color = switch (status) {
      _approved => AppTheme.success,
      _rejected || _cancelled => AppTheme.danger,
      _pendingHr => AppTheme.violet,
      _pendingManager => AppTheme.warning,
      _ => AppTheme.muted,
    };
    final label = switch (status) {
      _approved => 'Approved',
      _rejected => 'Rejected',
      _cancelled => 'Cancelled',
      _pendingHr => 'HR review',
      _pendingManager => 'Manager review',
      _ => status,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11),
      ),
    );
  }

  List<Map<String, dynamic>> _applyFilters(
    List<Map<String, dynamic>> requests, {
    bool ignoreStatus = false,
  }) {
    return requests.where((r) {
      if (!ignoreStatus &&
          _statusFilter != 'all' &&
          r['status'] != _statusFilter) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final hay =
            '${r['employeeName']} ${r['department']} ${r['leaveTypeName']} ${r['reason']} ${r['status']}'
                .toLowerCase();
        if (!hay.contains(_searchQuery.trim())) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _showRequestDialog(String companyId, Member member) async {
    final policiesSnapshot = await FirebaseFirestore.instance
        .collection('companies/$companyId/leavePolicies')
        .where('active', isEqualTo: true)
        .get();
    if (!mounted) return;
    if (policiesSnapshot.docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('HR has not configured any leave types yet.')),
      );
      return;
    }

    final policies = policiesSnapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data()})
        .toList();
    var selectedTypeId = policies.first['id'].toString();
    DateTime? startDate;
    DateTime? endDate;
    String? errorText;
    final reasonController = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Request leave'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedTypeId,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Leave type'),
                      items: policies
                          .map(
                            (policy) => DropdownMenuItem(
                              value: policy['id'].toString(),
                              child: Text(
                                '${policy['name']} • ${policy['paid'] == true ? 'Paid' : 'Unpaid'}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setDialogState(
                        () => selectedTypeId = value ?? selectedTypeId,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final range = await showDateRangePicker(
                          context: dialogContext,
                          firstDate: DateTime(now.year, 1, 1),
                          lastDate: DateTime(now.year, 12, 31),
                          initialDateRange: startDate == null || endDate == null
                              ? null
                              : DateTimeRange(start: startDate!, end: endDate!),
                        );
                        if (range != null) {
                          setDialogState(() {
                            startDate = range.start;
                            endDate = range.end;
                          });
                        }
                      },
                      icon: const Icon(Icons.date_range_rounded),
                      label: Text(
                        startDate == null || endDate == null
                            ? 'Choose dates'
                            : '${_dateFormat.format(startDate!)} – ${_dateFormat.format(endDate!)}',
                      ),
                    ),
                    if (startDate != null && endDate != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${LeaveDateUtils.workingDays(startDate!, endDate!)} working day(s), excluding weekends.',
                          style: const TextStyle(color: AppTheme.muted),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Reason',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (errorText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            errorText!,
                            style: const TextStyle(color: AppTheme.danger),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Paid leave is limited to the configured annual entitlement. '
                      'Requests go to your reporting manager first, then HR/Admin. '
                      'Without an assigned manager, requests go directly to HR/Admin.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  if (startDate == null || endDate == null) {
                    setDialogState(
                        () => errorText = 'Choose a leave date range.');
                    return;
                  }
                  final days = LeaveDateUtils.workingDays(startDate!, endDate!);
                  if (days == 0) {
                    setDialogState(() => errorText =
                        'The selected range has no working days. Choose a weekday.');
                    return;
                  }
                  if (reasonController.text.trim().isEmpty) {
                    setDialogState(
                        () => errorText = 'Enter a reason for the request.');
                    return;
                  }

                  final policy = policies.firstWhere(
                    (item) => item['id'] == selectedTypeId,
                  );
                  try {
                    if (policy['paid'] == true) {
                      final currentRequests = await FirebaseFirestore.instance
                          .collection('companies/$companyId/leaveRequests')
                          .where(
                            Filter.or(
                              Filter('employeeUid', isEqualTo: member.uid),
                              Filter('employeeId', isEqualTo: member.uid),
                            ),
                          )
                          .get();
                      final alreadyReserved = currentRequests.docs
                          .map((doc) => doc.data())
                          .where((request) =>
                              request['leaveTypeId'] == selectedTypeId &&
                              _requestYear(request) == startDate!.year &&
                              request['status'] != _rejected &&
                              request['status'] != _cancelled)
                          .fold<double>(
                            0,
                            (total, request) =>
                                total + _number(request['days']),
                          );
                      final allowance = _number(policy['annualDays']);
                      if (allowance <= 0 ||
                          alreadyReserved + days > allowance) {
                        setDialogState(
                          () => errorText = allowance <= 0
                              ? 'HR has not set an annual allowance for this paid leave type.'
                              : 'This request exceeds your remaining ${_dayCount((allowance - alreadyReserved).clamp(0, double.infinity).toDouble())} day(s).',
                        );
                        return;
                      }
                    }

                    final workspace = ref.read(workspaceProvider);
                    final managerId = _assignedManagerId(workspace, member);
                    final requestRef = FirebaseFirestore.instance
                        .collection('companies/$companyId/leaveRequests')
                        .doc();
                    await requestRef.set({
                      'employeeUid': member.uid,
                      'employeeId': member.uid,
                      'employeeName': member.displayName,
                      'employeeEmail': member.email,
                      'department': member.effectiveDepartment,
                      'managerApproverUid': managerId,
                      'managerApproverId': managerId,
                      'leaveTypeId': selectedTypeId,
                      'leaveTypeName': policy['name'],
                      'paid': policy['paid'] == true,
                      'startDate': LeaveDateUtils.dateKey(startDate!),
                      'endDate': LeaveDateUtils.dateKey(endDate!),
                      'days': days,
                      'reason': reasonController.text.trim(),
                      'status':
                          managerId == null ? _pendingHr : _pendingManager,
                      'createdAt': FieldValue.serverTimestamp(),
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                    if (mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                            content: Text('Leave request submitted.')),
                      );
                    }
                  } catch (error) {
                    setDialogState(
                      () =>
                          errorText = 'Could not submit leave request: $error',
                    );
                  }
                },
                child: const Text('Submit request'),
              ),
            ],
          ),
        ),
      );
    } finally {
      reasonController.dispose();
    }
  }

  Future<void> _showPolicyDialog({
    required String companyId,
    required String updatedBy,
    String? policyId,
    Map<String, dynamic>? existing,
  }) async {
    final nameController = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final annualDaysController = TextEditingController(
      text: existing == null ? '' : _number(existing['annualDays']).toString(),
    );
    var paid = existing?['paid'] != false;
    var active = existing?['active'] != false;
    String? errorText;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title:
                Text(existing == null ? 'Add leave type' : 'Edit leave type'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration:
                        const InputDecoration(labelText: 'Leave type name'),
                  ),
                  TextField(
                    controller: annualDaysController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Annual allowance in working days',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Paid leave'),
                    value: paid,
                    onChanged: (value) => setDialogState(() => paid = value),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: active,
                    onChanged: (value) => setDialogState(() => active = value),
                  ),
                  if (errorText != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        errorText!,
                        style: const TextStyle(color: AppTheme.danger),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  final days =
                      double.tryParse(annualDaysController.text.trim());
                  if (name.isEmpty || days == null || days < 0 || days > 366) {
                    setDialogState(() {
                      errorText =
                          'Enter a name and a valid annual allowance (0–366).';
                    });
                    return;
                  }
                  final id = policyId ?? _policyIdFor(name);
                  try {
                    await FirebaseFirestore.instance
                        .doc('companies/$companyId/leavePolicies/$id')
                        .set({
                      'name': name,
                      'annualDays': days,
                      'paid': paid,
                      'active': active,
                      'updatedBy': updatedBy,
                      'updatedAt': FieldValue.serverTimestamp(),
                      if (existing == null)
                        'createdAt': FieldValue.serverTimestamp(),
                    }, SetOptions(merge: true));
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                  } catch (error) {
                    setDialogState(
                      () => errorText = 'Could not save leave policy: $error',
                    );
                  }
                },
                child: const Text('Save policy'),
              ),
            ],
          ),
        ),
      );
    } finally {
      nameController.dispose();
      annualDaysController.dispose();
    }
  }

  Future<void> _seedDefaultPolicies(String companyId, String updatedBy) async {
    const defaults = [
      ('earned_leave', 'Earned Leave', true),
      ('casual_leave', 'Casual Leave', true),
      ('sick_leave', 'Sick Leave', true),
      ('unpaid_leave', 'Leave Without Pay', false),
    ];
    final batch = FirebaseFirestore.instance.batch();
    for (final (id, name, paid) in defaults) {
      batch.set(
        FirebaseFirestore.instance
            .doc('companies/$companyId/leavePolicies/$id'),
        {
          'name': name,
          'annualDays': 0,
          'paid': paid,
          'active': true,
          'updatedBy': updatedBy,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    try {
      await batch.commit();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add default leave types: $error')),
        );
      }
    }
  }

  Future<void> _decideManager(
    String companyId,
    String requestId,
    String approverId, {
    required bool approve,
  }) =>
      _updateRequest(companyId, requestId, {
        'status': approve ? _pendingHr : _rejected,
        'managerDecision': approve ? 'approved' : 'rejected',
        'managerDecisionBy': approverId,
        'managerDecisionAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> _decideHr(
    String companyId,
    String requestId,
    String approverId, {
    required bool approve,
  }) =>
      _updateRequest(companyId, requestId, {
        'status': approve ? _approved : _rejected,
        'hrDecision': approve ? 'approved' : 'rejected',
        'hrDecisionBy': approverId,
        'hrDecisionAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> _cancelRequest(
    String companyId,
    String requestId,
    String employeeId,
  ) =>
      _updateRequest(companyId, requestId, {
        'status': _cancelled,
        'cancelledBy': employeeId,
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> _updateRequest(
    String companyId,
    String requestId,
    Map<String, dynamic> values,
  ) async {
    try {
      await FirebaseFirestore.instance
          .doc('companies/$companyId/leaveRequests/$requestId')
          .update(values);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update leave request: $error')),
        );
      }
    }
  }

  Widget _errorCard(String message) => SectionCard(
        title: 'Leave management',
        child: Text(message),
      );

  List<Map<String, dynamic>> _sortedRequests(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final requests = docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
    requests.sort((a, b) {
      final aDate = LeaveDateUtils.parseDate(a['startDate']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = LeaveDateUtils.parseDate(b['startDate']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return requests;
  }

  String? _assignedManagerId(WorkspaceState workspace, Member member) {
    final id = member.reportingManagerId?.trim();
    if (id == null || id.isEmpty || id == member.uid) return null;
    final manager = workspace.members.where((person) => person.uid == id);
    if (manager.isEmpty ||
        manager.first.status != 'active' ||
        !_canReviewAsManager(manager.first)) {
      return null;
    }
    return id;
  }

  int _requestYear(Map<String, dynamic> request) =>
      LeaveDateUtils.parseDate(request['startDate'])?.year ?? -1;

  String? _employeeUid(Map<String, dynamic> request) =>
      _uidValue(request['employeeUid'] ?? request['employeeId']);

  String? _managerApproverUid(Map<String, dynamic> request) =>
      _uidValue(request['managerApproverUid'] ?? request['managerApproverId']);

  String? _uidValue(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  String _policyIdFor(String name) => name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  bool _canReviewAsManager(Member member) => [
        UserRole.superAdmin,
        UserRole.admin,
        UserRole.hrManager,
        UserRole.projectManager,
        UserRole.teamLead,
      ].contains(member.role);

  DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _dayCount(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}

// ============================================================================
// SUPPORTING VISUAL WIDGETS (Matching ResignationScreen)
// ============================================================================

class _LeaveFactoTabBar extends StatelessWidget {
  const _LeaveFactoTabBar({
    required this.tabs,
    required this.activeTab,
    required this.badgeCounts,
    required this.onSelect,
  });

  final List<String> tabs;
  final String activeTab;
  final Map<String, int> badgeCounts;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tabs.map((tab) {
          final isActive = tab == activeTab;
          final badge = badgeCounts[tab] ?? 0;
          return InkWell(
            onTap: () => onSelect(tab),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color:
                        isActive ? const Color(0xFF2563EB) : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tab,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                      color: isActive
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF475569),
                    ),
                  ),
                  if (badge > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFDC2626),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$badge',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _LeaveKpi {
  const _LeaveKpi(this.label, this.count, this.filterValue, this.accent);
  final String label;
  final int count;
  final String filterValue;
  final Color accent;
}

class _LeaveKpiCard extends StatelessWidget {
  const _LeaveKpiCard({
    required this.label,
    required this.value,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int value;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          width: 150,
          height: 92,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? accent : const Color(0xFFF1F5F9),
            border: Border.all(
              color: selected ? accent : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$value',
                style: TextStyle(
                  color: selected ? Colors.white : accent,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label.toUpperCase(),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

class _BalanceSummary {
  const _BalanceSummary({
    required this.name,
    required this.used,
    required this.pending,
    required this.allowance,
  });

  final String name;
  final double used;
  final double pending;
  final double allowance;
}
