import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/platform/android_file_picker_service.dart';
import '../../../core/services/onesignal_api_service.dart';
import '../../../data/cloudinary/cloudinary_upload_service.dart';

class _TicketTypeOption {
  const _TicketTypeOption({
    required this.category,
    required this.team,
    required this.teamLabel,
    required this.prefix,
  });

  final String category;
  final String team;
  final String teamLabel;
  final String prefix;
}

const _ticketTypes = <_TicketTypeOption>[
  _TicketTypeOption(
      category: 'IT Support',
      team: 'itSupport',
      teamLabel: 'IT Support',
      prefix: 'IT'),
  _TicketTypeOption(
      category: 'Installation / Setup',
      team: 'itSupport',
      teamLabel: 'IT Installation',
      prefix: 'INS'),
  _TicketTypeOption(
      category: 'QA / Bug Report',
      team: 'qualityAssurance',
      teamLabel: 'QA / Testing',
      prefix: 'QA'),
  _TicketTypeOption(
      category: 'Project / Delivery Blocker',
      team: 'projectManagement',
      teamLabel: 'Project Management',
      prefix: 'PRJ'),
  _TicketTypeOption(
      category: 'Access / Permission',
      team: 'itSupport',
      teamLabel: 'IT & Access',
      prefix: 'ACC'),
  _TicketTypeOption(
      category: 'Infrastructure / DevOps',
      team: 'devOps',
      teamLabel: 'DevOps / Infrastructure',
      prefix: 'OPS'),
  _TicketTypeOption(
      category: 'Production Incident',
      team: 'incidentResponse',
      teamLabel: 'Incident Response',
      prefix: 'INC'),
  _TicketTypeOption(
      category: 'Security / Compliance',
      team: 'security',
      teamLabel: 'Security / Admin',
      prefix: 'SEC'),
  _TicketTypeOption(
      category: 'Data / Reporting',
      team: 'projectManagement',
      teamLabel: 'Project Management',
      prefix: 'DATA'),
];

class TicketsScreen extends ConsumerStatefulWidget {
  const TicketsScreen({super.key, this.showBackButton = false});

  final bool showBackButton;

