import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'map_picker.dart';
import 'media_upload_service.dart';

class PostRideScreen extends StatefulWidget {
  const PostRideScreen({super.key});

  @override
  State<PostRideScreen> createState() => _PostRideScreenState();
}

class _PostRideScreenState extends State<PostRideScreen> {
  final TextEditingController _fareCtrl = TextEditingController();
  final TextEditingController _seatsCtrl = TextEditingController();

  LatLng? _source;
  LatLng? _destination;
  String _sourceAddress = '';
  String _destinationAddress = '';

  final Completer<GoogleMapController> _mapController = Completer();
  final List<XFile> _mediaFiles = [];

  bool _posting = false;

  @override
  void dispose() {
    _fareCtrl.dispose();
    _seatsCtrl.dispose();
    super.dispose();
  }

  // ---------------- PICK LOCATIONS ----------------

  Future<void> _pickSource() async {
    final res = await Navigator.push<MapPickerResult?>(
      context,
      MaterialPageRoute(builder: (_) => const MapPicker(title: 'Pick Pickup')),
    );

    if (res != null) {
      setState(() {
        _source = res.position;
        _sourceAddress = res.address;
      });
    }
  }

  Future<void> _pickDestination() async {
    final res = await Navigator.push<MapPickerResult?>(
      context,
      MaterialPageRoute(
        builder: (_) => const MapPicker(title: 'Pick Destination'),
      ),
    );

    if (res != null) {
      setState(() {
        _destination = res.position;
        _destinationAddress = res.address;
      });
    }
  }

  // ---------------- MEDIA PICK (OPTIONAL) ----------------

  Future<void> _pickMedia() async {
    final picker = ImagePicker();
    final files = await picker.pickMultipleMedia();
    if (files.isNotEmpty) {
      setState(() => _mediaFiles.addAll(files));
    }
  }

  // ---------------- POST RIDE (FIXED STEP-1) ----------------

  Future<void> _postRide() async {
    if (_posting) return;

    if (_source == null || _destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick pickup & destination')),
      );
      return;
    }

    if (_fareCtrl.text.isEmpty || _seatsCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter fare & seats')),
      );
      return;
    }

    final int fare = int.tryParse(_fareCtrl.text) ?? 0;
    final int seats = int.tryParse(_seatsCtrl.text) ?? 0;

    // 🚫 HARD BLOCK — NO 0 SEATS
    if (seats <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Available seats must be at least 1'),
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _posting = true);

    try {
      List<String> mediaUrls = [];

      // MEDIA IS OPTIONAL
      if (_mediaFiles.isNotEmpty) {
        final mediaService = MediaUploadService();
        mediaUrls = await mediaService.uploadRideMedia(_mediaFiles);
      }

      await FirebaseFirestore.instance.collection('rides').add({
        'driverId': user.uid,
        'source': {
          'lat': _source!.latitude,
          'lng': _source!.longitude,
        },
        'destination': {
          'lat': _destination!.latitude,
          'lng': _destination!.longitude,
        },
        'sourceAddress': _sourceAddress,
        'destinationAddress': _destinationAddress,
        'farePerSeat': fare,
        'availableSeats': seats, // ✅ GUARANTEED >= 1
        'media': mediaUrls,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Ride posted successfully')),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post Ride'),
        backgroundColor: Colors.teal,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.location_on),
              title: Text(
                _sourceAddress.isEmpty
                    ? 'Pick Pickup Location'
                    : _sourceAddress,
              ),
              onTap: _pickSource,
            ),
            ListTile(
              leading: const Icon(Icons.flag),
              title: Text(
                _destinationAddress.isEmpty
                    ? 'Pick Destination'
                    : _destinationAddress,
              ),
              onTap: _pickDestination,
            ),

            if (_source != null && _destination != null)
              SizedBox(
                height: 220,
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _source!,
                    zoom: 13,
                  ),
                  markers: {
                    Marker(markerId: const MarkerId('src'), position: _source!),
                    Marker(
                        markerId: const MarkerId('dest'),
                        position: _destination!),
                  },
                  onMapCreated: (c) {
                    if (!_mapController.isCompleted) {
                      _mapController.complete(c);
                    }
                  },
                ),
              ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _fareCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Fare per seat (₹)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _seatsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Available seats',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: _pickMedia,
              icon: const Icon(Icons.add_a_photo),
              label: const Text('Add photos / video (optional)'),
            ),

            if (_mediaFiles.isNotEmpty)
              Text(
                '${_mediaFiles.length} media selected',
                style: const TextStyle(color: Colors.green),
              ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _posting ? null : _postRide,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                minimumSize: const Size.fromHeight(50),
              ),
              child: _posting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Post Ride'),
            ),
          ],
        ),
      ),
    );
  }
}
