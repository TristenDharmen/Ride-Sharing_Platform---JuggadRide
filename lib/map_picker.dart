import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class MapPickerResult {
  final LatLng position;
  final String address;

  MapPickerResult({required this.position, required this.address});
}

class MapPicker extends StatefulWidget {
  final LatLng? initialPosition;
  final bool allowTapToPick;
  final String title;

  const MapPicker({
    this.initialPosition,
    this.allowTapToPick = true,
    this.title = "Pick location",
    super.key,
  });

  @override
  State<MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<MapPicker> {
  final Completer<GoogleMapController> _controller = Completer();

  LatLng? _picked;
  String _address = "";
  bool _loadingAddress = false;

  static const LatLng fallbackPos = LatLng(26.745, 94.216);

  @override
  void initState() {
    super.initState();
    _picked = widget.initialPosition;
    if (_picked != null) {
      _reverseGeocode(_picked!);
    }
  }

  // ---------------- LOCATION ----------------

  Future<LatLng> _getCurrentPos() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return fallbackPos;
      }

      LocationPermission p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
        if (p == LocationPermission.denied) return fallbackPos;
      }
      if (p == LocationPermission.deniedForever) return fallbackPos;

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return fallbackPos;
    }
  }

  // ---------------- REVERSE GEOCODE ----------------

  Future<void> _reverseGeocode(LatLng pos) async {
    if (!mounted) return;
    setState(() => _loadingAddress = true);

    try {
      final data =
      await placemarkFromCoordinates(pos.latitude, pos.longitude);

      if (!mounted) return;

      if (data.isNotEmpty) {
        final p = data.first;
        _address =
        "${p.name ?? ""}, ${p.locality ?? ""}, ${p.administrativeArea ?? ""}";
      } else {
        _address = "${pos.latitude}, ${pos.longitude}";
      }
    } catch (_) {
      _address = "${pos.latitude}, ${pos.longitude}";
    }

    if (!mounted) return;
    setState(() => _loadingAddress = false);
  }

  // ---------------- CAMERA ----------------

  Future<void> _moveCamera(LatLng target) async {
    if (!_controller.isCompleted) return;
    final c = await _controller.future;
    c.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: 16),
      ),
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.teal,
        actions: [
          TextButton(
            onPressed: _picked == null
                ? null
                : () {
              Navigator.pop(
                context,
                MapPickerResult(
                  position: _picked!,
                  address: _address,
                ),
              );
            },
            child: const Text(
              "Select",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: FutureBuilder<LatLng>(
        future: widget.initialPosition != null
            ? Future.value(widget.initialPosition)
            : _getCurrentPos(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final startPos = snapshot.data!;

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition:
                CameraPosition(target: startPos, zoom: 14),
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                onMapCreated: (c) {
                  if (!_controller.isCompleted) {
                    _controller.complete(c);
                  }
                  Future.microtask(() {
                    if (mounted) _moveCamera(startPos);
                  });
                },
                onTap: widget.allowTapToPick
                    ? (pos) {
                  if (!mounted) return;
                  setState(() => _picked = pos);
                  _reverseGeocode(pos);
                }
                    : null,
                markers: _picked == null
                    ? {}
                    : {
                  Marker(
                    markerId: const MarkerId("picked"),
                    position: _picked!,
                  ),
                },
              ),

              Positioned(
                right: 16,
                bottom: 100,
                child: FloatingActionButton(
                  backgroundColor: Colors.white,
                  child:
                  const Icon(Icons.my_location, color: Colors.teal),
                  onPressed: () async {
                    final pos = await _getCurrentPos();
                    if (!mounted) return;
                    setState(() => _picked = pos);
                    await _moveCamera(pos);
                    _reverseGeocode(pos);
                  },
                ),
              ),

              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _loadingAddress
                              ? const Text("Fetching address...")
                              : Text(
                            _picked == null
                                ? "Tap on map to select"
                                : _address,
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                          ),
                          onPressed: _picked == null
                              ? null
                              : () {
                            Navigator.pop(
                              context,
                              MapPickerResult(
                                position: _picked!,
                                address: _address,
                              ),
                            );
                          },
                          child: const Text("Select"),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
