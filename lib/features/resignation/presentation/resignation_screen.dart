import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/utils/calendar_period_utils.dart';
import '../../../core/widgets/admin_portal_page_frame.dart';
import '../../../data/models/member.dart';

/// Standard separation lifecycle statuses used across Employee, Manager, HR, and Admin.
class ResignationStatus {
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const withdrawn = 'withdrawn';
  static const completed = 'completed';
  static const terminated = 'terminated';

  static String label(String status) {
    switch (status) {
      case pending:
        return 'Pending Review';
      case approved:
        return 'Notice Period / Exit';
      case rejected:
        return 'Rejected';
      case withdrawn:
        return 'Withdrawn';
      case completed:
        return 'Completed / Relieved';
      case terminated:
        return 'Terminated';
      default:
        return status.toUpperCase();
    }
  }

  static Color color(String status) {
    switch (status) {
      case approved:
        return const Color(0xFF0284C7);
      case completed:
        return AppTheme.success;
      case rejected:
      case terminated:
        return AppTheme.danger;
      case withdrawn:
        return const Color(0xFF64748B);
      case pending:
      default:
        return AppTheme.warning;
    }
  }
}

class ResignationScreen extends ConsumerStatefulWidget {
  const ResignationScreen({
    super.key,
    this.adminPortalLayout = false,
  });

  final bool adminPortalLayout;

  @override
  ConsumerState<ResignationScreen> createState() => _ResignationScreenState();

  /// Opens the Employee Resignation Submission modal.
  static Future<void> showSubmitModal(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final workspace = ref.read(workspaceProvider);
    final member = workspace.currentMember;
    final companyId = workspace.company.companyId.trim();
    if (companyId.isEmpty || companyId == 'platform') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a company workspace first.')),
      );
      return;
    }

    final reasonController = TextEditingController();
    final lastWorkingDateController = TextEditingController();
    final handoverController = TextEditingController();
    var reasonCategory = 'Better Opportunity';
    var earlyReleaseRequested = false;

    const categories = <String>[
      'Better Opportunity',
      'Higher Studies',
      'Personal / Family',
      'Health Reasons',
      'Relocation',
      'Career Change',
      'Other',
    ];

    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) {
          Future<void> pickDate() async {
            final now = DateTime.now();
            final selected = await showDatePicker(
              context: dialogContext,
              initialDate: now.add(const Duration(days: 30)),
              firstDate: now,
              lastDate: now.add(const Duration(days: 365 * 2)),
            );
            if (selected != null) {
              setLocalState(() {
                lastWorkingDateController.text = _formatDate(selected);
              });
            }
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.all(18),
            title: const Row(
              children: [
                Icon(Icons.exit_to_app_rounded, color: Color(0xFF0284C7)),
                SizedBox(width: 10),
                Text('Submit Resignation'),
              ],
            ),
            content: SizedBox(
              width: 620,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'This request will be routed to your Manager, HR, and Admin for review, notice period confirmation, and exit clearance.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: reasonCategory,
                      decoration: const InputDecoration(
                        labelText: 'Separation Category *',
                      ),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setLocalState(() => reasonCategory = value);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: reasonController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Detailed Reason for Resignation *',
                        hintText:
                            'Provide clear context for HR and your manager.',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: lastWorkingDateController,
                      readOnly: true,
                      onTap: pickDate,
                      decoration: const InputDecoration(
                        labelText: 'Preferred Last Working Date *',
                        hintText: 'Select a date',
                        suffixIcon: Icon(Icons.calendar_month_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: earlyReleaseRequested,
                      onChanged: (val) => setLocalState(
                        () => earlyReleaseRequested = val ?? false,
                      ),
                      title: const Text(
                        'Request early release / notice period waiver',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: handoverController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Handover Plan',
                        hintText:
                            'List ongoing projects, documentation, repositories, and client contacts.',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  if (reasonController.text.trim().length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please provide a clear reason (at least 6 characters).',
                        ),
                      ),
                    );
                    return;
                  }
                  if (lastWorkingDateController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Please select a preferred last working date.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                icon: const Icon(Icons.send_rounded),
                label: const Text('Submit Request'),
              ),
            ],
          );
        },
      ),
    );

    final reason = reasonController.text.trim();
    final lastWorkingDate = lastWorkingDateController.text.trim();
    final handover = handoverController.text.trim();

    reasonController.dispose();
    lastWorkingDateController.dispose();
    handoverController.dispose();

    if (submitted != true || !context.mounted) return;

    try {
      final docRef = FirebaseFirestore.instance
          .doc('companies/$companyId/resignationRequests/${member.uid}');

      final defaultClearance = <String, dynamic>{
        'it': {
          'status': 'pending',
          'note': '',
          'label': 'IT Assets & Accounts'
        },
        'finance': {
          'status': 'pending',
          'note': '',
          'label': 'Finance & Payroll'
        },
        'admin': {
          'status': 'pending',
          'note': '',
          'label': 'Admin & Access Cards'
        },
        'manager': {
          'status': 'pending',
          'note': '',
          'label': 'Manager Handover'
        },
      };

      final timelineEntry = <String, dynamic>{
        'action': 'Resignation Submitted',
        'byUid': member.uid,
        'byName': member.displayName,
        'byRole': member.role.name,
        'note': 'Category: $reasonCategory',
        'at': Timestamp.now(),
      };

      await docRef.set({
        'employeeUid': member.uid,
        'employeeName': member.displayName,
        'employeeEmail': member.email,
        'employeeRole': member.role.name,
        'reasonCategory': reasonCategory,
        'reason': reason,
        'lastWorkingDate': lastWorkingDate,
        'earlyReleaseRequested': earlyReleaseRequested,
        'handover': handover,
        'status': ResignationStatus.pending,
        'loginEnabled': true,
        'accountStatus': 'active',
        'permanentlyTerminated': false,
        'managerApprovalStatus': 'pending',
        'hrApprovalStatus': 'pending',
        'exitInterviewStatus': 'pending',
        'exitInterviewDate': '',
        'exitInterviewNotes': '',
        'clearanceStatus': 'pending',
        'handoverStatus': 'pending',
        'clearances': defaultClearance,
        'adminNote': '',
        'requestedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([timelineEntry]),
      }, SetOptions(merge: true));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Resignation request submitted and routed to HR/Admin.'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit resignation: $error')),
        );
      }
    }
  }
}

class _ResignationScreenState extends ConsumerState<ResignationScreen> {
  String _adminFilter = 'all';
  String? _selectedResignationId;

  static const _managerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.hrManager,
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workspaceProvider);
    final companyId = state.company.companyId.trim();
    final member = state.currentMember;
    final canManage = _managerRoles.contains(member.role);

    if (widget.adminPortalLayout && canManage) {
      final selectedId = _selectedResignationId;
      return AdminPortalPageFrame(
        child: AdminDashboardPanel(
          title: selectedId == null
              ? 'Resignation & Separation Approvals'
              : '#$selectedId Details',
          subtitle: selectedId == null
              ? 'Review requests, inspect employee records, and manage exit access.'
              : 'Resignation request details and activity history.',
          action: selectedId == null
              ? FilledButton.icon(
                  onPressed: () => setState(() => _adminFilter = 'pending'),
                  icon: const Icon(Icons.pending_actions_rounded),
                  label: const Text('Review pending'),
                )
              : TextButton.icon(
                  onPressed: () =>
                      setState(() => _selectedResignationId = null),
                  icon: const Icon(Icons.list_alt_rounded, size: 17),
                  label: const Text('All Resignation Requests'),
                ),
          contentBuilder: (context, isWide) => _AdminReviewPanel(
            companyId: companyId,
            currentMember: member,
            filter: _adminFilter,
            onFilter: (value) => setState(() => _adminFilter = value),
            selectedRequestId: selectedId,
            onOpenDetails: (id) => setState(() => _selectedResignationId = id),
            onBackToList: () => setState(() => _selectedResignationId = null),
          ),
        ),
      );
    }

    final page = SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      canManage
                          ? 'Resignation & Separation Approvals'
                          : 'My Resignation & Exit Portal',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      canManage
                          ? 'Review requests, run bulk actions, inspect UID-linked records, and control login termination.'
                          : 'Submit your resignation, track approvals, view clearance progress, and review your exit timeline.',
                      style:
                          const TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (!canManage)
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
                  onPressed: () =>
                      ResignationScreen.showSubmitModal(context, ref),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Submit Resignation',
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
            child: canManage
                ? _AdminReviewPanel(
                    companyId: companyId,
                    currentMember: member,
                    filter: _adminFilter,
                    onFilter: (value) => setState(() => _adminFilter = value),
                    selectedRequestId: _selectedResignationId,
                    onOpenDetails: (id) =>
                        setState(() => _selectedResignationId = id),
                    onBackToList: () =>
                        setState(() => _selectedResignationId = null),
                  )
                : _EmployeeDashboard(
                    companyId: companyId,
                    member: member,
                    onSubmit: () =>
                        ResignationScreen.showSubmitModal(context, ref),
                  ),
          ),
        ],
      ),
    );
    return page;
  }
}

// ============================================================================
// EMPLOYEE VIEW
// ============================================================================

class _EmployeeDashboard extends StatelessWidget {
  const _EmployeeDashboard({
    required this.companyId,
    required this.member,
    required this.onSubmit,
  });

  final String companyId;
  final Member member;
  final VoidCallback onSubmit;

