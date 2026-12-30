import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.employeeUid,
    required this.employeeName,
    required this.dateKey,
    required this.status,
    required this.source,
    this.department = '',
    this.checkInAt,
    this.checkOutAt,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
    this.updatedBy = '',
  });

  final String id;
  final String employeeUid;
  final String employeeName;
  final String department;
  final String dateKey;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final String status;
  final String notes;
  final String source;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String updatedBy;

  factory AttendanceRecord.fromJson(
    String id,
    Map<String, dynamic> json,
  ) =>
      AttendanceRecord(
        id: id,
        employeeUid: _string(json['employeeUid']),
        employeeName: _string(json['employeeName'], fallback: 'Employee'),
        department: _string(json['department']),
        dateKey: _string(json['dateKey']),
        checkInAt: _date(json['checkInAt']),
        checkOutAt: _date(json['checkOutAt']),
        status: _string(json['status'], fallback: 'absent'),
        notes: _string(json['notes']),
        source: _string(json['source'], fallback: 'admin'),
        createdAt: _date(json['createdAt']),
        updatedAt: _date(json['updatedAt']),
        updatedBy: _string(json['updatedBy']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'employeeUid': employeeUid,
        'employeeName': employeeName,
        'department': department,
        'dateKey': dateKey,
        'checkInAt': checkInAt == null ? null : Timestamp.fromDate(checkInAt!),
        'checkOutAt':
            checkOutAt == null ? null : Timestamp.fromDate(checkOutAt!),
        'status': status,
        'notes': notes,
        'source': source,
        'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
        'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
        'updatedBy': updatedBy,
      };

  AttendanceRecord copyWith({
    String? employeeName,
    String? department,
    DateTime? checkInAt,
    bool clearCheckInAt = false,
    DateTime? checkOutAt,
    bool clearCheckOutAt = false,
    String? status,
    String? notes,
    String? source,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
  }) =>
      AttendanceRecord(
        id: id,
        employeeUid: employeeUid,
        employeeName: employeeName ?? this.employeeName,
        department: department ?? this.department,
        dateKey: dateKey,
        checkInAt: clearCheckInAt ? null : checkInAt ?? this.checkInAt,
        checkOutAt: clearCheckOutAt ? null : checkOutAt ?? this.checkOutAt,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        source: source ?? this.source,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        updatedBy: updatedBy ?? this.updatedBy,
      );

  static String dateKeyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate().toLocal();
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  static String _string(dynamic value, {String fallback = ''}) =>
      value is String ? value : fallback;
}