  static Future<void> showCreateTicketModal(
      BuildContext context, WidgetRef ref) async {
    final workspace = ref.read(workspaceProvider);
    final member = workspace.currentMember;
    final companyId = workspace.company.companyId.trim();
    if (!AppConfig.useFirebase) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connect Firebase to create a support ticket.'),
        ),
      );
      return;
    }
    if (companyId.isEmpty || companyId == 'platform') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Select a company workspace to raise a support ticket.')),
      );
      return;
    }

    final subject = TextEditingController();
    final description = TextEditingController();
    final attachmentUrl = TextEditingController();
    PickedBusinessFile? pickedAttachment;
    final canRaiseExpandedTypes =
        _TicketsScreenState._expandedTicketRaiserRoles.contains(member.role);
    final availableTypes = canRaiseExpandedTypes
        ? _ticketTypes
        : <_TicketTypeOption>[
            _ticketTypes.first,
            _ticketTypes[1],
            _ticketTypes[4]
          ];
    String selectedCategory = availableTypes.first.category;
    String priority = 'high';

    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocalState) {
          final selectedType = availableTypes.firstWhere(
            (type) => type.category == selectedCategory,
            orElse: () => availableTypes.first,
          );
          return AlertDialog(
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
            actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            title: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFE8F0FF),
                  child: Icon(Icons.support_agent_rounded,
                      color: Color(0xFF2556D8)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    canRaiseExpandedTypes
                        ? 'Raise Support / Operations Ticket'
                        : 'Raise Support Ticket',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 600,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFD7E7FF)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              size: 18, color: Color(0xFF2556D8)),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Routes to: ${selectedType.teamLabel}. Track ticket details and full status history from the Support Tickets dashboard.',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF24446F)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      decoration: const InputDecoration(
                          labelText: 'Ticket Category',
                          border: OutlineInputBorder()),
                      items: availableTypes
                          .map((type) => DropdownMenuItem<String>(
                                value: type.category,
                                child: Text(type.category),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setLocalState(() => selectedCategory = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: subject,
                      maxLength: 100,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Subject / Issue Summary',
                        hintText:
                            'Example: Installation Issue / Some intermittent internet issues',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: description,
                      minLines: 4,
                      maxLines: 7,
                      maxLength: 1500,
                      decoration: const InputDecoration(
                        labelText: 'Ticket Description',
                        hintText:
                            'Explain what happened, impact, when it started, and any error or evidence...',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: priority,
                      decoration: const InputDecoration(
                          labelText: 'Priority', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(
                            value: 'low', child: Text('Low — general request')),
                        DropdownMenuItem(
                            value: 'medium',
                            child: Text('Normal / Medium — work affected')),
                        DropdownMenuItem(
                            value: 'high', child: Text('High — work blocked')),
                        DropdownMenuItem(
                            value: 'urgent',
                            child: Text('Urgent — critical incident / outage')),
                      ],
                      onChanged: (value) {
                        if (value != null)
                          setLocalState(() => priority = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: attachmentUrl,
                      decoration: const InputDecoration(
                        labelText: 'External File Link / Reference (optional)',
                        hintText: 'Paste a link if the file is already hosted',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final picked =
                              await AndroidFilePickerService.pickBusinessFile();
                          if (picked == null || !context.mounted) return;
                          if (picked.sizeBytes >
                              AndroidFilePickerService.maxBusinessFileBytes) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Attachments must be 25 MB or smaller.'),
                              ),
                            );
                            return;
                          }
                          if (!AndroidFilePickerService.allowedMimeTypes
                              .contains(picked.mimeType)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Unsupported file type. Choose an image, PDF, Word, Excel, or text file.'),
                              ),
                            );
                            return;
                          }
                          setLocalState(() => pickedAttachment = picked);
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content:
                                      Text('Could not select file: $error')),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.upload_file_rounded),
                      label: Text(
                        pickedAttachment == null
                            ? 'Choose local file to upload'
                            : 'Replace selected file',
                      ),
                    ),
                    if (pickedAttachment != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.attach_file_rounded, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${pickedAttachment!.name} (${(pickedAttachment!.sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB)',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove attachment',
                            onPressed: () =>
                                setLocalState(() => pickedAttachment = null),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const Text(
                        'This file will be uploaded to Cloudinary and attached to the ticket.',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel')),
              FilledButton.icon(
                onPressed: () {
                  if (subject.text.trim().length < 4 ||
                      description.text.trim().length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Add a clear subject and ticket description.')),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                icon: const Icon(Icons.send_rounded),
                label: const Text('Raise Ticket'),
              ),
            ],
          );
        },
      ),
    );

    if (submitted != true || !context.mounted) {
      subject.dispose();
      description.dispose();
      attachmentUrl.dispose();
      return;
    }

    var isUploadingAttachment = false;
    try {
      final authUid = FirebaseAuth.instance.currentUser?.uid;
      if (authUid == null || authUid.isEmpty) {
        throw StateError('Sign in again before raising a support ticket.');
      }
      final now = DateTime.now();
      final ticketType = availableTypes.firstWhere(
        (type) => type.category == selectedCategory,
        orElse: () => availableTypes.first,
      );
      final docRef = FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('tickets')
          .doc();
      final datePrefix = DateFormat('yyyyMM').format(now);
      final tail = now.millisecondsSinceEpoch.toString();
      final ticketNumber = '$datePrefix-${tail.substring(tail.length - 4)}';
      final requesterName = member.displayName.trim().isEmpty
          ? workspace.user.email
          : member.displayName.trim();
      var attach = attachmentUrl.text.trim();
      var attachmentName = '';
      var attachmentPublicId = '';
      var attachmentContentType = '';
      final localFile = pickedAttachment;
      if (localFile != null) {
        isUploadingAttachment = true;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Uploading ${localFile.name} to Cloudinary…'),
              duration: const Duration(minutes: 2),
            ),
          );
        }
        final result = await CloudinaryUploadService().uploadFile(
          bytes: localFile.bytes,
          fileName: localFile.name,
          contentType: localFile.mimeType,
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
        isUploadingAttachment = false;
        attach = result.secureUrl;
        attachmentName = localFile.name;
        attachmentPublicId = result.publicId;
        attachmentContentType = localFile.mimeType;
      }

      await docRef.set({
        'ticketId': docRef.id,
        'ticketNumber': ticketNumber,
        'companyId': companyId,
        'subject': subject.text.trim(),
        'description': description.text.trim(),
        'priority': priority,
        'status': 'open',
        'category': ticketType.category,
        'assignedTeam': ticketType.team,
        'assignedTeamLabel': ticketType.teamLabel,
        'attachmentUrl': attach,
        'attachmentName': attachmentName,
        'attachmentPublicId': attachmentPublicId,
        'attachmentContentType': attachmentContentType,
        'hoursWorked': 0,
        'createdBy': authUid,
        'createdByName': requesterName,
        'createdByEmail': workspace.user.email.trim(),
        'createdByRole': member.role.value,
        'source': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'assignedToId': '',
        'assignedToName': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      String? historyWarning;
      try {
        await docRef.collection('messages').add({
          'senderId': authUid,
          'senderName': 'User ($requesterName)',
          'senderRole': member.role.value,
          'body': description.text.trim(),
          'statusSnapshot': 'open',
          'attachmentUrl': attach,
          'attachmentName': attachmentName,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (error) {
        historyWarning = 'Ticket was created, but its initial history entry '
            'could not be saved: $error';
        debugPrint(historyWarning);
      }

      final supportRecipients = workspace.members
          .where((m) =>
              m.uid.trim().isNotEmpty &&
              m.uid != member.uid &&
              const <UserRole>{
                UserRole.superAdmin,
                UserRole.admin,
                UserRole.itAdmin,
                UserRole.devOps,
                UserRole.projectManager,
                UserRole.teamLead,
                UserRole.qaTester,
              }.contains(m.role))
          .map((m) => m.uid.trim())
          .toList();
      if (supportRecipients.isNotEmpty) {
        unawaited(OneSignalApiService.sendPushToUsers(
          companyId: companyId,
          recipientUids: supportRecipients,
          title: '[${ticketType.category}] Ticket #$ticketNumber',
          message: '$requesterName: ${subject.text.trim()}',
          additionalData: {
            'ticketId': docRef.id,
            'ticketNumber': ticketNumber,
            'category': ticketType.category,
            'type': 'supportTicket',
            'route': '/notifications',
          },
        ));
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              historyWarning ??
                  'Ticket #$ticketNumber raised successfully in ${ticketType.category}.',
            ),
            duration: Duration(seconds: historyWarning == null ? 4 : 8),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        if (isUploadingAttachment) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not raise ticket: $error')));
      }
    } finally {
      subject.dispose();
      description.dispose();
      attachmentUrl.dispose();
    }
  }

  @override
  ConsumerState<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends ConsumerState<TicketsScreen> {
  String _periodFilter = 'week'; // today, week, month, year
  String _boxFilter = 'all'; // all, overdue, active, requests, aging, resolved
  String _searchQuery = '';
  final _searchController = TextEditingController();
  bool _sortAsc = false;
  _TicketRecord? _selectedTicketForDetails;
  String? _ticketStreamKey;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _ticketStream;

  static const _queueViewerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
    UserRole.projectManager,
    UserRole.teamLead,
    UserRole.qaTester,
  };

  static const _ticketManagerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
  };

  static const _expandedTicketRaiserRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
    UserRole.teamLead,
    UserRole.qaTester,
    UserRole.projectManager,
  };

  bool _canViewQueue(UserRole role) => _queueViewerRoles.contains(role);
  bool _canManageTickets(UserRole role) => _ticketManagerRoles.contains(role);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  CollectionReference<Map<String, dynamic>> _ticketsRef(String companyId) =>
      FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('tickets');

  Stream<QuerySnapshot<Map<String, dynamic>>>? _streamForTickets({
    required String companyId,
    required String memberUid,
    required bool canViewQueue,
  }) {
    final key = '${AppConfig.useFirebase}|$companyId|$memberUid|$canViewQueue';
    if (key == _ticketStreamKey) return _ticketStream;

    _ticketStreamKey = key;
    if (!AppConfig.useFirebase ||
        companyId.isEmpty ||
        companyId == 'platform') {
      _ticketStream = null;
      return null;
    }

    Query<Map<String, dynamic>> query = _ticketsRef(companyId);
    if (!canViewQueue) {
      query = query.where('createdBy', isEqualTo: memberUid);
    }
    _ticketStream = query.snapshots();
    return _ticketStream;
  }

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(workspaceProvider);
    final member = workspace.currentMember;
    final companyId = workspace.company.companyId.trim();
    final canViewQueue = _canViewQueue(member.role);
    final canManage = _canManageTickets(member.role);

    final stream = _streamForTickets(
      companyId: companyId,
      memberUid: member.uid,
      canViewQueue: canViewQueue,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: widget.showBackButton
          ? AppBar(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              title: Text(_selectedTicketForDetails != null
                  ? '#${_selectedTicketForDetails!.ticketNumber} Details'
                  : 'Support Tickets — MSP Desk'),
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () {
                  if (_selectedTicketForDetails != null) {
                    setState(() => _selectedTicketForDetails = null);
                  } else {
                    Navigator.maybePop(context);
                  }
                },
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            )
          : null,
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (stream == null) {
              return const Center(
                child: Text('Connect Firebase to view support tickets.'),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child:
                      Text('Could not load support tickets: ${snapshot.error}'),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final firestoreTickets =
                snapshot.data?.docs.map(_TicketRecord.fromDoc).toList() ??
                    <_TicketRecord>[];
            firestoreTickets.sort((a, b) {
              final byUpdate = b.updatedAt.compareTo(a.updatedAt);
              return byUpdate != 0
                  ? byUpdate
                  : b.createdAt.compareTo(a.createdAt);
            });

            final allTickets = firestoreTickets;

            // If a ticket is selected for the full #TicketNo Details view (image_57bb93.png),
            // keep it synced with live Firestore updates if available.
            if (_selectedTicketForDetails != null) {
              final updatedMatch = allTickets
                  .where((t) => t.id == _selectedTicketForDetails!.id)
                  .toList();
              final activeTicket = updatedMatch.isNotEmpty
                  ? updatedMatch.first
                  : _selectedTicketForDetails!;

              return _StructuredTicketDetailsView(
                ticket: activeTicket,
                companyId: companyId,
                currentUid: member.uid,
                currentName: member.displayName.trim().isEmpty
                    ? workspace.user.email
                    : member.displayName.trim(),
                currentRole: member.role,
                canManage: canManage,
                onBackToList: () =>
                    setState(() => _selectedTicketForDetails = null),
              );
            }

            final filtered = _applyFilters(allTickets);

            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                final hPad = isWide ? 24.0 : 14.0;

                return ListView(
                  padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 32),
                  children: [
                    // Top Dashboard Title & Raise Ticket CTA Bar
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'My Dashboard',
                            style: TextStyle(
                              color: Color(0xFF334155),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () =>
                              TicketsScreen.showCreateTicketModal(context, ref),
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              size: 18),
                          label: const Text(
                            'Raise New Ticket',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Main White MSP Manager Card Container (matches image_57bb5b.jpg)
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
                          // 1. My Stats + Period Filter Tabs + 3 Icon Metrics + Green Bar Chart (image_57bb5b.jpg)
                          _MspStatsAndChartSection(
                            tickets: allTickets,
                            periodFilter: _periodFilter,
                            selectedFilter: _boxFilter,
                            onPeriodChanged: (val) =>
                                setState(() => _periodFilter = val),
                            isWide: isWide,
                          ),
                          const SizedBox(height: 24),

                          // 2. 5 Interactive Filter KPI Boxes Row (image_57bb5b.jpg)
                          _MspTicketFilterBoxesRow(
                            tickets: allTickets,
                            selectedFilter: _boxFilter,
                            onSelectFilter: (val) =>
                                setState(() => _boxFilter = val),
                            isWide: isWide,
                          ),
                          const SizedBox(height: 22),

                          // 3. Queue Toolbar (showing count, sort, and search)
                          _MspQueueToolbar(
                            count: filtered.length,
                            sortAsc: _sortAsc,
                            searchController: _searchController,
                            searchQuery: _searchQuery,
                            onToggleSort: () =>
                                setState(() => _sortAsc = !_sortAsc),
                            onSearchChanged: (val) =>
                                setState(() => _searchQuery = val),
                          ),
                          const Divider(height: 1, color: Color(0xFFE2E8F0)),

                          // 4. Ticket Rows List (image_57bb5b.jpg)
                          if (filtered.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 36),
                              child: Center(
                                child: Column(
                                  children: [
                                    const Icon(
                                        Icons.confirmation_number_outlined,
                                        size: 38,
                                        color: Color(0xFF94A3B8)),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'No support tickets match this filter.',
                                      style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: () =>
                                          setState(() => _boxFilter = 'all'),
                                      child: const Text('Show all tickets'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            for (var i = 0; i < filtered.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                    height: 1, color: Color(0xFFE2E8F0)),
                              _MspTicketRowItem(
                                ticket: filtered[i],
                                companyName:
                                    workspace.company.name.trim().isEmpty
                                        ? 'Company Workspace'
                                        : workspace.company.name.trim(),
                                canManage: canManage,
                                onOpenDetails: () => setState(() =>
                                    _selectedTicketForDetails = filtered[i]),
                                onQuickStatusChange: (newStatus) =>
                                    _updateTicketStatus(
                                        companyId, filtered[i], newStatus),
                              ),
                            ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<_TicketRecord> _applyFilters(List<_TicketRecord> all) {
    var list = all.where((t) {
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase().replaceFirst('#', '');
        final searchable = <String>[
          t.id,
          t.ticketNumber,
          t.subject,
          t.description,
          t.category,
          t.assignedTeamLabel,
          t.priority,
          t.status,
          t.createdBy,
          t.createdByName,
          t.createdByEmail,
          t.assignedToId,
          t.assignedToName,
          t.attachmentName,
        ];
        final match = searchable.any(
          (value) => value.toLowerCase().contains(q),
        );
        if (!match) return false;
      }
      return _matchesTicketFilter(t, _boxFilter);
    }).toList();

    list.sort((a, b) {
      final byUpdate = a.updatedAt.compareTo(b.updatedAt);
      final byCreation = a.createdAt.compareTo(b.createdAt);
      final comparison = byUpdate != 0 ? byUpdate : byCreation;
      return _sortAsc ? comparison : -comparison;
    });
    return list;
  }

  Future<void> _updateTicketStatus(
      String companyId, _TicketRecord ticket, String newStatus) async {
    if (!AppConfig.useFirebase ||
        companyId.isEmpty ||
        companyId == 'platform') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Connect Firebase to update support tickets.'),
        ),
      );
      return;
    }
    try {
      final isClosed = newStatus == 'resolved' || newStatus == 'closed';
      await _ticketsRef(companyId).doc(ticket.id).update({
        'status': newStatus,
        'resolvedAt': isClosed ? FieldValue.serverTimestamp() : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e')),
        );
      }
    }
  }
}

// =============================================================================
// 1. MSP MANAGER STATS + 7-DAY BAR CHART SECTION (matches image_57bb5b.jpg)
// =============================================================================
class _MspStatsAndChartSection extends StatelessWidget {
  const _MspStatsAndChartSection({
    required this.tickets,
    required this.periodFilter,
    required this.selectedFilter,
    required this.onPeriodChanged,
    required this.isWide,
  });

  final List<_TicketRecord> tickets;
  final String periodFilter;
  final String selectedFilter;
  final ValueChanged<String> onPeriodChanged;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final startWindow = _periodStart(now, periodFilter);
    final dateRangeText =
        '${DateFormat('M/d/yyyy').format(startWindow)} 12:00 AM - ${DateFormat('M/d/yyyy').format(now)} 11:59 PM';

    final periodTickets = tickets
        .where((t) =>
            t.hasCreatedAt &&
            !t.createdAt.isBefore(startWindow) &&
            t.createdAt.isBefore(_periodEndExclusive(now, periodFilter)))
        .toList();
    final workedCount = periodTickets.where((t) => !_isClosedTicket(t)).length;
    final completedCount = tickets.where((t) {
      if (!_isClosedTicket(t)) return false;
      final resolvedAt = _ticketClosedAt(t);
      return !resolvedAt.isBefore(startWindow) &&
          resolvedAt.isBefore(_periodEndExclusive(now, periodFilter));
    }).length;
    final totalHours = periodTickets.fold<double>(
      0,
      (sum, ticket) => sum + ticket.hoursWorked,
    );

    final periodTabs = const [
      ('today', 'Today'),
      ('week', 'This Week'),
      ('month', 'This Month'),
      ('quarter', 'This Quarter'),
      ('year', 'This Year'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 10,
          spacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Stats',
                  style: TextStyle(
                    color: Color(0xFF334155),
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateRangeText,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tab in periodTabs)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => onPeriodChanged(tab.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: periodFilter == tab.$1
                              ? const Color(0xFF2B7BB9)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          tab.$2,
                          style: TextStyle(
                            color: periodFilter == tab.$1
                                ? Colors.white
                                : const Color(0xFF2B7BB9),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: _MspThreeMetricStack(
                  workedCount: workedCount,
                  completedCount: completedCount,
                  totalHours: totalHours,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: _MspTicketTrendChart(
                  tickets: tickets,
                  periodFilter: periodFilter,
                  selectedFilter: selectedFilter,
                ),
              ),
            ],
          )
        else
          Column(
            children: [
              _MspThreeMetricStack(
                workedCount: workedCount,
                completedCount: completedCount,
                totalHours: totalHours,
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 235,
                child: _MspTicketTrendChart(
                  tickets: tickets,
                  periodFilter: periodFilter,
                  selectedFilter: selectedFilter,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _MspThreeMetricStack extends StatelessWidget {
  const _MspThreeMetricStack({
    required this.workedCount,
    required this.completedCount,
    required this.totalHours,
  });

  final int workedCount;
  final int completedCount;
  final double totalHours;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MspStatRow(
          boxColor: const Color(0xFF3388C6),
          icon: Icons.confirmation_number_outlined,
          numberText: '$workedCount',
          labelText: 'TICKETS WORKED',
        ),
        const SizedBox(height: 6),
        _MspStatRow(
          boxColor: const Color(0xFF47A447),
          icon: Icons.check_box_outlined,
          numberText: '$completedCount',
          labelText: 'TICKETS COMPLETED',
        ),
        const SizedBox(height: 6),
        _MspStatRow(
          boxColor: const Color(0xFFF39C12),
          icon: Icons.access_time_rounded,
          numberText: totalHours.toStringAsFixed(2),
          labelText: 'HOURS WORKED',
        ),
      ],
    );
  }
}

class _MspStatRow extends StatelessWidget {
  const _MspStatRow({
    required this.boxColor,
    required this.icon,
    required this.numberText,
    required this.labelText,
  });

  final Color boxColor;
  final IconData icon;
  final String numberText;
  final String labelText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 44,
          decoration: BoxDecoration(
            color: boxColor,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Icon(icon, color: Colors.white, size: 25),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(color: Color(0xFF1E293B)),
              children: [
                TextSpan(
                  text: '$numberText ',
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0F172A),
                  ),
                ),
                TextSpan(
                  text: labelText,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

DateTime _periodStart(DateTime date, String period) {
  switch (period) {
    case 'today':
      return DateTime(date.year, date.month, date.day);
    case 'week':
      final today = DateTime(date.year, date.month, date.day);
      return today.subtract(Duration(days: today.weekday - DateTime.monday));
    case 'month':
      return DateTime(date.year, date.month);
    case 'quarter':
      final quarterStartMonth = ((date.month - 1) ~/ 3) * 3 + 1;
      return DateTime(date.year, quarterStartMonth);
    case 'year':
      return DateTime(date.year);
    default:
      return DateTime(date.year, date.month, date.day);
  }
}

DateTime _periodEndExclusive(DateTime date, String period) {
  final start = _periodStart(date, period);
  switch (period) {
    case 'today':
      return start.add(const Duration(days: 1));
    case 'week':
      return start.add(const Duration(days: 7));
    case 'month':
      return DateTime(start.year, start.month + 1);
    case 'quarter':
      return DateTime(start.year, start.month + 3);
    case 'year':
      return DateTime(start.year + 1);
    default:
      return start.add(const Duration(days: 1));
  }
}

DateTime _ticketClosedAt(_TicketRecord ticket) =>
    ticket.resolvedAt ?? ticket.updatedAt;

bool _isClosedTicket(_TicketRecord ticket) =>
    ticket.status == 'resolved' || ticket.status == 'closed';

bool _matchesTicketFilter(
  _TicketRecord ticket,
  String filter, {
  DateTime? now,
}) {
  final isClosed = _isClosedTicket(ticket);
  switch (filter) {
    case 'overdue':
      final currentTime = now ?? DateTime.now();
      return !isClosed &&
          (ticket.priority == 'high' ||
              ticket.priority == 'urgent' ||
              (ticket.hasCreatedAt &&
                  currentTime.difference(ticket.createdAt).inHours >= 24));
    case 'active':
      return !isClosed;
    case 'requests':
      return ticket.status == 'open';
    case 'aging':
      return ticket.status == 'inProgress' || ticket.status == 'waitingForUser';
    case 'resolved':
      return isClosed;
    default:
      return true;
  }
}

class _TicketTrendBucket {
  _TicketTrendBucket({
    required this.start,
    required this.end,
    required this.label,
  });

  final DateTime start;
  final DateTime end;
  final String label;
  int opened = 0;
  int closed = 0;
}

List<_TicketTrendBucket> _buildTrendBuckets(
  DateTime now,
  String period,
) {
  final start = _periodStart(now, period);
  final end = _periodEndExclusive(now, period);
  final buckets = <_TicketTrendBucket>[];

  if (period == 'today') {
    for (var hour = 0; hour < 24; hour++) {
      final bucketStart = start.add(Duration(hours: hour));
      buckets.add(_TicketTrendBucket(
        start: bucketStart,
        end: bucketStart.add(const Duration(hours: 1)),
        label: hour % 3 == 0 ? DateFormat('ha').format(bucketStart) : '',
      ));
    }
  } else if (period == 'week' || period == 'month') {
    for (var day = start;
        day.isBefore(end);
        day = day.add(const Duration(days: 1))) {
      buckets.add(_TicketTrendBucket(
        start: day,
        end: day.add(const Duration(days: 1)),
        label: period == 'week'
            ? DateFormat('EEE').format(day)
            : DateFormat('d').format(day),
      ));
    }
  } else {
    for (var month = start;
        month.isBefore(end);
        month = DateTime(month.year, month.month + 1)) {
      final bucketEnd = DateTime(month.year, month.month + 1);
      buckets.add(_TicketTrendBucket(
        start: month,
        end: bucketEnd,
        label: DateFormat('MMM').format(month),
      ));
    }
  }

  return buckets;
}

class _MspTicketTrendChart extends StatelessWidget {
  const _MspTicketTrendChart({
    required this.tickets,
    required this.periodFilter,
    required this.selectedFilter,
  });

  final List<_TicketRecord> tickets;
  final String periodFilter;
  final String selectedFilter;

  @override
  Widget build(BuildContext context) {
    final buckets = _buildTrendBuckets(DateTime.now(), periodFilter);
    final filteredTickets = tickets.where(
      (ticket) => _matchesTicketFilter(ticket, selectedFilter),
    );
    for (final ticket in filteredTickets) {
      final isClosed = _isClosedTicket(ticket);
      final eventDate = isClosed ? _ticketClosedAt(ticket) : ticket.createdAt;
      if (!ticket.hasCreatedAt && !isClosed) continue;
      for (final bucket in buckets) {
        if (eventDate.isBefore(bucket.start) ||
            !eventDate.isBefore(bucket.end)) {
          continue;
        }
        if (isClosed) {
          bucket.closed++;
        } else {
          bucket.opened++;
        }
        break;
      }
    }

    final maximum = buckets.fold<int>(
      0,
      (maxValue, bucket) => math.max(
        maxValue,
        math.max(bucket.opened, bucket.closed),
      ),
    );
    final axisMaximum =
        maximum <= 5 ? math.max(maximum, 1) : ((maximum + 3) ~/ 4) * 4;
    final filterLabel = switch (selectedFilter) {
      'overdue' => 'Overdue tickets',
      'active' => 'Active tickets',
      'requests' => 'Open requests',
      'aging' => 'Aging tickets',
      'resolved' => 'Resolved / completed tickets',
      _ => 'All tickets',
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        const bucketWidth = 42.0;
        const axisWidth = 38.0;
        final chartWidth = math.max(
          constraints.maxWidth,
          buckets.length * bucketWidth + axisWidth,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tickets opened / closed',
                    style: TextStyle(
                      color: Color(0xFF334155),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                _TicketChartLegend(color: Color(0xFF3388C6), label: 'Open'),
                const SizedBox(width: 12),
                _TicketChartLegend(color: Color(0xFF47A447), label: 'Closed'),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '$filterLabel · ${_periodLabel(periodFilter)}',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: chartWidth,
                child: Column(
                  children: [
                    SizedBox(
                      height: 150,
                      child: CustomPaint(
                        painter: _TicketTrendGridPainter(axisMaximum),
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: axisWidth,
                            top: 8,
                            bottom: 8,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < buckets.length; i++)
                                SizedBox(
                                  width: bucketWidth,
                                  height: 134,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      _TicketTrendBar(
                                        count: buckets[i].opened,
                                        maxCount: axisMaximum,
                                        color: const Color(0xFF3388C6),
                                        height: 132,
                                        label: 'Open',
                                        dateLabel: buckets[i].label,
                                      ),
                                      const SizedBox(width: 3),
                                      _TicketTrendBar(
                                        count: buckets[i].closed,
                                        maxCount: axisMaximum,
                                        color: const Color(0xFF47A447),
                                        height: 132,
                                        label: 'Closed',
                                        dateLabel: buckets[i].label,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const SizedBox(width: axisWidth),
                        for (final bucket in buckets)
                          SizedBox(
                            width: bucketWidth,
                            child: Text(
                              bucket.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _periodLabel(String period) => switch (period) {
      'today' => 'Today',
      'week' => 'This week',
      'month' => 'This month',
      'quarter' => 'This quarter',
      'year' => 'This year',
      _ => 'Selected period',
    };

class _TicketChartLegend extends StatelessWidget {
  const _TicketChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
        ),
      ],
    );
  }
}

class _TicketTrendBar extends StatelessWidget {
  const _TicketTrendBar({
    required this.count,
    required this.maxCount,
    required this.color,
    required this.height,
    required this.label,
    required this.dateLabel,
  });

  final int count;
  final int maxCount;
  final Color color;
  final double height;
  final String label;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox(width: 10);
    return Tooltip(
      message: '$dateLabel: $count $label ticket${count == 1 ? '' : 's'}',
      child: Container(
        width: 10,
        height: math.max(2, height * count / maxCount).toDouble(),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      ),
    );
  }
}

class _TicketTrendGridPainter extends CustomPainter {
  const _TicketTrendGridPainter(this.maxCount);

  final int maxCount;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0xFFE9EEF5)
      ..strokeWidth = 1;
    final textStyle = const TextStyle(
      color: Color(0xFF64748B),
      fontSize: 9,
      fontWeight: FontWeight.w600,
    );
    final axisWidth = 32.0;
    final chartTop = 8.0;
    final chartBottom = size.height - 8;
    final middleCount = maxCount ~/ 2;
    final ticks = <(int, double)>[
      (maxCount, chartTop),
      (middleCount, (chartTop + chartBottom) / 2),
      (0, chartBottom),
    ];

    for (final (value, y) in ticks) {
      canvas.drawLine(
        Offset(axisWidth, y),
        Offset(size.width, y),
        linePaint,
      );
      final painter = TextPainter(
        text: TextSpan(text: '$value', style: textStyle),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: axisWidth - 4);
      painter.paint(canvas, Offset(0, y - painter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _TicketTrendGridPainter oldDelegate) =>
      oldDelegate.maxCount != maxCount;
}

// =============================================================================
// 2. INTERACTIVE KPI FILTER BOXES ROW (matches image_57bb5b.jpg)
// =============================================================================
class _MspTicketFilterBoxesRow extends StatelessWidget {
  const _MspTicketFilterBoxesRow({
    required this.tickets,
    required this.selectedFilter,
    required this.onSelectFilter,
    required this.isWide,
  });

  final List<_TicketRecord> tickets;
  final String selectedFilter;
  final ValueChanged<String> onSelectFilter;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final overdueCount = tickets
        .where((t) => _matchesTicketFilter(t, 'overdue', now: now))
        .length;
    final activeCount =
        tickets.where((t) => _matchesTicketFilter(t, 'active')).length;
    final requestsCount =
        tickets.where((t) => _matchesTicketFilter(t, 'requests')).length;
    final agingCount =
        tickets.where((t) => _matchesTicketFilter(t, 'aging')).length;
    final resolvedCount =
        tickets.where((t) => _matchesTicketFilter(t, 'resolved')).length;

    final items = [
      (
        key: 'all',
        count: tickets.length,
        label: 'ALL TICKETS',
        valueColor: const Color(0xFF2B7BB9),
      ),
      (
        key: 'overdue',
        count: overdueCount,
        label: 'OVERDUE TICKETS',
        valueColor: const Color(0xFF2B7BB9),
      ),
      (
        key: 'active',
        count: activeCount,
        label: 'ACTIVE TICKETS',
        valueColor: const Color(0xFF2B7BB9),
      ),
      (
        key: 'requests',
        count: requestsCount,
        label: 'TICKET REQUESTS',
        valueColor: const Color(0xFF2B7BB9),
      ),
      (
        key: 'aging',
        count: agingCount,
        label: 'AGING TICKETS',
        valueColor: const Color(0xFFF39C12),
      ),
      (
        key: 'resolved',
        count: resolvedCount,
        label: 'RESOLVED / COMPLETED',
        valueColor: const Color(0xFF2B7BB9),
      ),
    ];

    if (!isWide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: 175,
                  child: _MspFilterBoxTile(
                    count: item.count,
                    label: item.label,
                    selected: selectedFilter == item.key,
                    unselectedNumberColor: item.valueColor,
                    onTap: () => onSelectFilter(item.key),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(
            child: _MspFilterBoxTile(
              count: items[i].count,
              label: items[i].label,
              selected: selectedFilter == items[i].key,
              unselectedNumberColor: items[i].valueColor,
              onTap: () => onSelectFilter(items[i].key),
            ),
          ),
        ],
      ],
    );
  }
}

class _MspFilterBoxTile extends StatelessWidget {
  const _MspFilterBoxTile({
    required this.count,
    required this.label,
    required this.selected,
    required this.unselectedNumberColor,
    required this.onTap,
  });

  final int count;
  final String label;
  final bool selected;
  final Color unselectedNumberColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBlue = const Color(0xFF2585C7);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: selected ? activeBlue : const Color(0xFFF5F6F8),
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 102,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? activeBlue : const Color(0xFFE5E9F0),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? Colors.white : unselectedNumberColor,
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : unselectedNumberColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (selected)
          CustomPaint(
            size: const Size(18, 9),
            painter: _DownTrianglePainter(color: activeBlue),
          )
        else
          const SizedBox(height: 9),
      ],
    );
  }
}

class _DownTrianglePainter extends CustomPainter {
  const _DownTrianglePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =============================================================================
// 3. MSP QUEUE TOOLBAR & TICKET ROW ITEM (matches image_57bb5b.jpg)
// =============================================================================
class _MspQueueToolbar extends StatelessWidget {
  const _MspQueueToolbar({
    required this.count,
    required this.sortAsc,
    required this.searchController,
    required this.searchQuery,
    required this.onToggleSort,
    required this.onSearchChanged,
  });

  final int count;
  final bool sortAsc;
  final TextEditingController searchController;
  final String searchQuery;
  final VoidCallback onToggleSort;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 10,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  border:
                      Border.all(color: const Color(0xFFCBD5E1), width: 1.4),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 18),
              Text(
                'Showing $count ${count == 1 ? 'ticket' : 'tickets'}',
                style: const TextStyle(
                  color: Color(0xFF475569),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 28),
              InkWell(
                onTap: onToggleSort,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Sort by ',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13,
                      ),
                    ),
                    const Text(
                      'Last Updated ',
                      style: TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Icon(
                      sortAsc
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 16,
                      color: const Color(0xFF334155),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(
            width: 250,
            height: 36,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Filter tickets by keyword or #ID...',
                hintStyle: const TextStyle(fontSize: 12),
                prefixIcon: const Icon(Icons.search_rounded, size: 17),
                suffixIcon: searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        onPressed: () {
                          searchController.clear();
                          onSearchChanged('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFDDE3EC)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MspTicketRowItem extends StatelessWidget {
  const _MspTicketRowItem({
    required this.ticket,
    required this.companyName,
    required this.canManage,
    required this.onOpenDetails,
    required this.onQuickStatusChange,
  });

  final _TicketRecord ticket;
  final String companyName;
  final bool canManage;
  final VoidCallback onOpenDetails;
  final ValueChanged<String> onQuickStatusChange;

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (ticket.status) {
      'inProgress' => 'In Progress',
      'waitingForUser' => 'Waiting for User',
      'resolved' => 'Resolved',
      'closed' => 'Closed',
      _ => 'Open',
    };
    final priorityLabel = switch (ticket.priority) {
      'urgent' => 'Urgent',
      'high' => 'High',
      'low' => 'Low',
      _ => 'Normal',
    };
    return InkWell(
      onTap: onOpenDetails,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 2),
        child: LayoutBuilder(
          builder: (context, box) {
            final isCompact = box.maxWidth < 680;

            final leftDetails = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      ticket.subject,
                      style: const TextStyle(
                        color: Color(0xFF1D70B8),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '#${ticket.ticketNumber}',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.business_rounded,
                        size: 15, color: Color(0xFF64748B)),
                    const SizedBox(width: 6),
                    Text(
                      companyName,
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      ticket.category,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded,
                        size: 15, color: Color(0xFF64748B)),
                    const SizedBox(width: 6),
                    Text(
                      ticket.createdByName,
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      ticket.assignedTeamLabel.toLowerCase(),
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            );

            final hoursWidget = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time_rounded,
                    size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ticket.hoursWorked.toStringAsFixed(2),
                      style: const TextStyle(
                        color: Color(0xFF334155),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'hours',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onOpenDetails,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        size: 17, color: Color(0xFF334155)),
                  ),
                ),
              ],
            );

            final rightMeta = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 96,
                      child: Text(
                        'Status/Priority:',
                        style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      statusLabel,
                      style: const TextStyle(
                          color: Color(0xFF1E293B),
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color:
                            priorityLabel == 'High' || priorityLabel == 'Urgent'
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        priorityLabel,
                        style: TextStyle(
                          color: priorityLabel == 'High' ||
                                  priorityLabel == 'Urgent'
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFF334155),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 96,
                      child: Text(
                        'Updated:',
                        style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      ticket.hasUpdatedAt
                          ? DateFormat('M/d/yyyy h:mm a')
                              .format(ticket.updatedAt.toLocal())
                          : 'Not recorded',
                      style: const TextStyle(
                          color: Color(0xFF334155),
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            );

            final actionsMenu = PopupMenuButton<String>(
              tooltip: 'Ticket actions',
              onSelected: (val) {
                if (val == 'details') {
                  onOpenDetails();
                } else {
                  onQuickStatusChange(val);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'details',
                  child: Text('Open #Ticket Details & History'),
                ),
                if (canManage) ...[
                  const PopupMenuItem(
                    value: 'inProgress',
                    child: Text('Mark as In Process'),
                  ),
                  const PopupMenuItem(
                    value: 'resolved',
                    child: Text('Mark as Resolved'),
                  ),
                ],
              ],
              child: Container(
                width: 30,
                height: 36,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Icon(Icons.arrow_drop_down_rounded,
                    color: Color(0xFF334155)),
              ),
            );

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  leftDetails,
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      hoursWidget,
                      actionsMenu,
                    ],
                  ),
                  const SizedBox(height: 10),
                  rightMeta,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3, right: 18),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: const Color(0xFFCBD5E1), width: 1.4),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Expanded(flex: 5, child: leftDetails),
                const SizedBox(width: 16),
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: hoursWidget,
                ),
                const SizedBox(width: 28),
                Expanded(flex: 4, child: rightMeta),
                const SizedBox(width: 10),
                actionsMenu,
              ],
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// 4. STRUCTURED #<TicketNo> DETAILS & TICKET HISTORY TABLE VIEW (image_57bb93.png)
// =============================================================================
class _StructuredTicketDetailsView extends StatefulWidget {
  const _StructuredTicketDetailsView({
    required this.ticket,
    required this.companyId,
    required this.currentUid,
    required this.currentName,
    required this.currentRole,
    required this.canManage,
    required this.onBackToList,
  });

  final _TicketRecord ticket;
  final String companyId;
  final String currentUid;
  final String currentName;
  final UserRole currentRole;
  final bool canManage;
  final VoidCallback onBackToList;

  @override
  State<_StructuredTicketDetailsView> createState() =>
      _StructuredTicketDetailsViewState();
}

class _StructuredTicketDetailsViewState
    extends State<_StructuredTicketDetailsView> {
  final _replyController = TextEditingController();
  final _attachmentController = TextEditingController();
  late String _selectedStatus;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.ticket.status;
  }

  @override
  void didUpdateWidget(covariant _StructuredTicketDetailsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ticket.status != widget.ticket.status) {
      _selectedStatus = widget.ticket.status;
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    _attachmentController.dispose();
    super.dispose();
  }

  DocumentReference<Map<String, dynamic>>? get _ticketRef {
    if (!AppConfig.useFirebase ||
        widget.companyId.isEmpty ||
        widget.companyId == 'platform') {
      return null;
    }
    return FirebaseFirestore.instance
        .collection('companies')
        .doc(widget.companyId)
        .collection('tickets')
        .doc(widget.ticket.id);
  }

  Future<void> _submitUpdate() async {
    final details = _replyController.text.trim();
    final attachment = _attachmentController.text.trim();
    if (details.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter ticket update details first.')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      final ref = _ticketRef;
      if (ref == null) {
        throw StateError('Connect Firebase to update support tickets.');
      }
      final updaterLabel = widget.canManage ? 'Admin' : 'User';
      if (widget.canManage && attachment.isNotEmpty) {
        await ref.update({
          'attachmentUrl': attachment,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await ref.collection('messages').add({
        'senderId': widget.currentUid,
        'senderName': updaterLabel,
        'senderDisplayName': widget.currentName,
        'senderRole': widget.currentRole.value,
        'body': details,
        'attachmentUrl': attachment,
        'statusSnapshot': _selectedStatus,
        'createdAt': FieldValue.serverTimestamp(),
      });
      var ticketTimestampUpdated = true;
      try {
        await ref.update({'updatedAt': FieldValue.serverTimestamp()});
      } catch (error) {
        ticketTimestampUpdated = false;
        debugPrint(
            'Ticket reply was saved, but ticket sorting time failed: $error');
      }
      _replyController.clear();
      _attachmentController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ticketTimestampUpdated
                  ? 'Ticket history updated.'
                  : 'Reply saved, but the ticket last-updated time could not be refreshed.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _saveStatus(String status) async {
    if (!widget.canManage || status == widget.ticket.status || _sending) return;

    final ref = _ticketRef;
    if (ref == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Connect Firebase to update ticket status.')),
      );
      return;
    }

    final previousStatus = widget.ticket.status;
    setState(() {
      _selectedStatus = status;
      _sending = true;
    });
    try {
      final isClosed = status == 'resolved' || status == 'closed';
      await ref.update({
        'status': status,
        'resolvedAt': isClosed ? FieldValue.serverTimestamp() : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      var historySaved = true;
      try {
        await ref.collection('messages').add({
          'senderId': widget.currentUid,
          'senderName': 'Admin',
          'senderDisplayName': widget.currentName,
          'senderRole': widget.currentRole.value,
          'body':
              'Status changed from ${_ticketStatusLabel(previousStatus)} to ${_ticketStatusLabel(status)}.',
          'statusSnapshot': status,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (error) {
        historySaved = false;
        debugPrint('Ticket status was saved, but history failed: $error');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              historySaved
                  ? 'Ticket marked as ${_ticketStatusLabel(status)}.'
                  : 'Ticket status updated, but its history entry could not be saved.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _selectedStatus = previousStatus);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update ticket status: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static String _ticketStatusLabel(String status) => switch (status) {
        'inProgress' => 'In Progress',
        'waitingForUser' => 'Waiting for User',
        'resolved' => 'Resolved',
        'closed' => 'Closed',
        _ => 'Open',
      };

  Future<void> _showAttachmentDialog(
    BuildContext context,
    String urlOrInfo, [
    String fileName = '',
  ]) async {
    final uri = Uri.tryParse(urlOrInfo);
    final canOpen = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(fileName.isEmpty ? 'Attached File' : fileName,
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: urlOrInfo.isEmpty
            ? Text(
                'No file URL was saved for Ticket #${widget.ticket.ticketNumber}.')
            : SelectableText(urlOrInfo),
        actions: [
          if (canOpen)
            FilledButton.icon(
              onPressed: () async {
                final opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!opened && ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                        content: Text('Could not open attached file.')),
                  );
                }
              },
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Open file'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;
    final ref = _ticketRef;
    final creationDateStr = ticket.hasCreatedAt
        ? DateFormat('dd-MM-yyyy HH:mm:ss').format(ticket.createdAt.toLocal())
        : 'Not recorded';

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
      children: [
        // Top Header: "#202402-0005 Details" on left, "Home / New Tickets" breadcrumb on right (image_57bb93.png)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Back to tickets dashboard',
                  onPressed: widget.onBackToList,
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Color(0xFF1E293B)),
                ),
                const SizedBox(width: 4),
                Text(
                  '#${ticket.ticketNumber} Details',
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: widget.onBackToList,
                  child: const Text(
                    'Home',
                    style: TextStyle(
                      color: Color(0xFF2563EB),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Text(
                  '  /  Support Tickets',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Main White Card Container ("Tickets Details" + 4-Column Table + "Ticket History" 5-Column Table)
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFDCE1E7)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x080F172A),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Card Title Bar: "Tickets Details"
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tickets Details',
                        style: TextStyle(
                          color: Color(0xFF475569),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.onBackToList,
                      icon: const Icon(Icons.list_alt_rounded, size: 17),
                      label: const Text('All Tickets Queue'),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. 4-Column Structured "Tickets Details" Table (matches image_57bb93.png)
                    _TicketsDetailsFourColumnTable(
                      ticket: ticket,
                      currentStatus: _selectedStatus,
                      creationDateStr: creationDateStr,
                      onOpenAttachment: () => _showAttachmentDialog(
                        context,
                        ticket.attachmentUrl,
                        ticket.attachmentName,
                      ),
                    ),
                    const SizedBox(height: 26),

                    // 2. "Ticket History" Banner + 5-Column Table (matches image_57bb93.png)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Ticket History',
                        style: TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: ref
                          ?.collection('messages')
                          .orderBy('createdAt')
                          .snapshots(),
                      builder: (context, msgSnapshot) {
                        if (msgSnapshot.hasError) {
                          return Text(
                            'Could not load ticket history: ${msgSnapshot.error}',
                            style: const TextStyle(color: Color(0xFFB42318)),
                          );
                        }
                        if (!msgSnapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.all(18),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final docs = msgSnapshot.data?.docs ?? const [];
                        final List<_HistoryRowData> historyRows = [];

                        if (docs.isNotEmpty) {
                          for (final d in docs) {
                            final map = d.data();
                            final ts = map['createdAt'];
                            final dt = ts is Timestamp
                                ? ts.toDate()
                                : ticket.createdAt;
                            final rawStatus =
                                (map['statusSnapshot'] ?? ticket.status)
                                    .toString();
                            final senderRole =
                                (map['senderRole'] ?? '').toString();
                            final isAdminSender = senderRole == 'superAdmin' ||
                                senderRole == 'admin' ||
                                senderRole == 'itAdmin' ||
                                senderRole == 'devOps' ||
                                (map['senderName'] ?? '')
                                    .toString()
                                    .toLowerCase()
                                    .contains('admin');
                            historyRows.add(
                              _HistoryRowData(
                                details: (map['body'] ?? '').toString(),
                                attachmentUrl:
                                    (map['attachmentUrl'] ?? '').toString(),
                                attachmentName:
                                    (map['attachmentName'] ?? '').toString(),
                                statusKey: rawStatus,
                                updatedBy: isAdminSender ? 'Admin' : 'User',
                                dateStr: ts is Timestamp || ticket.hasCreatedAt
                                    ? DateFormat('dd-MM-yyyy HH:mm:ss')
                                        .format(dt.toLocal())
                                    : 'Not recorded',
                              ),
                            );
                          }
                        }

                        if (historyRows.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child:
                                Text('No ticket updates have been recorded.'),
                          );
                        }
                        return _TicketHistoryFiveColumnTable(
                          rows: historyRows,
                          onOpenAttachment: (url) =>
                              _showAttachmentDialog(context, url),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // 3. Add Update / Status Change Form
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Add Ticket Update / Reply',
                            style: TextStyle(
                              color: Color(0xFF1E293B),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _replyController,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Ticket Updated Details',
                              hintText:
                                  'Enter update note, diagnostic feedback, or resolution details...',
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
                                width: 280,
                                child: TextField(
                                  controller: _attachmentController,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Attached File URL / Reference (optional)',
                                    hintText: 'Leave empty for NA',
                                    isDense: true,
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              if (widget.canManage)
                                SizedBox(
                                  width: 200,
                                  child: DropdownButtonFormField<String>(
                                    value: const {
                                      'open',
                                      'inProgress',
                                      'waitingForUser',
                                      'resolved',
                                      'closed'
                                    }.contains(_selectedStatus)
                                        ? _selectedStatus
                                        : 'open',
                                    decoration: const InputDecoration(
                                      labelText: 'Status',
                                      isDense: true,
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                          value: 'open',
                                          child: Text('New Ticket / Open')),
                                      DropdownMenuItem(
                                          value: 'inProgress',
                                          child: Text('In Process')),
                                      DropdownMenuItem(
                                          value: 'waitingForUser',
                                          child: Text('Waiting for User')),
                                      DropdownMenuItem(
                                          value: 'resolved',
                                          child: Text('Resolved')),
                                      DropdownMenuItem(
                                          value: 'closed',
                                          child: Text('Closed')),
                                    ],
                                    onChanged: _sending
                                        ? null
                                        : (val) {
                                            if (val != null) {
                                              unawaited(_saveStatus(val));
                                            }
                                          },
                                  ),
                                ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0284C7),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 15),
                                ),
                                onPressed: _sending ? null : _submitUpdate,
                                icon: _sending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    : const Icon(Icons.send_rounded, size: 17),
                                label: const Text(
                                  'Save Update to History',
                                  style: TextStyle(fontWeight: FontWeight.w800),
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
  }
}

class _TicketsDetailsFourColumnTable extends StatelessWidget {
  const _TicketsDetailsFourColumnTable({
    required this.ticket,
    required this.currentStatus,
    required this.creationDateStr,
    required this.onOpenAttachment,
  });

  final _TicketRecord ticket;
  final String currentStatus;
  final String creationDateStr;
  final VoidCallback onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    final priorityBadge = _buildPriorityPill(ticket.priority);
    final finalStatusBadge = _buildStatusPill(currentStatus);
    final hasAttachment = ticket.attachmentUrl.trim().isNotEmpty;

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 620) {
          return Table(
            border: TableBorder.all(color: const Color(0xFFE5E7EB)),
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(3),
            },
            children: [
              _twoColRow('Ticket No.', Text(ticket.ticketNumber)),
              _twoColRow('Creation Date', Text(creationDateStr)),
              _twoColRow(
                'Email Id',
                Text(ticket.createdByEmail.isEmpty
                    ? 'Not provided'
                    : ticket.createdByEmail),
              ),
              _twoColRow('Ticket Category', Text(ticket.category)),
              _twoColRow(
                  'Ticket Sub-Category', Text('${ticket.category} Issue')),
              _twoColRow(
                'Priority',
                Align(alignment: Alignment.centerLeft, child: priorityBadge),
              ),
              _twoColRow(
                'Ticket Description',
                Text(ticket.description.isEmpty
                    ? 'No description provided.'
                    : ticket.description),
              ),
              _twoColRow(
                'Final Status',
                Align(alignment: Alignment.centerLeft, child: finalStatusBadge),
              ),
              _twoColRow(
                'Attached File (if any)',
                hasAttachment
                    ? InkWell(
                        onTap: onOpenAttachment,
                        child: Text(
                          ticket.attachmentName.isEmpty
                              ? 'Open file'
                              : ticket.attachmentName,
                          style: TextStyle(
                            color: Color(0xFF2563EB),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const Text('NA'),
              ),
            ],
          );
        }

        return Column(
          children: [
            Table(
              border: TableBorder.all(color: const Color(0xFFE5E7EB)),
              columnWidths: const {
                0: FlexColumnWidth(1.8),
                1: FlexColumnWidth(2.7),
                2: FlexColumnWidth(1.8),
                3: FlexColumnWidth(2.7),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    _labelCell('Ticket No.'),
                    _valueCell(Text(ticket.ticketNumber,
                        style: const TextStyle(color: Color(0xFF374151)))),
                    _labelCell('Creation Date'),
                    _valueCell(Text(creationDateStr,
                        style: const TextStyle(color: Color(0xFF374151)))),
                  ],
                ),
                TableRow(
                  children: [
                    _labelCell('Email Id'),
                    _valueCell(Text(
                        ticket.createdByEmail.isEmpty
                            ? 'Not provided'
                            : ticket.createdByEmail,
                        style: const TextStyle(color: Color(0xFF374151)))),
                    _labelCell('Ticket Category'),
                    _valueCell(Text(ticket.category,
                        style: const TextStyle(color: Color(0xFF374151)))),
                  ],
                ),
                TableRow(
                  children: [
                    _labelCell('Ticket Category'),
                    _valueCell(Text(
                        ticket.subject.isNotEmpty
                            ? ticket.subject
                            : '${ticket.category} Issue',
                        style: const TextStyle(color: Color(0xFF374151)))),
                    _labelCell('Priority'),
                    _valueCell(Align(
                        alignment: Alignment.centerLeft, child: priorityBadge)),
                  ],
                ),
              ],
            ),
            // Full-width Ticket Description row spanning right 3 columns (matches image_57bb93.png)
            Table(
              border: const TableBorder(
                left: BorderSide(color: Color(0xFFE5E7EB)),
                right: BorderSide(color: Color(0xFFE5E7EB)),
                bottom: BorderSide(color: Color(0xFFE5E7EB)),
                verticalInside: BorderSide(color: Color(0xFFE5E7EB)),
              ),
              columnWidths: const {
                0: FlexColumnWidth(1.8),
                1: FlexColumnWidth(7.2),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    _labelCell('Ticket Description', verticalPad: 22),
                    _valueCell(
                      Text(
                        ticket.description.isEmpty
                            ? 'No description provided.'
                            : ticket.description,
                        style: const TextStyle(
                            color: Color(0xFF374151), height: 1.45),
                      ),
                      verticalPad: 22,
                    ),
                  ],
                ),
              ],
            ),
            // Final Status & Attached File row (matches image_57bb93.png)
            Table(
              border: const TableBorder(
                left: BorderSide(color: Color(0xFFE5E7EB)),
                right: BorderSide(color: Color(0xFFE5E7EB)),
                bottom: BorderSide(color: Color(0xFFE5E7EB)),
                verticalInside: BorderSide(color: Color(0xFFE5E7EB)),
              ),
              columnWidths: const {
                0: FlexColumnWidth(1.8),
                1: FlexColumnWidth(2.7),
                2: FlexColumnWidth(1.8),
                3: FlexColumnWidth(2.7),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    _labelCell('Final Status'),
                    _valueCell(Align(
                        alignment: Alignment.centerLeft,
                        child: finalStatusBadge)),
                    _labelCell('Attached File (if any)'),
                    _valueCell(
                      hasAttachment
                          ? InkWell(
                              onTap: onOpenAttachment,
                              child: Text(
                                ticket.attachmentName.isEmpty
                                    ? 'Open file'
                                    : ticket.attachmentName,
                                style: TextStyle(
                                  color: Color(0xFF2563EB),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : const Text('NA',
                              style: TextStyle(color: Color(0xFF374151))),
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

  static TableRow _twoColRow(String label, Widget value) {
    return TableRow(
      children: [
        _labelCell(label),
        _valueCell(value),
      ],
    );
  }

  static Widget _labelCell(String text, {double verticalPad = 15}) {
    return Container(
      color: const Color(0xFFF3F4F6),
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: verticalPad),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF1F2937),
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  static Widget _valueCell(Widget child, {double verticalPad = 15}) {
    return Container(
      color: const Color(0xFFFAFAFA),
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: verticalPad),
      child: child,
    );
  }

  static Widget _buildPriorityPill(String priority) {
    final (label, bg) = switch (priority.toLowerCase()) {
      'urgent' => ('Urgent', const Color(0xFFB91C1C)),
      'high' => ('High', const Color(0xFFDC3545)),
      'low' => ('Low', const Color(0xFF16A34A)),
      _ => ('Medium', const Color(0xFF2563EB)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  static Widget _buildStatusPill(String status) {
    final (label, bg) = switch (status) {
      'inProgress' => ('In Process', const Color(0xFF17A2B8)),
      'waitingForUser' => ('Waiting for User', const Color(0xFFD97706)),
      'resolved' || 'closed' => ('Resolved', const Color(0xFF28A745)),
      _ => ('New Ticket', const Color(0xFF6C757D)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _HistoryRowData {
  const _HistoryRowData({
    required this.details,
    required this.attachmentUrl,
    required this.attachmentName,
    required this.statusKey,
    required this.updatedBy,
    required this.dateStr,
  });

  final String details;
  final String attachmentUrl;
  final String attachmentName;
  final String statusKey;
  final String updatedBy;
  final String dateStr;
}

class _TicketHistoryFiveColumnTable extends StatelessWidget {
  const _TicketHistoryFiveColumnTable({
    required this.rows,
    required this.onOpenAttachment,
  });

  final List<_HistoryRowData> rows;
  final ValueChanged<String> onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    return Table(
      border: const TableBorder(
        left: BorderSide(color: Color(0xFFE5E7EB)),
        right: BorderSide(color: Color(0xFFE5E7EB)),
        bottom: BorderSide(color: Color(0xFFE5E7EB)),
        horizontalInside: BorderSide(color: Color(0xFFE5E7EB)),
        verticalInside: BorderSide(color: Color(0xFFE5E7EB)),
      ),
      columnWidths: const {
        0: FlexColumnWidth(3.6),
        1: FlexColumnWidth(1.8),
        2: FlexColumnWidth(1.5),
        3: FlexColumnWidth(1.3),
        4: FlexColumnWidth(1.8),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        // Table Header
        TableRow(
          decoration: const BoxDecoration(color: Colors.white),
          children: [
            _headerCell('Ticket Updated Details'),
            _headerCell('Attached File (if any)'),
            _headerCell('Status'),
            _headerCell('Updated By'),
            _headerCell('Date'),
          ],
        ),
        for (var i = 0; i < rows.length; i++)
          TableRow(
            decoration: BoxDecoration(
              color: i.isEven ? const Color(0xFFF3F4F6) : Colors.white,
            ),
            children: [
              _dataCell(
                Text(
                  rows[i].details,
                  style:
                      const TextStyle(color: Color(0xFF374151), fontSize: 13),
                ),
              ),
              _dataCell(
                rows[i].attachmentUrl.trim().isNotEmpty
                    ? InkWell(
                        onTap: () => onOpenAttachment(rows[i].attachmentUrl),
                        child: Text(
                          rows[i].attachmentName.isEmpty
                              ? 'Open file'
                              : rows[i].attachmentName,
                          style: TextStyle(
                            color: Color(0xFF2563EB),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const Text(
                        'NA',
                        style:
                            TextStyle(color: Color(0xFF374151), fontSize: 13),
                      ),
              ),
              _dataCell(
                Align(
                  alignment: Alignment.centerLeft,
                  child: _TicketsDetailsFourColumnTable._buildStatusPill(
                      rows[i].statusKey),
                ),
              ),
              _dataCell(
                Text(
                  rows[i].updatedBy,
                  style:
                      const TextStyle(color: Color(0xFF374151), fontSize: 13),
                ),
              ),
              _dataCell(
                Text(
                  rows[i].dateStr,
                  style:
                      const TextStyle(color: Color(0xFF374151), fontSize: 13),
                ),
              ),
            ],
          ),
      ],
    );
  }

  static Widget _headerCell(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF1F2937),
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  static Widget _dataCell(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      child: child,
    );
  }
}

class _TicketRecord {
  const _TicketRecord({
    required this.id,
    required this.ticketNumber,
    required this.subject,
    required this.description,
    required this.priority,
    required this.status,
    required this.category,
    required this.assignedTeamLabel,
    required this.createdBy,
    required this.createdByName,
    required this.createdByEmail,
    required this.assignedToId,
    required this.assignedToName,
    required this.attachmentUrl,
    required this.attachmentName,
    required this.hoursWorked,
    required this.createdAt,
    required this.updatedAt,
    required this.resolvedAt,
    required this.hasCreatedAt,
    required this.hasUpdatedAt,
  });

  final String id;
  final String ticketNumber;
  final String subject;
  final String description;
  final String priority;
  final String status;
  final String category;
  final String assignedTeamLabel;
  final String createdBy;
  final String createdByName;
  final String createdByEmail;
  final String assignedToId;
  final String assignedToName;
  final String attachmentUrl;
  final String attachmentName;
  final double hoursWorked;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;
  final bool hasCreatedAt;
  final bool hasUpdatedAt;

  factory _TicketRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdTs = data['createdAt'];
    final updatedTs = data['updatedAt'];
    final resolvedTs = data['resolvedAt'];
    final hasCreatedAt = createdTs is Timestamp;
    final createdDt = createdTs is Timestamp
        ? createdTs.toDate()
        : DateTime.fromMillisecondsSinceEpoch(0);
    final updatedDt = updatedTs is Timestamp ? updatedTs.toDate() : createdDt;
    final rawHours = data['hoursWorked'];
    final parsedHours = rawHours is num ? rawHours.toDouble() : 0.0;

    return _TicketRecord(
      id: doc.id,
      ticketNumber: (data['ticketNumber'] ?? doc.id).toString(),
      subject: (data['subject'] ?? 'IT support request').toString(),
      description: (data['description'] ?? '').toString(),
      priority: (data['priority'] ?? 'high').toString(),
      status: (data['status'] ?? 'open').toString(),
      category: (data['category'] ?? 'IT Support').toString(),
      assignedTeamLabel: (data['assignedTeamLabel'] ?? 'IT Support').toString(),
      createdBy: (data['createdBy'] ?? '').toString(),
      createdByName: (data['createdByName'] ?? 'Unknown requester').toString(),
      createdByEmail: (data['createdByEmail'] ?? '').toString(),
      assignedToId: (data['assignedToId'] ?? '').toString(),
      assignedToName: (data['assignedToName'] ?? '').toString(),
      attachmentUrl: (data['attachmentUrl'] ?? '').toString(),
      attachmentName: (data['attachmentName'] ?? '').toString(),
      hoursWorked: parsedHours,
      createdAt: createdDt,
      updatedAt: updatedDt,
      resolvedAt: resolvedTs is Timestamp ? resolvedTs.toDate() : null,
      hasCreatedAt: hasCreatedAt,
      hasUpdatedAt: updatedTs is Timestamp || hasCreatedAt,
    );
  }
}
