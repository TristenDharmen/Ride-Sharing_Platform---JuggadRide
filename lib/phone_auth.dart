// lib/phone_auth.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'home_screen.dart';
import 'profile_setup_screen.dart';
import 'notification_service.dart';

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});

  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController phoneController = TextEditingController();
  final TextEditingController otpController = TextEditingController();

  bool codeSent = false;
  String verificationId = '';
  bool isNewUser = false;
  bool _authInProgress = false;

  // 👉 Step 1: Send OTP
  Future<void> _verifyPhoneNumber() async {
    final raw = phoneController.text.trim();
    if (raw.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid phone number")),
      );
      return;
    }

    final phone = "+91$raw";

    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Auto-retrieval or instant verification
        await _auth.signInWithCredential(credential);
        await _checkUser();
      },
      verificationFailed: (FirebaseAuthException e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${e.message}")),
        );
      },
      codeSent: (String verId, int? resendToken) {
        setState(() {
          verificationId = verId;
          codeSent = true;
        });
      },
      codeAutoRetrievalTimeout: (String verId) {
        verificationId = verId;
      },
    );
  }

  // 👉 Step 2: Verify OTP
  Future<void> _verifyOTP() async {
    if (_authInProgress) return;
    setState(() => _authInProgress = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpController.text.trim(),
      );
      await _auth.signInWithCredential(credential);
      await _checkUser();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid OTP")),
      );
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }

  // 👉 Step 3: Check if new or existing user
  Future<void> _checkUser() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _firestore.collection('users').doc(user.uid);
    final doc = await docRef.get();

    // Try to save the FCM token, but don't block the UI for long.
    Future<void> trySaveTokenWithTimeout() async {
      try {
        // wait at most 5 seconds for token saving
        await NotificationService()
            .saveCurrentToken()
            .timeout(const Duration(seconds: 5), onTimeout: () => null);
      } catch (e) {
        debugPrint('saveCurrentToken error (ignored): $e');
      }
    }

    if (doc.exists) {
      // Returning user → attempt token save and go to HomeScreen
      setState(() => isNewUser = false);

      // Start token save but don't await longer than timeout
      trySaveTokenWithTimeout();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
            (route) => false,
      );
    } else {
      // New user → create basic doc, attempt token save and go to profile setup
      setState(() => isNewUser = true);

      await docRef.set({
        'phone': user.phoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
        'profileComplete': false,
      });

      // Start token save (with timeout)
      trySaveTokenWithTimeout();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
            (route) => false,
      );
    }
  }

  @override
  void dispose() {
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("RideSaathi Login"),
        backgroundColor: Colors.teal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isNewUser ? "Sign Up to RideSaathi" : "Welcome Back! Sign In",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
              ),
            ),
            const SizedBox(height: 20),
            if (!codeSent)
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: "Enter Phone Number",
                  border: OutlineInputBorder(),
                  prefixText: '+91 ',
                ),
              ),
            if (codeSent)
              TextField(
                controller: otpController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Enter OTP",
                  border: OutlineInputBorder(),
                ),
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: codeSent ? _verifyOTP : _verifyPhoneNumber,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                padding: const EdgeInsets.symmetric(horizontal: 80, vertical: 15),
              ),
              child: _authInProgress
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(codeSent ? "Verify OTP" : "Send OTP"),
            ),
          ],
        ),
      ),
    );
  }
}
