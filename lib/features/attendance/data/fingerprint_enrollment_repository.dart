import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../data/firebase/firebase_paths.dart';
import '../../../data/models/member.dart';
import 'fingerprint_enrollment.dart';

class FingerprintEnrollmentRepository {
  FingerprintEnrollmentRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<Map<String, FingerprintEnrollment>> watchCompanyEnrollments(
    String companyId,
  ) {
    return _firestore
        .collection(FirebasePaths.fingerprintEnrollments(companyId))
        .snapshots()
        .map((snapshot) {
      final enrollments = <String, FingerprintEnrollment>{};
      for (final document in snapshot.docs) {
        try {
          enrollments[document.id] =
              FingerprintEnrollment.fromJson(document.data());
        } catch (error, stackTrace) {
          debugPrint(
            'Fingerprint enrollment parser skipped ${document.id}: $error',
          );
          debugPrintStack(stackTrace: stackTrace);
        }
      }
      return enrollments;
    });
  }

  Future<void> prepareEnrollment({
    required String companyId,
    required Member employee,
    required String adminUid,
  }) async {
    final enrollmentRef = _firestore
        .collection(FirebasePaths.fingerprintEnrollments(companyId))
        .doc(employee.uid);
    final historyRef = enrollmentRef.collection('history').doc();
    final now = DateTime.now();

    await _firestore.runTransaction((transaction) async {
      final existingSnapshot = await transaction.get(enrollmentRef);
      final existingData = existingSnapshot.data();
      if (existingData?['status'] == 'registered') {
        throw StateError(
          '${employee.displayName} already has a fingerprint registration.',
        );
      }

      final enrollment = FingerprintEnrollment(
        employeeUid: employee.uid,
        employeeName: employee.displayName,
        department: employee.effectiveDepartment,
        status: 'pending',
        createdAt: existingData == null
            ? now
            : FingerprintEnrollment.fromJson(existingData).createdAt ?? now,
        updatedAt: now,
        updatedBy: adminUid,
      );
      final after = <String, dynamic>{
        'companyId': companyId,
        ...enrollment.toJson(),
      };

      transaction.set(enrollmentRef, after);
      transaction.set(historyRef, <String, dynamic>{
        'action': existingSnapshot.exists ? 'enrollmentRequested' : 'created',
        'changedBy': adminUid,
        'changedAt': Timestamp.fromDate(now),
        'before': existingData,
        'after': after,
      });
    });
  }
}
