import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FireStoreService {
  FireStoreService._();

  static FireStoreService service = FireStoreService._();

  FirebaseFirestore fireStore = FirebaseFirestore.instance;
  String userCollection = "Users";
  String chatRoomCollection = "Chatroom";

  static final Map<String, String> _userNameCache = {};

  /// Converts a raw display name or email into a clean username (never exposes @domain).
  static String formatDisplayName(String? rawName, {String? fallbackId}) {
    final trimmed = rawName?.trim() ?? '';
    if (trimmed.isNotEmpty && !trimmed.contains('@')) {
      return trimmed;
    }
    final source = trimmed.isNotEmpty ? trimmed : (fallbackId?.trim() ?? '');
    if (source.contains('@')) {
      final local = source.split('@').first.trim();
      if (local.isNotEmpty) return local;
    }
    return source.isNotEmpty ? source : 'User';
  }

  /// Resolves a user's real Firestore `name` (cached), never returning a raw email.
  Future<String> resolveUserName(String userId, {String? fallbackName}) async {
    final cleanFallback = formatDisplayName(fallbackName, fallbackId: userId);
    final key = userId.trim();
    if (key.isEmpty) return cleanFallback;
    final cached = _userNameCache[key];
    if (cached != null && cached.isNotEmpty && !cached.contains('@')) {
      return cached;
    }
    try {
      final doc = await fireStore.collection(userCollection).doc(key).get();
      final dbName = doc.data()?['name']?.toString().trim() ?? '';
      if (dbName.isNotEmpty && !dbName.contains('@')) {
        _userNameCache[key] = dbName;
        return dbName;
      }
      if (key.contains('@')) {
        final byEmail = await fireStore
            .collection(userCollection)
            .where('email', isEqualTo: key.toLowerCase())
            .limit(1)
            .get();
        if (byEmail.docs.isNotEmpty) {
          final found =
              byEmail.docs.first.data()['name']?.toString().trim() ?? '';
          if (found.isNotEmpty && !found.contains('@')) {
            _userNameCache[key] = found;
            return found;
          }
        }
      }
    } catch (_) {}
    return cleanFallback;
  }

  Future<void> addUser({required UserModel user}) async {
    final docId = user.email.isNotEmpty ? user.email : user.uid;
    final docRef = fireStore.collection(userCollection).doc(docId);
    final existing = await docRef.get();
    final existingData = existing.data();

    final data = Map<String, dynamic>.from(user.toMap);
    // Preserve previously saved phone/name if the incoming login payload is empty.
    if (existingData != null) {
      final oldPhone = existingData['phone']?.toString().trim() ?? '';
      final newPhone = user.phone.trim();
      if (newPhone.isEmpty && oldPhone.isNotEmpty) {
        data['phone'] = oldPhone;
      }
      final oldName = existingData['name']?.toString().trim() ?? '';
      final newName = user.name.trim();
      if (newName.isEmpty && oldName.isNotEmpty) {
        data['name'] = oldName;
      }
      final oldImage = existingData['image']?.toString().trim() ?? '';
      final newImage = user.image.trim();
      if (newImage.isEmpty && oldImage.isNotEmpty) {
        data['image'] = oldImage;
      }
    }

    await docRef.set(data, SetOptions(merge: true));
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

  Future<void> updateUserProfile({
    required String name,
    required String phone,
  }) async {
    final currentUser = AuthService.authServices.currentUser;
    if (currentUser == null) return;

    final email = currentUser.email ?? "";
    final docId = email.isNotEmpty ? email : currentUser.uid;
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();

    await fireStore.collection(userCollection).doc(docId).set(
      {
        'uid': currentUser.uid,
        'email': email,
        'name': trimmedName,
        'phone': trimmedPhone,
        if ((currentUser.photoURL ?? '').isNotEmpty)
          'image': currentUser.photoURL,
      },
      SetOptions(merge: true),
    );

    if (trimmedName.isNotEmpty) {
      _userNameCache[docId] = trimmedName;
      await currentUser.updateDisplayName(trimmedName);
    }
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

  /// Streams messages for a 1-to-1 chat room to compute unread counts & last message preview.
  Stream<QuerySnapshot<Map<String, dynamic>>> fetchChatSummary({
    required String sender,
    required String receiver,
  }) {
    final docId = createDocId(sender: sender, receiver: receiver);
    return fireStore
        .collection(chatRoomCollection)
        .doc(docId)
        .collection('Chats')
        .orderBy('time', descending: true)
        .limit(50)
        .snapshots();
  }

  Future<void> clearChatHistory({
    required String sender,
    required String receiver,
  }) async {
    final docId = createDocId(sender: sender, receiver: receiver);
    final ref =
        fireStore.collection(chatRoomCollection).doc(docId).collection('Chats');
    final snap = await ref.get();
    if (snap.docs.isEmpty) return;

    final batch = fireStore.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ==================== GROUP CHATTING ====================

  String groupCollection = "Groups";

  Future<GroupModel> createGroup({
    required String name,
    String description = '',
    String image = '',
    required List<UserModel> selectedMembers,
  }) async {
    final currentUser = AuthService.authServices.currentUser;
    final myId = (currentUser?.email?.isNotEmpty ?? false)
        ? currentUser!.email!
        : (currentUser?.uid ?? '');
    final myName = (currentUser?.displayName?.isNotEmpty ?? false)
        ? currentUser!.displayName!
        : myId;

    final memberIds = <String>{myId};
    final memberNames = <String, String>{myId: myName};

    for (final u in selectedMembers) {
      final uid = u.email.isNotEmpty ? u.email : u.uid;
      if (uid.isEmpty) continue;
      memberIds.add(uid);
      memberNames[uid] = u.name.isNotEmpty ? u.name : uid;
    }

    final now = Timestamp.now();
    final groupData = {
      'name': name.trim(),
      'description': description.trim(),
      'image': image.trim(),
      'createdBy': myId,
      'admins': [myId],
      'members': memberIds.toList(),
      'memberNames': memberNames,
      'lastMessage': 'Group created',
      'lastSender': myId,
      'lastSenderName': myName,
      'lastMessageType': 'system',
      'lastMessageTime': now,
      'createdAt': now,
    };

    final docRef = await fireStore.collection(groupCollection).add(groupData);
    return GroupModel.fromMap(id: docRef.id, data: groupData);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> fetchUserGroups(
    String currentUserId,
  ) {
    return fireStore
        .collection(groupCollection)
        .where('members', arrayContains: currentUserId)
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> streamGroup(String groupId) {
    return fireStore.collection(groupCollection).doc(groupId).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> fetchGroupMessages(
    String groupId,
  ) {
    return fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .orderBy('time', descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> fetchGroupUnreadSummary(
    String groupId,
  ) {
    return fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .orderBy('time', descending: true)
        .limit(50)
        .snapshots();
  }

  Future<void> sendGroupMessage({
    required String groupId,
    required GroupMessageModel message,
  }) async {
    final groupRef = fireStore.collection(groupCollection).doc(groupId);
    await groupRef.collection('Messages').add(message.toMap);

    final preview = message.type == 'image' ? '📷 Photo' : message.msg;
    await groupRef.update({
      'lastMessage': preview,
      'lastSender': message.sender,
      'lastSenderName': message.senderName,
      'lastMessageType': message.type,
      'lastMessageTime': message.time,
    });
  }

  Future<void> editGroupMessage({
    required String groupId,
    required String messageId,
    required String newMsg,
  }) async {
    await fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .doc(messageId)
        .update({
      'msg': newMsg,
      'isEdited': true,
      'editedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteGroupMessage({
    required String groupId,
    required String messageId,
  }) async {
    await fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .doc(messageId)
        .delete();
  }

  Future<void> togglePinGroupMessage({
    required String groupId,
    required String messageId,
    required bool isPinned,
  }) async {
    await fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .doc(messageId)
        .update({'isPinned': isPinned});
  }

  Future<void> updateGroupReaction({
    required String groupId,
    required String messageId,
    required Map<String, dynamic> reaction,
  }) async {
    await fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages')
        .doc(messageId)
        .update({'reaction': reaction});
  }

  Future<void> markGroupMessagesSeen({
    required String groupId,
    required String currentUserId,
    required List<String> messageIds,
  }) async {
    if (messageIds.isEmpty) return;
    final ref = fireStore
        .collection(groupCollection)
        .doc(groupId)
        .collection('Messages');
    final batch = fireStore.batch();
    for (final id in messageIds) {
      batch.update(ref.doc(id), {
        'seenBy': FieldValue.arrayUnion([currentUserId]),
      });
    }
    await batch.commit();
  }

  Future<void> updateGroupInfo({
    required String groupId,
    required String name,
    required String description,
  }) async {
    await fireStore.collection(groupCollection).doc(groupId).update({
      'name': name.trim(),
      'description': description.trim(),
    });
  }

  Future<void> updateGroupImage({
    required String groupId,
    required String image,
  }) async {
    await fireStore.collection(groupCollection).doc(groupId).update({
      'image': image,
    });
  }

  Future<void> addGroupMembers({
    required String groupId,
    required List<UserModel> users,
  }) async {
    if (users.isEmpty) return;
    final ids = <String>[];
    final names = <String, String>{};
    for (final u in users) {
      final id = u.email.isNotEmpty ? u.email : u.uid;
      if (id.isEmpty) continue;
      ids.add(id);
      names[id] = u.name.isNotEmpty ? u.name : id;
    }
    await fireStore.collection(groupCollection).doc(groupId).set(
      {
        'members': FieldValue.arrayUnion(ids),
        'memberNames': names,
      },
      SetOptions(merge: true),
    );
  }

  Future<void> removeGroupMember({
    required String groupId,
    required String memberId,
  }) async {
    await fireStore.collection(groupCollection).doc(groupId).update({
      'members': FieldValue.arrayRemove([memberId]),
      'admins': FieldValue.arrayRemove([memberId]),
    });
  }

  Future<void> leaveGroup({
    required String groupId,
    required String currentUserId,
  }) async {
    await removeGroupMember(groupId: groupId, memberId: currentUserId);
  }

  Future<void> deleteGroup(String groupId) async {
    final groupRef = fireStore.collection(groupCollection).doc(groupId);
    final msgs = await groupRef.collection('Messages').get();
    final batch = fireStore.batch();
    for (final d in msgs.docs) {
      batch.delete(d.reference);
    }
    batch.delete(groupRef);
    await batch.commit();
  }

  /// Extracts a clean Firestore Group ID from either a raw ID or an invite message,
  /// and adds the current user to the group if they are not already a member.
  Future<({GroupModel group, bool alreadyMember})> joinGroupById(
    String rawInput,
  ) async {
    final trimmed = rawInput.trim();
    final match =
        RegExp(r'Group ID:\s*([A-Za-z0-9_-]+)', caseSensitive: false)
            .firstMatch(trimmed);
    final groupId = (match != null ? match.group(1) : trimmed)?.trim() ?? '';

    if (groupId.isEmpty) {
      throw Exception('Please enter a valid Group ID.');
    }

    final currentUser = AuthService.authServices.currentUser;
    final myId = (currentUser?.email?.isNotEmpty ?? false)
        ? currentUser!.email!
        : (currentUser?.uid ?? '');
    if (myId.isEmpty) {
      throw Exception('Please sign in first to join a group.');
    }
    final myName = (currentUser?.displayName?.isNotEmpty ?? false)
        ? currentUser!.displayName!
        : myId;

    final groupRef = fireStore.collection(groupCollection).doc(groupId);
    final snap = await groupRef.get();
    final data = snap.data();
    if (!snap.exists || data == null) {
      throw Exception('Group not found. Please check the Group ID.');
    }

    final existingMembers = (data['members'] is List)
        ? (data['members'] as List).map((e) => e.toString()).toList()
        : <String>[];

    if (existingMembers.contains(myId)) {
      return (
        group: GroupModel.fromMap(id: snap.id, data: data),
        alreadyMember: true,
      );
    }

    final now = Timestamp.now();
    await groupRef.set(
      {
        'members': FieldValue.arrayUnion([myId]),
        'memberNames': {myId: myName},
        'lastMessage': '$myName joined via Group ID',
        'lastSender': myId,
        'lastSenderName': myName,
        'lastMessageType': 'system',
        'lastMessageTime': now,
      },
      SetOptions(merge: true),
    );

    final updatedSnap = await groupRef.get();
    final updatedData = updatedSnap.data() ?? data;
    return (
      group: GroupModel.fromMap(id: updatedSnap.id, data: updatedData),
      alreadyMember: false,
    );
  }
}
