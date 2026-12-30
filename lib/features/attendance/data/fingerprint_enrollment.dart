import 'package:cloud_firestore/cloud_firestore.dart';

class FingerprintEnrollment {
  FingerprintEnrollment({
    required this.employeeUid,
    required this.employeeName,
    required this.department,
    required this.status,
    this.credentialId,
    this.createdAt,
    this.updatedAt,
    this.updatedBy = '',
  }) {
    if (!const ['pending', 'registered'].contains(status) ||
        (status == 'registered' &&
            (credentialId == null || credentialId!.trim().isEmpty)) ||
        (status == 'pending' && credentialId != null)) {
      throw ArgumentError(
          'Invalid fingerprint enrollment status or credential.');
    }
  }

  final String employeeUid;
  final String employeeName;
  final String department;
  final String status;
  final String? credentialId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String updatedBy;

  factory FingerprintEnrollment.fromJson(Map<String, dynamic> json) {
    final status = _string(json['status'], fallback: 'pending');
    final rawCredentialId = json['credentialId'];
    if (rawCredentialId != null &&
        (rawCredentialId is! String || rawCredentialId.trim().isEmpty)) {
      throw const FormatException('Invalid fingerprint credential reference.');
    }
    final credentialId = _optionalString(json['credentialId']);
    if (!const ['pending', 'registered'].contains(status) ||
        (status == 'registered' && credentialId == null) ||
        (status == 'pending' && credentialId != null)) {
      throw const FormatException('Invalid fingerprint enrollment status.');
    }

    return FingerprintEnrollment(
      employeeUid: _string(json['employeeUid']),
      employeeName: _string(json['employeeName'], fallback: 'Employee'),
      department: _string(json['department']),
      status: status,
      credentialId: credentialId,
      createdAt: _date(json['createdAt']),
      updatedAt: _date(json['updatedAt']),
      updatedBy: _string(json['updatedBy']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'employeeUid': employeeUid,
        'employeeName': employeeName,
        'department': department,
        'status': status,
        'credentialId': credentialId,
        'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
        'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
        'updatedBy': updatedBy,
      };

  static String _string(dynamic value, {String fallback = ''}) =>
      value is String ? value : fallback;

  static String? _optionalString(dynamic value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate().toLocal();
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}
