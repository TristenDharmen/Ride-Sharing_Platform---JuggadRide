import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'create_post_screen.dart';
import 'comment_sheet.dart';

class SocialFeedScreen extends StatefulWidget {
  const SocialFeedScreen({super.key});

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _postController = TextEditingController();
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _postController.addListener(() {
      setState(() {}); // enable/disable send button
    });
  }

  @override
  void dispose() {
    _postController.dispose();
    super.dispose();
  }

  // ---------------- CREATE TEXT POST ----------------
  Future<void> _createPost() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final text = _postController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isPosting = true);

    try {
      String userName = user.phoneNumber ?? 'Rider';

      try {
        final userDoc =
        await _firestore.collection('users').doc(user.uid).get();
        if (userDoc.data()?['name'] != null) {
          userName = userDoc['name'];
        }
      } catch (_) {}

      final docRef = _firestore.collection('social_posts').doc();
      await docRef.set({
        'postId': docRef.id,
        'userId': user.uid,
        'userName': userName,
        'text': text,
        'likes': 0,
        'createdAt': Timestamp.now(),
      });

      _postController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  // ---------------- DELETE POST ----------------
  Future<void> _deletePost(String postId) async {
    await _firestore.collection('social_posts').doc(postId).delete();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Post deleted')));
  }

  // ---------------- REPORT POST ----------------
  Future<void> _reportPost(String postId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore.collection('reported_posts').add({
      'postId': postId,
      'reportedBy': user.uid,
      'createdAt': Timestamp.now(),
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Post reported')));
  }

  // ---------------- PROFILE DIALOG ----------------
  void _openProfile(String name) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('User Profile'),
        content: Text('Profile of $name\n(Profile screen coming soon)'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openComments(String postId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: CommentSheet(postId: postId),
      ),
    );
  }

  void _openMediaPostCreator() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreatePostScreen()),
    );
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final currentUserId = _auth.currentUser?.uid;

    return Column(
      children: [
        // CREATE POST BAR
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(radius: 18, child: Text('JR')),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _postController,
                  maxLines: null,
                  decoration: InputDecoration(
                    hintText: 'Share an update...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.photo_camera, color: Colors.teal),
                onPressed: _openMediaPostCreator,
              ),
              _isPosting
                  ? const Padding(
                padding: EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
                  : IconButton(
                icon: const Icon(Icons.send, color: Colors.teal),
                onPressed: _postController.text.trim().isEmpty
                    ? null
                    : _createPost,
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // FEED
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firestore
                .collection('social_posts')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data!.docs;
              if (docs.isEmpty) {
                return const Center(child: Text('No community posts yet'));
              }

              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data();
                  final isMyPost = data['userId'] == currentUserId;

                  return Card(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // HEADER
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              GestureDetector(
                                onTap: () =>
                                    _openProfile(data['userName'] ?? 'Rider'),
                                child: Text(
                                  data['userName'] ?? 'Rider',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.teal),
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'delete') {
                                    _deletePost(doc.id);
                                  } else {
                                    _reportPost(doc.id);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (isMyPost)
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  if (!isMyPost)
                                    const PopupMenuItem(
                                      value: 'report',
                                      child: Text('Report'),
                                    ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          if ((data['text'] ?? '').toString().isNotEmpty)
                            Text(data['text']),

                          const SizedBox(height: 8),

                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.comment_outlined,
                                    color: Colors.teal),
                                onPressed: () => _openComments(doc.id),
                              ),
                              const Text('Comment'),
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
      ],
    );
  }
}
