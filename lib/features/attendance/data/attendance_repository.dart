import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/firebase/firebase_paths.dart';
import 'attendance_record.dart';

enum AttendanceMode { manual, fingerprint }

class AttendanceRepository {
  AttendanceRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<AttendanceMode> watchMode(String companyId) {
    return _firestore
        .doc(FirebasePaths.attendanceSettings(companyId))
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return AttendanceMode.manual;
      final value = snapshot.data()?['mode'];
      return switch (value) {
        'manual' => AttendanceMode.manual,
        'fingerprint' => AttendanceMode.fingerprint,
        _ => throw StateError('Attendance mode configuration is invalid.'),
      };
    });
  }

  Future<void> saveMode({
    required String companyId,
    required AttendanceMode mode,
    required String editorUid,
  }) {
    return _firestore.doc(FirebasePaths.attendanceSettings(companyId)).set({
      'companyId': companyId,
      'mode': mode.name,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
      'updatedBy': editorUid,
    });
  }

  Stream<List<AttendanceRecord>> watchMonth({
    required String companyId,
    required DateTime month,
    String? employeeUid,
  }) {
    final collection =
        _firestore.collection(FirebasePaths.attendanceRecords(companyId));
    final firstOfMonth = DateTime(month.year, month.month);
    final firstOfNextMonth = DateTime(month.year, month.month + 1);
    Query<Map<String, dynamic>> query = collection;

    if (employeeUid != null) {
      query = query.where('employeeUid', isEqualTo: employeeUid);
    } else {
      query = query
          .where(
            'dateKey',
            isGreaterThanOrEqualTo: AttendanceRecord.dateKeyFor(firstOfMonth),
          )
          .where(
            'dateKey',
            isLessThan: AttendanceRecord.dateKeyFor(firstOfNextMonth),
          );
    }

    return query.snapshots().map((snapshot) {
      final records = snapshot.docs
          .map((document) =>
              AttendanceRecord.fromJson(document.id, document.data()))
          .where((record) =>
              record.dateKey.compareTo(
                    AttendanceRecord.dateKeyFor(firstOfMonth),
                  ) >=
                  0 &&
              record.dateKey.compareTo(
                    AttendanceRecord.dateKeyFor(firstOfNextMonth),
                  ) <
                  0)
          .toList()
        ..sort((a, b) {
          final dayOrder = b.dateKey.compareTo(a.dateKey);
          return dayOrder != 0
              ? dayOrder
              : a.employeeName
                  .toLowerCase()
                  .compareTo(b.employeeName.toLowerCase());
        });
      return records;
    });
  }

  Stream<AttendanceRecord?> watchDayRecord({
    required String companyId,
    required String employeeUid,
    required DateTime date,
  }) {
    final dateKey = AttendanceRecord.dateKeyFor(date);
    final recordId = '${employeeUid}_$dateKey';
    return _firestore
        .collection(FirebasePaths.attendanceRecords(companyId))
        .doc(recordId)
        .snapshots()
        .map((snapshot) {
      final data = snapshot.data();
      return data == null ? null : AttendanceRecord.fromJson(recordId, data);
    });
  }

  Future<void> saveAdminEdit({
    required String companyId,
    required AttendanceRecord record,
    required String editorUid,
  }) async {
    final recordRef = _firestore
        .collection(FirebasePaths.attendanceRecords(companyId))
        .doc(record.id);
    final historyRef = recordRef.collection('editHistory').doc();
    final editedAt = DateTime.now();

    await _firestore.runTransaction((transaction) async {
      final currentSnapshot = await transaction.get(recordRef);
      final currentData = currentSnapshot.data();
      final currentRecord = currentData == null
          ? null
          : AttendanceRecord.fromJson(record.id, currentData);
      final savedRecord = record.copyWith(
        source: 'admin',
        status: record.checkInAt == null ? 'absent' : 'present',
        createdAt: currentRecord?.createdAt ?? editedAt,
        updatedAt: editedAt,
        updatedBy: editorUid,
      );
      final savedData = <String, dynamic>{
        'companyId': companyId,
        ...savedRecord.toJson(),
      };

      transaction.set(recordRef, savedData);
      transaction.set(historyRef, <String, dynamic>{
        'action': currentSnapshot.exists ? 'updated' : 'created',
        'changedBy': editorUid,
        'changedAt': Timestamp.fromDate(editedAt),
        'before': currentData,
        'after': savedData,
      });
    });
  }

  Future<void> saveAdminPunch({
    required String companyId,
    required String employeeUid,
    required String employeeName,
    required String department,
    required String editorUid,
    required DateTime punchedAt,
    required bool punchIn,
  }) async {
    final dateKey = AttendanceRecord.dateKeyFor(punchedAt);
    final recordId = '${employeeUid}_$dateKey';
    final recordRef = _firestore
        .collection(FirebasePaths.attendanceRecords(companyId))
        .doc(recordId);
    final historyRef = recordRef.collection('editHistory').doc();
    final editedAt = DateTime.now();

    await _firestore.runTransaction((transaction) async {
      final currentSnapshot = await transaction.get(recordRef);
      final currentData = currentSnapshot.data();
      final currentRecord = currentData == null
          ? null
          : AttendanceRecord.fromJson(recordId, currentData);
      if (currentRecord?.checkOutAt != null) {
        throw StateError('$employeeName has already completed today’s shift.');
      }

      final isPunchIn = currentRecord?.checkInAt == null;
      if (isPunchIn != punchIn) {
        throw StateError(
          'Attendance changed while this form was open. Refresh and try again.',
        );
      }
      final punchedRecord = AttendanceRecord(
        id: recordId,
        employeeUid: employeeUid,
        employeeName: employeeName,
        department: department,
        dateKey: dateKey,
        checkInAt: isPunchIn ? punchedAt : currentRecord!.checkInAt,
        checkOutAt: isPunchIn ? null : punchedAt,
        status: 'present',
        notes: currentRecord?.notes ?? '',
        source: 'admin',
        createdAt: currentRecord?.createdAt ?? editedAt,
        updatedAt: editedAt,
        updatedBy: editorUid,
      );
      final savedData = <String, dynamic>{
        'companyId': companyId,
        ...punchedRecord.toJson(),
      };

      transaction.set(recordRef, savedData);
      transaction.set(historyRef, <String, dynamic>{
        'action': currentSnapshot.exists ? 'updated' : 'created',
        'changedBy': editorUid,
        'changedAt': Timestamp.fromDate(editedAt),
        'before': currentData,
        'after': savedData,
      });
    });
  }
}
