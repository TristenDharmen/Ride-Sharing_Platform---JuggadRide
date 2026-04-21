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

  /// Initialize FCM safely
  Future<void> init() async {
    try {
      // Request permission (mostly for iOS)
      await _fcm.requestPermission();

      // Save token if available
      await saveCurrentToken();

      // Foreground message listener (SAFE)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint(
          'FCM foreground: ${message.notification?.title}',
        );
      });

      debugPrint('NotificationService initialized');
    } catch (e) {
      debugPrint('NotificationService init error (ignored): $e');
    }
  }

  /// Get current token and save
  Future<String?> saveCurrentToken() async {
    try {
      final token = await _fcm.getToken();
      if (token == null) return null;

      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return null;

      await _db.collection('users').doc(uid).set({
        'fcmToken': token,
        'fcmUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return token;
    } catch (e) {
      debugPrint('saveCurrentToken failed (ignored): $e');
      return null;
    }
  }

  /// Clear token on logout (optional)
  Future<void> clearToken() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      await _db.collection('users').doc(uid).update({
        'fcmToken': FieldValue.delete(),
      });
    } catch (e) {
      debugPrint('clearToken failed (ignored): $e');
    }
  }
}
