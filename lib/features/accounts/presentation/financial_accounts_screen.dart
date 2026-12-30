import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/widgets/section_card.dart';

class FinancialAccountsScreen extends ConsumerWidget {
  const FinancialAccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final member = state.currentMember;
    final canManage =
        PermissionService.canManageFinancialAccounts(member);
    if (!canManage) {
      return const Center(
        child: Text('Financial Accounts is available to Company Admin and Accountant roles.'),
      );
    }

    final companyId = state.company.companyId.trim();
    final accounts = FirebaseFirestore.instance
        .collection('companies/$companyId/financialAccounts')
        .orderBy('code');
    final ledger = FirebaseFirestore.instance
        .collection('companies/$companyId/financialLedger')
        .orderBy('createdAt', descending: true);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Financial Accounts',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chart of accounts, balances, and financial ledger.',
            style: TextStyle(color: AppTheme.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              FilledButton.icon(
                onPressed: () => _showAccountDialog(context, companyId),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Account'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: () => _showLedgerDialog(context, companyId),
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('Add Ledger Entry'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Chart of Accounts',
            subtitle: 'All financial accounts for this company.',
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: accounts.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Could not load accounts: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Text('No financial accounts created yet.');
                }
                return Column(
                  children: docs.map((doc) {
                    final data = doc.data();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.account_balance_wallet_rounded),
                      title: Text('${data['code'] ?? ''} ${data['name'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${data['type'] ?? ''} • ${data['description'] ?? ''}'),
                      trailing: Text(
                        '${(data['balance'] ?? 0).toString()}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Financial Ledger',
            subtitle: 'Recent debit and credit entries.',
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: ledger.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Could not load ledger: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Text('No ledger entries yet.');
                }
                return Column(
                  children: docs.map((doc) {
                    final data = doc.data();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.receipt_long_rounded),
                      title: Text(data['description']?.toString() ?? ''),
                      subtitle: Text(
                          '${data['accountCode'] ?? ''} • ${data['type'] ?? ''} • ${data['reference'] ?? ''}'),
                      trailing: Text(
                        '${data['amount'] ?? 0}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAccountDialog(BuildContext context, String companyId) async {
    final code = TextEditingController();
    final name = TextEditingController();
    final description = TextEditingController();
    String type = 'asset';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add Financial Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: code, decoration: const InputDecoration(labelText: 'Account code')),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Account name')),
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const [
                  DropdownMenuItem(value: 'asset', child: Text('Asset')),
                  DropdownMenuItem(value: 'liability', child: Text('Liability')),
                  DropdownMenuItem(value: 'equity', child: Text('Equity')),
                  DropdownMenuItem(value: 'income', child: Text('Income')),
                  DropdownMenuItem(value: 'expense', child: Text('Expense')),
                ],
                onChanged: (value) => setState(() => type = value ?? 'asset'),
                decoration: const InputDecoration(labelText: 'Account type'),
              ),
              TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('companies/$companyId/financialAccounts')
                    .doc(code.text.trim())
                    .set({
                  'code': code.text.trim(),
                  'name': name.text.trim(),
                  'type': type,
                  'description': description.text.trim(),
                  'balance': 0,
                  'updatedAt': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLedgerDialog(BuildContext context, String companyId) async {
    final accountCode = TextEditingController();
    final description = TextEditingController();
    final amount = TextEditingController();
    final reference = TextEditingController();
    String type = 'debit';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add Ledger Entry'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: accountCode, decoration: const InputDecoration(labelText: 'Account code')),
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const [
                  DropdownMenuItem(value: 'debit', child: Text('Debit')),
                  DropdownMenuItem(value: 'credit', child: Text('Credit')),
                ],
                onChanged: (value) => setState(() => type = value ?? 'debit'),
                decoration: const InputDecoration(labelText: 'Entry type'),
              ),
              TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount')),
              TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
              TextField(controller: reference, decoration: const InputDecoration(labelText: 'Reference')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final entry = FirebaseFirestore.instance
                    .collection('companies/$companyId/financialLedger')
                    .doc();
                await entry.set({
                  'accountCode': accountCode.text.trim(),
                  'type': type,
                  'amount': num.tryParse(amount.text.trim()) ?? 0,
                  'description': description.text.trim(),
                  'reference': reference.text.trim(),
                  'createdAt': FieldValue.serverTimestamp(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
