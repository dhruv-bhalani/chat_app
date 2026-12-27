import 'package:cloud_firestore/cloud_firestore.dart';

class ChatModal {
  String msg;
  String sender;
  String receiver;
  String status;
  String type;
  Timestamp time;
  Timestamp? seenAt;
  bool isEdited;
  bool isPinned;
  bool isStarred;
  Timestamp? expiresAt;
  Timestamp? editedAt;
  Map<String, dynamic>? replyMessage;
  Map<String, dynamic>? reaction;

  ChatModal({
    required this.msg,
    required this.sender,
    required this.receiver,
    required this.time,
    required this.status,
    this.type = 'text',
    this.seenAt,
    this.isEdited = false,
    this.isPinned = false,
    this.isStarred = false,
    this.expiresAt,
    this.editedAt,
    this.replyMessage,
    this.reaction,
  });

  factory ChatModal.fromMap({required Map<String, dynamic> data}) => ChatModal(
        msg: data['msg'] ?? '',
        sender: data['sender'] ?? '',
        receiver: data['receiver'] ?? '',
        time: data['time'] ?? Timestamp.now(),
        status: data['status'] ?? 'unseen',
        type: data['type'] ?? 'text',
        seenAt:
            data['seenAt'] is Timestamp ? data['seenAt'] as Timestamp : null,
        isEdited: data['isEdited'] == true,
        isPinned: data['isPinned'] == true,
        isStarred: data['isStarred'] == true,
        expiresAt: data['expiresAt'] is Timestamp
            ? data['expiresAt'] as Timestamp
            : null,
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
        'receiver': receiver,
        'time': time,
        'status': status,
        'type': type,
        if (seenAt != null) 'seenAt': seenAt,
        if (isEdited) 'isEdited': isEdited,
        if (isPinned) 'isPinned': isPinned,
        if (isStarred) 'isStarred': isStarred,
        if (expiresAt != null) 'expiresAt': expiresAt,
        if (editedAt != null) 'editedAt': editedAt,
        if (replyMessage != null) 'replyMessage': replyMessage,
        if (reaction != null) 'reaction': reaction,
      };
}
