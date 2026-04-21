import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'home_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  // Controllers
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final ageController = TextEditingController();
  final addressController = TextEditingController();
  final stateController = TextEditingController();
  final countryController = TextEditingController();
  final aadhaarController = TextEditingController();
  final vehicleController = TextEditingController();
  final licenseController = TextEditingController();

  String? selectedGender;
  String selectedRole = 'rider';

  File? _profileImage;
  String? profileImageUrl;

  bool aadhaarVerified = false;
  bool licenseVerified = false;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ---------------- LOAD PROFILE ----------------
  Future<void> _loadProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final doc = await _firestore.collection('users').doc(user.uid).get();
    if (!doc.exists) return;

    final d = doc.data()!;
    setState(() {
      nameController.text = d['name'] ?? '';
      emailController.text = d['email'] ?? '';
      ageController.text = d['age']?.toString() ?? '';
      addressController.text = d['address'] ?? '';
      stateController.text = d['state'] ?? '';
      countryController.text = d['country'] ?? '';
      aadhaarController.text = d['aadhaarNumber'] ?? '';
      vehicleController.text = d['vehicleNumber'] ?? '';
      licenseController.text = d['licenseNumber'] ?? '';

      selectedGender = d['gender'];
      selectedRole = d['role'] ?? 'rider';

      aadhaarVerified = d['aadhaarVerified'] == true;
      licenseVerified = d['licenseVerified'] == true;
      profileImageUrl = d['profileImageUrl'];
    });
  }

  // ---------------- PICK IMAGE ----------------
  Future<File?> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
    );
    return picked == null ? null : File(picked.path);
  }

  // ---------------- PROFILE PHOTO ----------------
  Future<void> _updateProfilePhoto() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final file = await _pickImage();
    if (file == null) return;

    setState(() => isLoading = true);

    try {
      final ref = _storage.ref().child('profile_photos/${user.uid}.jpg');
      await ref.putFile(file);
      final url = await ref.getDownloadURL();

      await _firestore.collection('users').doc(user.uid).set({
        'profileImageUrl': url,
      }, SetOptions(merge: true));

      setState(() {
        _profileImage = file;
        profileImageUrl = url;
      });
    } catch (_) {
      _showError('Profile photo upload failed');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ---------------- AADHAAR ----------------
  Future<void> _uploadAadhaar() async {
    if (aadhaarVerified) {
      _showError('Aadhaar already verified');
      return;
    }

    final user = _auth.currentUser;
    if (user == null) return;

    final file = await _pickImage();
    if (file == null) return;

    setState(() => isLoading = true);

    try {
      final recognizer = TextRecognizer();
      final result = await recognizer.processImage(
        InputImage.fromFile(file),
      );
      recognizer.close();

      final text = result.text.replaceAll(' ', '');
      final match = RegExp(r'\b\d{12}\b').firstMatch(text);
      if (match == null) {
        _showError('Aadhaar number not detected');
        return;
      }

      aadhaarController.text = match.group(0)!;

      final ref = _storage.ref().child('aadhaar/${user.uid}.jpg');
      await ref.putFile(file);
      final url = await ref.getDownloadURL();

      await _firestore.collection('users').doc(user.uid).set({
        'aadhaarNumber': aadhaarController.text.trim(),
        'aadhaarImageUrl': url,
        'aadhaarVerified': true,
      }, SetOptions(merge: true));

      setState(() => aadhaarVerified = true);
    } catch (_) {
      _showError('Aadhaar upload failed');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ---------------- LICENSE ----------------
  Future<void> _uploadLicense() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final file = await _pickImage();
    if (file == null) return;

    setState(() => isLoading = true);

    try {
      final recognizer = TextRecognizer();
      final result = await recognizer.processImage(
        InputImage.fromFile(file),
      );
      recognizer.close();

      final text = result.text.replaceAll(' ', '');
      final match = RegExp(r'[A-Z]{2}[0-9]{13}').firstMatch(text);
      if (match != null) {
        licenseController.text = match.group(0)!;
      }

      final ref = _storage.ref().child('license/${user.uid}.jpg');
      await ref.putFile(file);
      final url = await ref.getDownloadURL();

      await _firestore.collection('users').doc(user.uid).set({
        'licenseNumber': licenseController.text.trim(),
        'licenseImageUrl': url,
        'licenseVerified': true,
      }, SetOptions(merge: true));

      setState(() => licenseVerified = true);
    } catch (_) {
      _showError('License upload failed');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ---------------- SAVE ----------------
  Future<void> _saveChanges() async {
    final user = _auth.currentUser;
    if (user == null) return;

    setState(() => isLoading = true);

    try {
      await _firestore.collection('users').doc(user.uid).set({
        'name': nameController.text.trim(),
        'email': emailController.text.trim(),
        'age': int.tryParse(ageController.text),
        'address': addressController.text.trim(),
        'state': stateController.text.trim(),
        'country': countryController.text.trim(),
        'gender': selectedGender,
        'role': selectedRole,
        'vehicleNumber':
        selectedRole == 'driver' ? vehicleController.text.trim() : null,
        'profileComplete': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (_) {
      _showError('Failed to save profile');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

              // PROFILE PHOTO
              Center(
                child: GestureDetector(
                  onTap: isLoading ? null : _updateProfilePhoto,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _profileImage != null
                        ? FileImage(_profileImage!)
                        : (profileImageUrl != null
                        ? NetworkImage(profileImageUrl!)
                        : null) as ImageProvider?,
                    child: profileImageUrl == null && _profileImage == null
                        ? const Icon(Icons.camera_alt, size: 36)
                        : null,
                  ),
                ),
              ),

              const SizedBox(height: 25),

              _field(nameController, 'Full Name'),
              _field(emailController, 'Email'),
              _field(ageController, 'Age', TextInputType.number),
              _field(addressController, 'Address'),
              _field(stateController, 'State'),
              _field(countryController, 'Country'),

              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Gender',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) => setState(() => selectedGender = v),
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: selectedRole,
                decoration: const InputDecoration(
                  labelText: 'Role',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'rider', child: Text('Rider')),
                  DropdownMenuItem(value: 'driver', child: Text('Driver')),
                ],
                onChanged: (v) => setState(() => selectedRole = v!),
              ),

              const SizedBox(height: 16),

              _field(aadhaarController, 'Aadhaar Number', TextInputType.number),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Upload Aadhaar Card'),
                trailing: ElevatedButton(
                  onPressed: isLoading ? null : _uploadAadhaar,
                  child: const Text('Upload'),
                ),
              ),

              if (selectedRole == 'driver') ...[
                const SizedBox(height: 12),
                _field(vehicleController, 'Vehicle Number'),
                _field(licenseController, 'License Number'),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Upload Driving License'),
                  trailing: ElevatedButton(
                    onPressed: isLoading ? null : _uploadLicense,
                    child: const Text('Upload'),
                  ),
                ),
              ],

              const SizedBox(height: 30),

              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: isLoading ? null : _saveChanges,
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Save & Continue'),
                ),
              ),
            ],
          ),
        ),
      ),

    );
  }

  Widget _field(TextEditingController c, String label,
      [TextInputType type = TextInputType.text]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }


  void _showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}
