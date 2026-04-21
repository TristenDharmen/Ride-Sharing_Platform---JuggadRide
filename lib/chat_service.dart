import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get uid => _auth.currentUser?.uid;

  /// ================= CHAT LIST =================
  Stream<QuerySnapshot<Map<String, dynamic>>> myChatsStream() {
    if (uid == null) return const Stream.empty();

    return _db
        .collection('chats')
        .where('participants', arrayContains: uid)
        .orderBy('lastUpdated', descending: true)
        .snapshots();
  }

  /// ================= MESSAGES =================
  Stream<QuerySnapshot<Map<String, dynamic>>> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }

  /// ================= CREATE CHAT =================
  Future<String> getOrCreateChat({
    required String otherUserId,
    required String otherUserName,
  }) async {
    final me = uid;
    if (me == null) throw Exception("User not logged in");

    final ids = [me, otherUserId]..sort();
    final chatId = ids.join('_');

    final chatRef = _db.collection('chats').doc(chatId);
    final snap = await chatRef.get();

    if (!snap.exists) {
      await chatRef.set({
        "chatId": chatId,
        "participants": ids,

        /// ✅ STORE NAMES (IMPORTANT FIX)
        "participantNames": {
          me: _auth.currentUser?.phoneNumber ?? "You",
          otherUserId: otherUserName,
        },

        "lastMessage": "",
        "lastUpdated": FieldValue.serverTimestamp(),

        "unreadCounts": {
          me: 0,
          otherUserId: 0,
        },

        "typing": {
          me: false,
          otherUserId: false,
        },
      });
    }

    return chatId;
  }

  /// ================= SEND TEXT =================
  Future<void> sendMessage({
    required String chatId,
    required String text,
    required String otherUserId,
  }) async {
    final me = uid;
    if (me == null) return;

    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    final batch = _db.batch();

    batch.set(msgRef, {
      "messageId": msgRef.id,
      "senderId": me,
      "text": text,
      "type": "text",
      "createdAt": FieldValue.serverTimestamp(),
      "seen": false,
    });

    batch.update(chatRef, {
      "lastMessage": text,
      "lastUpdated": FieldValue.serverTimestamp(),
      "unreadCounts.$otherUserId": FieldValue.increment(1),
      "typing.$me": false,
    });

    await batch.commit();
  }

  /// ================= SEND IMAGE =================
  Future<void> sendImage({
    required String chatId,
    required String imageUrl,
    required String otherUserId,
  }) async {
    final me = uid;
    if (me == null) return;

    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    final batch = _db.batch();

    batch.set(msgRef, {
      "messageId": msgRef.id,
      "senderId": me,
      "imageUrl": imageUrl,
      "type": "image",
      "createdAt": FieldValue.serverTimestamp(),
      "seen": false,
    });

    batch.update(chatRef, {
      "lastMessage": "📷 Image",
      "lastUpdated": FieldValue.serverTimestamp(),
      "unreadCounts.$otherUserId": FieldValue.increment(1),
      "typing.$me": false,
    });

    await batch.commit();
  }

  /// ================= MARK READ =================
  Future<void> markChatRead(String chatId) async {
    final me = uid;
    if (me == null) return;

    final chatRef = _db.collection('chats').doc(chatId);

    /// reset unread
    await chatRef.update({
      "unreadCounts.$me": 0,
    });

    /// only update unseen messages
    final msgs = await chatRef
        .collection('messages')
        .where('seen', isEqualTo: false)
        .get();

    for (var doc in msgs.docs) {
      if (doc['senderId'] != me) {
        doc.reference.update({"seen": true});
      }
    }
  }

  /// ================= TYPING =================
  Future<void> setTyping({
    required String chatId,
    required bool isTyping,
  }) async {
    final me = uid;
    if (me == null) return;

    await _db.collection('chats').doc(chatId).update({
      "typing.$me": isTyping,
    });
  }
  // Create chat (returns chatId) — you already have this signature
// Future<String> getOrCreateChat({required String otherUserId, required String otherUserName})

  /// 🔥 Send system message (for ride events)
  Future<void> sendSystemMessage({
    required String chatId,
    required String text,
  }) async {
    final me = uid;
    if (me == null) return;

    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    final batch = _db.batch();

    batch.set(msgRef, {
      "messageId": msgRef.id,
      "senderId": me,
      "text": text,
      "type": "system", // 👈 special type
      "createdAt": FieldValue.serverTimestamp(),
      "seen": false,
    });

    batch.update(chatRef, {
      "lastMessage": text,
      "lastUpdated": FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  /// 🔥 (Optional) ensure names exist in chat doc
  Future<void> ensureParticipantNames({
    required String chatId,
    required String otherUserId,
    required String otherUserName,
  }) async {
    final me = uid;
    if (me == null) return;

    final ref = _db.collection('chats').doc(chatId);
    await ref.set({
      "participantNames": {
        me: _auth.currentUser?.phoneNumber ?? "You",
        otherUserId: otherUserName,
      }
    }, SetOptions(merge: true));
  }
}