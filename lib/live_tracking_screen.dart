import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart'; // ✅ NEW

class LiveTrackingScreen extends StatefulWidget {
  const LiveTrackingScreen({super.key});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  final Location _location = Location();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  GoogleMapController? _mapController;
  StreamSubscription<LocationData>? _locationSubscription;
  LatLng? _currentPosition;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _startLiveTracking();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    super.dispose();
  }

  // 🚀 Start tracking + Firestore sync
  Future<void> _startLiveTracking() async {
    final user = _auth.currentUser;
    if (user == null) return;

    bool serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) return;
    }

    PermissionStatus permissionGranted = await _location.hasPermission();
    if (permissionGranted == PermissionStatus.denied) {
      permissionGranted = await _location.requestPermission();
      if (permissionGranted != PermissionStatus.granted) return;
    }

    _location.changeSettings(interval: 3000, accuracy: LocationAccuracy.high);

    _locationSubscription = _location.onLocationChanged.listen((loc) async {
      if (loc.latitude == null || loc.longitude == null) return;

      final pos = LatLng(loc.latitude!, loc.longitude!);
      setState(() => _currentPosition = pos);

      // 🔁 Update Firestore live location
      await _firestore.collection('live_locations').doc(user.uid).set({
        'latitude': loc.latitude,
        'longitude': loc.longitude,
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 🎯 Move camera smoothly
      if (_mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLng(pos));
      }
    });

    setState(() => _isSharing = true);
  }

  // 🧭 Stop sharing
  Future<void> _stopSharing() async {
    await _locationSubscription?.cancel();
    setState(() => _isSharing = false);
  }

  // 🌍 Generate shareable Google Maps link
  Future<void> _shareLiveLocation() async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Location not ready yet 🕓")),
      );
      return;
    }

    final lat = _currentPosition!.latitude;
    final lng = _currentPosition!.longitude;
    final googleMapsUrl = "https://www.google.com/maps?q=$lat,$lng";

    await Share.share(
      "🚗 I'm sharing my live location via RideSaathi!\n\nTrack me here:\n$googleMapsUrl",
      subject: "Live Ride Tracking",
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Live Ride Tracking"),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            icon: const Icon(Icons.safety_check, color: Colors.white),
            onPressed: () {
              Navigator.pushNamed(context, '/safety');
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          _currentPosition == null
              ? const Center(child: CircularProgressIndicator())
              : GoogleMap(
            onMapCreated: (controller) => _mapController = controller,
            initialCameraPosition: CameraPosition(
              target: _currentPosition!,
              zoom: 16,
            ),
            markers: {
              Marker(
                markerId: const MarkerId('me'),
                position: _currentPosition!,
                infoWindow: const InfoWindow(title: "Your Live Location"),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure,
                ),
              ),
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            zoomControlsEnabled: false,
          ),
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Column(
              children: [
                if (_isSharing)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.stop_circle, color: Colors.white),
                    label: const Text(
                      "Stop Sharing",
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _stopSharing,
                  ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.share_location, color: Colors.white),
                  label: const Text(
                    "Share Live Location",
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _shareLiveLocation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
