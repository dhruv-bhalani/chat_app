import 'dart:convert';

import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CallService {
  CallService._();

  static final CallService service = CallService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String callsCollection = 'Calls';

  /// Tracks whether the user is already viewing a call or incoming-call screen.
  bool isCallScreenOpen = false;

  /// Public Google + Cloudflare STUN servers with pre-allocated ICE candidate pool
  /// for faster and more reliable P2P NAT traversal.
  static const Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
          'stun:stun2.l.google.com:19302',
          'stun:stun3.l.google.com:19302',
          'stun:stun4.l.google.com:19302',
          'stun:stun.cloudflare.com:3478',
        ],
      },
    ],
    'sdpSemantics': 'unified-plan',
    'iceCandidatePoolSize': 10,
  };

  String get currentUserId {
    final user = AuthService.authServices.currentUser;
    if (user == null) return '';
    return (user.email?.isNotEmpty ?? false) ? user.email! : user.uid;
  }

  DocumentReference<Map<String, dynamic>> callDoc(String callId) =>
      _firestore.collection(callsCollection).doc(callId);

  String _chatRoomDocId(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }

  DocumentReference<Map<String, dynamic>> _chatCallDoc({
    required String callerId,
    required String receiverId,
    required String callId,
  }) {
    final roomId = _chatRoomDocId(callerId, receiverId);
    return _firestore
        .collection('Chatroom')
        .doc(roomId)
        .collection('Chats')
        .doc(callId);
  }

  Future<void> _upsertChatCallLog({
    required String callId,
    required String callerId,
    required String receiverId,
    required String callerName,
    required String receiverName,
    required bool isVideo,
    required String status,
    required Timestamp time,
    int durationSec = 0,
    bool markUnseen = false,
  }) async {
    if (callerId.isEmpty || receiverId.isEmpty || callId.isEmpty) return;
    final payload = jsonEncode({
      'callId': callId,
      'isVideo': isVideo,
      'status': status,
      'callerId': callerId,
      'receiverId': receiverId,
      'callerName': callerName,
      'receiverName': receiverName,
      'durationSec': durationSec < 0 ? 0 : durationSec,
    });

    final data = <String, dynamic>{
      'msg': payload,
      'sender': callerId,
      'receiver': receiverId,
      'type': 'call',
      'time': time,
    };
    if (markUnseen) {
      data['status'] = 'unseen';
    }

    await _chatCallDoc(
      callerId: callerId,
      receiverId: receiverId,
      callId: callId,
    ).set(data, SetOptions(merge: true));
  }

  Future<CallModel> createCall({
    required UserModel receiver,
    required bool isVideo,
  }) async {
    final user = AuthService.authServices.currentUser;
    final callerId = currentUserId;
    final receiverId = receiver.email.isNotEmpty ? receiver.email : receiver.uid;
    final docRef = _firestore.collection(callsCollection).doc();

    final callerName = await FireStoreService.service.resolveUserName(
      callerId,
      fallbackName: user?.displayName,
    );
    final receiverName = await FireStoreService.service.resolveUserName(
      receiverId,
      fallbackName: receiver.name,
    );

    final call = CallModel(
      callId: docRef.id,
      callerId: callerId,
      callerName: callerName,
      callerImage: user?.photoURL ?? '',
      receiverId: receiverId,
      receiverName: receiverName,
      receiverImage: receiver.image,
      isVideo: isVideo,
      status: 'ringing',
      createdAt: Timestamp.now(),
    );

    await docRef.set(call.toMap);

    // Log call card immediately inside the 1-to-1 chat timeline.
    try {
      await _upsertChatCallLog(
        callId: call.callId,
        callerId: callerId,
        receiverId: receiverId,
        callerName: call.callerName,
        receiverName: call.receiverName,
        isVideo: isVideo,
        status: 'ringing',
        time: call.createdAt,
        markUnseen: true,
      );
    } catch (_) {}

    try {
      await Notifications.notifications.sendToUser(
        userId: receiverId,
        title: isVideo
            ? 'Incoming video call from ${call.callerName}'
            : 'Incoming voice call from ${call.callerName}',
        body: 'Tap to answer',
        isCall: true,
        data: {
          'type': 'call',
          'callId': call.callId,
          'isVideo': '$isVideo',
        },
      );
    } catch (_) {}

    return call;
  }

  /// Queries only on `receiverId` so no Firestore composite index is required,
  /// filtering for active ringing calls created within the last 60 seconds.
  Stream<CallModel?> listenIncomingCalls(String receiverId) {
    if (receiverId.isEmpty) {
      return const Stream.empty();
    }

    return _firestore
        .collection(callsCollection)
        .where('receiverId', isEqualTo: receiverId)
        .snapshots()
        .map((snapshot) {
      final now = DateTime.now();
      final activeCalls = snapshot.docs
          .map((doc) => CallModel.fromMap(doc.id, doc.data()))
          .where((call) {
        if (call.status != 'ringing') return false;
        final age = now.difference(call.createdAt.toDate()).abs();
        return age.inSeconds <= 60;
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return activeCalls.isNotEmpty ? activeCalls.first : null;
    });
  }

  Stream<CallModel?> watchCall(String callId) {
    return callDoc(callId).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return CallModel.fromMap(doc.id, data);
    });
  }

  Future<void> setOffer(String callId, Map<String, dynamic> offer) async {
    await callDoc(callId).update({'offer': offer});
  }

  Future<void> requestVideoUpgrade({
    required String callId,
    required String requesterId,
  }) async {
    await callDoc(callId).set(
      {
        'videoRequest': {
          'from': requesterId,
          'status': 'pending',
          'requestedAt': FieldValue.serverTimestamp(),
        },
      },
      SetOptions(merge: true),
    );
  }

  Future<void> respondVideoUpgrade({
    required String callId,
    required bool accept,
  }) async {
    await callDoc(callId).update({
      if (accept) 'isVideo': true,
      'videoRequest.status': accept ? 'accepted' : 'declined',
    });

    if (accept) {
      try {
        final snap = await callDoc(callId).get();
        final data = snap.data();
        if (data != null) {
          final call = CallModel.fromMap(snap.id, data);
          await _upsertChatCallLog(
            callId: call.callId,
            callerId: call.callerId,
            receiverId: call.receiverId,
            callerName: call.callerName,
            receiverName: call.receiverName,
            isVideo: true,
            status: call.status,
            time: call.createdAt,
          );
        }
      } catch (_) {}
    }
  }

  Future<void> setAnswer(String callId, Map<String, dynamic> answer) async {
    await callDoc(callId).update({
      'answer': answer,
      'status': 'accepted',
      'answeredAt': FieldValue.serverTimestamp(),
    });

    try {
      final snap = await callDoc(callId).get();
      final data = snap.data();
      if (data != null) {
        final call = CallModel.fromMap(snap.id, data);
        await _upsertChatCallLog(
          callId: call.callId,
          callerId: call.callerId,
          receiverId: call.receiverId,
          callerName: call.callerName,
          receiverName: call.receiverName,
          isVideo: call.isVideo,
          status: 'accepted',
          time: call.createdAt,
        );
      }
    } catch (_) {}
  }

  Future<void> updateStatus(String callId, String status) async {
    CallModel? previous;
    try {
      final snap = await callDoc(callId).get();
      if (snap.exists && snap.data() != null) {
        previous = CallModel.fromMap(snap.id, snap.data()!);
      }
    } catch (_) {}

    final alreadyFinal = previous != null &&
        (previous.status == 'ended' ||
            previous.status == 'declined' ||
            previous.status == 'missed');

    String effectiveStatus = status;
    if (previous != null &&
        status == 'ended' &&
        previous.answeredAt == null &&
        previous.status == 'ringing') {
      // Caller hung up before receiver answered → mark as missed call.
      effectiveStatus = 'missed';
    }

    final updates = <String, dynamic>{'status': effectiveStatus};
    if (effectiveStatus == 'accepted') {
      updates['answeredAt'] = FieldValue.serverTimestamp();
    } else if (effectiveStatus == 'ended' ||
        effectiveStatus == 'declined' ||
        effectiveStatus == 'missed') {
      updates['endedAt'] = FieldValue.serverTimestamp();
    }
    await callDoc(callId).update(updates);

    // Update the in-chat call card & fire missed / declined push notification.
    if (previous != null && !alreadyFinal) {
      final durationSec = previous.answeredAt != null
          ? DateTime.now()
              .difference(previous.answeredAt!.toDate())
              .inSeconds
              .clamp(0, 864000)
          : 0;

      try {
        await _upsertChatCallLog(
          callId: previous.callId,
          callerId: previous.callerId,
          receiverId: previous.receiverId,
          callerName: previous.callerName,
          receiverName: previous.receiverName,
          isVideo: previous.isVideo,
          status: effectiveStatus,
          time: previous.createdAt,
          durationSec: durationSec,
          markUnseen: effectiveStatus == 'missed',
        );
      } catch (_) {}

      final callKind = previous.isVideo ? 'video call' : 'voice call';
      final callerLabel = await FireStoreService.service.resolveUserName(
        previous.callerId,
        fallbackName: previous.callerName,
      );
      final receiverLabel = await FireStoreService.service.resolveUserName(
        previous.receiverId,
        fallbackName: previous.receiverName,
      );
      try {
        if (effectiveStatus == 'missed') {
          await Notifications.notifications.sendToUser(
            userId: previous.receiverId,
            title: 'Missed $callKind',
            body: 'You missed a $callKind from $callerLabel',
            isCall: false,
            data: {
              'type': 'chat',
              'senderId': previous.callerId,
            },
          );
        } else if (effectiveStatus == 'declined') {
          await Notifications.notifications.sendToUser(
            userId: previous.callerId,
            title: 'Call declined',
            body: '$receiverLabel cut your $callKind',
            isCall: false,
            data: {
              'type': 'chat',
              'senderId': previous.receiverId,
            },
          );
        }
      } catch (_) {}
    }
  }

  Future<void> addCandidate({
    required String callId,
    required bool isCaller,
    required Map<String, dynamic> candidate,
  }) async {
    final sub = isCaller ? 'callerCandidates' : 'calleeCandidates';
    await callDoc(callId).collection(sub).add(candidate);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> listenRemoteCandidates({
    required String callId,
    required bool isCaller,
  }) {
    final sub = isCaller ? 'calleeCandidates' : 'callerCandidates';
    return callDoc(callId).collection(sub).snapshots();
  }

  bool _isHiddenForUser(Map<String, dynamic> data, String userId) {
    final raw = data['hiddenBy'];
    if (raw is List) {
      return raw.map((e) => e.toString()).contains(userId);
    }
    return false;
  }

  /// Single-field query for outgoing 1-to-1 calls (no composite index needed).
  Stream<List<CallModel>> listenOutgoingCalls(String userId) {
    if (userId.isEmpty) return const Stream.empty();
    return _firestore
        .collection(callsCollection)
        .where('callerId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final calls = snapshot.docs
          .where((doc) => !_isHiddenForUser(doc.data(), userId))
          .map((doc) => CallModel.fromMap(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return calls;
    });
  }

  /// Single-field query for received 1-to-1 calls (no composite index needed).
  Stream<List<CallModel>> listenReceivedCalls(String userId) {
    if (userId.isEmpty) return const Stream.empty();
    return _firestore
        .collection(callsCollection)
        .where('receiverId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final calls = snapshot.docs
          .where((doc) => !_isHiddenForUser(doc.data(), userId))
          .map((doc) => CallModel.fromMap(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return calls;
    });
  }

  /// Hides a call log entry only for the current user so the peer keeps theirs.
  Future<void> hideCallForUser({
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

  /// Clears all 1-to-1 call history entries for [userId].
  Future<void> clearUserCallHistory(String userId) async {
    if (userId.isEmpty) return;
    final outgoingSnap = await _firestore
        .collection(callsCollection)
        .where('callerId', isEqualTo: userId)
        .get();
    final receivedSnap = await _firestore
        .collection(callsCollection)
        .where('receiverId', isEqualTo: userId)
        .get();

    final seenIds = <String>{};
    final refs = <DocumentReference<Map<String, dynamic>>>[];
    for (final doc in [...outgoingSnap.docs, ...receivedSnap.docs]) {
      if (seenIds.add(doc.id) && !_isHiddenForUser(doc.data(), userId)) {
        refs.add(doc.reference);
      }
    }

    // Firestore batches allow up to 500 writes.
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
