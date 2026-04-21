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
      return Scaffold(
        appBar: AppBar(title: const Text('Chats')),
        body: const Center(child: Text('Please login')),
      );
    }

    final String myUid = uidNullable;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Chats',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),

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
            return const Center(
              child: Text(
                'No chats yet',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),

            itemBuilder: (context, index) {
              final data = docs[index].data();

              final chatId =
                  data['chatId'] ?? docs[index].id;

              final participants =
              List<String>.from(data['participants'] ?? []);

              final names =
              Map<String, dynamic>.from(
                  data['participantNames'] ?? {});

              final lastMessage =
                  data['lastMessage'] ?? '';

              final Timestamp? ts =
              data['lastUpdated'];

              final lastTime =
              ts?.toDate();

              final unreadCounts =
              Map<String, dynamic>.from(
                  data['unreadCounts'] ?? {});

              final otherId = participants.firstWhere(
                    (p) => p != myUid,
                orElse: () => '',
              );

              /// ✅ NAME FIX (NO LOADING ISSUE)
              final otherName =
                  names[otherId] ??
                      "User";

              final unread =
                  unreadCounts[myUid] ?? 0;

              return ListTile(
                contentPadding:
                const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 6),

                leading: Stack(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.black,
                      child: Icon(Icons.person,
                          color: Colors.white),
                    ),

                    if (unread > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding:
                          const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                          child: Text(
                            unread > 99
                                ? '99+'
                                : unread.toString(),
                            style:
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                title: Text(
                  otherName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600),
                ),

                subtitle: Text(
                  lastMessage.isNotEmpty
                      ? lastMessage
                      : 'Say hi 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                  const TextStyle(color: Colors.grey),
                ),

                trailing: Column(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    if (lastTime != null)
                      Text(
                        _formatTime(lastTime),
                        style:
                        const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    const SizedBox(height: 4),
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.grey,
                    ),
                  ],
                ),

                onTap: () async {
                  await service.markChatRead(chatId);

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        chatId: chatId,
                        otherId: otherId,
                        otherName: otherName,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  /// 🕒 TIME FORMAT
  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${dt.day}/${dt.month}';
  }
}