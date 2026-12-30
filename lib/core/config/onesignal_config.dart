class OneSignalConfig {
  const OneSignalConfig._();

  static const String backendBaseUrl = String.fromEnvironment(
    'ONESIGNAL_BACKEND_URL',
    defaultValue: '',
  );

  static Uri endpoint(String path) {
    final baseUrl = backendBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (baseUrl.isEmpty) {
      throw StateError(
        'ONESIGNAL_BACKEND_URL is not configured. '
        'Build the app with the deployed Vercel API URL.',
      );
    }
    return Uri.parse('$baseUrl${path.startsWith('/') ? path : '/$path'}');
  }
}
