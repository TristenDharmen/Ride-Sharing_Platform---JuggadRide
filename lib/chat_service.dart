// lib/chat_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get uid => _auth.currentUser?.uid;

  /// Stream of chats where current user participates
  Stream<QuerySnapshot<Map<String, dynamic>>> myChatsStream() {
    if (uid == null) return const Stream.empty();
    return _db
        .collection('chats')
        .where('participants', arrayContains: uid)
        .orderBy('lastUpdated', descending: true)
        .snapshots();
  }

  /// Get messages stream for a chat
  Stream<QuerySnapshot<Map<String, dynamic>>> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  /// Create or return existing chat between current user and otherUserId.
  Future<DocumentReference<Map<String, dynamic>>> getOrCreateChat({
    required String otherUserId,
    required String otherUserName,
  }) async {
    final me = uid;
    if (me == null) throw Exception('Not authenticated');

    final ids = [me, otherUserId]..sort();
    final chatDocId = ids.join('_');

    final chatRef = _db.collection('chats').doc(chatDocId);
    final chatSnap = await chatRef.get();

    if (chatSnap.exists) {
      return chatRef;
    }

    // create chat doc with unreadCounts map initialised to 0
    await chatRef.set({
      'chatId': chatDocId,
      'participants': [me, otherUserId],
      'participantNames': {
        me: (_auth.currentUser?.phoneNumber ?? 'You'),
        otherUserId: otherUserName,
      },
      'lastMessage': '',
      'lastUpdated': FieldValue.serverTimestamp(),
      'unreadCounts': {
        me: 0,
        otherUserId: 0,
      },
    });

    return chatRef;
  }

  /// Send a text message and update chat metadata and unread counts for others
  Future<void> sendMessage({
    required String chatId,
    required String text,
  }) async {
    final me = uid;
    if (me == null) throw Exception('Not authenticated');

    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    // read participants so we can increment unread count for others
    final chatSnap = await chatRef.get();
    if (!chatSnap.exists) {
      throw Exception('Chat does not exist');
    }
    final chatData = chatSnap.data()!;
    final participants = List<String>.from(chatData['participants'] ?? []);

    final batch = _db.batch();

    batch.set(msgRef, {
      'messageId': msgRef.id,
      'senderId': me,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'readBy': [me],
    });

    // update lastMessage & lastUpdated
    batch.update(chatRef, {
      'lastMessage': text,
      'lastUpdated': FieldValue.serverTimestamp(),
    });

    // increment unreadCounts for all other participants
    for (final p in participants) {
      if (p == me) continue;
      batch.update(chatRef, {
        'unreadCounts.$p': FieldValue.increment(1),
      });
    }

    await batch.commit();
  }

  /// Mark a chat as read for the current user (set unreadCounts.myUid = 0)
  Future<void> markChatRead(String chatId) async {
    final me = uid;
    if (me == null) return;

    final chatRef = _db.collection('chats').doc(chatId);
    await chatRef.set({
      'unreadCounts': {me: 0}
    }, SetOptions(merge: true));
    // Note: we only set unreadCounts.myUid = 0, leaving other keys intact.
  }
}
