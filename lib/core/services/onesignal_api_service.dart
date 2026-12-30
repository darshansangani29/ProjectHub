import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/onesignal_config.dart';

class OneSignalApiService {
  const OneSignalApiService._();

  // =========================================================================
  // 1. SEND TO MULTIPLE SPECIFIC USERS (BY EXTERNAL UID)
  // =========================================================================
  static Future<bool> sendPushToUsers({
    required String companyId,
    required List<String> recipientUids,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? groupKey,
    String? imageUrl,
    String? androidChannelId,
    List<Map<String, String>>? customButtons,
  }) async {
    if (recipientUids.isEmpty) return false;

    final cleanUids = recipientUids
        .map((uid) => uid.trim())
        .where((uid) => uid.isNotEmpty)
        .toList();

    if (cleanUids.isEmpty) return false;

    final payload = _buildBasePayload(
      title: title,
      message: message,
      additionalData: additionalData,
      groupKey: groupKey,
      imageUrl: imageUrl,
      androidChannelId: androidChannelId,
      customButtons: customButtons,
    );

    return _sendRequest(
      companyId: companyId,
      audience: 'users',
      payload: payload..['recipientUids'] = cleanUids,
    );
  }

  // =========================================================================
  // 2. SEND TO A SINGLE USER (CONVENIENCE API)
  // =========================================================================
  static Future<bool> sendPushToSingleUser({
    required String companyId,
    required String recipientUid,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? groupKey,
    String? imageUrl,
  }) async {
    return sendPushToUsers(
      companyId: companyId,
      recipientUids: [recipientUid],
      title: title,
      message: message,
      additionalData: additionalData,
      groupKey: groupKey,
      imageUrl: imageUrl,
    );
  }

  // =========================================================================
  // 3. SEND TO USERS BY TAG / ROLE / PROJECT (e.g., tagKey: 'department', tagValue: 'IT')
  // =========================================================================
  static Future<bool> sendPushByTag({
    required String companyId,
    required String tagKey,
    required String tagValue,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? groupKey,
    String? imageUrl,
  }) async {
    if (tagKey.trim().isEmpty || tagValue.trim().isEmpty) return false;

    final payload = _buildBasePayload(
      title: title,
      message: message,
      additionalData: additionalData,
      groupKey: groupKey,
      imageUrl: imageUrl,
    )
      ..['tagKey'] = tagKey.trim()
      ..['tagValue'] = tagValue.trim();

    return _sendRequest(
        companyId: companyId, audience: 'tag', payload: payload);
  }

  // =========================================================================
  // 4. BROADCAST PUSH TO ALL SUBSCRIBED USERS (COMPANY-WIDE ANNOUNCEMENTS)
  // =========================================================================
  static Future<bool> sendBroadcastToAll({
    required String companyId,
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? imageUrl,
  }) async {
    final payload = _buildBasePayload(
      title: title,
      message: message,
      additionalData: additionalData,
      imageUrl: imageUrl,
    );

    return _sendRequest(
      companyId: companyId,
      audience: 'broadcast',
      payload: payload,
    );
  }

  // =========================================================================
  // 5. CANCEL A SCHEDULED / PENDING NOTIFICATION BY ID
  // =========================================================================
  static Future<bool> cancelNotification({
    required String companyId,
    required String notificationId,
  }) async {
    if (notificationId.trim().isEmpty) return false;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw StateError('Sign in before cancelling a notification.');
      }
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Could not obtain the Firebase ID token.');
      }

      final uri = OneSignalConfig.endpoint(
        '/api/notifications/${Uri.encodeComponent(notificationId.trim())}',
      ).replace(queryParameters: {'companyId': companyId});
      final response = await http.delete(
        uri,
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        debugPrint(
            '[OneSignal backend] Notification cancelled: $notificationId');
        return true;
      } else {
        debugPrint(
            '[OneSignal backend] Cancel error: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('[OneSignal backend] Exception cancelling push: $e');
      return false;
    }
  }

  // =========================================================================
  // INTERNAL HELPERS
  // =========================================================================
  static Map<String, dynamic> _buildBasePayload({
    required String title,
    required String message,
    Map<String, dynamic>? additionalData,
    String? groupKey,
    String? imageUrl,
    String? androidChannelId,
    List<Map<String, String>>? customButtons,
  }) {
    return {
      'title': title,
      'message': message,
      'additionalData': additionalData ?? {},
      if (androidChannelId != null) 'androidChannelId': androidChannelId,
      if (groupKey != null) 'groupKey': groupKey,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (customButtons != null) 'customButtons': customButtons,
    };
  }

  static Future<bool> _sendRequest({
    required String companyId,
    required String audience,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw StateError('Sign in before sending a notification.');
      }
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Could not obtain the Firebase ID token.');
      }

      final response = await http.post(
        OneSignalConfig.endpoint('/api/notifications'),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          ...payload,
          'companyId': companyId,
          'audience': audience,
        }),
      );

      if (response.statusCode == 200) {
        debugPrint(
            '[OneSignal backend] Push sent successfully: ${response.body}');
        return true;
      } else {
        debugPrint(
            '[OneSignal backend] Error: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('[OneSignal backend] Exception sending push: $e');
      return false;
    }
  }
}
