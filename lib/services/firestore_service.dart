import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FireStoreService {
  FireStoreService._();

  static FireStoreService service = FireStoreService._();

  FirebaseFirestore fireStore = FirebaseFirestore.instance;
  String userCollection = "Users";
  String chatRoomCollection = "Chatroom";

  Future<void> addUser({required UserModel user}) async {
    final docId = user.email.isNotEmpty ? user.email : user.uid;
    await fireStore.collection(userCollection).doc(docId).set(user.toMap);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> fetchUsers() {
    String email = AuthService.authServices.currentUser?.email ?? "";
    return fireStore
        .collection(userCollection)
        .where("email", isNotEqualTo: email)
        .snapshots();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> fetchSingleUser() async {
    final currentUser = AuthService.authServices.currentUser;
    final email = currentUser?.email ?? "";
    final docId = email.isNotEmpty ? email : (currentUser?.uid ?? "");
    return await fireStore.collection(userCollection).doc(docId).get();
  }

  // Chats Logic

  String createDocId({
    required String sender,
    required String receiver,
  }) {
    List users = [sender, receiver];

    users.sort();

    String docId = users.join('_');

    return docId;
  }

  Future<void> sentChat({required ChatModal chatModal}) async {
    String docId =
        createDocId(sender: chatModal.sender, receiver: chatModal.receiver);

    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .add(chatModal.toMap);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> fetchChats({
    required String sender,
    required String receiver,
  }) {
    String docId = createDocId(sender: sender, receiver: receiver);

    return fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .orderBy('time', descending: false)
        .snapshots();
  }

  Future<void> deleteChat({
    required String sender,
    required String receiver,
    required String id,
  }) async {
    String docId = createDocId(sender: sender, receiver: receiver);

    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .doc(id)
        .delete();
  }

  Future<void> editChat({
    required String sender,
    required String receiver,
    required String id,
    required String msg,
  }) async {
    String docId = createDocId(sender: sender, receiver: receiver);

    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .doc(id)
        .update({
      'msg': msg,
      'isEdited': true,
      'editedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> togglePinChat({
    required String sender,
    required String receiver,
    required String id,
    required bool isPinned,
  }) async {
    String docId = createDocId(sender: sender, receiver: receiver);

    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .doc(id)
        .update({
      'isPinned': isPinned,
    });
  }

  Future<void> updateReaction({
    required String sender,
    required String receiver,
    required String id,
    required Map<String, dynamic> reaction,
  }) async {
    String docId = createDocId(sender: sender, receiver: receiver);

    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .doc(id)
        .update({
      'reaction': reaction,
    });
  }

  Future<void> seenChat({
    required String sent,
    required String receiver,
    required String id,
  }) async {
    String docId = createDocId(
      sender: sent,
      receiver: receiver,
    );
    await fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .doc(id)
        .update({
      'status': 'seen',
      'seenAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markMessagesAsSeen({
    required String currentUserId,
    required String otherUserId,
    required List<String> messageIds,
  }) async {
    if (messageIds.isEmpty) return;

    final docId = createDocId(
      sender: currentUserId,
      receiver: otherUserId,
    );
    final batch = fireStore.batch();
    final chatsRef =
        fireStore.collection(chatRoomCollection).doc(docId).collection('Chats');

    for (final id in messageIds) {
      batch.update(chatsRef.doc(id), {
        'status': 'seen',
        'seenAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }
}
