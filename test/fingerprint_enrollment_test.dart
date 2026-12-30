import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/features/attendance/data/fingerprint_enrollment.dart';

void main() {
  test('round-trips pending metadata without biometric payload fields', () {
    final enrollment = FingerprintEnrollment(
      employeeUid: 'employee-1',
      employeeName: 'Employee One',
      department: 'Engineering',
      status: 'pending',
      createdAt: DateTime(2026, 4, 10, 9),
      updatedAt: DateTime(2026, 4, 10, 9),
      updatedBy: 'admin-1',
    );

    final json = enrollment.toJson();
    final restored = FingerprintEnrollment.fromJson(json);

    expect(restored.status, 'pending');
    expect(restored.employeeUid, 'employee-1');
    expect(json.keys, isNot(contains('fingerprintTemplate')));
    expect(json.keys, isNot(contains('fingerprintImage')));
  });

  test('requires an opaque credential reference for registered status', () {
    expect(
      () => FingerprintEnrollment.fromJson({
        'employeeUid': 'employee-1',
        'employeeName': 'Employee One',
        'department': 'Engineering',
        'status': 'registered',
      }),
      throwsFormatException,
    );
    expect(
      FingerprintEnrollment.fromJson({
        'employeeUid': 'employee-1',
        'employeeName': 'Employee One',
        'department': 'Engineering',
        'status': 'registered',
        'credentialId': 'sdk-reference-1',
      }).credentialId,
      'sdk-reference-1',
    );
  });
}
