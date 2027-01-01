import 'package:flutter_test/flutter_test.dart';
import 'package:project_management_dashboard/core/constants/app_enums.dart';
import 'package:project_management_dashboard/core/permissions/permission_service.dart';
import 'package:project_management_dashboard/data/models/member.dart';
import 'package:project_management_dashboard/features/leave_management/leave_date_utils.dart';

void main() {
  group('LeaveDateUtils.workingDays', () {
    test('counts weekdays inclusively and excludes weekends', () {
      expect(
        LeaveDateUtils.workingDays(
          DateTime(2027, 1, 1),
          DateTime(2027, 1, 4),
        ),
        2,
      );
    });

    test('returns zero for a reversed date range', () {
      expect(
        LeaveDateUtils.workingDays(
          DateTime(2027, 1, 5),
          DateTime(2027, 1, 4),
        ),
        0,
      );
    });
  });

  test('leave access is available to employees but not client viewers', () {
    Member member(UserRole role) => Member(
          uid: 'member',
          displayName: 'Member',
          email: 'member@example.com',
          role: role,
          status: 'active',
        );

    expect(
      PermissionService.canAccessSection(
        member(UserRole.employee),
        MainSection.leaveManagement,
      ),
      isTrue,
    );
    expect(
      PermissionService.canAccessSection(
        member(UserRole.clientViewer),
        MainSection.leaveManagement,
      ),
      isFalse,
    );
  });
}
