import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'phone_auth.dart';
import 'profile_setup_screen.dart';
import 'home_screen.dart';
import 'package:firebase_app_check/firebase_app_check.dart';


class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _activateAppCheck();
    _decide(); // your existing navigation logic
  }
  Future<void> _activateAppCheck() async {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.debug,
      );
      debugPrint('✅ App Check activated (debug)');
    } catch (e) {
      debugPrint('❌ App Check activation error: $e');
    }
  }



  Future<void> _decide() async {
    await Future.delayed(const Duration(seconds: 2));

    final user = _auth.currentUser;

    // 1️⃣ Not logged in
    if (user == null) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PhoneAuthScreen()),
      );
      return;
    }

    // 2️⃣ Logged in → check Firestore profile
    final doc =
    await _firestore.collection('users').doc(user.uid).get();

    // No user doc
    if (!doc.exists) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => const ProfileSetupScreen()),
      );
      return;
    }

    final data = doc.data() as Map<String, dynamic>;
    final bool profileComplete = data['profileComplete'] == true;

    // Profile incomplete
    if (!profileComplete) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => const ProfileSetupScreen()),
      );
      return;
    }

    // 3️⃣ Everything OK → HOME ONLY
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF00796B),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.directions_car,
                size: 80, color: Colors.white),
            SizedBox(height: 16),
            Text(
              'JuggadRide',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
