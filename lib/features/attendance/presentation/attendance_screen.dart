import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../data/models/member.dart';
import '../data/attendance_record.dart';
import '../data/attendance_repository.dart';
import 'fingerprint_registration_screen.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  final AttendanceRepository _repository = AttendanceRepository();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  String? _selectedEmployeeUid;
  bool _savingMode = false;
  bool _savingPunch = false;

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(workspaceProvider);
    final member = workspace.currentMember;
    final canManage = PermissionService.canManageAttendance(member);
    final companyId = workspace.company.companyId;

    if (!AppConfig.useFirebase || companyId.trim().isEmpty) {
      return const _AttendanceUnavailable(
        message:
            'Attendance records are available when the company workspace is connected to Firebase.',
      );
    }

    return StreamBuilder<AttendanceMode>(
      stream: _repository.watchMode(companyId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AttendanceUnavailable(
            message: 'Could not load attendance settings: ${snapshot.error}',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final mode = snapshot.data!;
        return StreamBuilder<List<AttendanceRecord>>(
          stream: _repository.watchMonth(
            companyId: companyId,
            month: _month,
            employeeUid: canManage ? _selectedEmployeeUid : member.uid,
          ),
          builder: (context, recordSnapshot) {
            if (recordSnapshot.hasError) {
              return _AttendanceUnavailable(
                message: 'Could not load attendance: ${recordSnapshot.error}',
              );
            }
            if (!recordSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _buildContent(
              context,
              workspace.members,
              recordSnapshot.data!,
              member,
              companyId,
              canManage,
              mode,
            );
          },
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    List<Member> members,
    List<AttendanceRecord> records,
    Member currentMember,
    String companyId,
    bool canManage,
    AttendanceMode mode,
  ) {
    final theme = Theme.of(context);
    final selectedDateKey = AttendanceRecord.dateKeyFor(_selectedDate);
    final currentUid = currentMember.uid;
    final selectedRecords = records
        .where((record) => record.dateKey == selectedDateKey)
        .toList(growable: false);
    final presentCount =
        records.where((record) => record.checkInAt != null).length;
    final completedCount = records
        .where(
            (record) => record.checkInAt != null && record.checkOutAt != null)
        .length;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Attendance',
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(
                    canManage
                        ? 'Review attendance, make corrections, and track daily punches.'
                        : 'Your attendance history and punch details.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: const Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            if (canManage)
              mode == AttendanceMode.manual
                  ? FilledButton.icon(
                      onPressed: _savingPunch
                          ? null
                          : () => _openAdminManualPunch(
                                context: context,
                                members: members,
                                companyId: companyId,
                                editorUid: currentUid,
                              ),
                      icon: _savingPunch
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_task_rounded),
                      label: Text(_savingPunch ? 'Saving...' : 'Add punch'),
                    )
                  : OutlinedButton.icon(
                      onPressed: () => _openFingerprintRegistration(context),
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text('Register employees'),
                    ),
          ],
        ),
        const SizedBox(height: 18),
        if (canManage)
          _attendanceModeSelector(
            context,
            mode,
            companyId,
            currentUid,
          ),
        if (mode == AttendanceMode.fingerprint) ...[
          const SizedBox(height: 12),
          _FingerprintModeNotice(canManage: canManage),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricCard(
              label: 'Days with check-in',
              value: '$presentCount',
              icon: Icons.login_rounded,
              color: const Color(0xFF2563EB),
            ),
            _MetricCard(
              label: 'Completed shifts',
              value: '$completedCount',
              icon: Icons.task_alt_rounded,
              color: const Color(0xFF059669),
            ),
            _MetricCard(
              label: 'Selected day',
              value: DateFormat('EEE, d MMM').format(_selectedDate),
              icon: Icons.today_rounded,
              color: const Color(0xFF7C3AED),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (canManage) ...[
          _employeeFilter(members),
          const SizedBox(height: 12),
        ],
        _calendar(records),
        const SizedBox(height: 18),
        _selectedDayPanel(
          context,
          selectedRecords,
          members,
          companyId,
          currentUid,
          canManage,
        ),
      ],
    );
  }

  Future<void> _openAdminManualPunch({
    required BuildContext context,
    required List<Member> members,
    required String companyId,
    required String editorUid,
  }) async {
    final activeMembers = members
        .where((member) => member.status.toLowerCase() == 'active')
        .toList(growable: false);
    if (activeMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('There are no active employees to punch.')),
      );
      return;
    }

    final draft = await showDialog<_AdminPunchDraft>(
      context: context,
      builder: (_) => _AdminPunchDialog(
        members: activeMembers,
        companyId: companyId,
        repository: _repository,
      ),
    );
    if (draft == null || !context.mounted) return;

    setState(() => _savingPunch = true);
    try {
      await _repository.saveAdminPunch(
        companyId: companyId,
        employeeUid: draft.member.uid,
        employeeName: draft.member.displayName,
        department: draft.member.effectiveDepartment,
        editorUid: editorUid,
        punchedAt: draft.punchedAt,
        punchIn: draft.punchIn,
      );
      if (!context.mounted) return;
      final now = DateTime.now();
      setState(() {
        _month = DateTime(now.year, now.month);
        _selectedDate = now;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${draft.member.displayName} punch saved.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save employee punch: $error')),
      );
    } finally {
      if (mounted) setState(() => _savingPunch = false);
    }
  }

  Widget _attendanceModeSelector(
    BuildContext context,
    AttendanceMode mode,
    String companyId,
    String editorUid,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.tune_rounded, color: Color(0xFF475569)),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance method',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Choose how new attendance is recorded.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 190,
              child: DropdownButtonFormField<AttendanceMode>(
                key: ValueKey<AttendanceMode>(mode),
                initialValue: mode,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: AttendanceMode.manual,
                    child: Text('Manual'),
                  ),
                  DropdownMenuItem(
                    value: AttendanceMode.fingerprint,
                    child: Text('Fingerprint'),
                  ),
                ],
                onChanged: _savingMode
                    ? null
                    : (selectedMode) {
                        if (selectedMode == null || selectedMode == mode) {
                          return;
                        }
                        _saveAttendanceMode(
                          context,
                          companyId,
                          editorUid,
                          selectedMode,
                        );
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAttendanceMode(
    BuildContext context,
    String companyId,
    String editorUid,
    AttendanceMode mode,
  ) async {
    setState(() => _savingMode = true);
    try {
      await _repository.saveMode(
        companyId: companyId,
        mode: mode,
        editorUid: editorUid,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update attendance method: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingMode = false);
    }
  }

  Future<void> _openFingerprintRegistration(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const FingerprintRegistrationScreen(),
      ),
    );
  }

  Widget _employeeFilter(List<Member> members) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 340,
        child: DropdownButtonFormField<String?>(
          initialValue: _selectedEmployeeUid,
          decoration: const InputDecoration(
            labelText: 'Employee',
            prefixIcon: Icon(Icons.people_alt_outlined),
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('All employees'),
            ),
            ...members.map(
              (employee) => DropdownMenuItem<String?>(
                value: employee.uid,
                child:
                    Text(employee.displayName, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) => setState(() => _selectedEmployeeUid = value),
        ),
      ),
    );
  }

  Widget _calendar(List<AttendanceRecord> records) {
    final firstOfMonth = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leadingDays = firstOfMonth.weekday - 1;
    final days = <Widget>[
      for (var index = 0; index < leadingDays; index++) const SizedBox.shrink(),
      for (var day = 1; day <= daysInMonth; day++)
        _calendarDay(DateTime(_month.year, _month.month, day), records),
    ];

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                _WeekdayLabel('Mon'),
                _WeekdayLabel('Tue'),
                _WeekdayLabel('Wed'),
                _WeekdayLabel('Thu'),
                _WeekdayLabel('Fri'),
                _WeekdayLabel('Sat'),
                _WeekdayLabel('Sun'),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.15,
              children: days,
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarDay(DateTime day, List<AttendanceRecord> records) {
    final key = AttendanceRecord.dateKeyFor(day);
    final dayRecords = records.where((record) => record.dateKey == key);
    final hasCheckIn = dayRecords.any((record) => record.checkInAt != null);
    final hasCheckOut = dayRecords.any((record) => record.checkOutAt != null);
    final selected = _sameDay(day, _selectedDate);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selectedDate = day),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF2563EB) : const Color(0xFFF1F5F9),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: TextStyle(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? const Color(0xFF1D4ED8)
                    : const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 4),
            if (hasCheckIn)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _statusDot(const Color(0xFF10B981)),
                  if (hasCheckOut) ...[
                    const SizedBox(width: 3),
                    _statusDot(const Color(0xFF2563EB)),
                  ],
                ],
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _selectedDayPanel(
    BuildContext context,
    List<AttendanceRecord> records,
    List<Member> members,
    String companyId,
    String editorUid,
    bool canManage,
  ) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('EEEE, d MMMM yyyy').format(_selectedDate),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (records.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: canManage
                    ? Center(
                        child: Column(
                          children: [
                            const Text(
                              'No attendance records for this day.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => _editRecord(
                                context: context,
                                members: members,
                                companyId: companyId,
                                editorUid: editorUid,
                              ),
                              icon: const Icon(Icons.edit_calendar_rounded),
                              label: const Text('Add / correct'),
                            ),
                          ],
                        ),
                      )
                    : const Center(
                        child: Text(
                          'No attendance record has been posted for this day.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF64748B)),
                        ),
                      ),
              )
            else
              ...records.map(
                (record) => _AttendanceRow(
                  record: record,
                  canEdit: canManage,
                  onEdit: () => _editRecord(
                    context: context,
                    members: members,
                    companyId: companyId,
                    editorUid: editorUid,
                    record: record,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editRecord({
    required BuildContext context,
    required List<Member> members,
    required String companyId,
    required String editorUid,
    AttendanceRecord? record,
  }) async {
    if (!PermissionService.canManageAttendance(
      ref.read(workspaceProvider).currentMember,
    )) {
      return;
    }
    final activeMembers = members
        .where((member) => member.status.toLowerCase() == 'active')
        .toList(growable: false);
    if (activeMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are no active employees to edit.')),
      );
      return;
    }

    final initialMember = activeMembers.firstWhere(
      (employee) => employee.uid == record?.employeeUid,
      orElse: () => activeMembers.first,
    );
    final draft = await showDialog<_AttendanceDraft>(
      context: context,
      builder: (dialogContext) => _AttendanceEditDialog(
        members: activeMembers,
        initialMember: initialMember,
        initialDate:
            record == null ? _selectedDate : _dateFromKey(record.dateKey),
        initialRecord: record,
      ),
    );
    if (draft == null || !context.mounted) return;

    final dayKey = AttendanceRecord.dateKeyFor(draft.date);
    final recordId = record?.id ?? '${draft.member.uid}_$dayKey';
    final editedRecord = AttendanceRecord(
      id: recordId,
      employeeUid: draft.member.uid,
      employeeName: draft.member.displayName,
      department: draft.member.effectiveDepartment,
      dateKey: dayKey,
      checkInAt: draft.checkInAt,
      checkOutAt: draft.checkOutAt,
      status: draft.checkInAt == null ? 'absent' : 'present',
      notes: draft.notes,
      source: 'admin',
      createdAt: record?.createdAt,
    );
    try {
      await _repository.saveAdminEdit(
        companyId: companyId,
        record: editedRecord,
        editorUid: editorUid,
      );
      if (!context.mounted) return;
      setState(() {
        _selectedDate = draft.date;
        _month = DateTime(draft.date.year, draft.date.month);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attendance record saved.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save attendance: $error')),
      );
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      _selectedDate = DateTime(_month.year, _month.month, 1);
    });
  }

  static DateTime _dateFromKey(String value) {
    final parts = value.split('-');
    if (parts.length != 3) return DateTime.now();
    return DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      int.tryParse(parts[1]) ?? DateTime.now().month,
      int.tryParse(parts[2]) ?? DateTime.now().day,
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static Widget _statusDot(Color color) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _AttendanceUnavailable extends StatelessWidget {
  const _AttendanceUnavailable({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      );
}

class _FingerprintModeNotice extends StatelessWidget {
  const _FingerprintModeNotice({required this.canManage});

  final bool canManage;

  String get _platformMessage {
    if (kIsWeb) {
      return 'PC/web: the browser needs a Windows local reader connector and the MFS110 employee-matching SDK.';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows =>
        'Windows station: the MFS110 employee-matching SDK must be installed and connected.',
      TargetPlatform.android =>
        'Android OTG: a compatible native MFS110 matching SDK must be installed.',
      _ =>
        'This platform does not have a configured fingerprint reader connector.',
    };
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          border: Border.all(color: const Color(0xFFFDE68A)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.fingerprint_rounded, color: Color(0xFFB45309)),
            const SizedBox(width: 10),
            Expanded(
              child: _FingerprintModeMessage(
                canManage: canManage,
                platformMessage: _platformMessage,
              ),
            ),
          ],
        ),
      );
}

class _FingerprintModeMessage extends StatelessWidget {
  const _FingerprintModeMessage({
    required this.canManage,
    required this.platformMessage,
  });

  final bool canManage;
  final String platformMessage;

  @override
  Widget build(BuildContext context) => Text(
        canManage
            ? 'Fingerprint mode is selected, but scan-to-punch is not active yet. $platformMessage Fingerprint images and templates are never stored by this app.'
            : 'Fingerprint attendance is selected, but the scanner integration is not active yet. Your attendance remains read-only here.',
        style: const TextStyle(color: Color(0xFF78350F), height: 1.4),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              color: Color(0xFF64748B), fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(value,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({
    required this.record,
    required this.canEdit,
    required this.onEdit,
  });

  final AttendanceRecord record;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: const Color(0xFFEFF6FF),
              child: Text(
                record.employeeName.isEmpty
                    ? '?'
                    : record.employeeName[0].toUpperCase(),
                style: const TextStyle(
                    color: Color(0xFF2563EB), fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(record.employeeName,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (record.department.isNotEmpty)
                    Text(record.department,
                        style: const TextStyle(
                            color: Color(0xFF64748B), fontSize: 12)),
                ],
              ),
            ),
            Expanded(child: _timeLabel('IN', record.checkInAt)),
            Expanded(child: _timeLabel('OUT', record.checkOutAt)),
            _StatusPill(status: record.status),
            if (canEdit)
              IconButton(
                tooltip: 'Edit record',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
          ],
        ),
      );

  Widget _timeLabel(String label, DateTime? time) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(
            time == null ? '--:--' : DateFormat('h:mm a').format(time),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final present = status == 'present';
    final color = present ? const Color(0xFF047857) : const Color(0xFF64748B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        present ? 'Present' : 'Absent',
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _AttendanceDraft {
  const _AttendanceDraft({
    required this.member,
    required this.date,
    required this.checkInAt,
    required this.checkOutAt,
    required this.notes,
  });

  final Member member;
  final DateTime date;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final String notes;
}

class _AttendanceEditDialog extends StatefulWidget {
  const _AttendanceEditDialog({
    required this.members,
    required this.initialMember,
    required this.initialDate,
    required this.initialRecord,
  });

  final List<Member> members;
  final Member initialMember;
  final DateTime initialDate;
  final AttendanceRecord? initialRecord;

  @override
  State<_AttendanceEditDialog> createState() => _AttendanceEditDialogState();
}

class _AttendanceEditDialogState extends State<_AttendanceEditDialog> {
  late Member _member = widget.initialMember;
  late DateTime _date = widget.initialDate;
  late DateTime? _checkInAt = widget.initialRecord?.checkInAt;
  late DateTime? _checkOutAt = widget.initialRecord?.checkOutAt;
  late String _notes = widget.initialRecord?.notes ?? '';

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initialRecord == null
            ? 'Add attendance'
            : 'Correct attendance'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<Member>(
                  initialValue: _member,
                  decoration: InputDecoration(
                    labelText: 'Employee',
                    helperText: widget.initialRecord == null
                        ? null
                        : 'Employee cannot be changed on an existing record.',
                  ),
                  items: widget.members
                      .map((member) => DropdownMenuItem(
                            value: member,
                            child: Text(member.displayName),
                          ))
                      .toList(),
                  onChanged: widget.initialRecord != null
                      ? null
                      : (value) {
                          if (value != null) setState(() => _member = value);
                        },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                ),
                const SizedBox(height: 8),
                _timePickerRow(
                  label: 'Punch in',
                  value: _checkInAt,
                  onSelected: (value) => setState(() => _checkInAt = value),
                ),
                _timePickerRow(
                  label: 'Punch out',
                  value: _checkOutAt,
                  onSelected: (value) => setState(() => _checkOutAt = value),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: _notes,
                  maxLines: 2,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Correction note',
                    hintText: 'Reason for this manual change',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => _notes = value.trim(),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (_checkOutAt != null && _checkInAt == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Add a punch-in before setting punch-out.'),
                  ),
                );
                return;
              }
              Navigator.pop(
                context,
                _AttendanceDraft(
                  member: _member,
                  date: _date,
                  checkInAt: _checkInAt,
                  checkOutAt: _checkOutAt,
                  notes: _notes,
                ),
              );
            },
            child: const Text('Save correction'),
          ),
        ],
      );

  Widget _timePickerRow({
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime?> onSelected,
  }) =>
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(value == null ? 'Not set' : DateFormat('h:mm a').format(value)),
          IconButton(
            tooltip: 'Choose $label time',
            onPressed: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: value == null
                    ? const TimeOfDay(hour: 9, minute: 0)
                    : TimeOfDay.fromDateTime(value),
              );
              if (time == null) return;
              onSelected(DateTime(
                  _date.year, _date.month, _date.day, time.hour, time.minute));
            },
            icon: const Icon(Icons.schedule_rounded),
          ),
          IconButton(
            tooltip: 'Clear $label time',
            onPressed: value == null ? null : () => onSelected(null),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      );

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2010),
      lastDate: DateTime(2100),
    );
    if (date != null) setState(() => _date = date);
  }
}

