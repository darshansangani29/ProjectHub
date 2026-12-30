import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/platform/workspace_platform.dart';

/// Controls which product surface is running.
///
/// - [auto] keeps the existing single-entry behavior.
/// - [adminWeb] forces the fixed admin dashboard shell for admin roles.
/// - [employeeMobile] forces the employee shell.
enum AppSurfaceMode {
  auto,
  adminWeb,
  employeeMobile,
}

final appSurfaceModeProvider = Provider<AppSurfaceMode>((ref) => AppSurfaceMode.auto);

/// Allows any user (including admins/managers) to toggle into the redesigned
/// Employee Web Portal view on Web/Desktop.
final forceEmployeeWebPortalProvider = StateProvider<bool>((ref) => false);

/// True only for the native Android/iOS employee mobile runtime.
/// Web and Windows/macOS/Linux desktop always use the redesigned Employee Web Portal
/// instead of the mobile phone SDUI JSON renderer.
final useMobileServerDrivenUiProvider = Provider<bool>((ref) {
  if (WorkspacePlatform.isWeb || WorkspacePlatform.isDesktopApp) {
    return false;
  }
  final mode = ref.watch(appSurfaceModeProvider);
  return switch (mode) {
    AppSurfaceMode.employeeMobile => true,
    AppSurfaceMode.adminWeb => false,
    AppSurfaceMode.auto => WorkspacePlatform.isNativeMobileApp,
  };
});