  Future<void> _withdrawRequest(BuildContext context) async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Withdraw Resignation (Pullback)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Are you sure you want to withdraw your resignation request? HR and your manager will be notified via the activity log.',
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Withdrawal reason (optional)',
                hintText: 'Briefly explain why you are pulling back.',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Request'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.warning),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm Pullback'),
          ),
        ],
      ),
    );

    final note = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirm != true || !context.mounted) return;

    try {
      final entry = <String, dynamic>{
        'action': 'Resignation Withdrawn',
        'byUid': member.uid,
        'byName': member.displayName,
        'byRole': member.role.name,
        'note': note.isEmpty ? 'Withdrawn by employee.' : note,
        'at': Timestamp.now(),
      };

      await FirebaseFirestore.instance
          .doc('companies/$companyId/resignationRequests/${member.uid}')
          .set({
        'status': ResignationStatus.withdrawn,
        'withdrawnAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([entry]),
      }, SetOptions(merge: true));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resignation withdrawn successfully.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to withdraw: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestRef = FirebaseFirestore.instance
        .doc('companies/$companyId/resignationRequests/${member.uid}');

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: requestRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load resignation: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data!.data();
        final hasRequest = snapshot.data!.exists && data != null;
        if (!hasRequest) {
          return _EmptyRequest(onSubmit: onSubmit);
        }

        final status = data['status']?.toString() ?? ResignationStatus.pending;
        final statusColor = ResignationStatus.color(status);
        final lastWorkingDate =
            data['confirmedLastWorkingDate']?.toString().isNotEmpty == true
                ? data['confirmedLastWorkingDate'].toString()
                : (data['lastWorkingDate']?.toString() ?? '-');
        final clearances =
            Map<String, dynamic>.from(data['clearances'] as Map? ?? {});
        final rawTimeline = data['timeline'] as List<dynamic>? ?? const [];
        final timeline = rawTimeline
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WorkflowStepper(data: data, status: status),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _StatCard(
                  label: 'Status',
                  value: ResignationStatus.label(status),
                  color: statusColor,
                ),
                _StatCard(
                  label: 'Last Working Day',
                  value: lastWorkingDate.isEmpty ? '-' : lastWorkingDate,
                  color: const Color(0xFF7C3AED),
                ),
                _StatCard(
                  label: 'Exit Interview',
                  value: _titleCase(
                    data['exitInterviewStatus']?.toString() ?? 'pending',
                  ),
                  color: const Color(0xFF0284C7),
                ),
                _StatCard(
                  label: 'Clearance',
                  value: _titleCase(
                    data['clearanceStatus']?.toString() ?? 'pending',
                  ),
                  color: AppTheme.success,
                ),
              ],
            ),
            const SizedBox(height: 20),
            _RequestDetailsCard(
              data: data,
              status: status,
              onResubmit: (status == ResignationStatus.rejected ||
                      status == ResignationStatus.withdrawn)
                  ? onSubmit
                  : null,
              onWithdraw: status == ResignationStatus.pending
                  ? () => _withdrawRequest(context)
                  : null,
            ),
            if (clearances.isNotEmpty) ...[
              const SizedBox(height: 18),
              _ClearanceChecklist(
                clearances: clearances,
                readOnly: true,
                onToggle: (_, __) {},
              ),
            ],
            if (timeline.isNotEmpty) ...[
              const SizedBox(height: 18),
              _ActivityTimeline(timeline: timeline),
            ],
          ],
        );
      },
    );
  }
}

// ============================================================================
// ADMIN / HR / MANAGER PANEL (All 9 Tabs Connected by UID)
// ============================================================================

class _AdminReviewPanel extends StatefulWidget {
  const _AdminReviewPanel({
    required this.companyId,
    required this.currentMember,
    required this.filter,
    required this.onFilter,
    required this.selectedRequestId,
    required this.onOpenDetails,
    required this.onBackToList,
  });

  final String companyId;
  final Member currentMember;
  final String filter;
  final ValueChanged<String> onFilter;
  final String? selectedRequestId;
  final ValueChanged<String> onOpenDetails;
  final VoidCallback onBackToList;

  @override
  State<_AdminReviewPanel> createState() => _AdminReviewPanelState();
}

class _AdminReviewPanelState extends State<_AdminReviewPanel> {
  String _activeTab = 'RESIGNATION REQUESTS';
  String _search = '';
  String _selectedUid = '';
  String _bulkAction = 'Select Bulk Action';
  String _activityWindow = 'Last 50 Activities';
  String _groupBy = 'Employee Wise';
  String _statsPeriod = 'This Week';
  final Set<String> _selectedIds = <String>{};

  static const _tabs = <String>[
    'RESIGNATION REQUESTS',
    'LEAVE',
    'ATTENDANCE',
    'TIMESHEET',
    'TRAVEL & CLAIM',
    'PMS',
    'APPROVAL ACTIVITY LOG',
    'ONBOARDING',
    'TERMINATION',
  ];
  static const _statsPeriods = <String>[
    'Today',
    'This Week',
    'This Month',
    'This Quarter',
    'This Year',
  ];

