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

  static const LatLng fallbackPos = LatLng(26.745, 94.216); // Assam fallback

  @override
  void initState() {
    super.initState();
    _picked = widget.initialPosition;
    if (_picked != null) _reverseGeocode(_picked!);
  }

  // ---------------------- LOCATION FETCH ----------------------

  Future<LatLng> _getCurrentPos() async {
    try {
      bool enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return fallbackPos;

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

  // ---------------------- REVERSE GEOCODING ----------------------

  Future<void> _reverseGeocode(LatLng pos) async {
    setState(() => _loadingAddress = true);

    try {
      final data = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (data.isNotEmpty) {
        final p = data.first;
        _address =
        "${p.name ?? ""}, ${p.locality ?? ""}, ${p.administrativeArea ?? ""}, ${p.country ?? ""}";
      } else {
        _address = "${pos.latitude}, ${pos.longitude}";
      }
    } catch (_) {
      _address = "${pos.latitude}, ${pos.longitude}";
    }

    setState(() => _loadingAddress = false);
  }

  // ---------------------- CAMERA CONTROL ----------------------

  Future<void> _moveCamera(LatLng target) async {
    final c = await _controller.future;
    c.animateCamera(CameraUpdate.newCameraPosition(
      CameraPosition(target: target, zoom: 16),
    ));
  }

  // ---------------------- UI ----------------------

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
                MapPickerResult(position: _picked!, address: _address),
              );
            },
            child: const Text(
              "Select",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),

      body: FutureBuilder(
        future: widget.initialPosition != null
            ? Future.value(widget.initialPosition)
            : _getCurrentPos(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final LatLng startPos = snapshot.data!;

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(target: startPos, zoom: 14),
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                onMapCreated: (c) {
                  if (!_controller.isCompleted) _controller.complete(c);

                  // Smooth animate once map loads
                  Future.delayed(const Duration(milliseconds: 300), () {
                    _moveCamera(startPos);
                  });
                },

                onTap: widget.allowTapToPick
                    ? (LatLng pos) {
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

              // ---------------- Recenter Button ----------------
              Positioned(
                right: 16,
                bottom: 100,
                child: FloatingActionButton(
                  backgroundColor: Colors.white,
                  child: const Icon(Icons.my_location, color: Colors.teal),
                  onPressed: () async {
                    final pos = await _getCurrentPos();
                    await _moveCamera(pos);
                    setState(() => _picked = pos);
                    _reverseGeocode(pos);
                  },
                ),
              ),

              // ---------------- Address Card ----------------
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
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
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 8),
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
