import 'package:cloud_firestore/cloud_firestore.dart';

class CallModel {
  final String callId;
  final String callerId;
  final String callerName;
  final String callerImage;
  final String receiverId;
  final String receiverName;
  final String receiverImage;
  final bool isVideo;
  final String status; // ringing | accepted | declined | ended | missed
  final Map<String, dynamic>? offer;
  final Map<String, dynamic>? answer;
  final Timestamp createdAt;
  final Timestamp? answeredAt;
  final Timestamp? endedAt;
  final Map<String, dynamic>? videoRequest;

  const CallModel({
    required this.callId,
    required this.callerId,
    required this.callerName,
    required this.callerImage,
    required this.receiverId,
    required this.receiverName,
    required this.receiverImage,
    required this.isVideo,
    required this.status,
    required this.createdAt,
    this.offer,
    this.answer,
    this.answeredAt,
    this.endedAt,
    this.videoRequest,
  });

  factory CallModel.fromMap(String docId, Map<String, dynamic> data) {
    return CallModel(
      callId: data['callId']?.toString() ?? docId,
      callerId: data['callerId']?.toString() ?? '',
      callerName: data['callerName']?.toString() ?? 'User',
      callerImage: data['callerImage']?.toString() ?? '',
      receiverId: data['receiverId']?.toString() ?? '',
      receiverName: data['receiverName']?.toString() ?? 'User',
      receiverImage: data['receiverImage']?.toString() ?? '',
      isVideo: data['isVideo'] == true,
      status: data['status']?.toString() ?? 'ringing',
      offer: data['offer'] is Map
          ? Map<String, dynamic>.from(data['offer'] as Map)
          : null,
      answer: data['answer'] is Map
          ? Map<String, dynamic>.from(data['answer'] as Map)
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? data['createdAt'] as Timestamp
          : Timestamp.now(),
      answeredAt: data['answeredAt'] is Timestamp
          ? data['answeredAt'] as Timestamp
          : null,
      endedAt:
          data['endedAt'] is Timestamp ? data['endedAt'] as Timestamp : null,
      videoRequest: data['videoRequest'] is Map
          ? Map<String, dynamic>.from(data['videoRequest'] as Map)
          : null,
    );
  }

  Map<String, dynamic> get toMap => {
        'callId': callId,
        'callerId': callerId,
        'callerName': callerName,
        'callerImage': callerImage,
        'receiverId': receiverId,
        'receiverName': receiverName,
        'receiverImage': receiverImage,
        'isVideo': isVideo,
        'status': status,
        'createdAt': createdAt,
        if (offer != null) 'offer': offer,
        if (answer != null) 'answer': answer,
        if (answeredAt != null) 'answeredAt': answeredAt,
        if (endedAt != null) 'endedAt': endedAt,
        if (videoRequest != null) 'videoRequest': videoRequest,
      };
}
