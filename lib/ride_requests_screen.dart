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
  final String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;

  // local optimistic map to avoid flicker while waiting for Firestore writes
  final Map<String, String> _localStatus = {};

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      case 'pending':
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

  /// Accept request -> run transaction in RideService, then auto-create chat and open it.
  Future<void> _acceptRequest({
    required String requestId,
    required String rideId,
    required String passengerId,
    required String passengerName,
  }) async {
    // optimistic UI: show accepted immediately
    setState(() => _localStatus[requestId] = 'accepted');

    try {
      await _rideService.acceptRideRequest(requestId: requestId, rideId: rideId);

      // auto-create/get chat (non-fatal)
      DocumentReference<Map<String, dynamic>> chatRef;
      try {
        chatRef = await ChatService().getOrCreateChat(
          otherUserId: passengerId,
          otherUserName: passengerName.isNotEmpty ? passengerName : 'Rider',
        );
      } catch (e) {
        // chat creation failure should not block user — show a snackbar
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Accepted but chat creation failed: $e')),
          );
        }
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request accepted. Chat created.')),
      );

      // open chat automatically for driver
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatRef.id,
            otherId: passengerId,
            otherName: passengerName,
          ),
        ),
      );
    } catch (e) {
      // rollback optimistic UI
      setState(() => _localStatus.remove(requestId));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Accept failed: $e')));
    }
  }

  Future<void> _rejectRequest(String requestId) async {
    setState(() => _localStatus[requestId] = 'rejected');

    try {
      await _rideService.rejectRideRequest(requestId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request rejected')));
    } catch (e) {
      setState(() => _localStatus.remove(requestId));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reject failed: $e')));
    }
  }

  /// Open chat (create if missing) when message icon tapped
  Future<void> _openChatWithPassenger(String passengerId, String passengerName) async {
    if (passengerId.isEmpty) return;

    try {
      final chatRef = await ChatService().getOrCreateChat(
        otherUserId: passengerId,
        otherUserName: passengerName.isNotEmpty ? passengerName : 'Rider',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(chatId: chatRef.id, otherId: passengerId, otherName: passengerName),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to open chat: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserId == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view ride requests')),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _rideService.getRequestsForDriver(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('No requests yet'));
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data();

            final requestId = (data['requestId'] as String?) ?? doc.id;
            final passengerId = (data['passengerId'] as String?) ?? '';
            final passengerName = (data['passengerName'] as String?) ?? (data['passengerPhone'] as String?) ?? 'Rider';
            final dbStatus = (data['status'] as String?) ?? 'pending';
            final status = _localStatus[requestId] ?? dbStatus;
            final createdAtTs = data['createdAt'] as Timestamp?;
            final createdAt = createdAtTs?.toDate();
            final timeString = createdAt != null
                ? '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}'
                : '';
            final rideId = (data['rideId'] as String?) ?? '';

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: Colors.teal.shade50,
                    child: Text(
                      passengerName.isNotEmpty ? passengerName[0].toUpperCase() : 'R',
                      style: const TextStyle(color: Colors.teal),
                    ),
                  ),
                  title: Text(passengerName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((data['source'] as String?) != null && (data['destination'] as String?) != null)
                        Text('${data['source']} → ${data['destination']}'),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _statusColor(status),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _displayStatus(status),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (timeString.isNotEmpty)
                            Text(timeString, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (status == 'accepted') ...[
                        IconButton(
                          icon: const Icon(Icons.message, color: Colors.teal),
                          tooltip: 'Message',
                          onPressed: () => _openChatWithPassenger(passengerId, passengerName),
                        ),
                      ] else if (status == 'pending') ...[
                        TextButton(
                          onPressed: () => _acceptRequest(
                            requestId: requestId,
                            rideId: rideId,
                            passengerId: passengerId,
                            passengerName: passengerName,
                          ),
                          child: const Text('Accept'),
                        ),
                        TextButton(
                          onPressed: () => _rejectRequest(requestId),
                          child: const Text('Reject', style: TextStyle(color: Colors.red)),
                        ),
                      ] else ...[
                        const SizedBox.shrink(),
                      ],
                    ],
                  ),
                  isThreeLine: true,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
