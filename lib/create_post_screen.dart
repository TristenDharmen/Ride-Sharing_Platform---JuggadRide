import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:path/path.dart' as path;

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<File> _mediaFiles = [];
  final List<bool> _isVideo = [];
  final List<VideoPlayerController> _videoControllers = [];

  bool _isUploading = false;

  // ---------------- PICK IMAGE ----------------
  Future<void> _pickImages() async {
    final picked = await _picker.pickMultiImage();
    if (picked.isEmpty) return;

    setState(() {
      for (final x in picked) {
        _mediaFiles.add(File(x.path));
        _isVideo.add(false);
      }
    });
  }

  // ---------------- PICK VIDEO ----------------
  Future<void> _pickVideo() async {
    final picked = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 60),
    );
    if (picked == null) return;

    final file = File(picked.path);
    final controller = VideoPlayerController.file(file);
    await controller.initialize();

    setState(() {
      _mediaFiles.add(file);
      _isVideo.add(true);
      _videoControllers.add(controller);
    });
  }

  // ---------------- UPLOAD POST ----------------
  Future<void> _uploadPost() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final text = _captionController.text.trim();
    if (_mediaFiles.isEmpty && text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add text, photo, or video')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      // USER NAME
      String userName = user.phoneNumber ?? 'Juggad Rider';
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (userDoc.exists && userDoc.data()?['name'] != null) {
        userName = userDoc.data()!['name'];
      }

      // UPLOAD MEDIA
      final List<Map<String, dynamic>> media = [];

      for (int i = 0; i < _mediaFiles.length; i++) {
        final file = _mediaFiles[i];
        final ext = path.extension(file.path);
        final ref = FirebaseStorage.instance
            .ref()
            .child('social_posts/${DateTime.now().millisecondsSinceEpoch}$ext');

        await ref.putFile(file);
        final url = await ref.getDownloadURL();

        media.add({
          'url': url,
          'type': _isVideo[i] ? 'video' : 'image',
        });
      }

      final docRef =
      FirebaseFirestore.instance.collection('social_posts').doc();

      await docRef.set({
        'postId': docRef.id,
        'userId': user.uid,
        'userName': userName,
        'text': text,
        'media': media,
        'likes': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // ---------------- CLEANUP ----------------
  @override
  void dispose() {
    _captionController.dispose();
    for (final c in _videoControllers) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post'),
        backgroundColor: Colors.teal,
        actions: [
          TextButton(
            onPressed: _isUploading ? null : _uploadPost,
            child: _isUploading
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(color: Colors.white),
            )
                : const Text('Post',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // MEDIA PREVIEW
            if (_mediaFiles.isNotEmpty)
              SizedBox(
                height: 200,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _mediaFiles.length,
                  itemBuilder: (context, i) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _isVideo[i]
                          ? AspectRatio(
                        aspectRatio:
                        _videoControllers.first.value.aspectRatio,
                        child: VideoPlayer(_videoControllers.first),
                      )
                          : Image.file(
                        _mediaFiles[i],
                        width: 160,
                        fit: BoxFit.cover,
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 12),

            // ACTION BUTTONS (ALWAYS VISIBLE)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.photo),
                  label: const Text('Photos'),
                ),
                ElevatedButton.icon(
                  onPressed: _pickVideo,
                  icon: const Icon(Icons.videocam),
                  label: const Text('Video'),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // TEXT
            TextField(
              controller: _captionController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Write something...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
