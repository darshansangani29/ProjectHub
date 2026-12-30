import 'package:flutter/material.dart';
import 'app/app.dart';
import 'app/app_bootstrap.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Safely initialize OneSignal only on supported mobile platforms (Android/iOS).
  // Calling OneSignal directly on Windows/Web/Desktop throws MissingPluginException
  // before runApp() and causes a blank window.
  try {
    await NotificationService.initialize();
  } catch (error) {
    debugPrint('NotificationService initialization skipped: $error');
  }

  return runProjectWorkspaceApp(child: const ProjectManagementDashboardApp());
}