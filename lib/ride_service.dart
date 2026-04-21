// lib/ride_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RideService {

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get currentUserId => _auth.currentUser?.uid;



  /// CREATE RIDE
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

      'sourceAddress': sourceAddress ?? source,
      'destinationAddress': destinationAddress ?? destination,

      'dateTime': Timestamp.fromDate(dateTime),

      'totalSeats': totalSeats,
      'availableSeats': totalSeats,

      'farePerSeat': fare,

      /// IMPORTANT
      'status': 'active',

      'createdAt': FieldValue.serverTimestamp(),

      'sourceLat': sourceLat,
      'sourceLng': sourceLng,
      'destLat': destLat,
      'destLng': destLng,
    });

    return docRef.id;
  }



  /// SEND RIDE REQUEST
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

    if (currentUserId == driverId) {
      throw Exception("Driver cannot request own ride");
    }

    /// prevent duplicate
    final existing = await _db
        .collection('rideRequests')
        .where('rideId', isEqualTo: rideId)
        .where('passengerId', isEqualTo: currentUserId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      throw Exception("Already requested");
    }

    final docRef = _db.collection('rideRequests').doc();

    await docRef.set({

      'requestId': docRef.id,

      'rideId': rideId,

      'driverId': driverId,

      'passengerId': currentUserId,

      'sourceAddress': source,

      'destinationAddress': destination,

      'farePerSeat': fare,

      'status': 'pending',

      'createdAt': FieldValue.serverTimestamp(),
    });



    /// create notification for driver
    await _db.collection('notifications').add({

      'userId': driverId,

      'title': 'New Ride Request',

      'message': 'Someone requested your ride',

      'rideId': rideId,

      'createdAt': FieldValue.serverTimestamp(),

      'read': false,
    });


    return docRef.id;
  }



  /// GET REQUESTS FOR DRIVER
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



  /// ACCEPT REQUEST
  Future<void> acceptRideRequest({
    required String requestId,
    required String rideId,
  }) async {

    final requestRef =
    _db.collection('rideRequests').doc(requestId);

    final rideRef =
    _db.collection('rides').doc(rideId);


    await _db.runTransaction((transaction) async {

      final rideSnap =
      await transaction.get(rideRef);

      if (!rideSnap.exists) {
        throw Exception("Ride not found");
      }

      final seats =
          rideSnap.data()?['availableSeats'] ?? 0;

      if (seats <= 0) {
        throw Exception("No seats available");
      }

      transaction.update(requestRef, {

        'status': 'accepted',

        'respondedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(rideRef, {

        'availableSeats': seats - 1,
      });

      if (seats - 1 == 0) {

        transaction.update(rideRef, {
          'status': 'full',
        });
      }

    });
  }



  /// REJECT REQUEST  ← FIX ADDED
  Future<void> rejectRideRequest(String requestId) async {

    await _db
        .collection('rideRequests')
        .doc(requestId)
        .update({

      'status': 'rejected',

      'respondedAt': FieldValue.serverTimestamp(),

    });
  }



  /// CANCEL RIDE
  Future<void> cancelRideAndNotify({
    required String rideId,
    required String source,
    required String destination,
  }) async {

    await _db.collection('rides').doc(rideId).update({

      'status': 'cancelled',
    });


    final requests = await _db
        .collection('rideRequests')
        .where('rideId', isEqualTo: rideId)
        .where('status', isEqualTo: 'accepted')
        .get();


    for (final doc in requests.docs) {

      await _db.collection('notifications').add({

        'userId': doc['passengerId'],

        'title': 'Ride Cancelled',

        'message': '$source → $destination was cancelled',

        'createdAt': FieldValue.serverTimestamp(),

        'read': false,
      });
    }
  }

}