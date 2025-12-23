import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'ride_service.dart';

class RideFeedScreen extends StatefulWidget {
  const RideFeedScreen({super.key});

  @override
  State<RideFeedScreen> createState() => _RideFeedScreenState();
}

class _RideFeedScreenState extends State<RideFeedScreen> {
  final TextEditingController _searchController = TextEditingController();
  final RideService _rideService = RideService();

  String _searchText = '';

  /// Keeps track of rides already requested by this user (UI only)
  final Set<String> _requestedRideIds = {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchText = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Column(
      children: [
        // 🔍 SEARCH BAR
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search destination (e.g. Jorhat)',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              filled: true,
            ),
          ),
        ),

        // 📡 RIDE LIST
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('rides')
                .where('status', isEqualTo: 'active')
                .where('availableSeats', isGreaterThan: 0)
                .orderBy('availableSeats')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data!.docs;

              final filteredDocs = docs.where((doc) {
                final data = doc.data();
                final dest =
                (data['destinationAddress'] ?? '').toString().toLowerCase();
                return _searchText.isEmpty || dest.contains(_searchText);
              }).toList();

              if (filteredDocs.isEmpty) {
                return const Center(child: Text('No rides available'));
              }

              return ListView.builder(
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  final doc = filteredDocs[index];
                  final data = doc.data();

                  final String rideId = doc.id;
                  final String driverId = data['driverId'] ?? '';
                  final bool isOwnRide =
                      currentUserId != null && currentUserId == driverId;

                  final String source =
                      data['sourceAddress'] ?? 'Unknown';
                  final String destination =
                      data['destinationAddress'] ?? 'Unknown';

                  final int fare = data['farePerSeat'] ?? 0;
                  final int seats = data['availableSeats'] ?? 0;

                  final Timestamp? ts = data['createdAt'];
                  final DateTime time =
                  ts != null ? ts.toDate() : DateTime.now();

                  final bool alreadyRequested =
                  _requestedRideIds.contains(rideId);

                  return Card(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.directions_car,
                          color: Colors.teal),
                      title: Text('$source → $destination'),
                      subtitle: Text(
                        '₹$fare / seat • $seats seats\n'
                            'Posted at ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                      ),
                      trailing: isOwnRide
                          ? const SizedBox.shrink()
                          : ElevatedButton(
                        onPressed: (seats <= 0 || alreadyRequested)
                            ? null
                            : () async {
                          try {
                            await _rideService.sendRideRequest(
                              rideId: rideId,
                              driverId: driverId,
                              source: source,
                              destination: destination,
                              fare: fare,
                            );

                            setState(() {
                              _requestedRideIds.add(rideId);
                            });

                            if (!mounted) return;
                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Ride request sent successfully'),
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;

                            final msg = e
                                .toString()
                                .contains('already requested')
                                ? 'You have already requested this ride'
                                : 'Something went wrong. Try again';

                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          }
                        },
                        child: Text(
                          alreadyRequested ? 'Requested' : 'Request',
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
