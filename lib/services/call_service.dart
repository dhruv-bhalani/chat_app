import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CallService {
  CallService._();

  static final CallService service = CallService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String callsCollection = 'Calls';

  /// Tracks whether the user is already viewing a call or incoming-call screen.
  bool isCallScreenOpen = false;

  /// Free public Google STUN servers for P2P NAT traversal (no API key needed).
  static const Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
          'stun:stun2.l.google.com:19302',
        ],
      },
    ],
    'sdpSemantics': 'unified-plan',
  };

  String get currentUserId {
    final user = AuthService.authServices.currentUser;
    if (user == null) return '';
    return (user.email?.isNotEmpty ?? false) ? user.email! : user.uid;
  }

  DocumentReference<Map<String, dynamic>> callDoc(String callId) =>
      _firestore.collection(callsCollection).doc(callId);

  Future<CallModel> createCall({
    required UserModel receiver,
    required bool isVideo,
  }) async {
    final user = AuthService.authServices.currentUser;
    final callerId = currentUserId;
    final receiverId = receiver.email.isNotEmpty ? receiver.email : receiver.uid;
    final docRef = _firestore.collection(callsCollection).doc();

    final call = CallModel(
      callId: docRef.id,
      callerId: callerId,
      callerName: (user?.displayName?.isNotEmpty ?? false)
          ? user!.displayName!
          : callerId,
      callerImage: user?.photoURL ?? '',
      receiverId: receiverId,
      receiverName: receiver.name.isNotEmpty ? receiver.name : receiverId,
      receiverImage: receiver.image,
      isVideo: isVideo,
      status: 'ringing',
      createdAt: Timestamp.now(),
    );

    await docRef.set(call.toMap);

    if (receiver.token.isNotEmpty) {
      try {
        await Notifications.notifications.sendNotification(
          title: isVideo
              ? 'Incoming video call from ${call.callerName}'
              : 'Incoming voice call from ${call.callerName}',
          body: 'Tap to answer',
          token: receiver.token,
        );
      } catch (_) {}
    }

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

  Future<void> setAnswer(String callId, Map<String, dynamic> answer) async {
    await callDoc(callId).update({
      'answer': answer,
      'status': 'accepted',
      'answeredAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateStatus(String callId, String status) async {
    final updates = <String, dynamic>{'status': status};
    if (status == 'accepted') {
      updates['answeredAt'] = FieldValue.serverTimestamp();
    } else if (status == 'ended' || status == 'declined' || status == 'missed') {
      updates['endedAt'] = FieldValue.serverTimestamp();
    }
    await callDoc(callId).update(updates);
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
}
