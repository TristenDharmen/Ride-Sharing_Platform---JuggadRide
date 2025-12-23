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

  File? _mediaFile;
  bool _isVideo = false;
  bool _isUploading = false;
  VideoPlayerController? _videoController;

  // ---------------- PICK MEDIA ----------------

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      _mediaFile = File(picked.path);
      _isVideo = false;
      _videoController?.dispose();
      _videoController = null;
    });
  }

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
      _mediaFile = file;
      _isVideo = true;
      _videoController?.dispose();
      _videoController = controller;
    });
  }

  // ---------------- UPLOAD POST ----------------

  Future<void> _uploadPost() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final text = _captionController.text.trim();
    if (_mediaFile == null && text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add text, image, or video')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      // 🔹 Get display name
      String userName = user.phoneNumber ?? 'Juggad Rider';
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final data = doc.data();
        if (data != null && data['name'] != null) {
          userName = data['name'];
        }
      } catch (_) {}

      // 🔹 Upload media if exists
      String? mediaUrl;
      if (_mediaFile != null) {
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}${path.extension(_mediaFile!.path)}';
        final ref =
        FirebaseStorage.instance.ref().child('social_posts/$fileName');
        await ref.putFile(_mediaFile!);
        mediaUrl = await ref.getDownloadURL();
      }

      final docRef =
      FirebaseFirestore.instance.collection('social_posts').doc();

      await docRef.set({
        'postId': docRef.id,
        'userId': user.uid,
        'userName': userName,
        'text': text,
        'mediaUrl': mediaUrl,
        'isVideo': _isVideo,
        'likes': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post shared')),
      );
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
    _videoController?.dispose();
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
            // PREVIEW
            if (_mediaFile != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _isVideo
                    ? AspectRatio(
                  aspectRatio:
                  _videoController?.value.aspectRatio ?? 16 / 9,
                  child: VideoPlayer(_videoController!),
                )
                    : Image.file(
                  _mediaFile!,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.photo),
                    label: const Text('Photo'),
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
