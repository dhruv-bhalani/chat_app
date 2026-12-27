import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GroupCallService {
  GroupCallService._();

  static final GroupCallService service = GroupCallService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String collection = 'GroupCalls';

  String get currentUserId {
    final user = AuthService.authServices.currentUser;
    if (user == null) return '';
    return (user.email?.isNotEmpty ?? false) ? user.email! : user.uid;
  }

  String get currentUserName {
    final user = AuthService.authServices.currentUser;
    if (user == null) return 'User';
    return FireStoreService.formatDisplayName(
      user.displayName,
      fallbackId: currentUserId,
    );
  }

  /// Deterministic pair room ID so two participants always share the same signaling doc.
  /// The lexicographically smaller user ID always acts as the WebRTC offerer (zero glare).
  String pairRoomId(String a, String b) {
    final ids = [a, b]..sort();
    final safeA = ids[0].replaceAll('/', '_');
    final safeB = ids[1].replaceAll('/', '_');
    return '${safeA}__$safeB';
  }

  bool isOfferer(String myId, String peerId) => myId.compareTo(peerId) < 0;

  DocumentReference<Map<String, dynamic>> callDoc(String callId) =>
      _firestore.collection(collection).doc(callId);

  DocumentReference<Map<String, dynamic>> roomDoc(
    String callId,
    String peerA,
    String peerB,
  ) =>
      callDoc(callId).collection('Rooms').doc(pairRoomId(peerA, peerB));

  Future<GroupCallModel> startGroupCall({
    required GroupModel group,
    required bool isVideo,
  }) async {
    final myId = currentUserId;
    final myName = await FireStoreService.service.resolveUserName(
      myId,
      fallbackName: currentUserName,
    );
    final docRef = _firestore.collection(collection).doc();

    final call = GroupCallModel(
      callId: docRef.id,
      groupId: group.id,
      groupName: group.name,
      groupImage: group.image,
      hostId: myId,
      hostName: myName,
      isVideo: isVideo,
      status: 'active',
      invitedMembers: group.members,
      participants: [myId],
      participantNames: {myId: myName},
      createdAt: Timestamp.now(),
    );

    await docRef.set(call.toMap);

    try {
      await Notifications.notifications.sendToGroupMembers(
        members: group.members,
        excludeUserId: myId,
        title: isVideo
            ? 'Group Video Call • ${group.name}'
            : 'Group Voice Call • ${group.name}',
        body: '$myName started a call • Tap to join',
        isCall: true,
        data: {
          'type': 'group_call',
          'callId': call.callId,
          'groupId': group.id,
          'isVideo': '$isVideo',
        },
      );
    } catch (_) {}

    return call;
  }

  /// Watches active incoming group calls where the user is invited (not host & not joined).
  /// Single-field query avoids any Firestore composite index requirement.
  Stream<GroupCallModel?> listenIncomingGroupCalls(String myId) {
    if (myId.isEmpty) return const Stream.empty();
    return _firestore
        .collection(collection)
        .where('invitedMembers', arrayContains: myId)
        .snapshots()
        .map((snap) {
      final now = DateTime.now();
      final matches = snap.docs
          .map((d) => GroupCallModel.fromMap(d.id, d.data()))
          .where((c) {
        if (c.status != 'active') return false;
        if (c.hostId == myId) return false;
        if (c.participants.contains(myId)) return false;
        final age = now.difference(c.createdAt.toDate()).abs();
        return age.inMinutes <= 2;
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return matches.isNotEmpty ? matches.first : null;
    });
  }

  /// Streams any currently active call for a specific group (for the Join Call banner).
  Stream<GroupCallModel?> listenActiveCallForGroup(String groupId) {
    return _firestore
        .collection(collection)
        .where('groupId', isEqualTo: groupId)
        .snapshots()
        .map((snap) {
      final active = snap.docs
          .map((d) => GroupCallModel.fromMap(d.id, d.data()))
          .where((c) => c.status == 'active' && c.participants.isNotEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return active.isNotEmpty ? active.first : null;
    });
  }

  Stream<GroupCallModel?> watchCall(String callId) {
    return callDoc(callId).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return GroupCallModel.fromMap(doc.id, data);
    });
  }

  Future<void> joinCall({
    required String callId,
    required String userId,
    required String userName,
  }) async {
    await callDoc(callId).set(
      {
        'participants': FieldValue.arrayUnion([userId]),
        'participantNames': {userId: userName},
      },
      SetOptions(merge: true),
    );
  }

  Future<void> leaveCall({
    required String callId,
    required String userId,
  }) async {
    final doc = await callDoc(callId).get();
    final data = doc.data();
    if (data == null) return;

    final participants = (data['participants'] is List)
        ? (data['participants'] as List).map((e) => e.toString()).toList()
        : <String>[];
    participants.remove(userId);

    if (participants.isEmpty) {
      await callDoc(callId).update({
        'participants': [],
        'status': 'ended',
        'endedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await callDoc(callId).update({
        'participants': FieldValue.arrayRemove([userId]),
      });
    }
  }

  Future<void> endCallForAll(String callId) async {
    await callDoc(callId).update({
      'status': 'ended',
      'participants': [],
      'endedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setRoomOffer({
    required String callId,
    required String myId,
    required String peerId,
    required Map<String, dynamic> offer,
  }) async {
    await roomDoc(callId, myId, peerId).set(
      {'offer': offer},
      SetOptions(merge: true),
    );
  }

  Future<void> setRoomAnswer({
    required String callId,
    required String myId,
    required String peerId,
    required Map<String, dynamic> answer,
  }) async {
    await roomDoc(callId, myId, peerId).set(
      {'answer': answer},
      SetOptions(merge: true),
    );
  }

  Future<void> addRoomCandidate({
    required String callId,
    required String myId,
    required String peerId,
    required bool asOfferer,
    required Map<String, dynamic> candidate,
  }) async {
    final sub = asOfferer ? 'offerCandidates' : 'answerCandidates';
    await roomDoc(callId, myId, peerId).collection(sub).add(candidate);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> listenRoomCandidates({
    required String callId,
    required String myId,
    required String peerId,
    required bool asOfferer,
  }) {
    final sub = asOfferer ? 'answerCandidates' : 'offerCandidates';
    return roomDoc(callId, myId, peerId).collection(sub).snapshots();
  }

  bool _isHiddenForUser(Map<String, dynamic> data, String userId) {
    final raw = data['hiddenBy'];
    if (raw is List) {
      return raw.map((e) => e.toString()).contains(userId);
    }
    return false;
  }

  /// Single-field query for all group calls involving [userId].
  Stream<List<GroupCallModel>> listenUserGroupCalls(String userId) {
    if (userId.isEmpty) return const Stream.empty();
    return _firestore
        .collection(collection)
        .where('invitedMembers', arrayContains: userId)
        .snapshots()
        .map((snap) {
      final calls = snap.docs
          .where((d) => !_isHiddenForUser(d.data(), userId))
          .map((d) => GroupCallModel.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return calls;
    });
  }

  /// Hides a group call entry only for the current user so other members keep theirs.
  Future<void> hideGroupCallForUser({
    required String callId,
    required String userId,
  }) async {
    if (callId.isEmpty || userId.isEmpty) return;
    await callDoc(callId).set(
      {
        'hiddenBy': FieldValue.arrayUnion([userId]),
      },
      SetOptions(merge: true),
    );
  }

  /// Clears all group call history entries for [userId].
  Future<void> clearUserGroupCallHistory(String userId) async {
    if (userId.isEmpty) return;
    final snap = await _firestore
        .collection(collection)
        .where('invitedMembers', arrayContains: userId)
        .get();

    final refs = snap.docs
        .where((d) => !_isHiddenForUser(d.data(), userId))
        .map((d) => d.reference)
        .toList();

    for (var i = 0; i < refs.length; i += 400) {
      final batch = _firestore.batch();
      final chunk = refs.skip(i).take(400);
      for (final ref in chunk) {
        batch.set(
          ref,
          {
            'hiddenBy': FieldValue.arrayUnion([userId]),
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    }
  }
}
