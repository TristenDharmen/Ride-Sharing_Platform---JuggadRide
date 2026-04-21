// lib/ride_requests_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'ride_service.dart';
import 'chat_service.dart';
import 'chat_screen.dart';

class RideRequestsScreen extends StatefulWidget {
  const RideRequestsScreen({super.key});

  @override
  State<RideRequestsScreen> createState() => _RideRequestsScreenState();
}

class _RideRequestsScreenState extends State<RideRequestsScreen> {
  final RideService _rideService = RideService();
  final ChatService _chatService = ChatService();

  final String? _currentUserId =
      FirebaseAuth.instance.currentUser?.uid;

  final Map<String, String> _localStatus = {};

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }

  String _displayStatus(String status) {
    switch (status) {
      case 'accepted':
        return 'Accepted';
      case 'rejected':
        return 'Rejected';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  /// ✅ ACCEPT REQUEST → create chat + send system message
  Future<void> _acceptRequest({
    required String requestId,
    required String rideId,
    required String passengerId,
    required String passengerName,
  }) async {
    setState(() => _localStatus[requestId] = 'accepted');

    try {
      await _rideService.acceptRideRequest(
        requestId: requestId,
        rideId: rideId,
      );

      /// 🔥 CREATE CHAT
      final chatId = await _chatService.getOrCreateChat(
        otherUserId: passengerId,
        otherUserName:
        passengerName.isNotEmpty ? passengerName : "Rider",
      );

      /// 🔥 ENSURE NAMES
      await _chatService.ensureParticipantNames(
        chatId: chatId,
        otherUserId: passengerId,
        otherUserName:
        passengerName.isNotEmpty ? passengerName : "Rider",
      );

      /// 🔥 AUTO MESSAGE
      await _chatService.sendSystemMessage(
        chatId: chatId,
        text: "✅ Ride accepted. You can chat now.",
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Request accepted")),
      );

      /// 🔥 OPEN CHAT
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherId: passengerId,
            otherName: passengerName,
          ),
        ),
      );
    } catch (e) {
      setState(() => _localStatus.remove(requestId));
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Accept failed: $e")),
      );
    }
  }

  Future<void> _rejectRequest(String requestId) async {
    setState(() => _localStatus[requestId] = 'rejected');

    try {
      await _rideService.rejectRideRequest(requestId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Request rejected")),
      );
    } catch (e) {
      setState(() => _localStatus.remove(requestId));
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Reject failed: $e")),
      );
    }
  }

  /// 🔥 OPEN CHAT
  Future<void> _openChat(String passengerId, String name) async {
    final chatId = await _chatService.getOrCreateChat(
      otherUserId: passengerId,
      otherUserName: name,
    );

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: chatId,
          otherId: passengerId,
          otherName: name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserId == null) {
      return const Scaffold(
        body: Center(child: Text("Login required")),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _rideService.getRequestsForDriver(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;

        if (docs.isEmpty) {
          return const Center(child: Text("No requests yet"));
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();

            final requestId = data['requestId'] ?? docs[index].id;
            final passengerId = data['passengerId'] ?? '';
            final passengerName =
                data['passengerName'] ?? "Rider";
            final rideId = data['rideId'] ?? '';

            final status =
                _localStatus[requestId] ??
                    data['status'] ??
                    'pending';

            return ListTile(
              title: Text(passengerName),
              subtitle: Text(_displayStatus(status)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status == 'accepted')
                    IconButton(
                      icon: const Icon(Icons.message),
                      onPressed: () =>
                          _openChat(passengerId, passengerName),
                    ),
                  if (status == 'pending') ...[
                    TextButton(
                      onPressed: () => _acceptRequest(
                        requestId: requestId,
                        rideId: rideId,
                        passengerId: passengerId,
                        passengerName: passengerName,
                      ),
                      child: const Text("Accept"),
                    ),
                    TextButton(
                      onPressed: () =>
                          _rejectRequest(requestId),
                      child: const Text(
                        "Reject",
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ]
                ],
              ),
            );
          },
        );
      },
    );
  }
}