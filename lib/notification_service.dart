// lib/notification_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Initialize FCM (safe: won't crash app if emulator / Play Services missing)
  Future<void> init() async {
    try {
      // Request permission (iOS). On Android it's mostly a no-op.
      await _fcm.requestPermission();

      // Try to get token now and save if available.
      await saveCurrentToken();

      // Register background handler (must be a top-level function).
      try {
        FirebaseMessaging.onBackgroundMessage(_backgroundHandler);
      } catch (e, st) {
        debugPrint('Could not register onBackgroundMessage (ignored): $e\n$st');
      }

      // Foreground message listener (optional)
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        debugPrint('FCM onMessage: ${msg.messageId} ${msg.notification?.title}');
      });

      debugPrint('NotificationService.init() completed.');
    } catch (e, st) {
      // VERY defensive: don't allow notification init to crash the app.
      debugPrint('NotificationService.init() top-level error (ignored): $e\n$st');
    }
  }

  /// Fetch current device token (if possible) and save it to Firestore for the
  /// currently signed-in user. Safe and non-throwing: returns null on failure.
  Future<String?> saveCurrentToken() async {
    try {
      String? token;
      try {
        token = await _fcm.getToken();
      } catch (e, st) {
        debugPrint('FCM getToken failed (non-fatal): $e\n$st');
        token = null;
      }

      if (token == null) {
        debugPrint('No FCM token available (skipping save).');
        return null;
      }

      await saveToken(token);
      return token;
    } catch (e, st) {
      debugPrint('saveCurrentToken failed (ignored): $e\n$st');
      return null;
    }
  }

  /// Save a known token string for the currently signed-in user.
  Future<void> saveToken(String token) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        debugPrint('No signed-in user — token not saved.');
        return;
      }

      await _db.collection('users').doc(uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('Saved FCM token for user $uid');
    } catch (e, st) {
      debugPrint('Failed to save FCM token (ignored): $e\n$st');
    }
  }

  /// Optional: clear saved token for current user (use on sign-out)
  Future<void> clearTokenForCurrentUser() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      await _db.collection('users').doc(uid).set({
        'fcmToken': FieldValue.delete(),
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('Cleared FCM token for user $uid');
    } catch (e, st) {
      debugPrint('Failed to clear FCM token (ignored): $e\n$st');
    }
  }
}

/// Background handler MUST be a top-level or static function and reachable by the
/// background isolate. Mark as entry point so it isn't tree-shaken.
@pragma('vm:entry-point')
Future<void> _backgroundHandler(RemoteMessage message) async {
  debugPrint('Background FCM message received: ${message.messageId}');
}
