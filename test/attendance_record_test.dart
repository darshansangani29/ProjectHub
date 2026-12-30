import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/features/attendance/data/attendance_record.dart';

void main() {
  test('uses a stable local calendar key', () {
    expect(
      AttendanceRecord.dateKeyFor(DateTime(2026, 2, 3)),
      '2026-02-03',
    );
  });

  test('round-trips punch times without persisting biometric material', () {
    final checkIn = DateTime(2026, 12, 11, 9, 15);
    final checkOut = DateTime(2026, 12, 11, 17, 30);
    final record = AttendanceRecord(
      id: 'employee-1_2026-12-11',
      employeeUid: 'employee-1',
      employeeName: 'Employee One',
      dateKey: '2026-12-11',
      checkInAt: checkIn,
      checkOutAt: checkOut,
      status: 'present',
      source: 'admin',
      updatedBy: 'admin-1',
    );

    final json = record.toJson();
    final restored = AttendanceRecord.fromJson(record.id, json);

    expect(restored.checkInAt, checkIn);
    expect(restored.checkOutAt, checkOut);
    expect(json.keys, isNot(contains('fingerprintTemplate')));
    expect(json.keys, isNot(contains('fingerprintImage')));
  });
}
