import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';

import 'comment_sheet.dart';
import 'create_post_screen.dart';

class SocialFeedScreen extends StatefulWidget {
  const SocialFeedScreen({super.key});

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _postController = TextEditingController();

  final Map<String, Set<String>> _localLikes = {};
  bool _posting = false;

  // ---------------- TIME AGO ----------------
  String _timeAgo(Timestamp? ts) {
    if (ts == null) return '';
    final d = DateTime.now().difference(ts.toDate());
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m';
    if (d.inHours < 24) return '${d.inHours}h';
    return '${d.inDays}d';
  }

  // ---------------- CREATE POST ----------------
  Future<void> _createPost() async {
    final user = _auth.currentUser;
    if (user == null || _postController.text.trim().isEmpty) return;

    setState(() => _posting = true);

    final userDoc =
    await _firestore.collection('users').doc(user.uid).get();

    await _firestore.collection('social_posts').add({
      'userId': user.uid,
      'userName': userDoc.data()?['name'] ?? 'User',
      'profileImage': userDoc.data()?['profileImage'] ?? '',
      'text': _postController.text.trim(),
      'media': [],
      'likes': [],
      'createdAt': FieldValue.serverTimestamp(),
    });

    _postController.clear();
    setState(() => _posting = false);
  }

  // ---------------- LIKE (SAFE) ----------------
  Future<void> _toggleLike(String postId, Set<String> likes) async {
    final uid = _auth.currentUser!.uid;

    // optimistic UI
    setState(() {
      likes.contains(uid) ? likes.remove(uid) : likes.add(uid);
      _localLikes[postId] = likes;
    });

    try {
      await _firestore.collection('social_posts').doc(postId).update({
        'likes': likes.contains(uid)
            ? FieldValue.arrayUnion([uid])
            : FieldValue.arrayRemove([uid]),
      });
    } catch (_) {
      // ❗ silently ignore backend failure
    }
  }

  // ---------------- IMAGE VIEW ----------------
  void _openImage(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(url),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- COMMENTS ----------------
  void _openComments(String postId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CommentSheet(postId: postId),
    );
  }

  // ---------------- SHARE ----------------
  void _sharePost(String text) {
    Share.share(text.isEmpty ? 'Post from JuggadRide' : text);
  }

  @override
  Widget build(BuildContext context) {
    final uid = _auth.currentUser?.uid;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // CREATE POST
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  const CircleAvatar(child: Icon(Icons.person)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _postController,
                      decoration: const InputDecoration(
                        hintText: 'Share an update...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  _posting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : IconButton(
                    icon:
                    const Icon(Icons.send, color: Colors.teal),
                    onPressed: _createPost,
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // FEED
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('social_posts')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (_, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(
                        child: CircularProgressIndicator());
                  }

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: snapshot.data!.docs.map((doc) {
                      final data =
                      doc.data() as Map<String, dynamic>;

                      final rawLikes = data['likes'];
                      final Set<String> likes =
                      (_localLikes[doc.id] ??
                          (rawLikes is List
                              ? Set<String>.from(rawLikes)
                              : <String>{}))
                          .toSet();

                      final liked = likes.contains(uid);
                      final media = data['media'] ?? [];
                      final profileImg =
                      (data['profileImage'] ?? '').toString();

                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                              leading: CircleAvatar(
                                backgroundImage: profileImg.isNotEmpty
                                    ? NetworkImage(profileImg)
                                    : null,
                                child: profileImg.isEmpty
                                    ? const Icon(Icons.person)
                                    : null,
                              ),
                              title: Text(
                                data['userName'] ?? 'User',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle:
                              Text(_timeAgo(data['createdAt'])),
                            ),

                            if ((data['text'] ?? '').isNotEmpty)
                              Padding(
                                padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(data['text']),
                              ),

                            if (media.isNotEmpty)
                              GestureDetector(
                                onTap: () =>
                                    _openImage(media[0]['url']),
                                child: Image.network(
                                  media[0]['url'],
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),

                            Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    liked
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    color:
                                    liked ? Colors.red : Colors.black,
                                  ),
                                  onPressed: () =>
                                      _toggleLike(doc.id, likes),
                                ),
                                Text('${likes.length}'),
                                IconButton(
                                  icon: const Icon(
                                      Icons.comment_outlined),
                                  onPressed: () =>
                                      _openComments(doc.id),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.share),
                                  onPressed: () =>
                                      _sharePost(data['text'] ?? ''),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
