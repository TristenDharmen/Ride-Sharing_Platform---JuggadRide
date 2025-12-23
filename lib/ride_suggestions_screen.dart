import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // ✅ For opening Google Maps

class RideSuggestionsScreen extends StatefulWidget {
  final String origin;
  final String destination;

  const RideSuggestionsScreen({
    super.key,
    required this.origin,
    required this.destination,
  });

  @override
  State<RideSuggestionsScreen> createState() => _RideSuggestionsScreenState();
}

class _RideSuggestionsScreenState extends State<RideSuggestionsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController searchController = TextEditingController();
  List<QueryDocumentSnapshot> _rideResults = [];
  bool _isLoading = false;

  // 🔍 Search function
  Future<void> _searchRides(String query) async {
    if (query.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _rideResults = [];
    });

    final ridesRef = _firestore.collection('rides');
    final results = await ridesRef
        .where('destination', isGreaterThanOrEqualTo: query)
        .where('destination', isLessThanOrEqualTo: '$query\uf8ff')
        .orderBy('destination')
        .get();

    setState(() {
      _rideResults = results.docs;
      _isLoading = false;
    });
  }

  // 🧭 Fetch similar rides (for partial matches)
  Future<void> _fetchSimilarRides() async {
    setState(() => _isLoading = true);

    final ridesRef = _firestore.collection('rides');
    final results = await ridesRef
        .where('destination',
        isGreaterThanOrEqualTo: widget.destination.substring(0, 3))
        .get();

    setState(() {
      _rideResults = results.docs;
      _isLoading = false;
    });
  }

  // 🗺️ Open in Google Maps
  Future<void> _openInMaps(String destination) async {
    final Uri mapsUrl =
    Uri.parse("https://www.google.com/maps/search/?api=1&query=$destination");
    if (await canLaunchUrl(mapsUrl)) {
      await launchUrl(mapsUrl, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Unable to open Google Maps 🚫")),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    searchController.text = widget.destination;
    _fetchSimilarRides();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Ride Suggestions 🚗"),
        backgroundColor: Colors.teal,
      ),
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // 🔎 Search bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                labelText: "Search destination",
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () => _searchRides(searchController.text.trim()),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: _searchRides,
            ),
          ),

          // 🕑 Loading Indicator
          if (_isLoading)
            const Expanded(
              child: Center(child: CircularProgressIndicator()),
            )

          // 📋 Ride List
          else if (_rideResults.isEmpty)
            const Expanded(
              child: Center(
                child: Text(
                  "No rides found 😅\nTry searching a nearby destination!",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _rideResults.length,
                itemBuilder: (context, index) {
                  final ride = _rideResults[index];
                  final name = ride['name'] ?? 'Unknown Rider';
                  final vehicle = ride['vehicle'] ?? 'N/A';
                  final destination = ride['destination'] ?? 'Unknown';
                  final time = ride['time'] ?? 'Not specified';
                  final seats = ride['seats'] ?? 'N/A';

                  return Card(
                    margin:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 3,
                    child: ListTile(
                      leading: const Icon(Icons.directions_car,
                          color: Colors.teal),
                      title: Text("$name — $vehicle"),
                      subtitle: Text(
                        "To: $destination\nTime: $time\nSeats: $seats",
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.map, color: Colors.blueAccent),
                        tooltip: "Show on Map",
                        onPressed: () => _openInMaps(destination),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                "You selected a ride to $destination 🚗"),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
