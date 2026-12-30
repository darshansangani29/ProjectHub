import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/widgets/section_card.dart';

class ResignationScreen extends ConsumerWidget {
  const ResignationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final role = state.currentMember.role;
    final canManage = role == UserRole.admin ||
        role == UserRole.itAdmin ||
        role == UserRole.hrManager;
    if (!canManage) {
      return const Center(
        child: Text('Resignation management is available to Company Admin, IT Admin, and HR Manager.'),
      );
    }

    final companyId = state.company.companyId.trim();
    final stream = FirebaseFirestore.instance
        .collection('companies/$companyId/resignationRequests')
        .orderBy('requestedAt', descending: true)
        .snapshots();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: SectionCard(
        title: 'Resignation Requests',
        subtitle: 'Employees submit requests; tagged admins review and respond.',
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Could not load resignations: ${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const Text('No resignation requests yet.');
            }
            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                final status = data['status']?.toString() ?? 'pending';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.exit_to_app_rounded),
                  title: Text(data['employeeName']?.toString() ?? 'Employee'),
                  subtitle: Text(
                    '${data['reason'] ?? ''}\nStatus: $status',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Wrap(
                    spacing: 6,
                    children: [
                      TextButton(
                        onPressed: status == 'pending'
                            ? () => _updateStatus(doc.id, companyId, 'rejected')
                            : null,
                        child: const Text('Reject'),
                      ),
                      FilledButton(
                        onPressed: status == 'pending'
                            ? () => _updateStatus(doc.id, companyId, 'approved')
                            : null,
                        child: const Text('Approve'),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }

  Future<void> _updateStatus(
      String requestId, String companyId, String status) async {
    await FirebaseFirestore.instance
        .doc('companies/$companyId/resignationRequests/$requestId')
        .set({
      'status': status,
      'respondedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
