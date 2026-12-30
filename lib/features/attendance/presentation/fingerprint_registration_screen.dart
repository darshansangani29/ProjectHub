import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../data/models/member.dart';
import '../data/fingerprint_enrollment.dart';
import '../data/fingerprint_enrollment_repository.dart';

class FingerprintRegistrationScreen extends ConsumerStatefulWidget {
  const FingerprintRegistrationScreen({super.key});

  @override
  ConsumerState<FingerprintRegistrationScreen> createState() =>
      _FingerprintRegistrationScreenState();
}

class _FingerprintRegistrationScreenState
    extends ConsumerState<FingerprintRegistrationScreen> {
  final FingerprintEnrollmentRepository _repository =
      FingerprintEnrollmentRepository();
  String _query = '';
  String? _workingUid;

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(workspaceProvider);
    final member = workspace.currentMember;

    if (!PermissionService.canManageAttendance(member)) {
      return const Scaffold(
        body: Center(
            child: Text(
                'Only attendance administrators can register fingerprints.')),
      );
    }
    if (!AppConfig.useFirebase || workspace.company.companyId.trim().isEmpty) {
      return const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Fingerprint enrollment records require a Firebase company workspace.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final employees = workspace.members
        .where(
          (employee) =>
              employee.status.toLowerCase() == 'active' &&
              employee.role != UserRole.clientViewer,
        )
        .toList()
      ..sort((a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    final normalizedQuery = _query.trim().toLowerCase();
    final visibleEmployees = employees
        .where((employee) =>
            normalizedQuery.isEmpty ||
            employee.displayName.toLowerCase().contains(normalizedQuery) ||
            employee.email.toLowerCase().contains(normalizedQuery) ||
            employee.effectiveDepartment
                .toLowerCase()
                .contains(normalizedQuery))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        title: const Text('Fingerprint registration'),
      ),
      body: StreamBuilder<Map<String, FingerprintEnrollment>>(
        stream:
            _repository.watchCompanyEnrollments(workspace.company.companyId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _RegistrationMessage(
              message:
                  'Could not load fingerprint registrations: ${snapshot.error}',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final enrollments = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _ScannerSetupNotice(
                isPc: kIsWeb || defaultTargetPlatform == TargetPlatform.windows,
                isAndroid:
                    !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
              ),
              const SizedBox(height: 18),
              _RegistrationSummary(
                total: employees.length,
                registered: enrollments.values
                    .where((enrollment) => enrollment.status == 'registered')
                    .length,
                pending: enrollments.values
                    .where((enrollment) => enrollment.status == 'pending')
                    .length,
              ),
              const SizedBox(height: 18),
              TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Search employees',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (visibleEmployees.isEmpty)
                const _RegistrationMessage(
                  message: 'No active employees match this search.',
                )
              else
                ...visibleEmployees.map(
                  (employee) => _EmployeeEnrollmentTile(
                    employee: employee,
                    enrollment: enrollments[employee.uid],
                    busy: _workingUid == employee.uid,
                    onPrepare: () => _prepareEnrollment(
                      companyId: workspace.company.companyId,
                      employee: employee,
                      adminUid: member.uid,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _prepareEnrollment({
    required String companyId,
    required Member employee,
    required String adminUid,
  }) async {
    setState(() => _workingUid = employee.uid);
    try {
      await _repository.prepareEnrollment(
        companyId: companyId,
        employee: employee,
        adminUid: adminUid,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${employee.displayName}: enrollment is pending. No scan has been captured.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not prepare enrollment: $error')),
      );
    } finally {
      if (mounted) setState(() => _workingUid = null);
    }
  }
}

class _ScannerSetupNotice extends StatelessWidget {
  const _ScannerSetupNotice({
    required this.isPc,
    required this.isAndroid,
  });

  final bool isPc;
  final bool isAndroid;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          border: Border.all(color: const Color(0xFFFDE68A)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.fingerprint_rounded, color: Color(0xFFB45309)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isPc
                    ? 'This screen lists and prepares employee enrollment records. PC/web scanning still needs the MFS110 Windows matching SDK and local connector. OTG scanning needs the compatible Android SDK. Until then, entries remain Pending; no fingerprint data is captured or stored.'
                    : isAndroid
                        ? 'This screen lists and prepares employee enrollment records. OTG scanning still needs the MFS110 Android matching SDK. Until then, entries remain Pending; no fingerprint data is captured or stored.'
                        : 'This screen lists and prepares employee enrollment records. Scanner enrollment is not supported on this platform yet. PC/web needs the MFS110 Windows matching SDK and local connector; Android OTG needs the compatible Android SDK. Until then, entries remain Pending; no fingerprint data is captured or stored.',
                style: const TextStyle(
                  color: Color(0xFF78350F),
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
}

class _RegistrationSummary extends StatelessWidget {
  const _RegistrationSummary({
    required this.total,
    required this.registered,
    required this.pending,
  });

  final int total;
  final int registered;
  final int pending;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _SummaryCard(label: 'Active employees', value: total),
          _SummaryCard(label: 'Registered', value: registered),
          _SummaryCard(label: 'Pending', value: pending),
        ],
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 185,
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(0xFF64748B))),
                const SizedBox(height: 6),
                Text(
                  '$value',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _EmployeeEnrollmentTile extends StatelessWidget {
  const _EmployeeEnrollmentTile({
    required this.employee,
    required this.enrollment,
    required this.busy,
    required this.onPrepare,
  });

  final Member employee;
  final FingerprintEnrollment? enrollment;
  final bool busy;
  final VoidCallback onPrepare;

  @override
  Widget build(BuildContext context) {
    final registered = enrollment?.status == 'registered';
    final pending = enrollment?.status == 'pending';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEFF6FF),
          child: Text(
            employee.displayName.isEmpty
                ? '?'
                : employee.displayName[0].toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF2563EB),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        title: Text(
          employee.displayName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            employee.effectiveDepartment,
            pending ? 'Enrollment pending' : null,
            registered ? 'Fingerprint registered' : null,
            if (!pending && !registered) 'Not registered',
          ].whereType<String>().join(' • '),
        ),
        trailing: registered
            ? const Chip(
                avatar: Icon(Icons.verified_rounded, size: 16),
                label: Text('Registered'),
              )
            : FilledButton.tonal(
                onPressed: busy ? null : onPrepare,
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(pending ? 'Retry request' : 'Prepare'),
              ),
      ),
    );
  }
}

class _RegistrationMessage extends StatelessWidget {
  const _RegistrationMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(message, textAlign: TextAlign.center),
        ),
      );
}
