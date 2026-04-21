import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherId;
  final String otherName;

  const ChatScreen({
    required this.chatId,
    required this.otherId,
    required this.otherName,
    super.key,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _service = ChatService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? myUid;
  bool isTyping = false;

  @override
  void initState() {
    super.initState();

    myUid = FirebaseAuth.instance.currentUser?.uid;

    _service.markChatRead(widget.chatId);

    _controller.addListener(() async {
      final typing = _controller.text.isNotEmpty;

      if (typing != isTyping) {
        isTyping = typing;

        await _service.setTyping(
          chatId: widget.chatId,
          isTyping: typing,
        );

        setState(() {});
      }
    });
  }

  /// ✅ SEND TEXT
  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    await _service.sendMessage(
      chatId: widget.chatId,
      text: text,
      otherUserId: widget.otherId,
    );

    _controller.clear();
  }

  /// ✅ SEND IMAGE
  Future<void> _sendImage() async {
    try {
      final picked =
      await ImagePicker().pickImage(source: ImageSource.gallery);

      if (picked == null) return;

      final file = File(picked.path);

      final ref = FirebaseStorage.instance
          .ref()
          .child("chat_images/${DateTime.now().millisecondsSinceEpoch}.jpg");

      await ref.putFile(file);
      final url = await ref.getDownloadURL();

      await _service.sendImage(
        chatId: widget.chatId,
        imageUrl: url,
        otherUserId: widget.otherId,
      );
    } catch (e) {
      debugPrint("Image error: $e");
    }
  }

  /// ✅ NAME FIX (NO FIRESTORE CALL)
  Widget _buildTitle() {
    return Text(
      widget.otherName,
      style: const TextStyle(fontWeight: FontWeight.bold),
    );
  }

  /// ✅ TYPING
  Widget _typingIndicator() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();

        final data = snap.data!.data() as Map<String, dynamic>?;
        if (data == null) return const SizedBox();

        final typing = data['typing'] ?? {};
        final otherTyping = typing[widget.otherId] ?? false;

        if (!otherTyping) return const SizedBox();

        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text("Typing...", style: TextStyle(color: Colors.grey)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (myUid == null) {
      return const Scaffold(
        body: Center(child: Text("User not logged in")),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade100,

      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: _buildTitle(),
      ),

      body: Column(
        children: [

          _typingIndicator(),

          /// 💬 MESSAGES
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _service.messagesStream(widget.chatId),
              builder: (context, snap) {

                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final msgs = snap.data!.docs;

                /// ✅ SAFE AUTO SCROLL
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    );
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount: msgs.length,
                  itemBuilder: (context, i) {

                    final m = msgs[i].data();

                    final sender = m['senderId'];
                    final text = m['text'] ?? '';
                    final imageUrl = m['imageUrl'];
                    final isImage = m['type'] == 'image';
                    final seen = m['seen'] ?? false;
                    final ts = m['createdAt'] as Timestamp?;

                    final isMe = sender == myUid;

                    final time = ts != null
                        ? '${ts.toDate().hour}:${ts.toDate().minute.toString().padLeft(2, '0')}'
                        : '';

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(10),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.75,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.black : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [

                            if (isImage && imageUrl != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(imageUrl, width: 200),
                              )
                            else
                              Text(
                                text,
                                style: TextStyle(
                                  color: isMe ? Colors.white : Colors.black,
                                ),
                              ),

                            const SizedBox(height: 6),

                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  time,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isMe
                                        ? Colors.white70
                                        : Colors.grey,
                                  ),
                                ),
                                if (isMe) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    seen
                                        ? Icons.done_all
                                        : Icons.done,
                                    size: 14,
                                    color: seen
                                        ? Colors.blue
                                        : Colors.white70,
                                  ),
                                ]
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          /// ✍️ INPUT
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [

                  IconButton(
                    icon: const Icon(Icons.attach_file),
                    onPressed: _sendImage,
                  ),

                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: TextField(
                        controller: _controller,
                        decoration: const InputDecoration(
                          hintText: "Type message...",
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  CircleAvatar(
                    backgroundColor: Colors.black,
                    child: IconButton(
                      icon: Icon(
                        isTyping ? Icons.send : Icons.mic,
                        color: Colors.white,
                      ),
                      onPressed: isTyping ? _send : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}