class _AdminPunchDraft {
  const _AdminPunchDraft({
    required this.member,
    required this.punchedAt,
    required this.punchIn,
  });

  final Member member;
  final DateTime punchedAt;
  final bool punchIn;
}

class _AdminPunchDialog extends StatefulWidget {
  const _AdminPunchDialog({
    required this.members,
    required this.companyId,
    required this.repository,
  });

  final List<Member> members;
  final String companyId;
  final AttendanceRepository repository;

  @override
  State<_AdminPunchDialog> createState() => _AdminPunchDialogState();
}

class _AdminPunchDialogState extends State<_AdminPunchDialog> {
  late Member _selectedMember;
  late DateTime _capturedAt;
  late Stream<AttendanceRecord?> _recordStream;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _selectedMember = widget.members.first;
    _capturedAt = DateTime.now();
    _recordStream = _watchSelectedMember();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (AttendanceRecord.dateKeyFor(now) !=
          AttendanceRecord.dateKeyFor(_capturedAt)) {
        _recordStream = _watchSelectedMember(date: now);
      }
      setState(() => _capturedAt = now);
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Stream<AttendanceRecord?> _watchSelectedMember({DateTime? date}) {
    return widget.repository.watchDayRecord(
      companyId: widget.companyId,
      employeeUid: _selectedMember.uid,
      date: date ?? DateTime.now(),
    );
  }