  Future<void> _reviewRequest(
    BuildContext context,
    String requestId,
    String actionStatus,
    Map<String, dynamic> existing,
  ) async {
    final noteCtrl = TextEditingController(
      text: existing['adminNote']?.toString() ?? '',
    );
    final noticeCtrl = TextEditingController(
      text: existing['noticePeriod']?.toString() ?? '30',
    );
    final confirmedDateCtrl = TextEditingController(
      text: existing['confirmedLastWorkingDate']?.toString() ??
          existing['lastWorkingDate']?.toString() ??
          '',
    );
    final relievingDateCtrl = TextEditingController(
      text: existing['relievingDate']?.toString() ?? '',
    );
    var noticeUnit = existing['noticePeriodUnit']?.toString() ?? 'days';

    final isApprove = actionStatus == ResignationStatus.approved;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) {
          Future<void> pickTargetDate(TextEditingController target) async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: dialogContext,
              initialDate: now.add(const Duration(days: 30)),
              firstDate: now.subtract(const Duration(days: 30)),
              lastDate: now.add(const Duration(days: 365 * 2)),
            );
            if (picked != null) {
              setLocalState(() => target.text = _formatDate(picked));
            }
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.all(18),
            title: Text(
              isApprove ? 'Approve Resignation' : 'Reject Resignation',
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isApprove) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: noticeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Notice Period *',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 130,
                            child: DropdownButtonFormField<String>(
                              initialValue: noticeUnit,
                              decoration:
                                  const InputDecoration(labelText: 'Unit'),
                              items: const [
                                DropdownMenuItem(
                                  value: 'days',
                                  child: Text('Days'),
                                ),
                                DropdownMenuItem(
                                  value: 'weeks',
                                  child: Text('Weeks'),
                                ),
                                DropdownMenuItem(
                                  value: 'months',
                                  child: Text('Months'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setLocalState(() => noticeUnit = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: confirmedDateCtrl,
                        readOnly: true,
                        onTap: () => pickTargetDate(confirmedDateCtrl),
                        decoration: const InputDecoration(
                          labelText: 'Approved Last Working Date *',
                          suffixIcon: Icon(Icons.calendar_month_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: relievingDateCtrl,
                        readOnly: true,
                        onTap: () => pickTargetDate(relievingDateCtrl),
                        decoration: const InputDecoration(
                          labelText: 'Relieving Date (optional)',
                          suffixIcon: Icon(Icons.event_available_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextField(
                      controller: noteCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: isApprove
                            ? 'Remarks (optional)'
                            : 'Reason for Rejection *',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      isApprove ? const Color(0xFF16A34A) : AppTheme.danger,
                ),
                onPressed: () {
                  if (isApprove && confirmedDateCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Select approved last working date.'),
                      ),
                    );
                    return;
                  }
                  if (!isApprove && noteCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter a rejection reason.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: Text(isApprove ? 'Approve' : 'Reject'),
              ),
            ],
          );
        },
      ),
    );

    final note = noteCtrl.text.trim();
    final noticeVal = int.tryParse(noticeCtrl.text.trim());
    final confirmedDate = confirmedDateCtrl.text.trim();
    final reliefDate = relievingDateCtrl.text.trim();
    noteCtrl.dispose();
    noticeCtrl.dispose();
    confirmedDateCtrl.dispose();
    relievingDateCtrl.dispose();

    if (confirmed != true || !context.mounted) return;

    try {
      final entry = <String, dynamic>{
        'action': isApprove ? 'Resignation Approved' : 'Resignation Rejected',
        'byUid': widget.currentMember.uid,
        'byName': widget.currentMember.displayName,
        'byRole': widget.currentMember.role.name,
        'note': note,
        'at': Timestamp.now(),
      };

      final updates = <String, dynamic>{
        'status': actionStatus,
        'adminNote': note,
        'hrApprovalStatus': isApprove ? 'approved' : 'rejected',
        'managerApprovalStatus': isApprove ? 'approved' : 'rejected',
        'reviewedBy': widget.currentMember.displayName,
        'reviewedByUid': widget.currentMember.uid,
        'respondedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([entry]),
      };

      if (isApprove) {
        final days = noticeVal == null
            ? 30
            : noticeUnit == 'weeks'
                ? noticeVal * 7
                : noticeUnit == 'months'
                    ? noticeVal * 30
                    : noticeVal;
        updates.addAll({
          'noticePeriod': noticeVal ?? 30,
          'noticePeriodUnit': noticeUnit,
          'noticePeriodDays': days,
          'confirmedLastWorkingDate': confirmedDate,
          'relievingDate': reliefDate,
        });
      }

      await FirebaseFirestore.instance
          .doc('companies/${widget.companyId}/resignationRequests/$requestId')
          .set(updates, SetOptions(merge: true));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isApprove ? 'Resignation approved.' : 'Resignation rejected.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update request: $e')),
        );
      }
    }
  }

  Future<void> _runBulkAction(BuildContext context, String action) async {
    if (_selectedIds.isEmpty || action == 'Select Bulk Action') return;
    final targetStatus = action == 'Approve Selected'
        ? ResignationStatus.approved
        : ResignationStatus.rejected;

    final db = FirebaseFirestore.instance;
    final batch = db.batch();
    for (final id in _selectedIds) {
      final ref =
          db.doc('companies/${widget.companyId}/resignationRequests/$id');
      batch.set(
        ref,
        {
          'status': targetStatus,
          'reviewedBy': widget.currentMember.displayName,
          'reviewedByUid': widget.currentMember.uid,
          'respondedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'timeline': FieldValue.arrayUnion([
            {
              'action': action == 'Approve Selected'
                  ? 'Resignation Approved (Bulk)'
                  : 'Resignation Rejected (Bulk)',
              'byUid': widget.currentMember.uid,
              'byName': widget.currentMember.displayName,
              'byRole': widget.currentMember.role.name,
              'note': '',
              'at': Timestamp.now(),
            }
          ]),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
    setState(() {
      _selectedIds.clear();
      _bulkAction = 'Select Bulk Action';
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bulk action applied to selected requests.'),
        ),
      );
    }
  }

  Widget _buildResignationDashboard(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> allDocs,
    int pendingCount,
  ) {
    final now = DateTime.now();
    final periodRange = calendarPeriodRange(_statsPeriod, now);
    final periodStart = periodRange.start;
    final bucketCount = _statsPeriod == 'Today' ? 6 : 7;
    final periodDays = periodRange.end.difference(periodStart).inDays + 1;
    final filedByPeriod = List<int>.filled(bucketCount, 0);
    final reviewedByPeriod = List<int>.filled(bucketCount, 0);
    var filedCount = 0;
    var reviewedCount = 0;
    var approvedCount = 0;
    var rejectedCount = 0;
    var completedCount = 0;
    var terminatedCount = 0;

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

    bool isInPeriod(DateTime date) =>
        !date.isBefore(periodStart) && !date.isAfter(now);

    for (final doc in allDocs) {
      final data = doc.data();
      final status = data['status']?.toString() ?? ResignationStatus.pending;
      final requestedAt = _resignationDate(data['requestedAt']) ??
          _resignationDate(data['createdAt']);
      final reviewedAt = _resignationDate(data['respondedAt']) ??
          _resignationDate(data['updatedAt']);

      if (requestedAt != null && isInPeriod(requestedAt)) {
        filedCount++;
        filedByPeriod[bucketFor(requestedAt)]++;
      }
      if (status != ResignationStatus.pending &&
          reviewedAt != null &&
          isInPeriod(reviewedAt)) {
        reviewedCount++;
        reviewedByPeriod[bucketFor(reviewedAt)]++;
      }

      switch (status) {
        case ResignationStatus.approved:
          approvedCount++;
        case ResignationStatus.rejected:
          rejectedCount++;
        case ResignationStatus.completed:
          completedCount++;
        case ResignationStatus.terminated:
          terminatedCount++;
      }
    }

    final kpis = <_ResignationKpi>[
      _ResignationKpi(
          'All requests', allDocs.length, 'all', const Color(0xFF2D8BCB)),
      _ResignationKpi(
          'Pending', pendingCount, 'pending', const Color(0xFFF59E0B)),
      _ResignationKpi(
          'Approved', approvedCount, 'approved', const Color(0xFF43A047)),
      _ResignationKpi(
          'Rejected', rejectedCount, 'rejected', const Color(0xFFEF4444)),
      _ResignationKpi(
          'Completed', completedCount, 'completed', const Color(0xFF0F9D8A)),
      _ResignationKpi(
          'Terminated', terminatedCount, 'terminated', const Color(0xFF64748B)),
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
                const Text(
                  'Resignation activity',
                  style: TextStyle(
                    color: Color(0xFF334155),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatDate(periodStart)} – ${_formatDate(periodRange.end)}',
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
                _resignationMetric(
                  'REQUESTS FILED',
                  filedCount,
                  Icons.assignment_outlined,
                  const Color(0xFF2D8BCB),
                ),
                const SizedBox(height: 10),
                _resignationMetric(
                  'AWAITING REVIEW',
                  pendingCount,
                  Icons.pending_actions_rounded,
                  const Color(0xFFF59E0B),
                ),
                const SizedBox(height: 10),
                _resignationMetric(
                  'DECISIONS RECORDED',
                  reviewedCount,
                  Icons.task_alt_rounded,
                  const Color(0xFF43A047),
                ),
              ],
            );
            final chart = _buildResignationActivityChart(
              filedByPeriod,
              reviewedByPeriod,
            );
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
                (kpi) => _ResignationKpiCard(
                  label: kpi.label,
                  value: kpi.count,
                  accent: kpi.accent,
                  selected: widget.filter == kpi.filterValue,
                  onTap: () {
                    widget.onFilter(kpi.filterValue);
                    setState(() => _activeTab = 'RESIGNATION REQUESTS');
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _resignationMetric(
    String label,
    int value,
    IconData icon,
    Color color,
  ) =>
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

  Widget _buildResignationActivityChart(
    List<int> filed,
    List<int> reviewed,
  ) {
    var maxValue = 1;
    for (var index = 0; index < filed.length; index++) {
      if (filed[index] > maxValue) maxValue = filed[index];
      if (reviewed[index] > maxValue) maxValue = reviewed[index];
    }
    final labels = _statsPeriod == 'This Week'
        ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : _statsPeriod == 'Today'
            ? const ['00', '04', '08', '12', '16', '20']
            : List<String>.generate(7, (index) => 'P${index + 1}');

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
                  child: const Divider(
                    height: 1,
                    color: Color(0xFFE2E8F0),
                  ),
                ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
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
                                    _activityBar(
                                      barHeight(filed[index]),
                                      const Color(0xFF2D8BCB),
                                    ),
                                    const SizedBox(width: 3),
                                    _activityBar(
                                      barHeight(reviewed[index]),
                                      const Color(0xFF43A047),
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

  Widget _activityBar(double height, Color color) => Container(
        width: 9,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      );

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

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('companies/${widget.companyId}/resignationRequests')
        .orderBy('requestedAt', descending: true)
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load resignations: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final allDocs = snapshot.data!.docs;
        final pendingCount = allDocs
            .where((d) =>
                (d.data()['status']?.toString() ?? 'pending') == 'pending')
            .length;

        final selectedRequestId = widget.selectedRequestId;
        if (selectedRequestId != null) {
          QueryDocumentSnapshot<Map<String, dynamic>>? selectedDoc;
          for (final doc in allDocs) {
            if (doc.id == selectedRequestId) {
              selectedDoc = doc;
              break;
            }
          }
          if (selectedDoc == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('This resignation request is no longer available.'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: widget.onBackToList,
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Back to requests'),
                  ),
                ),
              ],
            );
          }
          return _ResignationDetailsView(
            companyId: widget.companyId,
            requestId: selectedDoc.id,
            data: selectedDoc.data(),
            currentMember: widget.currentMember,
            onApprove: selectedDoc.data()['status'] == ResignationStatus.pending
                ? () => _reviewRequest(
                      context,
                      selectedDoc!.id,
                      ResignationStatus.approved,
                      selectedDoc.data(),
                    )
                : null,
            onReject: selectedDoc.data()['status'] == ResignationStatus.pending
                ? () => _reviewRequest(
                      context,
                      selectedDoc!.id,
                      ResignationStatus.rejected,
                      selectedDoc.data(),
                    )
                : null,
            onBackToList: widget.onBackToList,
          );
        }

        final filteredDocs = allDocs.where((doc) {
          final data = doc.data();
          final s = data['status']?.toString() ?? ResignationStatus.pending;
          if (widget.filter != 'all' && s != widget.filter) return false;
          if (_search.isNotEmpty) {
            final hay =
                '${doc.id} ${data['employeeUid']} ${data['employeeName']} ${data['employeeEmail']} ${data['reasonCategory']}'
                    .toLowerCase();
            if (!hay.contains(_search)) return false;
          }
          return true;
        }).toList();

        final uidOptions = <String, String>{};
        for (final doc in allDocs) {
          final d = doc.data();
          final uid = d['employeeUid']?.toString().trim().isNotEmpty == true
              ? d['employeeUid'].toString().trim()
              : doc.id;
          final name = d['employeeName']?.toString() ?? 'Employee';
          uidOptions[uid] = name;
        }
        final activeUid = uidOptions.containsKey(_selectedUid)
            ? _selectedUid
            : (uidOptions.keys.isNotEmpty ? uidOptions.keys.first : '');

        final allChecked = filteredDocs.isNotEmpty &&
            filteredDocs.every((d) => _selectedIds.contains(d.id));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildResignationDashboard(allDocs, pendingCount),
            _FactoTabBar(
              tabs: _tabs,
              activeTab: _activeTab,
              pendingCount: pendingCount,
              onSelect: (t) => setState(() => _activeTab = t),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 14),
            if (uidOptions.isNotEmpty &&
                const {
                  'LEAVE',
                  'ATTENDANCE',
                  'TIMESHEET',
                  'TRAVEL & CLAIM',
                  'PMS',
                  'ONBOARDING',
                }.contains(_activeTab)) ...[
              _UidSelectorBar(
                uidOptions: uidOptions,
                selectedUid: activeUid,
                onChanged: (v) => setState(() => _selectedUid = v),
              ),
              const SizedBox(height: 14),
            ],
            if (_activeTab == 'TERMINATION')
              _TerminationPanel(
                companyId: widget.companyId,
                currentMember: widget.currentMember,
                allDocs: allDocs,
              )
            else if (_activeTab == 'APPROVAL ACTIVITY LOG')
              _GlobalActivityLog(allDocs: allDocs)
            else if (_activeTab == 'LEAVE')
              _UidCollectionListTab(
                title: 'Leave Requests',
                collectionPath: 'companies/${widget.companyId}/leaveRequests',
                uid: activeUid,
                uidField: 'employeeId',
                emptyMessage: 'No leave requests found for this UID.',
                fields: const [
                  'leaveTypeName',
                  'startDate',
                  'endDate',
                  'status',
                  'reason'
                ],
              )
            else if (_activeTab == 'ATTENDANCE')
              _UidCollectionListTab(
                title: 'Attendance Records',
                collectionPath:
                    'companies/${widget.companyId}/attendanceRecords',
                uid: activeUid,
                emptyMessage: 'No attendance records found for this UID.',
                fields: const ['dateKey', 'status', 'source', 'notes'],
              )
            else if (_activeTab == 'TIMESHEET')
              _UidTasksTab(
                companyId: widget.companyId,
                uid: activeUid,
              )
            else if (_activeTab == 'TRAVEL & CLAIM')
              _UidCollectionListTab(
                title: 'Travel & Expense Claims',
                collectionPath: 'companies/${widget.companyId}/expenseClaims',
                uid: activeUid,
                emptyMessage: 'No travel or expense claims found for this UID.',
                fields: const [
                  'category',
                  'amount',
                  'date',
                  'status',
                  'description'
                ],
              )
            else if (_activeTab == 'PMS')
              _UidMemberDetailTab(
                companyId: widget.companyId,
                uid: activeUid,
                title: 'PMS / Appraisal Summary',
                keys: const [
                  ('Appraisal Score', 'appraisalScore'),
                  ('Previous Score', 'previousAppraisalScore'),
                  ('Appraisal Status', 'appraisalStatus'),
                  ('Appraisal Period', 'appraisalPeriod'),
                  ('Manager Review', 'appraisalManagerReview'),
                  ('Notes', 'appraisalNotes'),
                ],
              )
            else if (_activeTab == 'ONBOARDING')
              _UidMemberDetailTab(
                companyId: widget.companyId,
                uid: activeUid,
                title: 'Employee Onboarding & Account Profile',
                keys: const [
                  ('Display Name', 'displayName'),
                  ('Email', 'email'),
                  ('Role', 'role'),
                  ('Department', 'department'),
                  ('Job Title', 'jobTitle'),
                  ('Account Status', 'accountStatus'),
                  ('Member Status', 'status'),
                ],
              )
            else ...[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Checkbox(
                    value: allChecked,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedIds.addAll(filteredDocs.map((d) => d.id));
                        } else {
                          _selectedIds.clear();
                        }
                      });
                    },
                  ),
                  Text(
                    'Showing ${filteredDocs.length} requests',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(
                    width: 185,
                    child: DropdownButtonFormField<String>(
                      initialValue: _bulkAction,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Select Bulk Action',
                          child: Text('Select Bulk Action',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'Approve Selected',
                          child: Text('Approve Selected',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'Reject Selected',
                          child: Text('Reject Selected',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _bulkAction = v);
                        if (v != 'Select Bulk Action' &&
                            _selectedIds.isNotEmpty) {
                          _runBulkAction(context, v);
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      onChanged: (v) =>
                          setState(() => _search = v.toLowerCase()),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Search by name, email, or UID',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded,
                        color: Color(0xFF64748B)),
                  ),
                  SizedBox(
                    width: 170,
                    child: DropdownButtonFormField<String>(
                      initialValue: _activityWindow,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Last 50 Activities',
                          child: Text('Last 50 Activities',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'Last 100 Activities',
                          child: Text('Last 100 Activities',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _activityWindow = v);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 155,
                    child: DropdownButtonFormField<String>(
                      initialValue: _groupBy,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Employee Wise',
                          child: Text('Employee Wise',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'Date Wise',
                          child: Text('Date Wise',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _groupBy = v);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 155,
                    child: DropdownButtonFormField<String>(
                      initialValue: widget.filter,
                      isExpanded: true,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'all',
                          child: Text('All', style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'pending',
                          child: Text('Initiated / Pending',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'approved',
                          child: Text('Approved',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'completed',
                          child: Text('Completed',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'rejected',
                          child: Text('Rejected',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'terminated',
                          child: Text('Terminated',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) widget.onFilter(v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (filteredDocs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Center(
                    child: Text('No resignation requests found.'),
                  ),
                )
              else
                ...filteredDocs.map((doc) {
                  final data = doc.data();
                  final isChecked = _selectedIds.contains(doc.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 0),
                    child: _FactoApprovalCard(
                      companyId: widget.companyId,
                      docNo: data['requestNumber']?.toString() ?? doc.id,
                      requestId: doc.id,
                      data: data,
                      isExpanded: false,
                      isChecked: isChecked,
                      onToggleExpand: () => widget.onOpenDetails(doc.id),
                      onOpenDetails: () => widget.onOpenDetails(doc.id),
                      onCheckChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedIds.add(doc.id);
                          } else {
                            _selectedIds.remove(doc.id);
                          }
                        });
                      },
                      onApprove: () => _reviewRequest(
                        context,
                        doc.id,
                        ResignationStatus.approved,
                        data,
                      ),
                      onReject: () => _reviewRequest(
                        context,
                        doc.id,
                        ResignationStatus.rejected,
                        data,
                      ),
                    ),
                  );
                }),
            ],
          ],
        );
      },
    );
  }
}

// ============================================================================
// UID-CONNECTED TAB WIDGETS (Lazy-loaded per active tab)
// ============================================================================

class _UidSelectorBar extends StatelessWidget {
  const _UidSelectorBar({
    required this.uidOptions,
    required this.selectedUid,
    required this.onChanged,
  });

  final Map<String, String> uidOptions;
  final String selectedUid;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.badge_outlined, size: 18, color: Color(0xFF2563EB)),
          const Text(
            'Employee UID:',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          SizedBox(
            width: 340,
            child: DropdownButtonFormField<String>(
              initialValue: selectedUid,
              isDense: true,
              decoration: const InputDecoration(
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(),
              ),
              items: uidOptions.entries
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.key,
                      child: Text(
                        '${e.key} - ${e.value}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UidCollectionListTab extends StatelessWidget {
  const _UidCollectionListTab({
    required this.title,
    required this.collectionPath,
    required this.uid,
    required this.emptyMessage,
    required this.fields,
    this.uidField = 'employeeUid',
  });

  final String title;
  final String collectionPath;
  final String uid;
  final String emptyMessage;
  final List<String> fields;
  final String uidField;

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) {
      return Text(emptyMessage);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(collectionPath)
          .where(uidField, isEqualTo: uid)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load $title: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(child: Text(emptyMessage)),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFDDE3EC)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
              columns: [
                const DataColumn(label: Text('DOC ID')),
                ...fields.map((f) => DataColumn(label: Text(_titleCase(f)))),
              ],
              rows: docs.map((doc) {
                final d = doc.data();
                return DataRow(
                  cells: [
                    DataCell(
                      SelectableText(
                        doc.id,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    ...fields.map(
                      (f) => DataCell(Text(d[f]?.toString() ?? '-')),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}

class _UidTasksTab extends StatelessWidget {
  const _UidTasksTab({
    required this.companyId,
    required this.uid,
  });

  final String companyId;
  final String uid;

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) {
      return const Text('Select an employee UID to view assigned tasks.');
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('companies/$companyId/tasks')
          .where('assignedToIds', arrayContains: uid)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load timesheet/tasks: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text('No assigned tasks found for this UID.'),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFDDE3EC)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
              columns: const [
                DataColumn(label: Text('Title')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Priority')),
                DataColumn(label: Text('Logged Hours')),
              ],
              rows: docs.map((doc) {
                final d = doc.data();
                return DataRow(
                  cells: [
                    DataCell(Text(d['title']?.toString() ?? '-')),
                    DataCell(Text(_titleCase(d['status']?.toString() ?? '-'))),
                    DataCell(
                        Text(_titleCase(d['priority']?.toString() ?? '-'))),
                    DataCell(Text(d['loggedHours']?.toString() ?? '0')),
                  ],
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}

class _UidMemberDetailTab extends StatelessWidget {
  const _UidMemberDetailTab({
    required this.companyId,
    required this.uid,
    required this.title,
    required this.keys,
  });

  final String companyId;
  final String uid;
  final String title;
  final List<(String, String)> keys;

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) {
      return const Text('Select an employee UID.');
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .doc('companies/$companyId/members/$uid')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load $title: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final d = snapshot.data!.data() ?? const <String, dynamic>{};

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFDDE3EC)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$title ($uid)',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 24,
                runSpacing: 14,
                children: keys
                    .map(
                      (k) => _DetailItem(
                        k.$1,
                        d[k.$2]?.toString().isNotEmpty == true
                            ? d[k.$2].toString()
                            : '-',
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// factoHR APPROVALS VISUAL COMPONENTS (Live UID-connected)
// ============================================================================

class _ResignationKpi {
  const _ResignationKpi(
    this.label,
    this.count,
    this.filterValue,
    this.accent,
  );

  final String label;
  final int count;
  final String filterValue;
  final Color accent;
}

class _ResignationKpiCard extends StatelessWidget {
  const _ResignationKpiCard({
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

class _FactoTabBar extends StatelessWidget {
  const _FactoTabBar({
    required this.tabs,
    required this.activeTab,
    required this.pendingCount,
    required this.onSelect,
  });

  final List<String> tabs;
  final String activeTab;
  final int pendingCount;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tabs.map((tab) {
          final isActive = tab == activeTab;
          final showBadge = tab == 'RESIGNATION REQUESTS' && pendingCount > 0;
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
                  if (showBadge) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: const BoxDecoration(
                        color: Color(0xFFDC2626),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$pendingCount',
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

class _FactoApprovalCard extends StatelessWidget {
  const _FactoApprovalCard({
    required this.companyId,
    required this.docNo,
    required this.requestId,
    required this.data,
    required this.isExpanded,
    required this.isChecked,
    required this.onCheckChanged,
    required this.onToggleExpand,
    required this.onOpenDetails,
    required this.onApprove,
    required this.onReject,
  });

  final String companyId;
  final String docNo;
  final String requestId;
  final Map<String, dynamic> data;
  final bool isExpanded;
  final bool isChecked;
  final ValueChanged<bool?> onCheckChanged;
  final VoidCallback onToggleExpand;
  final VoidCallback onOpenDetails;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final uid = (data['employeeUid']?.toString().trim().isNotEmpty == true)
        ? data['employeeUid'].toString().trim()
        : requestId;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .doc('companies/$companyId/members/$uid')
          .snapshots(),
      builder: (context, memberSnap) {
        final member = memberSnap.data?.data() ?? const <String, dynamic>{};

        final name =
            (member['displayName']?.toString().trim().isNotEmpty == true)
                ? member['displayName'].toString().trim()
                : (data['employeeName']?.toString() ?? 'Employee');
        final email = (member['email']?.toString().trim().isNotEmpty == true)
            ? member['email'].toString().trim()
            : (data['employeeEmail']?.toString() ?? '-');
        final role = (member['role']?.toString().trim().isNotEmpty == true)
            ? member['role'].toString().trim()
            : (data['employeeRole']?.toString() ?? 'employee');
        final department =
            member['department']?.toString().trim().isNotEmpty == true
                ? member['department'].toString().trim()
                : '-';
        final jobTitle =
            member['jobTitle']?.toString().trim().isNotEmpty == true
                ? member['jobTitle'].toString().trim()
                : _titleCase(role);

        final isPermanent = member['permanentlyTerminated'] == true ||
            data['permanentlyTerminated'] == true ||
            data['status']?.toString() == ResignationStatus.terminated;
        final loginEnabled = !isPermanent &&
            (member['loginEnabled'] != false) &&
            (data['loginEnabled'] != false);
        final loginLabel = isPermanent
            ? 'TERMINATED'
            : loginEnabled
                ? 'ACTIVE'
                : 'STOPPED';
        final loginColor = isPermanent
            ? AppTheme.danger
            : loginEnabled
                ? const Color(0xFF16A34A)
                : AppTheme.warning;

        final status = data['status']?.toString() ?? ResignationStatus.pending;
        final isPending = status == ResignationStatus.pending;

        final badgeLabel = status == ResignationStatus.pending
            ? 'Initiated'
            : ResignationStatus.label(status);
        final badgeColor = status == ResignationStatus.pending
            ? const Color(0xFF16A34A)
            : ResignationStatus.color(status);

        final reqTs = data['requestedAt'];
        final appliedOn = reqTs is Timestamp
            ? _formatDateTime(reqTs.toDate(), withTime: false)
            : '-';
        final updTs = data['updatedAt'] ?? data['respondedAt'] ?? reqTs;
        final lastActionOn = updTs is Timestamp
            ? _formatDateTime(updTs.toDate(), withTime: true)
            : '-';
        final lastActionBy = data['reviewedBy']?.toString().isNotEmpty == true
            ? '${data['reviewedByUid'] ?? ''} - ${data['reviewedBy']}'
            : '$uid - $name';

        if (!isExpanded) {
          final summary = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Color(0xFF1D70B8),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '#$docNo',
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _resignationInlineMeta(
                    Icons.business_rounded,
                    department,
                  ),
                  _resignationInlineMeta(
                    Icons.work_outline_rounded,
                    jobTitle,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              _resignationInlineMeta(Icons.person_outline_rounded, uid),
            ],
          );
          final rightMeta = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  const Text(
                    'Status:',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      badgeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Updated: $lastActionOn',
                style: const TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (lastActionBy.isNotEmpty)
                Text(
                  'By: ${data['reviewedBy']?.toString().isNotEmpty == true ? data['reviewedBy'] : name}',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
                  ),
                ),
            ],
          );

          return Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: Row(
              children: [
                Checkbox(value: isChecked, onChanged: onCheckChanged),
                Expanded(
                  child: InkWell(
                    onTap: onOpenDetails,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 4,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 620) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                summary,
                                const SizedBox(height: 10),
                                rightMeta,
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(flex: 5, child: summary),
                              const SizedBox(width: 20),
                              Expanded(flex: 3, child: rightMeta),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Resignation actions',
                  onSelected: (action) {
                    if (action == 'details') {
                      onOpenDetails();
                    } else if (action == 'approve') {
                      onApprove();
                    } else if (action == 'reject') {
                      onReject();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Text('Open Resignation Details & History'),
                    ),
                    if (isPending) ...[
                      const PopupMenuItem(
                        value: 'approve',
                        child: Text('Approve Resignation'),
                      ),
                      const PopupMenuItem(
                        value: 'reject',
                        child: Text('Reject Resignation'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        }

        final changeRows = <(String, String, String)>[
          ('Employee UID', uid, uid),
          ('Employee Name', data['employeeName']?.toString() ?? '-', name),
          ('Email', data['employeeEmail']?.toString() ?? '-', email),
          (
            'Department / Designation',
            _titleCase(role),
            '$department / $jobTitle'
          ),
          ('Login Access Status', 'ACTIVE', loginLabel),
          ('Resignation Submitted On', '', appliedOn),
          (
            'Reason of Leaving',
            '',
            data['reasonCategory']?.toString() ?? 'Resigned'
          ),
          (
            'Preferred Last Working Date',
            '',
            data['lastWorkingDate']?.toString() ?? '-'
          ),
          (
            'Confirmed Last Working Date',
            '',
            data['confirmedLastWorkingDate']?.toString().isNotEmpty == true
                ? data['confirmedLastWorkingDate'].toString()
                : '-'
          ),
          ('Remarks', '', data['reason']?.toString() ?? '-'),
        ];

        return InkWell(
          onTap: onOpenDetails,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const CircleAvatar(
                        radius: 13,
                        backgroundColor: Color(0xFFCBD5E1),
                        child: Icon(Icons.person_rounded,
                            size: 17, color: Colors.white),
                      ),
                      SelectableText(
                        '$uid - ${name.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                      Text(
                        '($email • $department)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: loginColor.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'LOGIN: $loginLabel',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: loginColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.menu_rounded,
                              size: 18, color: Color(0xFF334155)),
                          SizedBox(width: 10),
                          Text(
                            'RESIGNATION',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _MetaCol('DOC NO', docNo),
                      _MetaCol('UID', uid),
                      _MetaCol('APPLIED ON', appliedOn),
                      _MetaCol('LAST ACTION BY', lastActionBy),
                      _MetaCol('LAST ACTION ON', lastActionOn),
                      if (isPending)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Approve Resignation',
                              onPressed: onApprove,
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                color: Color(0xFF16A34A),
                                size: 24,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Reject Resignation',
                              onPressed: onReject,
                              icon: const Icon(
                                Icons.cancel_outlined,
                                color: Color(0xFFDC2626),
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: onToggleExpand,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isExpanded ? Icons.remove_rounded : Icons.add_rounded,
                          size: 16,
                          color: const Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'OPEN RESIGNATION DETAILS & HISTORY',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isExpanded)
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Checkbox(
                            value: isChecked,
                            onChanged: onCheckChanged,
                          ),
                        ),
                        Expanded(
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(2.2),
                              1: FlexColumnWidth(1.8),
                              2: FlexColumnWidth(2.5),
                            },
                            border: TableBorder.symmetric(
                              inside:
                                  const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            children: [
                              const TableRow(
                                decoration:
                                    BoxDecoration(color: Color(0xFFF1F5F9)),
                                children: [
                                  _TableCell('HEAD NAME', isHeader: true),
                                  _TableCell('OLD VALUE', isHeader: true),
                                  _TableCell('NEW VALUE', isHeader: true),
                                ],
                              ),
                              ...changeRows.map(
                                (row) => TableRow(
                                  children: [
                                    _TableCell(row.$1),
                                    _TableCell(row.$2),
                                    _TableCell(row.$3),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ResignationDetailsView extends StatefulWidget {
  const _ResignationDetailsView({
    required this.companyId,
    required this.requestId,
    required this.data,
    required this.currentMember,
    required this.onBackToList,
    this.onApprove,
    this.onReject,
  });

  final String companyId;
  final String requestId;
  final Map<String, dynamic> data;
  final Member currentMember;
  final VoidCallback onBackToList;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  State<_ResignationDetailsView> createState() =>
      _ResignationDetailsViewState();
}

class _ResignationDetailsViewState extends State<_ResignationDetailsView> {
  final _updateController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _updateController.dispose();
    super.dispose();
  }

  Future<void> _saveUpdate() async {
    final note = _updateController.text.trim();
    if (note.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter update details first.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final status =
          widget.data['status']?.toString() ?? ResignationStatus.pending;
      final entry = <String, dynamic>{
        'action': 'HR / Manager Update',
        'statusSnapshot': status,
        'byUid': widget.currentMember.uid,
        'byName': widget.currentMember.displayName,
        'byRole': widget.currentMember.role.name,
        'note': note,
        'at': Timestamp.now(),
      };
      await FirebaseFirestore.instance
          .doc(
        'companies/${widget.companyId}/resignationRequests/${widget.requestId}',
      )
          .set({
        'adminNote': note,
        'reviewedBy': widget.currentMember.displayName,
        'reviewedByUid': widget.currentMember.uid,
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([entry]),
      }, SetOptions(merge: true));

      _updateController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resignation history updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save resignation update: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.data['employeeUid']?.toString().trim().isNotEmpty == true
        ? widget.data['employeeUid'].toString().trim()
        : widget.requestId;
    final memberStream = FirebaseFirestore.instance
        .doc('companies/${widget.companyId}/members/$uid')
        .snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: memberStream,
      builder: (context, memberSnapshot) {
        final member = memberSnapshot.data?.data() ?? const <String, dynamic>{};
        final status =
            widget.data['status']?.toString() ?? ResignationStatus.pending;
        final requestedAt = _resignationDate(widget.data['requestedAt']) ??
            _resignationDate(widget.data['createdAt']);
        final timeline = _timelineEntries(widget.data['timeline']);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFDCE1E7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        const Text(
                          'Resignation Details',
                          style: TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: widget.onBackToList,
                          icon: const Icon(Icons.list_alt_rounded, size: 17),
                          label: const Text('All Resignation Requests'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE5E7EB)),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ResignationDetailsTable(
                          fields: [
                            (
                              'Request No.',
                              Text(
                                widget.data['requestNumber']?.toString() ??
                                    widget.requestId,
                              ),
                            ),
                            (
                              'Creation Date',
                              Text(
                                requestedAt == null
                                    ? 'Not recorded'
                                    : _formatDateTime(
                                        requestedAt,
                                        withTime: true,
                                      ),
                              ),
                            ),
                            (
                              'Employee Name',
                              Text(
                                _memberValue(
                                  member,
                                  'displayName',
                                  widget.data['employeeName']?.toString() ??
                                      'Employee',
                                ),
                              ),
                            ),
                            (
                              'Email Id',
                              Text(
                                _memberValue(
                                  member,
                                  'email',
                                  widget.data['employeeEmail']?.toString() ??
                                      'Not provided',
                                ),
                              ),
                            ),
                            (
                              'Department',
                              Text(
                                _memberValue(member, 'department', 'Not set'),
                              ),
                            ),
                            (
                              'Designation',
                              Text(
                                _memberValue(
                                  member,
                                  'jobTitle',
                                  _titleCase(
                                    widget.data['employeeRole']?.toString() ??
                                        member['role']?.toString() ??
                                        'Employee',
                                  ),
                                ),
                              ),
                            ),
                            (
                              'Reason Category',
                              Text(
                                widget.data['reasonCategory']?.toString() ??
                                    'Not provided',
                              ),
                            ),
                            (
                              'Preferred Last Working Date',
                              Text(
                                widget.data['lastWorkingDate']?.toString() ??
                                    'Not provided',
                              ),
                            ),
                            (
                              'Confirmed Last Working Date',
                              Text(
                                widget.data['confirmedLastWorkingDate']
                                            ?.toString()
                                            .trim()
                                            .isNotEmpty ==
                                        true
                                    ? widget.data['confirmedLastWorkingDate']
                                        .toString()
                                    : 'Not confirmed',
                              ),
                            ),
                            (
                              'Notice Period',
                              Text(_noticePeriod(widget.data)),
                            ),
                            (
                              'Login Access',
                              Text(_loginAccessLabel(widget.data)),
                            ),
                            (
                              'Final Status',
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _ResignationStatusBadge(status: status),
                              ),
                            ),
                          ],
                          longFields: [
                            (
                              'Resignation Reason',
                              widget.data['reason']?.toString() ??
                                  'No reason provided.',
                            ),
                            (
                              'Handover Plan',
                              widget.data['handover']?.toString() ??
                                  'Not provided.',
                            ),
                            (
                              'HR / Manager Remarks',
                              widget.data['adminNote']?.toString().trim() ?? '',
                            ),
                            (
                              'Relieving Date',
                              widget.data['relievingDate']?.toString() ??
                                  'Not set',
                            ),
                            (
                              'Attached File (if any)',
                              widget.data['attachmentName']?.toString() ??
                                  widget.data['attachmentUrl']?.toString() ??
                                  'NA',
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            border: Border.all(
                              color: const Color(0xFFE5E7EB),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Resignation History',
                            style: TextStyle(
                              color: Color(0xFF1F2937),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _ResignationHistoryTable(
                          entries: timeline,
                          currentStatus: status,
                        ),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Add Resignation Update / Reply',
                                style: TextStyle(
                                  color: Color(0xFF1E293B),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _updateController,
                                minLines: 2,
                                maxLines: 4,
                                decoration: const InputDecoration(
                                  labelText: 'Resignation Update Details',
                                  hintText:
                                      'Enter an HR / manager update or reply...',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 180,
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Current Status',
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                      child: _ResignationStatusBadge(
                                        status: status,
                                      ),
                                    ),
                                  ),
                                  if (widget.onApprove != null)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF16A34A),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: widget.onApprove,
                                      icon: const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 17,
                                      ),
                                      label: const Text('Approve'),
                                    ),
                                  if (widget.onReject != null)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFDC2626),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: widget.onReject,
                                      icon: const Icon(
                                        Icons.cancel_outlined,
                                        size: 17,
                                      ),
                                      label: const Text('Reject'),
                                    ),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF0284C7),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 14,
                                      ),
                                    ),
                                    onPressed: _saving ? null : _saveUpdate,
                                    icon: _saving
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.send_rounded,
                                            size: 17,
                                          ),
                                    label: const Text(
                                      'Save Update to History',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _memberValue(
      Map<String, dynamic> member, String key, String fallback) {
    final value = member[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  String _noticePeriod(Map<String, dynamic> data) {
    final days = data['noticePeriod']?.toString().trim() ?? '';
    if (days.isEmpty) return 'Not set';
    final unit = data['noticePeriodUnit']?.toString().trim() ?? 'days';
    return '$days $unit';
  }

  String _loginAccessLabel(Map<String, dynamic> data) {
    if (data['permanentlyTerminated'] == true ||
        data['status'] == ResignationStatus.terminated) {
      return 'Terminated';
    }
    return data['loginEnabled'] == false ? 'Stopped' : 'Active';
  }

  List<Map<String, dynamic>> _timelineEntries(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }
}

class _ResignationDetailsTable extends StatelessWidget {
  const _ResignationDetailsTable({
    required this.fields,
    required this.longFields,
  });

  final List<(String, Widget)> fields;
  final List<(String, String)> longFields;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 620) {
            return Column(
              children: [
                Table(
                  border: TableBorder.all(color: const Color(0xFFE5E7EB)),
                  columnWidths: const {
                    0: FlexColumnWidth(2),
                    1: FlexColumnWidth(3),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    for (final field in fields)
                      TableRow(
                        children: [
                          _resignationLabelCell(field.$1),
                          _resignationValueCell(field.$2),
                        ],
                      ),
                  ],
                ),
                if (longFields.isNotEmpty)
                  Table(
                    border: const TableBorder(
                      left: BorderSide(color: Color(0xFFE5E7EB)),
                      right: BorderSide(color: Color(0xFFE5E7EB)),
                      bottom: BorderSide(color: Color(0xFFE5E7EB)),
                      horizontalInside: BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    columnWidths: const {
                      0: FlexColumnWidth(2),
                      1: FlexColumnWidth(3),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      for (final field in longFields)
                        TableRow(
                          children: [
                            _resignationLabelCell(field.$1),
                            _resignationValueCell(
                              SelectableText(
                                field.$2.isEmpty ? 'NA' : field.$2,
                              ),
                              verticalPad: 16,
                            ),
                          ],
                        ),
                    ],
                  ),
              ],
            );
          }

          final rows = <TableRow>[];
          for (var index = 0; index < fields.length; index += 2) {
            final first = fields[index];
            final second = index + 1 < fields.length ? fields[index + 1] : null;
            rows.add(
              TableRow(
                children: [
                  _resignationLabelCell(first.$1),
                  _resignationValueCell(first.$2),
                  _resignationLabelCell(second?.$1 ?? ''),
                  _resignationValueCell(second?.$2 ?? const SizedBox.shrink()),
                ],
              ),
            );
          }

          return Column(
            children: [
              Table(
                border: TableBorder.all(color: const Color(0xFFE5E7EB)),
                columnWidths: const {
                  0: FlexColumnWidth(1.7),
                  1: FlexColumnWidth(2.8),
                  2: FlexColumnWidth(1.7),
                  3: FlexColumnWidth(2.8),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: rows,
              ),
              if (longFields.isNotEmpty)
                Table(
                  border: const TableBorder(
                    left: BorderSide(color: Color(0xFFE5E7EB)),
                    right: BorderSide(color: Color(0xFFE5E7EB)),
                    bottom: BorderSide(color: Color(0xFFE5E7EB)),
                    verticalInside: BorderSide(color: Color(0xFFE5E7EB)),
                    horizontalInside: BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  columnWidths: const {
                    0: FlexColumnWidth(1.7),
                    1: FlexColumnWidth(7.3),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    for (final field in longFields)
                      TableRow(
                        children: [
                          _resignationLabelCell(field.$1, verticalPad: 18),
                          _resignationValueCell(
                            SelectableText(
                              field.$2.isEmpty ? 'NA' : field.$2,
                            ),
                            verticalPad: 18,
                          ),
                        ],
                      ),
                  ],
                ),
            ],
          );
        },
      );
}

class _ResignationHistoryTable extends StatelessWidget {
  const _ResignationHistoryTable({
    required this.entries,
    required this.currentStatus,
  });

  final List<Map<String, dynamic>> entries;
  final String currentStatus;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Text('No resignation history has been recorded.'),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            children: entries.map((entry) {
              final action = entry['action']?.toString() ?? 'Update';
              final note = entry['note']?.toString().trim() ?? '';
              final date = _resignationDate(entry['at']);
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(note),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      '${entry['byName'] ?? entry['byUid'] ?? 'Unknown'}  •  '
                      '${date == null ? 'Date not recorded' : _formatDateTime(date, withTime: true)}',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        }

        return Table(
          border: TableBorder.all(color: const Color(0xFFE5E7EB)),
          columnWidths: const {
            0: FlexColumnWidth(4),
            1: FlexColumnWidth(2.1),
            2: FlexColumnWidth(2),
            3: FlexColumnWidth(2.2),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            const TableRow(
              decoration: BoxDecoration(color: Color(0xFFF3F4F6)),
              children: [
                _ResignationHistoryCell('Update Details', isHeader: true),
                _ResignationHistoryCell('Status', isHeader: true),
                _ResignationHistoryCell('Updated By', isHeader: true),
                _ResignationHistoryCell('Date', isHeader: true),
              ],
            ),
            for (final entry in entries)
              TableRow(
                children: [
                  _ResignationHistoryCell(
                    [
                      entry['action']?.toString() ?? 'Update',
                      if ((entry['note']?.toString().trim() ?? '').isNotEmpty)
                        entry['note'].toString().trim(),
                    ].join('\n'),
                  ),
                  _ResignationHistoryCell(
                    _historyStatusLabel(entry, currentStatus),
                  ),
                  _ResignationHistoryCell(
                    (entry['byName'] ?? entry['byUid'] ?? 'Unknown').toString(),
                  ),
                  _ResignationHistoryCell(
                    _historyDateLabel(entry['at']),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ResignationHistoryCell extends StatelessWidget {
  const _ResignationHistoryCell(this.text, {this.isHeader = false});

  final String text;
  final bool isHeader;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        color: isHeader ? const Color(0xFFF3F4F6) : Colors.white,
        child: Text(
          text,
          style: TextStyle(
            color: isHeader ? const Color(0xFF334155) : const Color(0xFF475569),
            fontSize: isHeader ? 12 : 11.5,
            fontWeight: isHeader ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      );
}

class _ResignationStatusBadge extends StatelessWidget {
  const _ResignationStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ResignationStatus.color(status),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          ResignationStatus.label(status),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

Widget _resignationLabelCell(String label, {double verticalPad = 12}) =>
    Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: verticalPad),
      color: const Color(0xFFF3F4F6),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF334155),
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

Widget _resignationValueCell(Widget child, {double verticalPad = 12}) =>
    Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: verticalPad),
      color: const Color(0xFFFAFAFA),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Color(0xFF475569),
          fontSize: 11.5,
        ),
        child: child,
      ),
    );

Widget _resignationInlineMeta(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11.5,
          ),
        ),
      ],
    );

String _historyDateLabel(Object? value) {
  final date = _resignationDate(value);
  return date == null ? 'Not recorded' : _formatDateTime(date, withTime: true);
}

String _historyStatusLabel(
  Map<String, dynamic> entry,
  String currentStatus,
) {
  final rawStatus =
      (entry['statusSnapshot'] ?? entry['status'])?.toString().trim() ?? '';
  if (rawStatus.isNotEmpty) return ResignationStatus.label(rawStatus);
  return entry['action']?.toString() ?? ResignationStatus.label(currentStatus);
}

class _MetaCol extends StatelessWidget {
  const _MetaCol(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell(this.text, {this.isHeader = false});
  final String text;
  final bool isHeader;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: isHeader ? 11.5 : 12,
          fontWeight: isHeader ? FontWeight.w700 : FontWeight.w500,
          color: const Color(0xFF334155),
        ),
      ),
    );
  }
}

class _GlobalActivityLog extends StatelessWidget {
  const _GlobalActivityLog({required this.allDocs});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> allDocs;

  @override
  Widget build(BuildContext context) {
    final entries = <Map<String, dynamic>>[];
    for (final doc in allDocs) {
      final raw = doc.data()['timeline'] as List<dynamic>? ?? const [];
      for (final item in raw.whereType<Map>()) {
        entries.add(Map<String, dynamic>.from(item));
      }
    }
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('No approval activity logged yet.'),
      );
    }
    return _ActivityTimeline(timeline: entries);
  }
}

// ============================================================================
// TERMINATION & LOGIN ACCESS CONTROL PANEL
// ============================================================================

class _TerminationPanel extends StatefulWidget {
  const _TerminationPanel({
    required this.companyId,
    required this.currentMember,
    required this.allDocs,
  });

  final String companyId;
  final Member currentMember;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> allDocs;

  @override
  State<_TerminationPanel> createState() => _TerminationPanelState();
}

class _TerminationPanelState extends State<_TerminationPanel> {
  String _search = '';

  Future<void> _updateAccess({
    required BuildContext context,
    required String uid,
    required String employeeName,
    required String action, // 'stop' | 'resume' | 'permanent_terminate'
  }) async {
    final reasonCtrl = TextEditingController();
    final isPermanent = action == 'permanent_terminate';
    final isStop = action == 'stop';

    final title = isPermanent
        ? 'Permanently Terminate Employee'
        : isStop
            ? 'Stop User Login'
            : 'Resume User Login';

    final description = isPermanent
        ? 'This will permanently revoke login access for $employeeName (UID: $uid) and mark the separation as Terminated.'
        : isStop
            ? 'This will temporarily block $employeeName (UID: $uid) from signing into the workspace until resumed.'
            : 'This will restore login access for $employeeName (UID: $uid).';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isPermanent
                  ? Icons.dangerous_rounded
                  : isStop
                      ? Icons.pause_circle_rounded
                      : Icons.play_circle_rounded,
              color: isPermanent
                  ? AppTheme.danger
                  : isStop
                      ? AppTheme.warning
                      : AppTheme.success,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                description,
                style: const TextStyle(color: AppTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isPermanent
                      ? 'Termination Reason *'
                      : 'Action Note (optional)',
                  hintText: isPermanent
                      ? 'Provide the official reason for permanent termination.'
                      : 'Add context for the audit log.',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isPermanent
                  ? AppTheme.danger
                  : isStop
                      ? AppTheme.warning
                      : AppTheme.success,
            ),
            onPressed: () {
              if (isPermanent && reasonCtrl.text.trim().length < 4) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a termination reason.'),
                  ),
                );
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: Text(
              isPermanent
                  ? 'Confirm Permanent Terminate'
                  : isStop
                      ? 'Stop Login'
                      : 'Resume Login',
            ),
          ),
        ],
      ),
    );

    final note = reasonCtrl.text.trim();
    reasonCtrl.dispose();

    if (confirmed != true || !context.mounted) return;

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      final resignationRef = db.doc(
        'companies/${widget.companyId}/resignationRequests/$uid',
      );
      final memberRef = db.doc(
        'companies/${widget.companyId}/members/$uid',
      );

      final timelineEntry = <String, dynamic>{
        'action': isPermanent
            ? 'Permanently Terminated'
            : isStop
                ? 'Login Stopped (Suspended)'
                : 'Login Resumed (Active)',
        'byUid': widget.currentMember.uid,
        'byName': widget.currentMember.displayName,
        'byRole': widget.currentMember.role.name,
        'note': note.isEmpty ? 'No additional note.' : note,
        'at': Timestamp.now(),
      };

      final loginEnabled = action == 'resume';
      final accountStatus = isPermanent
          ? 'terminated'
          : isStop
              ? 'suspended'
              : 'active';

      final resignationUpdates = <String, dynamic>{
        'loginEnabled': loginEnabled,
        'accountStatus': accountStatus,
        'permanentlyTerminated': isPermanent,
        'updatedAt': FieldValue.serverTimestamp(),
        'timeline': FieldValue.arrayUnion([timelineEntry]),
      };
      if (isPermanent) {
        resignationUpdates['status'] = ResignationStatus.terminated;
        resignationUpdates['terminatedAt'] = FieldValue.serverTimestamp();
        resignationUpdates['terminationReason'] = note;
      }

      batch.set(resignationRef, resignationUpdates, SetOptions(merge: true));

      final memberUpdates = <String, dynamic>{
        'loginEnabled': loginEnabled,
        'isActive': loginEnabled,
        'accountStatus': accountStatus,
        'permanentlyTerminated': isPermanent,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (isPermanent) {
        memberUpdates['terminatedAt'] = FieldValue.serverTimestamp();
        memberUpdates['terminationReason'] = note;
      }

      batch.set(memberRef, memberUpdates, SetOptions(merge: true));

      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isPermanent
                  ? '$employeeName permanently terminated.'
                  : isStop
                      ? 'Login stopped for $employeeName.'
                      : 'Login resumed for $employeeName.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update access: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = widget.allDocs.where((doc) {
      if (_search.isEmpty) return true;
      final data = doc.data();
      final hay =
          '${doc.id} ${data['employeeUid']} ${data['employeeName']} ${data['employeeEmail']}'
              .toLowerCase();
      return hay.contains(_search);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                  'Termination & Login Access Control',
                  style: TextStyle(
                    color: Color(0xFF2563EB),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Manage employee login access by UID: Stop, Resume, or Permanently Terminate.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
              ],
            ),
            SizedBox(
              width: 260,
              child: TextField(
                onChanged: (v) => setState(() => _search = v.toLowerCase()),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Search by Name, Email, or UID...',
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (docs.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text('No resignation records found for termination.'),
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
                dataRowMinHeight: 64,
                dataRowMaxHeight: 72,
                headingRowColor:
                    const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
                columns: const [
                  DataColumn(label: Text('UID')),
                  DataColumn(label: Text('Employee')),
                  DataColumn(label: Text('Resignation Status')),
                  DataColumn(label: Text('Login Status')),
                  DataColumn(label: Text('Login & Termination Actions')),
                ],
                rows: docs.map((doc) {
                  final data = doc.data();
                  final uid = data['employeeUid']?.toString() ?? doc.id;
                  final name = data['employeeName']?.toString() ?? 'Employee';
                  final email = data['employeeEmail']?.toString() ?? '-';
                  final status = data['status']?.toString() ?? 'pending';
                  final isPermanent = data['permanentlyTerminated'] == true ||
                      status == ResignationStatus.terminated;
                  final loginEnabled =
                      !isPermanent && (data['loginEnabled'] != false);

                  final loginLabel = isPermanent
                      ? 'TERMINATED'
                      : loginEnabled
                          ? 'ACTIVE'
                          : 'STOPPED';
                  final loginColor = isPermanent
                      ? AppTheme.danger
                      : loginEnabled
                          ? AppTheme.success
                          : AppTheme.warning;

                  return DataRow(
                    cells: [
                      DataCell(
                        SelectableText(
                          uid,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      DataCell(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              email,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(Text(_titleCase(status))),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: loginColor.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            loginLabel,
                            style: TextStyle(
                              color: loginColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        isPermanent
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.danger.withValues(alpha: .08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        AppTheme.danger.withValues(alpha: .25),
                                  ),
                                ),
                                child: const Text(
                                  'Permanently Closed',
                                  style: TextStyle(
                                    color: AppTheme.danger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (loginEnabled)
                                    SizedBox(
                                      height: 36,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFFB45309),
                                          backgroundColor:
                                              const Color(0xFFFFFBEB),
                                          side: const BorderSide(
                                            color: Color(0xFFF59E0B),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        onPressed: () => _updateAccess(
                                          context: context,
                                          uid: uid,
                                          employeeName: name,
                                          action: 'stop',
                                        ),
                                        icon: const Icon(
                                          Icons.pause_circle_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Stop Login',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    SizedBox(
                                      height: 36,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFF15803D),
                                          backgroundColor:
                                              const Color(0xFFF0FDF4),
                                          side: const BorderSide(
                                            color: Color(0xFF22C55E),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        onPressed: () => _updateAccess(
                                          context: context,
                                          uid: uid,
                                          employeeName: name,
                                          action: 'resume',
                                        ),
                                        icon: const Icon(
                                          Icons.play_circle_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Resume Login',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    height: 36,
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFDC2626),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onPressed: () => _updateAccess(
                                        context: context,
                                        uid: uid,
                                        employeeName: name,
                                        action: 'permanent_terminate',
                                      ),
                                      icon: const Icon(
                                        Icons.block_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Permanent Terminate',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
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
  }
}

// ============================================================================
// SHARED UI COMPONENTS
// ============================================================================

class _WorkflowStepper extends StatelessWidget {
  const _WorkflowStepper({required this.data, required this.status});

  final Map<String, dynamic> data;
  final String status;

  @override
  Widget build(BuildContext context) {
    final isRejected = status == ResignationStatus.rejected;
    final isTerminated = status == ResignationStatus.terminated;
    final isWithdrawn = status == ResignationStatus.withdrawn;
    final isApprovedOrDone = status == ResignationStatus.approved ||
        status == ResignationStatus.completed;
    final clearanceDone = data['clearanceStatus'] == 'cleared';
    final isCompleted = status == ResignationStatus.completed;

    final steps = <(String, Color, IconData)>[
      ('1. Submitted', AppTheme.success, Icons.send_rounded),
      (
        isTerminated
            ? '2. Terminated'
            : isRejected
                ? '2. Rejected'
                : isWithdrawn
                    ? '2. Withdrawn'
                    : '2. Approval',
        (isRejected || isTerminated)
            ? AppTheme.danger
            : isWithdrawn
                ? const Color(0xFF64748B)
                : isApprovedOrDone
                    ? AppTheme.success
                    : AppTheme.warning,
        (isRejected || isTerminated)
            ? Icons.cancel_rounded
            : Icons.verified_user_rounded,
      ),
      (
        '3. Exit Clearance',
        clearanceDone || isCompleted
            ? AppTheme.success
            : isApprovedOrDone
                ? const Color(0xFF0284C7)
                : const Color(0xFF94A3B8),
        Icons.checklist_rounded,
      ),
      (
        '4. Relieved',
        isCompleted ? AppTheme.success : const Color(0xFF94A3B8),
        Icons.badge_rounded,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: steps.map((step) {
          return Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: step.$2,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(step.$3, size: 16, color: Colors.white),
                const SizedBox(width: 7),
                Text(
                  step.$1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _RequestDetailsCard extends StatelessWidget {
  const _RequestDetailsCard({
    required this.data,
    required this.status,
    this.onWithdraw,
    this.onResubmit,
  });

  final Map<String, dynamic> data;
  final String status;
  final VoidCallback? onWithdraw;
  final VoidCallback? onResubmit;

  @override
  Widget build(BuildContext context) {
    final color = ResignationStatus.color(status);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data['employeeName']?.toString() ?? 'Resignation Request',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  ResignationStatus.label(status),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 12,
            children: [
              _DetailItem(
                  'Category', data['reasonCategory']?.toString() ?? '-'),
              _DetailItem(
                'Preferred LWD',
                data['lastWorkingDate']?.toString() ?? '-',
              ),
              _DetailItem(
                'Confirmed LWD',
                data['confirmedLastWorkingDate']?.toString().isNotEmpty == true
                    ? data['confirmedLastWorkingDate'].toString()
                    : '-',
              ),
              _DetailItem(
                'Notice Period',
                data['noticePeriod'] == null
                    ? '-'
                    : '${data['noticePeriod']} ${data['noticePeriodUnit'] ?? 'days'}',
              ),
              _DetailItem(
                'Early Release',
                data['earlyReleaseRequested'] == true ? 'Requested' : 'No',
              ),
              _DetailItem(
                'Relieving Date',
                data['relievingDate']?.toString().isNotEmpty == true
                    ? data['relievingDate'].toString()
                    : '-',
              ),
            ],
          ),
          const SizedBox(height: 12),
          _DetailBlock('Reason', data['reason']?.toString() ?? '-'),
          _DetailBlock('Handover Plan', data['handover']?.toString() ?? '-'),
          if ((data['adminNote']?.toString() ?? '').isNotEmpty)
            _DetailBlock('HR / Manager Note', data['adminNote'].toString()),
          if (onWithdraw != null || onResubmit != null) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (onWithdraw != null)
                  OutlinedButton.icon(
                    onPressed: onWithdraw,
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Withdraw Request'),
                  ),
                if (onResubmit != null)
                  FilledButton.icon(
                    onPressed: onResubmit,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Submit Again'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ClearanceChecklist extends StatelessWidget {
  const _ClearanceChecklist({
    required this.clearances,
    required this.readOnly,
    required this.onToggle,
  });

  final Map<String, dynamic> clearances;
  final bool readOnly;
  final void Function(String key, bool cleared) onToggle;

  @override
  Widget build(BuildContext context) {
    final entries = clearances.entries.toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Department Clearance Checklist',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 8),
          ...entries.map((e) {
            final item = Map<String, dynamic>.from(e.value as Map? ?? {});
            final isCleared = item['status'] == 'cleared';
            final label = item['label']?.toString() ?? _titleCase(e.key);
            return CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: isCleared,
              onChanged:
                  readOnly ? null : (val) => onToggle(e.key, val ?? false),
              title: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: isCleared ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                isCleared
                    ? 'Cleared${item['updatedBy'] != null ? ' by ${item['updatedBy']}' : ''}'
                    : 'Pending clearance',
                style: const TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ActivityTimeline extends StatelessWidget {
  const _ActivityTimeline({required this.timeline});

  final List<Map<String, dynamic>> timeline;

  @override
  Widget build(BuildContext context) {
    final sorted = timeline.reversed.toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Audit & Activity Timeline',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 10),
          ...sorted.map((item) {
            final ts = item['at'];
            final dateStr = ts is Timestamp ? _formatDate(ts.toDate()) : '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.circle,
                    size: 9,
                    color: Color(0xFF0284C7),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['action']?.toString() ?? 'Update',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${item['byName'] ?? 'User'} (${item['byRole'] ?? '-'})'
                          '${dateStr.isNotEmpty ? ' • $dateStr' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                        if ((item['note']?.toString() ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              item['note'].toString(),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _EmptyRequest extends StatelessWidget {
  const _EmptyRequest({required this.onSubmit});
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.exit_to_app_rounded,
            size: 44,
            color: Color(0xFF0284C7),
          ),
          const SizedBox(height: 12),
          const Text(
            'No active resignation request',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
          const SizedBox(height: 6),
          const Text(
            'When you submit a resignation, it will connect directly with your Manager, HR, and Admin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onSubmit,
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: const Text('Submit Resignation'),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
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
      constraints: const BoxConstraints(minWidth: 165),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(value.isEmpty ? '-' : value),
        ],
      ),
    );
  }
}

DateTime? _resignationDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String _formatDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _formatDateTime(DateTime d, {required bool withTime}) {
  const months = [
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
    'Dec',
  ];
  final date =
      '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year}';
  if (!withTime) return date;
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '$date $h:$m';
}

String _titleCase(String s) {
  if (s.isEmpty) return s;
  return s
      .split('_')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
