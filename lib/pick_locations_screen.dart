import 'package:flutter/material.dart';
import 'package:ride_saathi/map_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PickLocationsScreen extends StatefulWidget {
  const PickLocationsScreen({super.key});

  @override
  State<PickLocationsScreen> createState() => _PickLocationsScreenState();
}

class _PickLocationsScreenState extends State<PickLocationsScreen> {
  LatLng? pickupPos;
  LatLng? dropPos;

  String pickupAddress = "";
  String dropAddress = "";

  // Pick pickup location
  Future<void> _selectPickup() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MapPicker(title: "Pick pickup location"),
      ),
    );

    if (!mounted || result == null) return;

    setState(() {
      pickupPos = result.position;
      pickupAddress = result.address;
    });
  }

  // Pick destination
  Future<void> _selectDrop() async {
    if (pickupPos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please pick pickup location first.")),
      );
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MapPicker(title: "Pick destination"),
      ),
    );

    if (!mounted || result == null) return;

    setState(() {
      dropPos = result.position;
      dropAddress = result.address;
    });
  }

  void _continue() {
    if (pickupPos == null || dropPos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select both locations.")),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RideSummaryScreen(
          pickupPos: pickupPos!,
          dropPos: dropPos!,
          pickupAddress: pickupAddress,
          dropAddress: dropAddress,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Set Ride Locations"),
        backgroundColor: Colors.teal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Pickup Location",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _selectPickup,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal),
                ),
                child: Text(
                  pickupAddress.isEmpty
                      ? "Select pickup location"
                      : pickupAddress,
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              "Destination",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _selectDrop,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal),
                ),
                child: Text(
                  dropAddress.isEmpty
                      ? "Select destination"
                      : dropAddress,
                ),
              ),
            ),

            const Spacer(),

            ElevatedButton(
              onPressed: _continue,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                minimumSize: const Size(double.infinity, 50),
              ),
              child: const Text("Continue"),
            )
          ],
        ),
      ),
    );
  }
}

class RideSummaryScreen extends StatelessWidget {
  final LatLng pickupPos;
  final LatLng dropPos;
  final String pickupAddress;
  final String dropAddress;

  const RideSummaryScreen({
    super.key,
    required this.pickupPos,
    required this.dropPos,
    required this.pickupAddress,
    required this.dropAddress,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Ride Summary"),
        backgroundColor: Colors.teal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Pickup: $pickupAddress"),
            const SizedBox(height: 10),
            Text("Destination: $dropAddress"),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                // Step 2: Save ride request (later)
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
              ),
              child: const Text("Request Ride"),
            ),
          ],
        ),
      ),
    );
  }
}
