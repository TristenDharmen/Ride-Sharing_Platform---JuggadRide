import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart';
import 'package:share_plus/share_plus.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  final Location _location = Location();

  GoogleMapController? _mapController;
  LatLng? _currentLatLng;
  StreamSubscription<LocationData>? _locationSub;

  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _startLocation();
  }

  // ================= LOCATION =================

  Future<void> _startLocation() async {
    bool serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) return;
    }

    PermissionStatus permission = await _location.hasPermission();
    if (permission == PermissionStatus.denied) {
      permission = await _location.requestPermission();
      if (permission != PermissionStatus.granted) return;
    }

    final first = await _location.getLocation();
    if (!mounted) return;

    if (first.latitude != null && first.longitude != null) {
      setState(() {
        _currentLatLng = LatLng(first.latitude!, first.longitude!);
      });
    }

    _locationSub = _location.onLocationChanged.listen((loc) {
      if (!mounted) return;
      if (loc.latitude == null || loc.longitude == null) return;

      final pos = LatLng(loc.latitude!, loc.longitude!);
      setState(() => _currentLatLng = pos);

      if (_mapReady && _mapController != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLng(pos),
        );
      }
    });
  }

  // ================= SHARE =================

  Future<void> _shareLocation() async {
    if (_currentLatLng == null) return;

    final lat = _currentLatLng!.latitude;
    final lng = _currentLatLng!.longitude;

    final url = "https://maps.google.com/?q=$lat,$lng";

    await Share.share(
      "🚨 SOS ALERT 🚨\nI need help!\nMy live location:\n$url",
    );
  }

  // ================= CLEANUP =================

  @override
  void dispose() {
    _locationSub?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("SOS"),
        actions: [
          TextButton.icon(
            onPressed: _shareLocation,
            icon: const Icon(Icons.share, color: Colors.white),
            label: const Text("Share", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),

      body: _currentLatLng == null
          ? const Center(child: CircularProgressIndicator())
          : SizedBox.expand(
        child: GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _currentLatLng!,
            zoom: 16,
          ),
          myLocationEnabled: true,
          myLocationButtonEnabled: true,
          zoomControlsEnabled: true,
          onMapCreated: (controller) {
            _mapController = controller;
            _mapReady = true;
          },
        ),
      ),

      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.red,
        onPressed: _shareLocation,
        child: const Icon(Icons.sos),
      ),
    );
  }
}
