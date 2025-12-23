// lib/chat_list_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'chat_service.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ChatService service = ChatService();
    final String? uidNullable = FirebaseAuth.instance.currentUser?.uid;

    if (uidNullable == null) {
      // Return a normal (non-const) scaffold to avoid const/type issues
      return Scaffold(
        appBar: AppBar(title: const Text('Chats'), backgroundColor: Colors.teal),
        body: const Center(child: Text('Please log in to view chats')),
      );
    }

    final String myUid = uidNullable;

    return Scaffold(
      appBar: AppBar(title: const Text('Chats'), backgroundColor: Colors.teal),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: service.myChatsStream(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No conversations yet'));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final d = docs[index].data();

              final chatId = (d['chatId'] as String?) ?? docs[index].id;

              // participants (defensive)
              final List<String> participants = <String>[];
              if (d['participants'] is List) {
                try {
                  participants.addAll(List<String>.from(d['participants']));
                } catch (_) {}
              }

              // participant names map
              final Map<String, dynamic> names =
              (d['participantNames'] is Map) ? Map<String, dynamic>.from(d['participantNames']) : {};

              final String lastMessage = (d['lastMessage'] as String?) ?? '';
              final Timestamp? lastUpdatedTs = d['lastUpdated'] as Timestamp?;
              final DateTime? lastUpdated = lastUpdatedTs?.toDate();

              final Map<String, dynamic> unreadCounts =
              (d['unreadCounts'] is Map) ? Map<String, dynamic>.from(d['unreadCounts']) : {};

              final otherId = participants.firstWhere((p) => p != myUid, orElse: () => '');
              final otherName = (names[otherId] as String?) ?? 'Rider';

              final int unreadForMe = (unreadCounts[myUid] is int) ? (unreadCounts[myUid] as int) : 0;

              return ListTile(
                leading: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const CircleAvatar(child: Icon(Icons.person)),
                    if (unreadForMe > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          child: Center(
                            child: Text(
                              unreadForMe > 99 ? '99+' : unreadForMe.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                title: Text(otherName),
                subtitle: Text(
                  lastMessage.isNotEmpty ? lastMessage : 'Say hi!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (lastUpdated != null)
                      Text(
                        _formatTimeAgo(lastUpdated),
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    const SizedBox(height: 6),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () async {
                        try {
                          await service.markChatRead(chatId);
                        } catch (_) {}
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(chatId: chatId, otherId: otherId, otherName: otherName),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
