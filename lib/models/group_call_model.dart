import 'package:cloud_firestore/cloud_firestore.dart';

class GroupCallModel {
  final String callId;
  final String groupId;
  final String groupName;
  final String groupImage;
  final String hostId;
  final String hostName;
  final bool isVideo;
  final String status; // 'active' | 'ended'
  final List<String> invitedMembers;
  final List<String> participants;
  final Map<String, String> participantNames;
  final Timestamp createdAt;
  final Timestamp? endedAt;

  GroupCallModel({
    required this.callId,
    required this.groupId,
    required this.groupName,
    this.groupImage = '',
    required this.hostId,
    required this.hostName,
    required this.isVideo,
    required this.status,
    required this.invitedMembers,
    required this.participants,
    required this.participantNames,
    required this.createdAt,
    this.endedAt,
  });

  factory GroupCallModel.fromMap(String id, Map<String, dynamic> data) {
    final rawNames = data['participantNames'];
    final names = <String, String>{};
    if (rawNames is Map) {
      rawNames.forEach((k, v) {
        names[k.toString()] = v?.toString() ?? '';
      });
    }

    return GroupCallModel(
      callId: id,
      groupId: data['groupId']?.toString() ?? '',
      groupName: data['groupName']?.toString() ?? 'Group Call',
      groupImage: data['groupImage']?.toString() ?? '',
      hostId: data['hostId']?.toString() ?? '',
      hostName: data['hostName']?.toString() ?? 'Host',
      isVideo: data['isVideo'] == true,
      status: data['status']?.toString() ?? 'ended',
      invitedMembers: (data['invitedMembers'] is List)
          ? (data['invitedMembers'] as List).map((e) => e.toString()).toList()
          : [],
      participants: (data['participants'] is List)
          ? (data['participants'] as List).map((e) => e.toString()).toList()
          : [],
      participantNames: names,
      createdAt: data['createdAt'] is Timestamp
          ? data['createdAt'] as Timestamp
          : Timestamp.now(),
      endedAt:
          data['endedAt'] is Timestamp ? data['endedAt'] as Timestamp : null,
    );
  }

  Map<String, dynamic> get toMap => {
        'callId': callId,
        'groupId': groupId,
        'groupName': groupName,
        'groupImage': groupImage,
        'hostId': hostId,
        'hostName': hostName,
        'isVideo': isVideo,
        'status': status,
        'invitedMembers': invitedMembers,
        'participants': participants,
        'participantNames': participantNames,
        'createdAt': createdAt,
        if (endedAt != null) 'endedAt': endedAt,
      };
}
