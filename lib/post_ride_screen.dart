import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'map_picker.dart';
import 'media_upload_service.dart';

class PostRideScreen extends StatefulWidget {
  /// 🔥 NEW: used for EDIT
  final String? rideId; // null = create, not null = edit
  final Map<String, dynamic>? existingData;

  const PostRideScreen({
    super.key,
    this.rideId,
    this.existingData,
  });

  @override
  State<PostRideScreen> createState() => _PostRideScreenState();
}

class _PostRideScreenState extends State<PostRideScreen> {
  final _fareCtrl = TextEditingController();
  final _seatsCtrl = TextEditingController();
  final _pickupManualCtrl = TextEditingController();
  final _destManualCtrl = TextEditingController();

  LatLng? _source;
  LatLng? _destination;

  final List<XFile> _mediaFiles = [];
  bool _posting = false;

  String? _vehicleNumber;
  String? _licenseNumber;

  // =====================================================
  // 🔥 PREFILL DATA WHEN EDITING
  // =====================================================
  @override
  void initState() {
    super.initState();

    if (widget.existingData != null) {
      final d = widget.existingData!;

      _pickupManualCtrl.text = d['sourceAddress'] ?? '';
      _destManualCtrl.text = d['destinationAddress'] ?? '';
      _fareCtrl.text = (d['farePerSeat'] ?? '').toString();
      _seatsCtrl.text = (d['availableSeats'] ?? '').toString();
    }
  }

  // =====================================================
  // PICK LOCATIONS
  // =====================================================
  Future<void> _pickSource() async {
    final res = await Navigator.push<MapPickerResult?>(
      context,
      MaterialPageRoute(builder: (_) => const MapPicker(title: 'Pickup')),
    );
    if (res != null) {
      setState(() {
        _source = res.position;
        _pickupManualCtrl.text = res.address;
      });
    }
  }

  Future<void> _pickDestination() async {
    final res = await Navigator.push<MapPickerResult?>(
      context,
      MaterialPageRoute(builder: (_) => const MapPicker(title: 'Destination')),
    );
    if (res != null) {
      setState(() {
        _destination = res.position;
        _destManualCtrl.text = res.address;
      });
    }
  }

  // =====================================================
  // PICK MEDIA
  // =====================================================
  Future<void> _pickMedia() async {
    final picker = ImagePicker();
    final files = await picker.pickMultipleMedia();
    if (files.isNotEmpty) {
      setState(() => _mediaFiles.addAll(files));
    }
  }

  // =====================================================
  // 🔥 CREATE OR UPDATE RIDE (THIS IS STEP 3 FIX)
  // =====================================================
  Future<void> _postRide() async {
    if (_posting) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final profile = userDoc.data();
    if (profile == null) {
      _showError('User profile not found');
      return;
    }

    // 🔒 DRIVER CHECK
    if (profile['role'] != 'driver') {
      _showError('Only drivers can post rides');
      return;
    }

    if (profile['profileComplete'] != true ||
        profile['aadhaarVerified'] != true) {
      _showError('Complete profile verification first');
      return;
    }

    _vehicleNumber = profile['vehicleNumber'];
    _licenseNumber = profile['licenseNumber'];

    if (_vehicleNumber == null || _licenseNumber == null) {
      _showError('Vehicle or license missing in profile');
      return;
    }

    if (_pickupManualCtrl.text.trim().isEmpty ||
        _destManualCtrl.text.trim().isEmpty) {
      _showError('Enter pickup & destination');
      return;
    }

    final fare = int.tryParse(_fareCtrl.text) ?? 0;
    final seats = int.tryParse(_seatsCtrl.text) ?? 0;

    if (fare <= 0 || seats <= 0) {
      _showError('Invalid fare or seats');
      return;
    }

    setState(() => _posting = true);

    try {
      // ---------- MEDIA ----------
      List<String> mediaUrls = [];
      String? imageUrl;

      if (_mediaFiles.isNotEmpty) {
        mediaUrls =
        await MediaUploadService().uploadRideMedia(_mediaFiles);
        if (mediaUrls.isNotEmpty) {
          imageUrl = mediaUrls.first;
        }
      }

      final ridesRef = FirebaseFirestore.instance.collection('rides');

      // =====================================================
      // 🔥 DIFFERENCE BETWEEN CREATE & EDIT
      // =====================================================
      if (widget.rideId == null) {
        // ➕ CREATE
        await ridesRef.add({
          'driverId': user.uid,
          'sourceAddress': _pickupManualCtrl.text.trim(),
          'destinationAddress': _destManualCtrl.text.trim(),
          'farePerSeat': fare,
          'availableSeats': seats,
          'vehicleNumber': _vehicleNumber,
          'licenseNumber': _licenseNumber,
          'userName': profile['name'] ?? 'Rider',
          'media': mediaUrls,
          'imageUrl': imageUrl,
          'status': 'active',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        // ✏️ EDIT
        await ridesRef.doc(widget.rideId).update({
          'sourceAddress': _pickupManualCtrl.text.trim(),
          'destinationAddress': _destManualCtrl.text.trim(),
          'farePerSeat': fare,
          'availableSeats': seats,
          'media': mediaUrls,
          'imageUrl': imageUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.rideId == null
                ? '✅ Ride posted successfully'
                : '✏️ Ride updated successfully',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      _showError(e.toString());
    } finally {
      setState(() => _posting = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  // =====================================================
  // UI
  // =====================================================
  @override
  Widget build(BuildContext context) {
    final isEdit = widget.rideId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Ride' : 'Post Ride',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Route'),
            _card(
              Column(
                children: [
                  TextField(
                    controller: _pickupManualCtrl,
                    decoration: InputDecoration(
                      labelText: 'Pickup location',
                      prefixIcon: const Icon(Icons.my_location),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.map),
                        onPressed: _pickSource,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _destManualCtrl,
                    decoration: InputDecoration(
                      labelText: 'Destination',
                      prefixIcon: const Icon(Icons.location_on),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.map),
                        onPressed: _pickDestination,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle('Ride Details'),
            _card(
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _fareCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Fare (₹)',
                        prefixIcon: Icon(Icons.currency_rupee),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _seatsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Seats',
                        prefixIcon: Icon(Icons.event_seat),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle('Photos'),
            _card(
              OutlinedButton.icon(
                icon: const Icon(Icons.photo),
                label: Text(
                  _mediaFiles.isEmpty
                      ? 'Add ride photos'
                      : '${_mediaFiles.length} photo(s) added',
                ),
                onPressed: _pickMedia,
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _posting ? null : _postRide,
                child: Text(
                  isEdit ? 'Update Ride' : 'Post Ride',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title,
        style:
        const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
  );

  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.grey.shade300),
    ),
    child: child,
  );
}
