import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/widgets/admin_portal_page_frame.dart';
import '../../../core/widgets/section_card.dart';
import '../pdf/finance_document_pdf_builder.dart';
import 'finance_document_creation_dialog.dart';
import 'financial_accounts_screen.dart';

const _documentKinds = <String, String>{
  'invoice': 'Sales invoice',
  'purchaseOrder': 'Purchase order',
  'bill': 'Supplier bill',
};

class _FinanceKpi {
  const _FinanceKpi({
    required this.label,
    required this.value,
    required this.description,
    required this.icon,
    required this.color,
    required this.tab,
  });

  final String label;
  final String value;
  final String description;
  final IconData icon;
  final Color color;
  final int tab;
}

class FinanceDashboardScreen extends ConsumerStatefulWidget {
  const FinanceDashboardScreen({
    super.key,
    this.adminPortalLayout = false,
  });

  final bool adminPortalLayout;

  @override
  ConsumerState<FinanceDashboardScreen> createState() =>
      _FinanceDashboardScreenState();
}

class _FinanceDashboardScreenState
    extends ConsumerState<FinanceDashboardScreen> {
  static final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  static final _dateFormat = DateFormat('dd MMM yyyy');
  static final _monthFormat = DateFormat('MMMM yyyy');

  int _selectedTab = 0;
  String _documentSearch = '';
  String _documentStatusFilter = 'all';
  String _financePeriod = 'This Month';
  DateTime _gstMonth = DateTime(DateTime.now().year, DateTime.now().month);
  static const _financePeriods = [
    'Today',
    'This Week',
    'This Month',
    'This Quarter',
    'This Year',
  ];

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(workspaceProvider);
    final member = workspace.currentMember;
    if (!PermissionService.canManageFinancialAccounts(member)) {
      return const Center(
        child: Text(
          'Finance is available to Super Admin, Company Admin, and Accountant roles.',
        ),
      );
    }

    final companyId = workspace.company.companyId.trim();
    if (companyId.isEmpty) {
      return const Center(child: Text('A company workspace is required.'));
    }

    final documents = FirebaseFirestore.instance
        .collection('companies/$companyId/financialDocuments')
        .orderBy('createdAt', descending: true);

    final page = StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: documents.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load finance documents: ${snapshot.error}'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        return _buildContent(
          context,
          companyId: companyId,
          companyName: workspace.company.legalName?.trim().isNotEmpty == true
              ? workspace.company.legalName!.trim()
              : workspace.company.name,
          memberUid: member.uid,
          documents: docs,
        );
      },
    );
    return widget.adminPortalLayout ? AdminPortalPageFrame(child: page) : page;
  }

  Widget _buildContent(
    BuildContext context, {
    required String companyId,
    required String companyName,
    required String memberUid,
    required List<Map<String, dynamic>> documents,
  }) {
    final invoices = _ofKind(documents, 'invoice');
    final purchaseOrders = _ofKind(documents, 'purchaseOrder');
    final bills = _ofKind(documents, 'bill');
    final periodInvoices = invoices.where(_isInSelectedMonth).toList();
    final financeDashboard = _buildFinanceDashboard(
      documents: documents,
      invoices: invoices,
      purchaseOrders: purchaseOrders,
      bills: bills,
    );
    final labels = const [
      'Overview',
      'Sales invoices',
      'Purchase orders',
      'Supplier bills',
      'GST returns',
      'Accounts & ledger',
    ];

    final createDocumentAction = PopupMenuButton<String>(
      tooltip: 'Choose a finance document to create',
      onSelected: (kind) => _showDocumentDialog(
        context,
        companyId: companyId,
        memberUid: memberUid,
        kind: kind,
      ),
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'invoice',
          child: Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18),
              SizedBox(width: 10),
              Text('New sales invoice'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'purchaseOrder',
          child: Row(
            children: [
              Icon(Icons.shopping_cart_outlined, size: 18),
              SizedBox(width: 10),
              Text('New purchase order'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'bill',
          child: Row(
            children: [
              Icon(Icons.request_quote_outlined, size: 18),
              SizedBox(width: 10),
              Text('Record supplier bill'),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0284C7),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'Create document',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(width: 6),
            Icon(
              Icons.arrow_drop_down_rounded,
              color: Colors.white,
              size: 18,
            ),
          ],
        ),
      ),
    );
    final tabSelector = _FinanceTabBar(
      labels: labels,
      selectedIndex: _selectedTab,
      onSelect: (index) => setState(() {
        _selectedTab = index;
        _documentSearch = '';
        _documentStatusFilter = 'all';
      }),
    );
    final selectedContent = switch (_selectedTab) {
      0 => _buildOverview(
          context,
          companyId: companyId,
          memberUid: memberUid,
          companyName: companyName,
          invoices: invoices,
          purchaseOrders: purchaseOrders,
          bills: bills,
        ),
      1 => _buildDocumentRegister(
          context,
          title: 'Sales invoices',
          subtitle: 'Customer invoices and payment status.',
          items: invoices,
          companyName: companyName,
          companyId: companyId,
          memberUid: memberUid,
          kind: 'invoice',
        ),
      2 => _buildDocumentRegister(
          context,
          title: 'Purchase orders',
          subtitle: 'Purchase orders issued to suppliers.',
          items: purchaseOrders,
          companyName: companyName,
          companyId: companyId,
          memberUid: memberUid,
          kind: 'purchaseOrder',
        ),
      3 => _buildDocumentRegister(
          context,
          title: 'Supplier bills',
          subtitle: 'Bills received from suppliers and payment status.',
          items: bills,
          companyName: companyName,
          companyId: companyId,
          memberUid: memberUid,
          kind: 'bill',
        ),
      4 => _buildGstReturn(
          context,
          companyName: companyName,
          invoices: periodInvoices,
        ),
      _ => const FinancialAccountsScreen(),
    };

    if (widget.adminPortalLayout) {
      return AdminDashboardPanel(
        title: 'Finance',
        subtitle:
            'Company accounts, sales, purchasing, bills, and GST working papers.',
        action: createDocumentAction,
        contentBuilder: (context, isWide) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tabSelector,
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 16),
            financeDashboard,
            const SizedBox(height: 20),
            selectedContent,
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Finance',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Company accounts, sales, purchasing, bills, and GST working papers.',
                    style: TextStyle(
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              createDocumentAction,
            ],
          ),
          const SizedBox(height: 20),
          tabSelector,
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 16),
          financeDashboard,
          const SizedBox(height: 20),
          selectedContent,
        ],
      ),
    );
  }

  Widget _buildFinanceDashboard({
    required List<Map<String, dynamic>> documents,
    required List<Map<String, dynamic>> invoices,
    required List<Map<String, dynamic>> purchaseOrders,
    required List<Map<String, dynamic>> bills,
  }) {
    final now = DateTime.now();
    final periodStart = switch (_financePeriod) {
      'Today' => DateTime(now.year, now.month, now.day),
      'This Week' => DateTime(now.year, now.month, now.day - now.weekday + 1),
      'This Quarter' => DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1),
      'This Year' => DateTime(now.year),
      _ => DateTime(now.year, now.month),
    };
    final periodEnd = switch (_financePeriod) {
      'Today' => periodStart,
      'This Week' => periodStart.add(const Duration(days: 6)),
      'This Quarter' => DateTime(periodStart.year, periodStart.month + 3, 0),
      'This Year' => DateTime(now.year, 12, 31),
      _ => DateTime(now.year, now.month + 1, 0),
    };
    bool inPeriod(Map<String, dynamic> document) {
      final date = _issueDate(document);
      return !date.isBefore(periodStart) && !date.isAfter(now);
    }

    final periodInvoices = invoices.where(inPeriod).toList();
    final periodPurchaseOrders = purchaseOrders.where(inPeriod).toList();
    final bucketCount = switch (_financePeriod) {
      'Today' => 6,
      'This Week' => 7,
      'This Quarter' => 3,
      'This Year' => 12,
      _ => 5,
    };
    final invoiceCounts = List<int>.filled(bucketCount, 0);
    final purchaseOrderCounts = List<int>.filled(bucketCount, 0);
    final billCounts = List<int>.filled(bucketCount, 0);
    int bucketFor(Map<String, dynamic> document) {
      final date = _issueDate(document);
      if (_financePeriod == 'Today') return (date.hour ~/ 4).clamp(0, 5);
      if (_financePeriod == 'This Week') return date.weekday - 1;
      if (_financePeriod == 'This Year') return date.month - 1;
      if (_financePeriod == 'This Quarter') {
        return (date.month - periodStart.month).clamp(0, 2);
      }
      return ((date.day - 1) ~/ 7).clamp(0, 4);
    }

    for (final document in documents.where(inPeriod)) {
      final index = bucketFor(document);
      switch (document['kind']) {
        case 'invoice':
          invoiceCounts[index]++;
        case 'purchaseOrder':
          purchaseOrderCounts[index]++;
        case 'bill':
          billCounts[index]++;
      }
    }
    final activityLabels = switch (_financePeriod) {
      'Today' => const ['00', '04', '08', '12', '16', '20'],
      'This Week' => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
      'This Year' => List<String>.generate(
          12,
          (index) => DateFormat('MMM').format(DateTime(now.year, index + 1)),
        ),
      'This Quarter' => List<String>.generate(
          3,
          (index) => DateFormat('MMM')
              .format(DateTime(periodStart.year, periodStart.month + index)),
        ),
      _ => const ['W1', 'W2', 'W3', 'W4', 'W5'],
    };
    final outstandingInvoices = invoices.where((doc) {
      final status = doc['status']?.toString();
      return status != 'paid' && status != 'draft';
    }).toList();
    final payableBills = bills.where((doc) {
      final status = doc['status']?.toString();
      return status != 'paid' && status != 'draft';
    }).toList();
    double totalOf(List<Map<String, dynamic>> items, String key) =>
        items.fold<double>(0, (total, item) => total + _number(item[key]));
    final periodTax = periodInvoices.fold<double>(
      0,
      (total, invoice) =>
          total +
          (invoice.containsKey('taxTotal')
              ? _number(invoice['taxTotal'])
              : _number(invoice['cgst']) +
                  _number(invoice['sgst']) +
                  _number(invoice['igst'])),
    );

    final kpis = <_FinanceKpi>[
      _FinanceKpi(
        label: 'Sales this period',
        value: _currency.format(totalOf(periodInvoices, 'total')),
        description: '${periodInvoices.length} sales invoices',
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF2D8BCB),
        tab: 1,
      ),
      _FinanceKpi(
        label: 'Open receivables',
        value: _currency.format(totalOf(outstandingInvoices, 'total')),
        description:
            'Current balance • ${outstandingInvoices.length} unpaid invoices',
        icon: Icons.call_received_rounded,
        color: const Color(0xFFF59E0B),
        tab: 1,
      ),
      _FinanceKpi(
        label: 'Purchase order value',
        value: _currency.format(totalOf(periodPurchaseOrders, 'total')),
        description: '${periodPurchaseOrders.length} this period',
        icon: Icons.shopping_cart_outlined,
        color: const Color(0xFF7C3AED),
        tab: 2,
      ),
      _FinanceKpi(
        label: 'Bills payable',
        value: _currency.format(totalOf(payableBills, 'total')),
        description:
            'Current balance • ${payableBills.length} unpaid supplier bills',
        icon: Icons.payments_outlined,
        color: const Color(0xFFEF4444),
        tab: 3,
      ),
      _FinanceKpi(
        label: 'GST on sales',
        value: _currency.format(periodTax),
        description: 'Tax on invoices this period',
        icon: Icons.account_balance_outlined,
        color: const Color(0xFF0F9D8A),
        tab: 4,
      ),
      _FinanceKpi(
        label: 'Finance documents',
        value: '${documents.length}',
        description: 'All-time document count',
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF64748B),
        tab: 0,
      ),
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
                  'Finance overview',
                  style: TextStyle(
                    color: Color(0xFF334155),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_dateFormat.format(periodStart)} – ${_dateFormat.format(periodEnd)}',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Activity through ${_dateFormat.format(now)}',
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _financePeriods
                  .map(
                    (period) => ChoiceChip(
                      label: Text(period),
                      selected: _financePeriod == period,
                      onSelected: (_) =>
                          setState(() => _financePeriod = period),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _FinanceActivityChart(
          labels: activityLabels,
          invoices: invoiceCounts,
          purchaseOrders: purchaseOrderCounts,
          bills: billCounts,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: kpis
              .map(
                (kpi) => _FinanceKpiCard(
                  kpi: kpi,
                  onTap: () => setState(() {
                    _selectedTab = kpi.tab;
                    _documentSearch = '';
                    _documentStatusFilter = 'all';
                  }),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildOverview(
    BuildContext context, {
    required String companyId,
    required String memberUid,
    required String companyName,
    required List<Map<String, dynamic>> invoices,
    required List<Map<String, dynamic>> purchaseOrders,
    required List<Map<String, dynamic>> bills,
  }) {
    final recent = [...invoices, ...purchaseOrders, ...bills]
      ..sort((a, b) => _issueDate(b).compareTo(_issueDate(a)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionCard(
          title: 'Finance workspace',
          subtitle:
              'Create and print business documents, track payment status, and prepare GST data.',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _quickAction(
                context,
                label: 'New sales invoice',
                icon: Icons.receipt_long_rounded,
                onTap: () => _showDocumentDialog(
                  context,
                  companyId: companyId,
                  memberUid: memberUid,
                  kind: 'invoice',
                ),
              ),
              _quickAction(
                context,
                label: 'New purchase order',
                icon: Icons.shopping_cart_outlined,
                onTap: () => _showDocumentDialog(
                  context,
                  companyId: companyId,
                  memberUid: memberUid,
                  kind: 'purchaseOrder',
                ),
              ),
              _quickAction(
                context,
                label: 'Record supplier bill',
                icon: Icons.request_quote_outlined,
                onTap: () => _showDocumentDialog(
                  context,
                  companyId: companyId,
                  memberUid: memberUid,
                  kind: 'bill',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedTab = 4),
                icon: const Icon(Icons.table_view_rounded),
                label: const Text('Prepare GST return data'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SectionCard(
          title: 'Recent finance documents',
          subtitle: 'Latest invoices, purchase orders, and bills.',
          child: recent.isEmpty
              ? const Text(
                  'No finance documents yet. Create one to get started.')
              : Column(
                  children: recent
                      .take(6)
                      .map(
                        (doc) => _documentTile(
                          context,
                          doc,
                          companyName: companyName,
                          companyId: companyId,
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: AppTheme.muted)),
                    const SizedBox(height: 4),
                    Text(value,
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
      );

  Widget _buildDocumentRegister(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> items,
    required String companyName,
    required String companyId,
    required String memberUid,
    required String kind,
  }) {
    final normalizedSearch = _documentSearch.trim().toLowerCase();
    final periodItems = items.where(_isInSelectedPeriod).toList();
    final periodRange = _selectedPeriodRange();
    final filteredItems = periodItems.where((doc) {
      final status = doc['status']?.toString() ?? 'draft';
      if (_documentStatusFilter != 'all' && status != _documentStatusFilter) {
        return false;
      }
      if (normalizedSearch.isEmpty) return true;
      final searchable =
          '${doc['number']} ${doc['partyName']} ${doc['partyGstin']} ${doc['description']} ${doc['projectName']}'
              .toLowerCase();
      return searchable.contains(normalizedSearch);
    }).toList();

    return SectionCard(
      title: title,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Showing ${_dateFormat.format(periodRange.$1)} through today.',
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => _showDocumentDialog(
              context,
              companyId: companyId,
              memberUid: memberUid,
              kind: kind,
            ),
            icon: const Icon(Icons.add_rounded),
            label: Text('Create ${_documentKinds[kind]!.toLowerCase()}'),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  onChanged: (value) => setState(() => _documentSearch = value),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search number, party, GSTIN',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  initialValue: _documentStatusFilter,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All statuses')),
                    DropdownMenuItem(value: 'draft', child: Text('Draft')),
                    DropdownMenuItem(value: 'unpaid', child: Text('Unpaid')),
                    DropdownMenuItem(value: 'paid', child: Text('Paid')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _documentStatusFilter = value);
                    }
                  },
                ),
              ),
              Text(
                '${filteredItems.length} documents',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (filteredItems.isEmpty)
            Text(
              periodItems.isEmpty
                  ? 'No documents in this register for the selected period.'
                  : 'No documents match the current search and status filter.',
            )
          else
            ...filteredItems.map(
              (doc) => _documentTile(
                context,
                doc,
                companyName: companyName,
                companyId: companyId,
              ),
            ),
        ],
      ),
    );
  }

  Widget _documentTile(
    BuildContext context,
    Map<String, dynamic> doc, {
    required String companyName,
    required String companyId,
  }) {
    final kind = doc['kind']?.toString() ?? '';
    final status = doc['status']?.toString() ?? 'draft';
    final docId = doc['id']?.toString() ?? '';
    final statusColor = switch (status) {
      'paid' => const Color(0xFF16A34A),
      'unpaid' => const Color(0xFFF59E0B),
      'draft' => const Color(0xFF64748B),
      _ => const Color(0xFF2D8BCB),
    };
    final details = InkWell(
      onTap: () => _showDocumentDetails(
        context,
        doc,
        companyName: companyName,
        companyId: companyId,
      ),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFFEAF2F9),
              child: Icon(
                kind == 'invoice'
                    ? Icons.receipt_long_rounded
                    : kind == 'purchaseOrder'
                        ? Icons.shopping_cart_outlined
                        : Icons.request_quote_outlined,
                size: 18,
                color: const Color(0xFF2D8BCB),
              ),
            ),
            const SizedBox(width: 10),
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
                        doc['number']?.toString() ?? 'Document',
                        style: const TextStyle(
                          color: Color(0xFF1D70B8),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        doc['partyName']?.toString() ?? '',
                        style: const TextStyle(
                          color: Color(0xFF334155),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_documentKinds[kind] ?? 'Finance document'} • '
                    '${_dateFormat.format(_issueDate(doc))}'
                    '${(doc['projectName']?.toString().isNotEmpty ?? false) ? ' • ${doc['projectName']}' : ''}'
                    '${(doc['partyGstin']?.toString().isNotEmpty ?? false) ? ' • ${doc['partyGstin']}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: statusColor,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final amount = Text(
      _currency.format(_number(doc['total'])),
      style: const TextStyle(
        color: Color(0xFF1E293B),
        fontSize: 13,
        fontWeight: FontWeight.w800,
      ),
    );
    final actions = Wrap(
      spacing: 2,
      children: [
        IconButton(
          tooltip: 'Print / save PDF',
          onPressed: () => _printDocument(doc, companyName),
          icon: const Icon(Icons.print_outlined),
        ),
        if ((kind == 'invoice' || kind == 'bill') && status != 'paid')
          IconButton(
            tooltip: 'Mark as paid',
            onPressed:
                docId.isEmpty ? null : () => _markAsPaid(companyId, docId),
            icon: const Icon(
              Icons.check_circle_outline_rounded,
              color: Color(0xFF16A34A),
            ),
          ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                details,
                Padding(
                  padding: const EdgeInsets.only(left: 48, top: 4),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [statusBadge, amount, actions],
                  ),
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 5, child: details),
              const SizedBox(width: 16),
              statusBadge,
              const SizedBox(width: 16),
              SizedBox(width: 130, child: amount),
              actions,
            ],
          );
        },
      ),
    );
  }

  Future<void> _showDocumentDetails(
    BuildContext context,
    Map<String, dynamic> doc, {
    required String companyName,
    required String companyId,
  }) async {
    final kind = doc['kind']?.toString() ?? '';
    final status = doc['status']?.toString() ?? 'draft';
    final documentId = doc['id']?.toString() ?? '';
    final details = <(String, String)>[
      ('Document No.', doc['number']?.toString() ?? 'Not recorded'),
      ('Document Type', _documentKinds[kind] ?? 'Finance document'),
      ('Issue Date', _dateFormat.format(_issueDate(doc))),
      ('Status', status.toUpperCase()),
      if (doc['projectName']?.toString().isNotEmpty == true)
        ('Project', doc['projectName'].toString()),
      ('Customer / Supplier', doc['partyName']?.toString() ?? 'Not provided'),
      ('GSTIN', doc['partyGstin']?.toString() ?? 'Not provided'),
      ('Place of Supply', doc['placeOfSupply']?.toString() ?? 'Not provided'),
      ('Description', doc['description']?.toString() ?? 'Not provided'),
      ('Taxable Value', _currency.format(_number(doc['taxableValue']))),
      ('GST Rate', '${_number(doc['gstRate']).toStringAsFixed(2)}%'),
      ('CGST', _currency.format(_number(doc['cgst']))),
      ('SGST', _currency.format(_number(doc['sgst']))),
      ('IGST', _currency.format(_number(doc['igst']))),
      ('Total', _currency.format(_number(doc['total']))),
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(18),
        title: Text(
          '${_documentKinds[kind] ?? 'Finance document'} details',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final (label, value) in details)
                  _FinanceDetailRow(label: label, value: value),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _printDocument(doc, companyName);
            },
            icon: const Icon(Icons.print_outlined),
            label: const Text('Print / save PDF'),
          ),
          if ((kind == 'invoice' || kind == 'bill') && status != 'paid')
            FilledButton.icon(
              onPressed: documentId.isEmpty
                  ? null
                  : () {
                      Navigator.pop(dialogContext);
                      _markAsPaid(companyId, documentId);
                    },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Mark as paid'),
            ),
        ],
      ),
    );
  }

  Widget _buildGstReturn(
    BuildContext context, {
    required String companyName,
    required List<Map<String, dynamic>> invoices,
  }) {
    final taxableTotal = invoices.fold<double>(
      0,
      (total, invoice) => total + _number(invoice['taxableValue']),
    );
    final taxTotal = invoices.fold<double>(
      0,
      (total, invoice) => total + _number(invoice['taxTotal']),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionCard(
          title: 'GSTR-1 preparation',
          subtitle: 'Outward sales invoices grouped by invoice date.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => setState(
                      () => _gstMonth =
                          DateTime(_gstMonth.year, _gstMonth.month - 1),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text(
                    _monthFormat.format(_gstMonth),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => setState(
                      () => _gstMonth =
                          DateTime(_gstMonth.year, _gstMonth.month + 1),
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _summaryCard('Invoices', '${invoices.length}',
                      Icons.receipt_long_rounded),
                  _summaryCard('Taxable value', _currency.format(taxableTotal),
                      Icons.currency_rupee_rounded),
                  _summaryCard('GST collected', _currency.format(taxTotal),
                      Icons.account_balance_rounded),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: invoices.isEmpty
                    ? null
                    : () => _exportGstCsv(invoices, _gstMonth),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Export GST working-paper CSV'),
              ),
              const SizedBox(height: 12),
              const Text(
                'This export is a preparation worksheet, not a GSTN portal upload file '
                'or tax filing. Reconcile GSTIN, place of supply, invoice classification, '
                'and the current GSTN schema with your accountant before filing.',
                style: TextStyle(color: AppTheme.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Invoices for ${_monthFormat.format(_gstMonth)}',
          subtitle:
              'Only sales invoices dated in this selected month are included.',
          child: invoices.isEmpty
              ? const Text('No sales invoices found for this period.')
              : Column(
                  children: invoices
                      .map(
                        (doc) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${doc['number']} • ${doc['partyName']}'),
                          subtitle: Text(
                            '${doc['partyGstin'] ?? 'GSTIN not provided'} • ${doc['placeOfSupply'] ?? 'Place of supply not provided'}',
                          ),
                          trailing:
                              Text(_currency.format(_number(doc['total']))),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  Future<void> _showDocumentDialog(
    BuildContext context, {
    required String companyId,
    required String memberUid,
    required String kind,
    String? projectId,
  }) async {
    await showFinanceDocumentCreationDialog(
      context,
      companyId: companyId,
      memberUid: memberUid,
      kind: kind,
      projects: ref.read(workspaceProvider).projects,
      initialProjectId: projectId,
    );
  }

  Future<void> _printDocument(
    Map<String, dynamic> doc,
    String companyName,
  ) async {
    try {
      final bytes = await FinanceDocumentPdfBuilder.build(
        companyName: companyName,
        documentType: _documentKinds[doc['kind']] ?? 'Finance document',
        documentNumber: doc['number']?.toString() ?? '',
        partyName: doc['partyName']?.toString() ?? '',
        partyGstin: doc['partyGstin']?.toString() ?? '',
        description: doc['description']?.toString() ?? '',
        placeOfSupply: doc['placeOfSupply']?.toString() ?? '',
        issueDate: _issueDate(doc),
        taxableValue: _number(doc['taxableValue']),
        gstRate: _number(doc['gstRate']),
        cgst: _number(doc['cgst']),
        sgst: _number(doc['sgst']),
        igst: _number(doc['igst']),
        total: _number(doc['total']),
      );
      await Printing.layoutPdf(
        name: '${doc['number'] ?? 'finance_document'}.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not print document: $error')),
        );
      }
    }
  }

  Future<void> _markAsPaid(String companyId, String documentId) async {
    try {
      await FirebaseFirestore.instance
          .doc('companies/$companyId/financialDocuments/$documentId')
          .update({
        'status': 'paid',
        'paidAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update payment status: $error')),
        );
      }
    }
  }

  Future<void> _exportGstCsv(
    List<Map<String, dynamic>> invoices,
    DateTime month,
  ) async {
    const headers = [
      'GSTIN/UIN of Recipient',
      'Receiver Name',
      'Invoice Number',
      'Invoice Date',
      'Invoice Value',
      'Place Of Supply',
      'Reverse Charge',
      'Invoice Type',
      'Rate',
      'Taxable Value',
      'IGST Amount',
      'CGST Amount',
      'SGST Amount',
      'Cess Amount',
    ];
    final rows = <List<String>>[
      headers,
      ...invoices.map(
        (invoice) => [
          invoice['partyGstin']?.toString() ?? '',
          invoice['partyName']?.toString() ?? '',
          invoice['number']?.toString() ?? '',
          _dateFormat.format(_issueDate(invoice)),
          _number(invoice['total']).toStringAsFixed(2),
          invoice['placeOfSupply']?.toString() ?? '',
          'N',
          (invoice['partyGstin']?.toString().isNotEmpty ?? false)
              ? 'B2B'
              : 'B2C',
          _number(invoice['gstRate']).toStringAsFixed(2),
          _number(invoice['taxableValue']).toStringAsFixed(2),
          _number(invoice['igst']).toStringAsFixed(2),
          _number(invoice['cgst']).toStringAsFixed(2),
          _number(invoice['sgst']).toStringAsFixed(2),
          '0.00',
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save GST working-paper CSV',
        fileName:
            'GSTR1_working_paper_${DateFormat('yyyy_MM').format(month)}.csv',
        type: FileType.custom,
        allowedExtensions: const ['csv'],
        bytes: Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]),
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('GST working-paper CSV saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export GST working paper: $error')),
        );
      }
    }
  }

  String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';

  List<Map<String, dynamic>> _ofKind(
    List<Map<String, dynamic>> documents,
    String kind,
  ) =>
      documents.where((doc) => doc['kind'] == kind).toList();

  bool _isInSelectedMonth(Map<String, dynamic> invoice) {
    final date = _issueDate(invoice);
    return date.year == _gstMonth.year && date.month == _gstMonth.month;
  }

  (DateTime, DateTime) _selectedPeriodRange() {
    final now = DateTime.now();
    final start = switch (_financePeriod) {
      'Today' => DateTime(now.year, now.month, now.day),
      'This Week' => DateTime(now.year, now.month, now.day - now.weekday + 1),
      'This Quarter' => DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1),
      'This Year' => DateTime(now.year),
      _ => DateTime(now.year, now.month),
    };
    final end = switch (_financePeriod) {
      'Today' => start,
      'This Week' => start.add(const Duration(days: 6)),
      'This Quarter' => DateTime(start.year, start.month + 3, 0),
      'This Year' => DateTime(now.year, 12, 31),
      _ => DateTime(now.year, now.month + 1, 0),
    };
    return (start, end);
  }

  bool _isInSelectedPeriod(Map<String, dynamic> document) {
    final now = DateTime.now();
    final start = _selectedPeriodRange().$1;
    final date = _issueDate(document);
    return !date.isBefore(start) && !date.isAfter(now);
  }

  DateTime _issueDate(Map<String, dynamic> doc) {
    final value = doc['issueDate']?.toString();
    return value == null
        ? DateTime.now()
        : DateTime.tryParse(value) ?? DateTime.now();
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _FinanceKpiCard extends StatelessWidget {
  const _FinanceKpiCard({
    required this.kpi,
    required this.onTap,
  });

  final _FinanceKpi kpi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 205,
        child: Material(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              constraints: const BoxConstraints(minHeight: 128),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: kpi.color.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(kpi.icon, color: kpi.color, size: 19),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.arrow_outward_rounded,
                        color: kpi.color,
                        size: 16,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    kpi.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    kpi.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    kpi.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _FinanceActivityChart extends StatelessWidget {
  const _FinanceActivityChart({
    required this.labels,
    required this.invoices,
    required this.purchaseOrders,
    required this.bills,
  });

  final List<String> labels;
  final List<int> invoices;
  final List<int> purchaseOrders;
  final List<int> bills;

  static const _invoiceColor = Color(0xFF2D8BCB);
  static const _orderColor = Color(0xFF7C3AED);
  static const _billColor = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    var maxCount = 1;
    for (var index = 0; index < labels.length; index++) {
      if (invoices[index] > maxCount) maxCount = invoices[index];
      if (purchaseOrders[index] > maxCount) {
        maxCount = purchaseOrders[index];
      }
      if (bills[index] > maxCount) maxCount = bills[index];
    }

    double barHeight(int count) =>
        (count / maxCount * 86).clamp(2, 86).toDouble();
    final barWidth = labels.length > 7 ? 4.0 : 7.0;
    final barGap = labels.length > 7 ? 1.0 : 2.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFDFE),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              const Text(
                'Finance document activity',
                style: TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  _legend(_invoiceColor, 'Invoices'),
                  _legend(_orderColor, 'Purchase orders'),
                  _legend(_billColor, 'Bills'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 126,
            child: Stack(
              children: [
                for (var line = 0; line < 4; line++)
                  Positioned(
                    top: 8.0 + line * 26,
                    left: 0,
                    right: 0,
                    child: const Divider(
                      height: 1,
                      color: Color(0xFFE8EDF3),
                    ),
                  ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List.generate(
                        labels.length,
                        (index) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      _bar(
                                        barHeight(invoices[index]),
                                        _invoiceColor,
                                        barWidth,
                                      ),
                                      SizedBox(width: barGap),
                                      _bar(
                                        barHeight(purchaseOrders[index]),
                                        _orderColor,
                                        barWidth,
                                      ),
                                      SizedBox(width: barGap),
                                      _bar(
                                        barHeight(bills[index]),
                                        _billColor,
                                        barWidth,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  labels[index],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 9,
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
      ),
    );
  }

  Widget _bar(double height, Color color, double width) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      );

  Widget _legend(Color color, String label) => Row(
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
}

class _FinanceTabBar extends StatelessWidget {
  const _FinanceTabBar({
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(
            labels.length,
            (index) {
              final selected = selectedIndex == index;
              return InkWell(
                onTap: () => onSelect(index),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected
                            ? const Color(0xFF2D8BCB)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    labels[index],
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFF1D70B8)
                          : const Color(0xFF64748B),
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _FinanceDetailRow extends StatelessWidget {
  const _FinanceDetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final labelCell = Container(
              padding: const EdgeInsets.all(10),
              color: const Color(0xFFF3F4F6),
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
            final valueCell = Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: const Color(0xFFFAFAFA),
              child: SelectableText(
                value.isEmpty ? 'Not provided' : value,
                style: const TextStyle(
                  color: Color(0xFF475569),
                  fontSize: 11.5,
                ),
              ),
            );
            if (constraints.maxWidth < 480) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [labelCell, valueCell],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 170, child: labelCell),
                Expanded(child: valueCell),
              ],
            );
          },
        ),
      );
}
