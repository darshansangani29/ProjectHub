import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../data/models/member.dart';

class ResignationScreen extends ConsumerStatefulWidget {
  const ResignationScreen({super.key});

  @override
  ConsumerState<ResignationScreen> createState() => _ResignationScreenState();
}

class _ResignationScreenState extends ConsumerState<ResignationScreen> {
  String _filter = 'pending';

  bool get _canManage {
    final role = ref.read(workspaceProvider).currentMember.role;
    return role == UserRole.admin ||
        role == UserRole.itAdmin ||
        role == UserRole.hrManager;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workspaceProvider);
    final companyId = state.company.companyId.trim();
    final member = state.currentMember;
    final canManage = member.role == UserRole.admin ||
        member.role == UserRole.itAdmin ||
        member.role == UserRole.hrManager;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            canManage ? 'Resignation Management' : 'My Resignation',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            canManage
                ? 'Review employee resignation requests and record final decisions.'
                : 'Submit a resignation request and track its review status.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 22),
          if (canManage)
            _AdminReview(companyId: companyId, filter: _filter, onFilter: (value) {
              setState(() => _filter = value);
            })
          else
            _EmployeeRequest(companyId: companyId, member: member),
        ],
      ),
    );
  }
}

class _EmployeeRequest extends StatelessWidget {
  const _EmployeeRequest({required this.companyId, required this.member});

  final String companyId;
  final Member member;

  @override
  Widget build(BuildContext context) {
    final requestRef = FirebaseFirestore.instance
        .doc('companies/$companyId/resignationRequests/${member.uid}');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: requestRef.snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final status = data?['status']?.toString() ?? '';
        final hasRequest = snapshot.hasData && snapshot.data!.exists;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusCard(
              hasRequest: hasRequest,
              status: status,
              data: data,
            ),
            const SizedBox(height: 18),
            if (!hasRequest || status == 'rejected')
              _SubmitRequest(companyId: companyId, member: member),
            if (hasRequest)
              _RequestDetails(data: data ?? const <String, dynamic>{}),
          ],
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.hasRequest,
    required this.status,
    required this.data,
  });

  final bool hasRequest;
  final String status;
  final Map<String, dynamic>? data;

  @override
  Widget build(BuildContext context) {
    final label = !hasRequest
        ? 'No request submitted'
        : status == 'approved'
            ? 'Approved'
            : status == 'rejected'
                ? 'Rejected'
                : 'Pending review';
    final color = !hasRequest
        ? AppTheme.muted
        : status == 'approved'
            ? AppTheme.success
            : status == 'rejected'
                ? AppTheme.danger
                : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(.22)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color,
            child: Icon(
              status == 'approved'
                  ? Icons.check_rounded
                  : status == 'rejected'
                      ? Icons.close_rounded
                      : Icons.exit_to_app_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(height: 4),
                Text(
                  hasRequest
                      ? 'Your resignation request is stored in the company workspace.'
                      : 'Submit your resignation request below.',
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w700,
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

class _SubmitRequest extends StatefulWidget {
  const _SubmitRequest({required this.companyId, required this.member});

  final String companyId;
  final Member member;

  @override
  State<_SubmitRequest> createState() => _SubmitRequestState();
}

class _SubmitRequestState extends State<_SubmitRequest> {
  final _reason = TextEditingController();
  final _lastWorkingDate = TextEditingController();
  final _handover = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    _lastWorkingDate.dispose();
    _handover.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reason.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reason is required.')),
      );
      return;
    }
    setState(() => _saving = true);
    await FirebaseFirestore.instance
        .doc(
            'companies/${widget.companyId}/resignationRequests/${widget.member.uid}')
        .set({
      'employeeUid': widget.member.uid,
      'employeeName': widget.member.displayName,
      'employeeEmail': widget.member.email,
      'reason': _reason.text.trim(),
      'lastWorkingDate': _lastWorkingDate.text.trim(),
      'handover': _handover.text.trim(),
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Submit Resignation Request',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 14),
          TextField(
            controller: _reason,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Reason for resignation',
              hintText: 'Explain your reason clearly.',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _lastWorkingDate,
            decoration: const InputDecoration(
              labelText: 'Preferred last working date',
              hintText: 'YYYY-MM-DD',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _handover,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Handover plan',
              hintText: 'Tasks, files, projects, or responsibilities to hand over.',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.exit_to_app_rounded),
            label: Text(_saving ? 'Submitting...' : 'Submit Resignation'),
          ),
        ],
      ),
    );
  }
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Request Details',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 12),
          Text('Reason: ${data['reason'] ?? '-'}'),
          const SizedBox(height: 8),
          Text(
              'Preferred last working date: ${data['lastWorkingDate'] ?? '-'}'),
          const SizedBox(height: 8),
          Text('Handover: ${data['handover'] ?? '-'}'),
          const SizedBox(height: 8),
          Text('Admin note: ${data['adminNote'] ?? '-'}'),
        ],
      ),
    );
  }
}

class _AdminReview extends StatelessWidget {
  const _AdminReview({
    required this.companyId,
    required this.filter,
    required this.onFilter,
  });

  final String companyId;
  final String filter;
  final ValueChanged<String> onFilter;

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('companies/$companyId/resignationRequests')
        .orderBy('requestedAt', descending: true)
        .snapshots();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: ['pending', 'approved', 'rejected'].map((value) {
            return ChoiceChip(
              label: Text(value[0].toUpperCase() + value.substring(1)),
              selected: filter == value,
              onSelected: (_) => onFilter(value),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Could not load resignations: ${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snapshot.data!.docs.where((doc) {
              final status = doc.data()['status']?.toString() ?? 'pending';
              return status == filter;
            }).toList();
            if (docs.isEmpty) {
              return Text('No $filter resignation requests.');
            }
            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                return _AdminRequestCard(
                  requestId: doc.id,
                  companyId: companyId,
                  data: data,
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _AdminRequestCard extends StatelessWidget {
  const _AdminRequestCard({
    required this.requestId,
    required this.companyId,
    required this.data,
  });

  final String requestId;
  final String companyId;
  final Map<String, dynamic> data;

  Future<void> _update(BuildContext context, String status) async {
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'approved' ? 'Approve Resignation' : 'Reject Resignation'),
        content: TextField(
          controller: note,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Admin note'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(status == 'approved' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await FirebaseFirestore.instance
        .doc('companies/$companyId/resignationRequests/$requestId')
        .set({
      'status': status,
      'adminNote': note.text.trim(),
      'respondedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    final status = data['status']?.toString() ?? 'pending';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data['employeeName']?.toString() ?? 'Employee',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 17),
                ),
              ),
              Text(status.toUpperCase(),
                  style: TextStyle(
                    color: status == 'approved'
                        ? AppTheme.success
                        : status == 'rejected'
                            ? AppTheme.danger
                            : AppTheme.warning,
                    fontWeight: FontWeight.w900,
                  )),
            ],
          ),
          const SizedBox(height: 8),
          Text('Email: ${data['employeeEmail'] ?? '-'}'),
          const SizedBox(height: 8),
          Text('Reason: ${data['reason'] ?? '-'}'),
          const SizedBox(height: 8),
          Text(
              'Preferred last working date: ${data['lastWorkingDate'] ?? '-'}'),
          const SizedBox(height: 8),
          Text('Handover: ${data['handover'] ?? '-'}'),
          const SizedBox(height: 8),
          Text('Admin note: ${data['adminNote'] ?? '-'}'),
          if (status == 'pending') ...[
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () => _update(context, 'rejected'),
                  child: const Text('Reject'),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => _update(context, 'approved'),
                  child: const Text('Approve'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
