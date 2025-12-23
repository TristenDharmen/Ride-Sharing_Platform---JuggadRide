import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MediaUploadService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Upload multiple media files & return download URLs
  Future<List<String>> uploadRideMedia(List<XFile> files) async {
    final user = _auth.currentUser;
    if (user == null) return [];

    List<String> urls = [];

    for (final file in files) {
      final ext = file.path.split('.').last;
      final ref = _storage.ref(
        'ride_media/${user.uid}/${DateTime.now().millisecondsSinceEpoch}.$ext',
      );

      final uploadTask = await ref.putFile(File(file.path));
      final url = await uploadTask.ref.getDownloadURL();
      urls.add(url);
    }

    return urls;
  }
}
