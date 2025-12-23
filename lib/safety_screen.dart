import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

class SafetyScreen extends StatefulWidget {
  const SafetyScreen({super.key});

  @override
  State<SafetyScreen> createState() => _SafetyScreenState();
}

class _SafetyScreenState extends State<SafetyScreen> {
  final Location _location = Location();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  GoogleMapController? _mapController;
  LatLng? _currentLatLng;
  StreamSubscription<LocationData>? _locationSub;

  bool _sending = false;

  // ---------------- LOCATION ----------------

  Future<void> _startLocation() async {
    bool enabled = await _location.serviceEnabled();
    if (!enabled) {
      enabled = await _location.requestService();
      if (!enabled) return;
    }

    PermissionStatus permission = await _location.hasPermission();
    if (permission == PermissionStatus.denied) {
      permission = await _location.requestPermission();
      if (permission != PermissionStatus.granted) return;
    }

    _locationSub?.cancel();
    _locationSub = _location.onLocationChanged.listen((loc) {
      if (loc.latitude == null || loc.longitude == null) return;

      final latLng = LatLng(loc.latitude!, loc.longitude!);
      setState(() => _currentLatLng = latLng);

      _mapController?.animateCamera(
        CameraUpdate.newLatLng(latLng),
      );
    });
  }

  // ---------------- CONFIRM SOS ----------------

  Future<bool> _confirmSOS() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Send SOS?'),
        content: const Text(
          'This will alert emergency contacts and admins.\n'
              'Use only if you are in real danger.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send SOS'),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  // ---------------- SEND SOS ----------------

  Future<void> _sendSOS() async {
    if (_sending) return;

    final user = _auth.currentUser;
    if (user == null || _currentLatLng == null) return;

    final confirmed = await _confirmSOS();
    if (!confirmed) return;

    setState(() => _sending = true);

    try {
      // 🔹 Fetch emergency contacts snapshot
      final contactsSnap = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('emergency_contacts')
          .get();

      final contacts = contactsSnap.docs.map((d) => {
        'name': d['name'],
        'phone': d['phone'],
      }).toList();

      // 🔹 Create SOS alert
      final docRef = await _firestore.collection('safety_alerts').add({
        'userId': user.uid,
        'phone': user.phoneNumber,
        'lat': _currentLatLng!.latitude,
        'lng': _currentLatLng!.longitude,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'emergencyContacts': contacts,
      });

      // 🔹 Live location update
      _locationSub?.cancel();
      _locationSub = _location.onLocationChanged.listen((loc) {
        if (loc.latitude == null || loc.longitude == null) return;

        _firestore.collection('safety_alerts').doc(docRef.id).update({
          'lat': loc.latitude,
          'lng': loc.longitude,
        });
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🚨 SOS sent. Live tracking started')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ---------------- ACTIONS ----------------

  Future<void> _callEmergency() async {
    final uri = Uri.parse('tel:112');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _shareLocation() async {
    if (_currentLatLng == null) return;

    final url =
        'https://www.google.com/maps/search/?api=1&query=${_currentLatLng!.latitude},${_currentLatLng!.longitude}';
    Share.share('🚨 I need help! My location: $url');
  }

  // ---------------- LIFECYCLE ----------------

  @override
  void initState() {
    super.initState();
    _startLocation();
  }

  @override
  void dispose() {
    _locationSub?.cancel();
    super.dispose();
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 🗺 FULL MAP
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentLatLng ?? const LatLng(26.1445, 91.7362),
              zoom: 15,
            ),
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            onMapCreated: (c) => _mapController = c,
          ),

          // 🔝 TOP ACTIONS
          Positioned(
            top: 20,
            left: 16,
            right: 16,
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _callEmergency,
                    icon: const Icon(Icons.call),
                    label: const Text('Call 112'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _shareLocation,
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 🔴 BOTTOM CENTER SOS
          Positioned(
            left: 0,
            right: 0,
            bottom: 30,
            child: Center(
              child: GestureDetector(
                onTap: _sendSOS,
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red,
                    boxShadow: [
                      BoxShadow(color: Colors.black26, blurRadius: 15),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: _sending
                      ? const CircularProgressIndicator(
                    valueColor:
                    AlwaysStoppedAnimation<Color>(Colors.white),
                  )
                      : const Text(
                    'SOS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
