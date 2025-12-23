import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class AdminSOSMapScreen extends StatefulWidget {
  final String alertId;
  const AdminSOSMapScreen({super.key, required this.alertId});

  @override
  State<AdminSOSMapScreen> createState() => _AdminSOSMapScreenState();
}

class _AdminSOSMapScreenState extends State<AdminSOSMapScreen> {
  GoogleMapController? _mapController;

  Future<void> _resolveSOS() async {
    await FirebaseFirestore.instance
        .collection('safety_alerts')
        .doc(widget.alertId)
        .update({'status': 'resolved'});

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SOS Location'),
        backgroundColor: Colors.red,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('safety_alerts')
            .doc(widget.alertId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!;
          final lat = data['lat'];
          final lng = data['lng'];

          final position = LatLng(lat, lng);

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: position,
                  zoom: 16,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('sos'),
                    position: position,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueRed),
                  ),
                },
                onMapCreated: (c) => _mapController = c,
              ),

              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: ElevatedButton(
                  onPressed: _resolveSOS,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.all(16),
                  ),
                  child: const Text(
                    'Mark as Resolved',
                    style: TextStyle(fontSize: 18),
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