  void _selectMember(Member member) {
    setState(() {
      _selectedMember = member;
      _capturedAt = DateTime.now();
      _recordStream = _watchSelectedMember(date: _capturedAt);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AttendanceRecord?>(
      stream: _recordStream,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        final record = snapshot.data;
        final canPunchIn = record == null ||
            (record.checkInAt == null && record.checkOutAt == null);
        final canPunchOut =
            record?.checkInAt != null && record?.checkOutAt == null;
        final shiftComplete =
            record?.checkInAt != null && record?.checkOutAt != null;
        final canSave = !waiting &&
            !snapshot.hasError &&
            (canPunchIn || canPunchOut) &&
            !shiftComplete;

        return AlertDialog(
          title: const Text('Add employee punch'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<Member>(
                  initialValue: _selectedMember,
                  decoration: const InputDecoration(
                    labelText: 'Employee',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.members
                      .map(
                        (member) => DropdownMenuItem<Member>(
                          value: member,
                          child: Text(member.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (member) {
                    if (member != null) _selectMember(member);
                  },
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current time',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              DateFormat('EEE, d MMM  •  h:mm:ss a')
                                  .format(_capturedAt),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (waiting)
                  const Center(child: CircularProgressIndicator())
                else if (snapshot.hasError)
                  Text(
                    'Could not load this employee’s attendance: ${snapshot.error}',
                    style: const TextStyle(color: Color(0xFFB91C1C)),
                  )
                else
                  Text(
                    shiftComplete
                        ? 'This employee has already punched in and out today.'
                        : canPunchIn
                            ? 'Saving will record this time as punch-in.'
                            : canPunchOut
                                ? 'Punched in at ${DateFormat('h:mm a').format(record.checkInAt!)}. Saving will record punch-out.'
                                : 'This attendance record needs administrator review.',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: canSave
                  ? () => Navigator.pop(
                        context,
                        _AdminPunchDraft(
                          member: _selectedMember,
                          punchedAt: DateTime.now(),
                          punchIn: canPunchIn,
                        ),
                      )
                  : null,
              child: Text(
                canPunchIn
                    ? 'Save punch-in'
                    : canPunchOut
                        ? 'Save punch-out'
                        : 'Completed',
              ),
            ),
          ],
        );
      },
    );
  }
}
