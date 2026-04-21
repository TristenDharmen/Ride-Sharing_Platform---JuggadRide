import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'ride_service.dart';
import 'post_ride_screen.dart';

class RideFeedScreen extends StatefulWidget {
  const RideFeedScreen({super.key});

  @override
  State<RideFeedScreen> createState() => _RideFeedScreenState();
}

class _RideFeedScreenState extends State<RideFeedScreen> {
  final _searchController = TextEditingController();
  final _rideService = RideService();

  String _searchText = '';

  /// stores requested rideIds from Firestore
  final Set<String> _requestedRideIds = {};

  String? currentUserId;

  @override
  void initState() {
    super.initState();

    currentUserId = FirebaseAuth.instance.currentUser?.uid;

    _searchController.addListener(() {
      setState(() {
        _searchText =
            _searchController.text.trim().toLowerCase();
      });
    });

    /// load already requested rides
    _loadRequestedRides();
  }

  Future<void> _loadRequestedRides() async {
    if (currentUserId == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('rideRequests')
        .where('passengerId', isEqualTo: currentUserId)
        .get();

    for (var doc in snapshot.docs) {
      _requestedRideIds.add(doc['rideId']);
    }

    setState(() {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [

        /// SEARCH BAR
        Padding(
          padding:
          const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText:
              'Search destination (e.g. Jorhat)',
              prefixIcon:
              const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius:
                BorderRadius.circular(20),
              ),
              filled: true,
            ),
          ),
        ),

        /// RIDES LIST
        Expanded(
          child: StreamBuilder<
              QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('rides')
                .where('status',
                isEqualTo: 'active')
                .where('availableSeats',
                isGreaterThan: 0)
                .orderBy('availableSeats')
                .orderBy('createdAt',
                descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    "Error: ${snapshot.error}",
                    style: const TextStyle(
                        color: Colors.red),
                  ),
                );
              }

              if (!snapshot.hasData) {
                return const Center(
                    child:
                    CircularProgressIndicator());
              }

              final docs = snapshot.data!.docs;

              final filtered = docs.where((doc) {
                final dest =
                (doc.data()['destinationAddress'] ??
                    '')
                    .toString()
                    .toLowerCase();

                return _searchText.isEmpty ||
                    dest.contains(_searchText);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(
                    child: Text(
                        "No rides available"));
              }

              return ListView.builder(
                itemCount: filtered.length,
                itemBuilder:
                    (context, index) {
                  final doc = filtered[index];
                  final data = doc.data();

                  final rideId = doc.id;
                  final driverId =
                  data['driverId'];

                  final isOwnRide =
                      currentUserId ==
                          driverId;

                  final source =
                      data['sourceAddress'] ??
                          "Unknown";

                  final destination =
                      data[
                      'destinationAddress'] ??
                          "Unknown";

                  final fare =
                      data['farePerSeat'] ?? 0;

                  final seats =
                      data['availableSeats'] ??
                          0;

                  final ts =
                  data['createdAt']
                  as Timestamp?;

                  final time =
                      ts?.toDate() ??
                          DateTime.now();

                  /// 🔥 IMPORTANT FIX
                  final alreadyRequested =
                  _requestedRideIds
                      .contains(rideId);

                  return Card(
                    margin:
                    const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                          12),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.directions_car,
                        color: Colors.teal,
                      ),
                      title: Text(
                        "$source → $destination",
                        style:
                        const TextStyle(
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        "₹$fare / seat • $seats seats\n"
                            "Posted at "
                            "${time.hour.toString().padLeft(2, '0')}:"
                            "${time.minute.toString().padLeft(2, '0')}",
                      ),

                      trailing: isOwnRide
                          ? PopupMenuButton<
                          String>(
                        onSelected:
                            (value) async {
                          if (value ==
                              "edit") {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PostRideScreen(
                                      rideId:
                                      rideId,
                                      existingData:
                                      data,
                                    ),
                              ),
                            );
                          }

                          if (value ==
                              "cancel") {
                            await _rideService
                                .cancelRideAndNotify(
                              rideId:
                              rideId,
                              source:
                              source,
                              destination:
                              destination,
                            );

                            ScaffoldMessenger.of(
                                context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                    "Ride cancelled"),
                              ),
                            );
                          }
                        },
                        itemBuilder:
                            (_) =>
                        const [
                          PopupMenuItem(
                            value:
                            "edit",
                            child: Text(
                                "Edit Ride"),
                          ),
                          PopupMenuItem(
                            value:
                            "cancel",
                            child: Text(
                                "Cancel Ride"),
                          ),
                        ],
                      )
                          : ElevatedButton(
                        onPressed:
                        alreadyRequested ||
                            seats <=
                                0
                            ? null
                            : () async {
                          try {
                            await _rideService
                                .sendRideRequest(
                              rideId:
                              rideId,
                              driverId:
                              driverId,
                              source:
                              source,
                              destination:
                              destination,
                              fare:
                              fare,
                            );

                            setState(
                                    () {
                                  _requestedRideIds
                                      .add(
                                      rideId);
                                });

                            ScaffoldMessenger.of(
                                context)
                                .showSnackBar(
                              const SnackBar(
                                content:
                                Text(
                                    "Request sent"),
                              ),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(
                                context)
                                .showSnackBar(
                              SnackBar(
                                content:
                                Text(e
                                    .toString()),
                              ),
                            );
                          }
                        },

                        /// 🔥 BUTTON STYLE FIX
                        style: ElevatedButton
                            .styleFrom(
                          backgroundColor:
                          alreadyRequested
                              ? Colors
                              .grey
                              : Colors
                              .black,
                          foregroundColor:
                          Colors.white,
                        ),

                        child: Text(
                          alreadyRequested
                              ? "Requested"
                              : "Request",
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