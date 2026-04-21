import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CommentSheet extends StatefulWidget {
  final String postId;

  const CommentSheet({super.key, required this.postId});

  @override
  State<CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends State<CommentSheet> {
  final _controller = TextEditingController();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // 🔹 SEND COMMENT
  Future<void> _sendComment() async {
    final user = _auth.currentUser;
    final text = _controller.text.trim();
    if (user == null || text.isEmpty) return;

    final userDoc =
    await _firestore.collection('users').doc(user.uid).get();

    final userName = userDoc.data()?['name'] ?? 'Rider';
    final userPhoto = userDoc.data()?['photoUrl'];

    _controller.clear();

    await _firestore
        .collection('social_posts')
        .doc(widget.postId)
        .collection('comments')
        .add({
      'userId': user.uid,
      'userName': userName,
      'userPhoto': userPhoto,
      'text': text,
      'createdAt': Timestamp.now(),
    });

    // 🔹 update comment count
    await _firestore
        .collection('social_posts')
        .doc(widget.postId)
        .update({
      'commentCount': FieldValue.increment(1),
    });
  }

  // 🔹 DELETE COMMENT
  Future<void> _deleteComment(String commentId) async {
    await _firestore
        .collection('social_posts')
        .doc(widget.postId)
        .collection('comments')
        .doc(commentId)
        .delete();

    await _firestore
        .collection('social_posts')
        .doc(widget.postId)
        .update({
      'commentCount': FieldValue.increment(-1),
    });
  }

  // 🔹 EDIT COMMENT
  void _editComment(
      String commentId, String oldText) {
    final editCtrl = TextEditingController(text: oldText);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Comment'),
        content: TextField(controller: editCtrl),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          ElevatedButton(
            child: const Text('Save'),
            onPressed: () async {
              await _firestore
                  .collection('social_posts')
                  .doc(widget.postId)
                  .collection('comments')
                  .doc(commentId)
                  .update({
                'text': editCtrl.text.trim(),
              });
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _auth.currentUser?.uid;

    return Padding(
      padding: MediaQuery.of(context).viewInsets,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 12),
            const Text(
              'Comments',
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),

            // 🔹 COMMENTS LIST
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _firestore
                    .collection('social_posts')
                    .doc(widget.postId)
                    .collection('comments')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(
                        child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) {
                    return const Center(
                        child: Text('No comments yet'));
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data();
                      final isOwner =
                          data['userId'] == currentUserId;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage:
                          data['userPhoto'] != null
                              ? NetworkImage(
                              data['userPhoto'])
                              : null,
                          child: data['userPhoto'] == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(
                          data['userName'] ?? 'Rider',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(data['text'] ?? ''),
                        trailing: isOwner
                            ? PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              _editComment(
                                  doc.id, data['text']);
                            } else if (value ==
                                'delete') {
                              _deleteComment(doc.id);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit')),
                            PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete')),
                          ],
                        )
                            : null,
                      );
                    },
                  );
                },
              ),
            ),

            // 🔹 INPUT BAR
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Write a comment...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send,
                        color: Colors.teal),
                    onPressed: _sendComment,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
