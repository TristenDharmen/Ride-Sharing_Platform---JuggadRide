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

  bool _authInProgress = false;
  bool _sendingOtp = false;
  bool _navigationDone = false;

  // ---------------- SEND OTP ----------------
  Future<void> _verifyPhoneNumber() async {
    if (_sendingOtp) return;

    final raw = phoneController.text.trim();
    if (raw.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid phone number")),
      );
      return;
    }

    setState(() {
      _sendingOtp = true;
      _authInProgress = true;
    });

    final phone = "+91$raw";

    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),

      verificationCompleted: (PhoneAuthCredential credential) async {
        if (_navigationDone) return;
        await _auth.signInWithCredential(credential);
        await _checkUser();
      },

      verificationFailed: (FirebaseAuthException e) {
        if (mounted) {
          setState(() {
            _sendingOtp = false;
            _authInProgress = false;
          });
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message ?? 'Error')));
      },

      codeSent: (String verId, int? resendToken) {
        if (!mounted) return;
        setState(() {
          verificationId = verId;
          codeSent = true;
          _sendingOtp = false;
          _authInProgress = false;
        });
      },

      codeAutoRetrievalTimeout: (String verId) {
        verificationId = verId;
        if (mounted) {
          setState(() {
            _sendingOtp = false;
            _authInProgress = false;
          });
        }
      },
    );
  }

  // ---------------- VERIFY OTP ----------------
  Future<void> _verifyOTP() async {
    if (_authInProgress || _navigationDone) return;

    setState(() => _authInProgress = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpController.text.trim(),
      );

      await _auth.signInWithCredential(credential);
      await _checkUser();
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid OTP")),
      );
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }

  // ---------------- CHECK USER (FIXED) ----------------
  Future<void> _checkUser() async {
    if (_navigationDone) return;
    _navigationDone = true;

    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _firestore.collection('users').doc(user.uid);
    final doc = await docRef.get();

    try {
      NotificationService()
          .saveCurrentToken()
          .timeout(const Duration(seconds: 5));
    } catch (_) {}

    if (!mounted) return;

    // ✅ KEY FIX HERE
    if (doc.exists && doc.data()?['profileComplete'] == true) {
      // Existing COMPLETE user → Home
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
            (_) => false,
      );
    } else {
      // New OR incomplete user → Profile setup
      await docRef.set({
        'phone': user.phoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
        'profileComplete': false,
      }, SetOptions(merge: true));

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
            (_) => false,
      );
    }
  }


  @override
  void dispose() {
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("JuggadRide", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                height: 90,
                width: 90,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(Icons.directions_car, color: Colors.white, size: 48),
              ),

              const SizedBox(height: 24),
              const Text("Welcome to JuggadRide",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text("Share rides • Save money • Travel smart",
                  style: TextStyle(color: Colors.grey)),

              const SizedBox(height: 30),

              if (!codeSent)
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: "Phone Number",
                    prefixText: "+91 ",
                  ),
                ),

              if (codeSent)
                TextField(
                  controller: otpController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: "OTP"),
                ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: (_authInProgress || _sendingOtp)
                      ? null
                      : (codeSent ? _verifyOTP : _verifyPhoneNumber),
                  child: _authInProgress
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(codeSent ? "Verify OTP" : "Send OTP"),
                ),
              ),

              const SizedBox(height: 16),
              const Text("We never share your phone number",
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}
