// lib/ride_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RideService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get currentUserId => _auth.currentUser?.uid;

  /// Mark ride as completed (driver finishes ride)
  Future<void> completeRide(String rideId) async {
    if (currentUserId == null) {
      throw Exception('User not logged in');
    }

    final rideRef = _db.collection('rides').doc(rideId);

    await rideRef.update({
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Create a new ride (driver posts a ride)
  ///
  /// New optional fields: sourceLat/sourceLng/destLat/destLng and
  /// sourceAddress/destinationAddress — all optional and stored when provided.
  Future<String> createRide({
    required String source,
    required String destination,
    required DateTime dateTime,
    required int totalSeats,
    required int fare,
    double? sourceLat,
    double? sourceLng,
    double? destLat,
    double? destLng,
    String? sourceAddress,
    String? destinationAddress,
  }) async {
    if (currentUserId == null) {
      throw Exception("User not logged in");
    }

    final docRef = _db.collection('rides').doc();

    await docRef.set({
      'rideId': docRef.id,
      'driverId': currentUserId,
      'source': source,
      'destination': destination,
      'dateTime': Timestamp.fromDate(dateTime),
      'totalSeats': totalSeats,
      'availableSeats': totalSeats,
      'fare': fare,
      'status': 'upcoming', // upcoming | ongoing | completed | cancelled
      'createdAt': FieldValue.serverTimestamp(),

      // optional geo/address fields
      'sourceLat': sourceLat,
      'sourceLng': sourceLng,
      'destLat': destLat,
      'destLng': destLng,
      'sourceAddress': sourceAddress,
      'destinationAddress': destinationAddress,
    });

    return docRef.id;
  }

  /// Get all upcoming rides (for ride feed) – if you want to use it later
  Stream<QuerySnapshot<Map<String, dynamic>>> getUpcomingRides() {
    return _db
        .collection('rides')
        .where('status', isEqualTo: 'upcoming')
        .orderBy('dateTime')
        .snapshots();
  }

  /// Send ride request from passenger to driver
  /// Send ride request from passenger to driver
  Future<String> sendRideRequest({
    required String rideId,
    required String driverId,
    required String source,
    required String destination,
    required int fare,
  }) async {
    if (currentUserId == null) {
      throw Exception("User not logged in");
    }

    // 🔍 Check if already requested
    final existing = await _db
        .collection('rideRequests')
        .where('rideId', isEqualTo: rideId)
        .where('passengerId', isEqualTo: currentUserId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      throw Exception('already requested');
    }

    final docRef = _db.collection('rideRequests').doc();

    await docRef.set({
      'requestId': docRef.id,
      'rideId': rideId,
      'driverId': driverId,
      'passengerId': currentUserId,
      'source': source,
      'destination': destination,
      'fare': fare,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  /// Get all requests for the current driver
  Stream<QuerySnapshot<Map<String, dynamic>>> getRequestsForDriver() {
    if (currentUserId == null) {
      return const Stream.empty();
    }

    return _db
        .collection('rideRequests')
        .where('driverId', isEqualTo: currentUserId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Accept a ride request and decrease seat count
  Future<void> acceptRideRequest({
    required String requestId,
    required String rideId,
  }) async {
    final requestRef =
    _db.collection('rideRequests').doc(requestId);
    final rideRef =
    _db.collection('rides').doc(rideId);

    await _db.runTransaction((transaction) async {
      final rideSnap = await transaction.get(rideRef);

      if (!rideSnap.exists) {
        throw Exception('Ride not found');
      }

      final int availableSeats =
      (rideSnap.data()!['availableSeats'] ?? 0);

      if (availableSeats <= 0) {
        throw Exception('No seats available');
      }

      // ✅ 1️⃣ Accept the request
      transaction.update(requestRef, {
        'status': 'accepted',
        'respondedAt': FieldValue.serverTimestamp(),
      });

      // ✅ 2️⃣ Decrease seat count
      transaction.update(rideRef, {
        'availableSeats': availableSeats - 1,
      });

      // ✅ 3️⃣ Auto-complete ride if seats become 0 (optional but pro)
      if (availableSeats - 1 == 0) {
        transaction.update(rideRef, {
          'status': 'full',
        });
      }
    });
  }


  /// Reject a ride request
  Future<void> rejectRideRequest(String requestId) async {
    final requestRef = _db.collection('rideRequests').doc(requestId);
    await requestRef.update({'status': 'rejected'});
  }

  /// Cancel a ride (driver cancels)
  Future<void> cancelRide(String rideId) async {
    await _db.collection('rides').doc(rideId).update({
      'status': 'cancelled',
    });
  }

  /// Get completed rides for current driver (history)
  Stream<QuerySnapshot<Map<String, dynamic>>> getMyCompletedRides() {
    if (currentUserId == null) {
      return const Stream.empty();
    }

    return _db
        .collection('rides')
        .where('driverId', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'completed')
        .orderBy('completedAt', descending: true)
        .snapshots();
  }
}
