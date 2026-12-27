import 'package:cloud_firestore/cloud_firestore.dart';

class GroupModel {
  final String id;
  final String name;
  final String description;
  final String image;
  final String createdBy;
  final List<String> admins;
  final List<String> members;
  final Map<String, String> memberNames;
  final String lastMessage;
  final String lastSender;
  final String lastSenderName;
  final String lastMessageType;
  final Timestamp? lastMessageTime;
  final Timestamp createdAt;
  // WhatsApp-style group permissions & join approvals
  final bool onlyAdminsCanSend;
  final bool onlyAdminsCanEditInfo;
  final bool allowMembersToAdd;
  final bool allowJoinByLink;
  final bool requireAdminApproval;
  final List<String> pendingRequests;
  final Map<String, String> pendingRequestNames;

  GroupModel({
    required this.id,
    required this.name,
    this.description = '',
    this.image = '',
    required this.createdBy,
    required this.admins,
    required this.members,
    this.memberNames = const {},
    this.lastMessage = '',
    this.lastSender = '',
    this.lastSenderName = '',
    this.lastMessageType = 'text',
    this.lastMessageTime,
    required this.createdAt,
    this.onlyAdminsCanSend = false,
    this.onlyAdminsCanEditInfo = true,
    this.allowMembersToAdd = false,
    this.allowJoinByLink = true,
    this.requireAdminApproval = false,
    this.pendingRequests = const [],
    this.pendingRequestNames = const {},
  });

  factory GroupModel.fromMap({
    required String id,
    required Map<String, dynamic> data,
  }) {
    final rawMemberNames = data['memberNames'];
    final Map<String, String> parsedNames = {};
    if (rawMemberNames is Map) {
      rawMemberNames.forEach((k, v) {
        parsedNames[k.toString()] = v?.toString() ?? '';
      });
    }

    final rawPendingNames = data['pendingRequestNames'];
    final Map<String, String> parsedPendingNames = {};
    if (rawPendingNames is Map) {
      rawPendingNames.forEach((k, v) {
        parsedPendingNames[k.toString()] = v?.toString() ?? '';
      });
    }

    return GroupModel(
      id: id,
      name: data['name']?.toString() ?? 'Group',
      description: data['description']?.toString() ?? '',
      image: data['image']?.toString() ?? '',
      createdBy: data['createdBy']?.toString() ?? '',
      admins: (data['admins'] is List)
          ? (data['admins'] as List).map((e) => e.toString()).toList()
          : [],
      members: (data['members'] is List)
          ? (data['members'] as List).map((e) => e.toString()).toList()
          : [],
      memberNames: parsedNames,
      lastMessage: data['lastMessage']?.toString() ?? '',
      lastSender: data['lastSender']?.toString() ?? '',
      lastSenderName: data['lastSenderName']?.toString() ?? '',
      lastMessageType: data['lastMessageType']?.toString() ?? 'text',
      lastMessageTime: data['lastMessageTime'] is Timestamp
          ? data['lastMessageTime'] as Timestamp
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? data['createdAt'] as Timestamp
          : Timestamp.now(),
      onlyAdminsCanSend: data['onlyAdminsCanSend'] == true,
      onlyAdminsCanEditInfo: data['onlyAdminsCanEditInfo'] != false,
      allowMembersToAdd: data['allowMembersToAdd'] == true,
      allowJoinByLink: data['allowJoinByLink'] != false,
      requireAdminApproval: data['requireAdminApproval'] == true,
      pendingRequests: (data['pendingRequests'] is List)
          ? (data['pendingRequests'] as List).map((e) => e.toString()).toList()
          : [],
      pendingRequestNames: parsedPendingNames,
    );
  }

  Map<String, dynamic> get toMap => {
        'name': name,
        'description': description,
        'image': image,
        'createdBy': createdBy,
        'admins': admins,
        'members': members,
        'memberNames': memberNames,
        'lastMessage': lastMessage,
        'lastSender': lastSender,
        'lastSenderName': lastSenderName,
        'lastMessageType': lastMessageType,
        if (lastMessageTime != null) 'lastMessageTime': lastMessageTime,
        'createdAt': createdAt,
        'onlyAdminsCanSend': onlyAdminsCanSend,
        'onlyAdminsCanEditInfo': onlyAdminsCanEditInfo,
        'allowMembersToAdd': allowMembersToAdd,
        'allowJoinByLink': allowJoinByLink,
        'requireAdminApproval': requireAdminApproval,
        'pendingRequests': pendingRequests,
        'pendingRequestNames': pendingRequestNames,
      };
}

class GroupMessageModel {
  final String id;
  final String msg;
  final String sender;
  final String senderName;
  final String type;
  final Timestamp time;
  final List<String> seenBy;
  final bool isEdited;
  final bool isPinned;
  final Timestamp? editedAt;
  final Map<String, dynamic>? replyMessage;
  final Map<String, dynamic>? reaction;

  GroupMessageModel({
    required this.id,
    required this.msg,
    required this.sender,
    required this.senderName,
    this.type = 'text',
    required this.time,
    this.seenBy = const [],
    this.isEdited = false,
    this.isPinned = false,
    this.editedAt,
    this.replyMessage,
    this.reaction,
  });

  factory GroupMessageModel.fromMap({
    required String id,
    required Map<String, dynamic> data,
  }) =>
      GroupMessageModel(
        id: id,
        msg: data['msg']?.toString() ?? '',
        sender: data['sender']?.toString() ?? '',
        senderName: data['senderName']?.toString() ?? 'User',
        type: data['type']?.toString() ?? 'text',
        time: data['time'] is Timestamp
            ? data['time'] as Timestamp
            : Timestamp.now(),
        seenBy: (data['seenBy'] is List)
            ? (data['seenBy'] as List).map((e) => e.toString()).toList()
            : [],
        isEdited: data['isEdited'] == true,
        isPinned: data['isPinned'] == true,
        editedAt: data['editedAt'] is Timestamp
            ? data['editedAt'] as Timestamp
            : null,
        replyMessage: data['replyMessage'] is Map
            ? Map<String, dynamic>.from(data['replyMessage'] as Map)
            : null,
        reaction: data['reaction'] is Map
            ? Map<String, dynamic>.from(data['reaction'] as Map)
            : null,
      );

  Map<String, dynamic> get toMap => {
        'msg': msg,
        'sender': sender,
        'senderName': senderName,
        'type': type,
        'time': time,
        'seenBy': seenBy,
        if (isEdited) 'isEdited': isEdited,
        if (isPinned) 'isPinned': isPinned,
        if (editedAt != null) 'editedAt': editedAt,
        if (replyMessage != null) 'replyMessage': replyMessage,
        if (reaction != null) 'reaction': reaction,
      };
}
