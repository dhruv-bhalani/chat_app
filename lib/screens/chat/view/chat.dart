import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/screens/chat/widgets/chat_action_sheet.dart';
import 'package:chat_app/screens/profile/view/user_profile_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:chatview/chatview.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class Chat extends StatefulWidget {
  const Chat({super.key});

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  late final UserModel _receiver;
  late final String _currentUserId;
  late final String _receiverId;
  late final ChatController _chatController;
  late final ScrollController _scrollController;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _chatSubscription;
  ChatViewState _chatViewState = ChatViewState.loading;
  bool _isSendingImage = false;
  bool _readReceiptsEnabled = true;

  final Map<String, String> _cachedImagePaths = {};
  final Map<String, DateTime> _seenTimes = {};
  final Map<String, ChatModal> _rawChats = {};
  final Map<String, Message> _messageCache = {};
  final Set<String> _markingSeenIds = {};
  final ValueNotifier<int> _seenTickNotifier = ValueNotifier<int>(0);
  Timer? _seenAgoTimer;
  int _snapshotSeq = 0;

  ReplyMessage? _pendingReply;
  String? _pendingReplyPreview;
  String? _pinnedDocId;
  String? _pinnedPreview;

  @override
  void initState() {
    super.initState();
    _receiver = Get.arguments as UserModel;

    final firebaseUser = AuthService.authServices.currentUser;
    _currentUserId = (firebaseUser?.email?.isNotEmpty ?? false)
        ? firebaseUser!.email!
        : (firebaseUser?.uid ?? '');
    _receiverId = _receiver.email.isNotEmpty ? _receiver.email : _receiver.uid;
    Notifications.notifications.activeChatPeerId = _receiverId;

    _scrollController = ScrollController();
    _chatController = ChatController(
      initialMessageList: [],
      scrollController: _scrollController,
      currentUser: ChatUser(
        id: _currentUserId,
        name: firebaseUser?.displayName?.isNotEmpty == true
            ? firebaseUser!.displayName!
            : _currentUserId,
        profilePhoto: firebaseUser?.photoURL,
      ),
      otherUsers: [
        ChatUser(
          id: _receiverId,
          name: _receiver.name.isNotEmpty ? _receiver.name : _receiverId,
          profilePhoto: _receiver.image.isNotEmpty ? _receiver.image : null,
        ),
      ],
    );

    _seenAgoTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) _seenTickNotifier.value++;
      },
    );

    _initChatWithPreferences();
  }

  Future<void> _initChatWithPreferences() async {
    try {
      _readReceiptsEnabled = await ShrHelper().getReadReceiptsEnabled();
    } catch (_) {
      _readReceiptsEnabled = true;
    }
    if (!mounted) return;
    _listenToChats();
  }

  String _formatSeenAgo(DateTime? seenAt) {
    if (seenAt == null) return 'Seen';
    final diff = DateTime.now().difference(seenAt);
    if (diff.inSeconds < 60) return 'Seen just now';
    if (diff.inMinutes < 60) return 'Seen ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Seen ${diff.inHours} hr ago';
    return 'Seen ${diff.inDays}d ago';
  }

  String _formatTimestamp(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day}/${dt.month}/${dt.year} $hour:$min $period';
  }

  Widget _buildReceiptIcon(MessageStatus status) {
    return Padding(
      padding: EdgeInsets.only(left: context.responsiveSize(2), right: context.responsiveSize(4), bottom: context.responsiveSize(2)),
      child: switch (status) {
        MessageStatus.read => Icon(
            Icons.done_all_rounded,
            size: context.responsiveSize(16),
            color: AppColors.mint,
          ),
        MessageStatus.delivered => Icon(
            Icons.done_rounded,
            size: context.responsiveSize(15),
            color: AppColors.textMuted,
          ),
        MessageStatus.undelivered => Icon(
            Icons.done_rounded,
            size: context.responsiveSize(15),
            color: AppColors.textMuted,
          ),
        MessageStatus.pending => Icon(
            Icons.access_time_rounded,
            size: context.responsiveSize(13),
            color: AppColors.textMuted,
          ),
      },
    );
  }

  /// Writes a `data:image/...;base64,...` string to a cached temp file because
  /// `chatview` 2.5.0 treats `data:` URIs as network URLs in `isUrl` before
  /// checking `fromMemory`, which throws "No host specified in URI".
  Future<String> _resolveImageMessage(String docId, String dataUri) async {
    final cached = _cachedImagePaths[docId];
    if (cached != null && await File(cached).exists()) {
      return cached;
    }

    final commaIndex = dataUri.indexOf(',');
    if (commaIndex == -1) return dataUri;

    final bytes = base64Decode(dataUri.substring(commaIndex + 1));
    final isPng = bytes.length > 3 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    final ext = isPng ? 'png' : 'jpg';
    final file = File('${Directory.systemTemp.path}/chat_img_$docId.$ext');
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    _cachedImagePaths[docId] = file.path;
    return file.path;
  }

  void _listenToChats() {
    _chatSubscription = FireStoreService.service
        .fetchChats(sender: _currentUserId, receiver: _receiverId)
        .listen(
      (snapshot) async {
        final seq = ++_snapshotSeq;
        final messages = <Message>[];
        final toMarkSeen = <String>[];
        final nextRawChats = <String, ChatModal>{};
        String? latestPinnedId;
        String? latestPinnedPreview;

        for (final doc in snapshot.docs) {
          final chat = ChatModal.fromMap(data: doc.data());
          nextRawChats[doc.id] = chat;

          final isSeen = chat.status == 'seen';
          final messageStatus =
              isSeen ? MessageStatus.read : MessageStatus.delivered;

          if (isSeen && chat.seenAt != null) {
            _seenTimes[doc.id] = chat.seenAt!.toDate();
          }

          if (chat.sender == _receiverId &&
              !isSeen &&
              !_markingSeenIds.contains(doc.id)) {
            toMarkSeen.add(doc.id);
            _markingSeenIds.add(doc.id);
          }

          final isCall = chat.type == 'call';
          final isImage = !isCall &&
              (chat.type == 'image' ||
                  chat.msg.startsWith('data:image') ||
                  (chat.msg.startsWith('http://') && chat.type == 'image') ||
                  (chat.msg.startsWith('https://') && chat.type == 'image'));

          if (chat.isPinned) {
            latestPinnedId = doc.id;
            latestPinnedPreview =
                isCall ? 'Call' : (isImage ? 'Photo' : chat.msg);
          }

          String messageContent = chat.msg;
          if (isImage && chat.msg.startsWith('data:image')) {
            try {
              messageContent = await _resolveImageMessage(doc.id, chat.msg);
            } catch (_) {
              continue;
            }
          }

          final replyMsg = chat.replyMessage != null
              ? ReplyMessage.fromJson(chat.replyMessage!)
              : const ReplyMessage();
          final reactionObj = chat.reaction != null
              ? Reaction.fromJson(chat.reaction!)
              : Reaction(reactions: [], reactedUserIds: []);

          final msgType = isCall
              ? MessageType.custom
              : (isImage ? MessageType.image : MessageType.text);
          final existing = _messageCache[doc.id];
          final reactionChanged = existing == null ||
              existing.reaction.reactions.join('|') !=
                  reactionObj.reactions.join('|') ||
              existing.reaction.reactedUserIds.join('|') !=
                  reactionObj.reactedUserIds.join('|');

          if (existing != null &&
              existing.message == messageContent &&
              existing.messageType == msgType &&
              existing.replyMessage.messageId == replyMsg.messageId &&
              !reactionChanged) {
            if (existing.status != messageStatus) {
              existing.setStatus = messageStatus;
            }
            messages.add(existing);
          } else {
            final msg = Message(
              id: doc.id,
              message: messageContent,
              createdAt: chat.time.toDate(),
              sentBy: chat.sender,
              messageType: msgType,
              status: messageStatus,
              replyMessage: replyMsg,
              reaction: reactionObj,
            );
            _messageCache[doc.id] = msg;
            messages.add(msg);
          }
        }

        if (_readReceiptsEnabled && toMarkSeen.isNotEmpty) {
          FireStoreService.service
              .markMessagesAsSeen(
            currentUserId: _currentUserId,
            otherUserId: _receiverId,
            messageIds: toMarkSeen,
          )
              .catchError((_) {
            _markingSeenIds.removeAll(toMarkSeen);
          });
        }

        if (!mounted || seq != _snapshotSeq) return;

        final validIds = messages.map((m) => m.id).toSet();
        _messageCache.removeWhere((key, _) => !validIds.contains(key));
        _rawChats
          ..clear()
          ..addAll(nextRawChats);

        _seenTickNotifier.value++;

        final nextState =
            messages.isEmpty ? ChatViewState.noData : ChatViewState.hasMessages;
        final pinChanged = _pinnedDocId != latestPinnedId ||
            _pinnedPreview != latestPinnedPreview;

        _chatController.initialMessageList
          ..clear()
          ..addAll(messages);

        if (_chatViewState != nextState || pinChanged) {
          setState(() {
            _chatViewState = nextState;
            _pinnedDocId = latestPinnedId;
            _pinnedPreview = latestPinnedPreview;
          });
        }

        if (!_chatController.messageStreamController.isClosed) {
          _chatController.messageStreamController.sink
              .add(List<Message>.from(messages));
        }

        if (messages.isNotEmpty && _chatViewState == ChatViewState.hasMessages) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _chatController.scrollToLastMessage();
            }
          });
        }
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _chatViewState = ChatViewState.error;
        });
        Get.snackbar("Error", "Chat load failed: $error");
      },
    );
  }

  Future<void> _openMoreActions(Message message, bool sentByCurrentUser) async {
    if (!mounted) return;
    final raw = _rawChats[message.id];
    final isText = message.messageType.isText;
    final isPinned = raw?.isPinned ?? false;
    final preview = isText ? message.message : 'Photo';

    final action = await showModalBottomSheet<ChatMessageAction>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ChatActionsBottomSheet(
        previewText: preview,
        isMine: sentByCurrentUser,
        isText: isText,
        isPinned: isPinned,
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case ChatMessageAction.reply:
        _startReply(message);
      case ChatMessageAction.edit:
        await _editMessage(message);
      case ChatMessageAction.copy:
        await _copyMessage(message);
      case ChatMessageAction.cut:
        await _cutMessage(message);
      case ChatMessageAction.forward:
        await _forwardMessage(message);
      case ChatMessageAction.pinToggle:
        await _togglePin(message.id);
      case ChatMessageAction.info:
        _showMessageInfo(message);
      case ChatMessageAction.delete:
        await _deleteMessage(message);
    }
  }

  void _startReply(Message message) {
    final isImage = message.messageType.isImage;
    final preview = isImage ? 'Photo' : message.message;
    setState(() {
      _pendingReply = ReplyMessage(
        messageId: message.id,
        message: preview,
        replyTo: message.sentBy,
        replyBy: _currentUserId,
        messageType: MessageType.text,
      );
      _pendingReplyPreview = preview;
    });
  }

  void _clearReply() {
    setState(() {
      _pendingReply = null;
      _pendingReplyPreview = null;
    });
  }

  Future<void> _copyMessage(Message message) async {
    await Clipboard.setData(ClipboardData(text: message.message));
    Get.snackbar(
      "Copied",
      "Message copied to clipboard",
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _cutMessage(Message message) async {
    await Clipboard.setData(ClipboardData(text: message.message));
    try {
      await FireStoreService.service.deleteChat(
        sender: _currentUserId,
        receiver: _receiverId,
        id: message.id,
      );
      Get.snackbar(
        "Cut",
        "Message copied and removed",
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar("Error", "Could not remove message: $e");
    }
  }

  Future<void> _editMessage(Message message) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => EditMessageDialog(initialText: message.message),
    );
    if (updated == null || updated == message.message) return;

    try {
      await FireStoreService.service.editChat(
        sender: _currentUserId,
        receiver: _receiverId,
        id: message.id,
        msg: updated,
      );
      Get.snackbar(
        "Updated",
        "Message updated",
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar("Error", "Failed to update message: $e");
    }
  }

  Future<void> _deleteMessage(Message message) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
          side: const BorderSide(color: AppColors.border),
        ),
        title: const Text(
          'Delete Message?',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'This message will be permanently deleted for both users.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: const Color(0xFFFFFFFF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.responsiveSize(12)),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FireStoreService.service.deleteChat(
        sender: _currentUserId,
        receiver: _receiverId,
        id: message.id,
      );
      Get.snackbar(
        "Deleted",
        "Message deleted",
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar("Error", "Failed to delete message: $e");
    }
  }

  Future<void> _forwardMessage(Message message) async {
    final raw = _rawChats[message.id];
    final isImage = raw != null
        ? (raw.type == 'image' || raw.msg.startsWith('data:image'))
        : message.messageType.isImage;

    String payloadMsg = raw?.msg ?? message.message;
    if (raw == null && isImage && !payloadMsg.startsWith('data:image') && !payloadMsg.startsWith('http')) {
      final file = File(payloadMsg);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final isPng = bytes.length > 3 &&
            bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47;
        payloadMsg = 'data:image/${isPng ? 'png' : 'jpeg'};base64,${base64Encode(bytes)}';
      }
    }

    if (!mounted) return;
    final targetUser = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ForwardMessageSheet(
        previewText: isImage ? 'Photo' : payloadMsg,
      ),
    );
    if (targetUser == null) return;

    final targetId =
        targetUser.email.isNotEmpty ? targetUser.email : targetUser.uid;
    if (targetId.isEmpty) {
      Get.snackbar("Error", "Selected user has no valid account ID");
      return;
    }

    try {
      await FireStoreService.service.sentChat(
        chatModal: ChatModal(
          msg: payloadMsg,
          sender: _currentUserId,
          receiver: targetId,
          time: Timestamp.now(),
          status: 'unseen',
          type: isImage ? 'image' : 'text',
        ),
      );

      try {
        final senderName = await FireStoreService.service.resolveUserName(
          _currentUserId,
          fallbackName: AuthService.authServices.currentUser?.displayName,
        );
        await Notifications.notifications.sendToUser(
          userId: targetId,
          title: senderName,
          body: isImage ? '📷 Forwarded an image' : payloadMsg,
          data: {
            'type': 'chat',
            'senderId': _currentUserId,
          },
        );
      } catch (_) {}

      Get.snackbar(
        "Forwarded",
        "Sent to ${targetUser.name.isNotEmpty ? targetUser.name : targetId}",
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar("Error", "Failed to forward message: $e");
    }
  }

  Future<void> _togglePin(String docId) async {
    final raw = _rawChats[docId];
    final nextPinned = !(raw?.isPinned ?? false);
    try {
      await FireStoreService.service.togglePinChat(
        sender: _currentUserId,
        receiver: _receiverId,
        id: docId,
        isPinned: nextPinned,
      );
      Get.snackbar(
        nextPinned ? "Pinned" : "Unpinned",
        nextPinned ? "Message pinned to top" : "Message unpinned",
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar("Error", "Failed to update pin: $e");
    }
  }

  void _showMessageInfo(Message message) {
    final raw = _rawChats[message.id];
    final senderId = raw?.sender ?? message.sentBy;
    final isMine = senderId == _currentUserId;
    final seenTime = _seenTimes[message.id] ?? raw?.seenAt?.toDate();
    final isSeen = raw != null
        ? raw.status == 'seen'
        : message.status == MessageStatus.read;
    final isImage = raw != null
        ? (raw.type == 'image' || raw.msg.startsWith('data:image'))
        : message.messageType.isImage;
    final sentTime = raw?.time.toDate() ?? message.createdAt;

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (_) => MessageInfoDialog(
        senderLabel: isMine
            ? 'You'
            : (_receiver.name.isNotEmpty ? _receiver.name : _receiverId),
        typeLabel: isImage ? 'Photo' : 'Text',
        statusLabel: isSeen ? 'Seen' : 'Delivered',
        sentAtLabel: _formatTimestamp(sentTime),
        seenAtLabel: isSeen && seenTime != null
            ? '${_formatTimestamp(seenTime)} (${_formatSeenAgo(seenTime)})'
            : null,
        isEdited: raw?.isEdited ?? false,
        isPinned: raw?.isPinned ?? false,
      ),
    );
  }

  void _scrollToMessage(String messageId) {
    final list = _chatController.initialMessageList;
    final index = list.indexWhere((m) => m.id == messageId);
    if (index == -1 || !_scrollController.hasClients) return;

    final maxExtent = _scrollController.position.maxScrollExtent;
    final fraction = list.length > 1 ? index / (list.length - 1) : 1.0;
    final targetOffset = (maxExtent * (1 - fraction)).clamp(0.0, maxExtent);
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _syncReactionToFirestore(Message message, String emoji) async {
    final raw = _rawChats[message.id];
    if (raw == null) return;

    final currentMap = raw.reaction != null
        ? Map<String, dynamic>.from(raw.reaction!)
        : <String, dynamic>{};
    final reactions = List<String>.from(
      (currentMap['reactions'] as List?)?.map((e) => e.toString()) ?? const [],
    );
    final userIds = List<String>.from(
      (currentMap['reactedUserIds'] as List?)?.map((e) => e.toString()) ??
          const [],
    );

    final userIndex = userIds.indexOf(_currentUserId);
    if (userIndex != -1) {
      if (reactions[userIndex] == emoji) {
        reactions.removeAt(userIndex);
        userIds.removeAt(userIndex);
      } else {
        reactions[userIndex] = emoji;
      }
    } else {
      reactions.add(emoji);
      userIds.add(_currentUserId);
    }

    try {
      await FireStoreService.service.updateReaction(
        sender: _currentUserId,
        receiver: _receiverId,
        id: message.id,
        reaction: {
          'reactions': reactions,
          'reactedUserIds': userIds,
        },
      );
    } catch (_) {}
  }

  Future<void> _onSendTap(
    String message,
    ReplyMessage replyMessage,
    MessageType messageType,
  ) async {
    try {
      String payload = message;
      String type = 'text';
      String notificationBody = message;

      final activeReply =
          replyMessage.messageId.isNotEmpty ? replyMessage : _pendingReply;
      Map<String, dynamic>? replyPayload;
      if (activeReply != null && activeReply.messageId.isNotEmpty) {
        final safePreview = activeReply.messageType.isImage
            ? 'Photo'
            : (activeReply.message.startsWith('data:image')
                ? 'Photo'
                : activeReply.message);
        replyPayload = ReplyMessage(
          messageId: activeReply.messageId,
          message: safePreview,
          replyTo: activeReply.replyTo,
          replyBy: activeReply.replyBy.isNotEmpty
              ? activeReply.replyBy
              : _currentUserId,
          messageType: MessageType.text,
        ).toJson();
      }

      if (messageType.isImage) {
        if (_isSendingImage) return;
        setState(() => _isSendingImage = true);

        final file = File(message);
        if (!await file.exists()) {
          Get.snackbar("Error", "Image file not found");
          return;
        }

        final bytes = await file.readAsBytes();
        final isPng = bytes.length > 3 &&
            bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47;
        final mime = isPng ? 'png' : 'jpeg';
        final encoded = 'data:image/$mime;base64,${base64Encode(bytes)}';

        // Firestore document limit is 1 MiB.
        if (encoded.length > 900 * 1024) {
          Get.snackbar(
            "Image Too Large",
            "Please select a smaller image.",
          );
          return;
        }

        payload = encoded;
        type = 'image';
        notificationBody = 'Sent an image';
      } else {
        payload = message.trim();
        if (payload.isEmpty) return;
        notificationBody = payload;
      }

      await FireStoreService.service.sentChat(
        chatModal: ChatModal(
          msg: payload,
          sender: _currentUserId,
          receiver: _receiverId,
          time: Timestamp.now(),
          status: 'unseen',
          type: type,
          replyMessage: replyPayload,
        ),
      );

      if (_pendingReply != null) {
        _clearReply();
      }

      try {
        final senderName = await FireStoreService.service.resolveUserName(
          _currentUserId,
          fallbackName: AuthService.authServices.currentUser?.displayName,
        );
        await Notifications.notifications.sendToUser(
          userId: _receiverId,
          title: senderName,
          body: notificationBody,
          data: {
            'type': 'chat',
            'senderId': _currentUserId,
          },
        );
      } catch (_) {}
    } catch (e) {
      Get.snackbar("Error", "Failed to send message: $e");
    } finally {
      if (mounted && _isSendingImage) {
        setState(() => _isSendingImage = false);
      }
    }
  }

  Future<void> _startCall({required bool isVideo}) async {
    try {
      final call = await CallService.service.createCall(
        receiver: _receiver,
        isVideo: isVideo,
      );
      if (!mounted) return;
      await Get.to(() => CallScreen(call: call, isCaller: true));
    } catch (e) {
      Get.snackbar("Call Error", "Could not start call: $e");
    }
  }

  String _formatCallDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  Widget _buildCallBubble(Message message) {
    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is Map) {
        data = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    final isVideo = data['isVideo'] == true;
    final status = data['status']?.toString() ?? 'ended';
    final callerId = data['callerId']?.toString() ?? message.sentBy;
    final durationSec = data['durationSec'] is int
        ? data['durationSec'] as int
        : int.tryParse(data['durationSec']?.toString() ?? '') ?? 0;

    final isOutgoing = callerId == _currentUserId;
    final callKind = isVideo ? 'video call' : 'voice call';
    final isDark = AppColors.isDark(context);

    final String title;
    final String subtitle;
    final IconData icon;
    final Color accent;

    if (status == 'ringing') {
      title = isOutgoing ? 'Calling...' : 'Incoming $callKind';
      subtitle = isVideo ? 'Video call' : 'Voice call';
      icon = isVideo ? Icons.videocam_rounded : Icons.call_rounded;
      accent = AppColors.accentOf(context);
    } else if (status == 'accepted') {
      title = isVideo ? 'Video call' : 'Voice call';
      subtitle = 'Ongoing...';
      icon = isVideo ? Icons.videocam_rounded : Icons.call_rounded;
      accent = AppColors.accentOf(context);
    } else if (status == 'declined') {
      title = isOutgoing ? 'Call declined' : 'You declined call';
      subtitle = 'Tap to call back';
      icon = Icons.call_end_rounded;
      accent = AppColors.coral;
    } else if (status == 'missed') {
      title = isOutgoing ? 'No answer' : 'Missed $callKind';
      subtitle = isOutgoing ? 'Unanswered $callKind' : 'Tap to call back';
      icon = isOutgoing
          ? Icons.call_missed_outgoing_rounded
          : Icons.call_missed_rounded;
      accent = AppColors.coral;
    } else {
      title = isVideo ? 'Video call' : 'Voice call';
      final dir = isOutgoing ? 'Outgoing' : 'Incoming';
      subtitle = durationSec > 0
          ? '$dir • ${_formatCallDuration(durationSec)}'
          : dir;
      icon = isOutgoing ? Icons.call_made_rounded : Icons.call_received_rounded;
      accent = isOutgoing ? AppColors.cyan : AppColors.accentOf(context);
    }

    final maxW = (MediaQuery.sizeOf(context).width * 0.74).clamp(210.0, 290.0);

    return GestureDetector(
      onTap: () => _startCall(isVideo: isVideo),
      child: Container(
        constraints: BoxConstraints(maxWidth: maxW),
        margin: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(6),
          vertical: context.responsiveSize(3),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(12),
          vertical: context.responsiveSize(10),
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceAltOf(context)
              .withValues(alpha: isDark ? 0.96 : 1),
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          border: Border.all(
            color: accent.withValues(alpha: 0.45),
            width: context.responsiveSize(1.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: context.responsiveSize(40),
              height: context.responsiveSize(40),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: accent,
                size: context.responsiveSize(20),
              ),
            ),
            SizedBox(width: context.responsiveSize(10)),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: status == 'missed' || status == 'declined'
                          ? AppColors.coral
                          : AppColors.textPrimaryOf(context),
                      fontSize: context.responsiveFontSize(13.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(2)),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(11.5),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.responsiveSize(8)),
            Container(
              width: context.responsiveSize(32),
              height: context.responsiveSize(32),
              decoration: BoxDecoration(
                color: AppColors.accentOf(context).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.responsiveSize(10)),
              ),
              child: Icon(
                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                color: AppColors.accentOf(context),
                size: context.responsiveSize(17),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (Notifications.notifications.activeChatPeerId == _receiverId) {
      Notifications.notifications.activeChatPeerId = null;
    }
    _seenAgoTimer?.cancel();
    _seenTickNotifier.dispose();
    _chatSubscription?.cancel();
    _chatController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.96),
            border: const Border(
              bottom: BorderSide(color: AppColors.border),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(10), vertical: context.responsiveSize(8)),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IconButton(
                      onPressed: () => Get.back(),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: context.responsiveSize(18),
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                      onTap: () => Get.to(
                        () => UserProfileScreen(
                          user: _receiver,
                          openedFromChat: true,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.responsiveSize(4),
                          vertical: context.responsiveSize(4),
                        ),
                        child: Row(
                          children: [
                            Hero(
                              tag: 'avatar_$_receiverId',
                              child: AuroraAvatar(
                                imageUrl: _receiver.image,
                                radius: context.responsiveSize(21),
                                fallbackText: _receiver.name.isNotEmpty
                                    ? _receiver.name
                                    : _receiver.email,
                              ),
                            ),
                            SizedBox(width: context.responsiveSize(11)),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _receiver.name.isNotEmpty
                                        ? _receiver.name
                                        : 'User',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: context.responsiveFontSize(16),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: context.responsiveSize(2)),
                                  Text(
                                    'Tap for contact info',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.mint,
                                      fontSize: context.responsiveFontSize(11),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(6)),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IconButton(
                      onPressed: () => _startCall(isVideo: false),
                      icon: Icon(
                        Icons.call_rounded,
                        size: context.responsiveSize(20),
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(6)),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IconButton(
                      onPressed: () => _startCall(isVideo: true),
                      icon: Icon(
                        Icons.videocam_rounded,
                        size: context.responsiveSize(22),
                        color: AppColors.mint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_pinnedDocId != null && _pinnedPreview != null)
            PinnedMessageBanner(
              preview: _pinnedPreview!,
              onTap: () => _scrollToMessage(_pinnedDocId!),
              onUnpin: () => _togglePin(_pinnedDocId!),
            ),
          if (_pendingReply != null && _pendingReplyPreview != null)
            Container(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(8)),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                border: Border(
                  bottom: const BorderSide(color: AppColors.border),
                  left: BorderSide(color: AppColors.iris, width: context.responsiveSize(3)),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.reply_rounded,
                    size: context.responsiveSize(17),
                    color: AppColors.iris,
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _pendingReply!.replyTo == _currentUserId
                              ? 'Replying to yourself'
                              : 'Replying to ${_receiver.name.isNotEmpty ? _receiver.name : 'User'}',
                          style: TextStyle(
                            color: AppColors.iris,
                            fontSize: context.responsiveFontSize(11),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _pendingReplyPreview!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: context.responsiveFontSize(13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _clearReply,
                    icon: Icon(
                      Icons.close_rounded,
                      size: context.responsiveSize(18),
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          if (_isSendingImage)
            const LinearProgressIndicator(
              color: AppColors.mint,
              backgroundColor: AppColors.surfaceAlt,
            ),
          Expanded(
            child: ChatView(
              chatController: _chatController,
              chatViewState: _chatViewState,
              onSendTap: _onSendTap,
              featureActiveConfig: const FeatureActiveConfig(
                lastSeenAgoBuilderVisibility: true,
                receiptsBuilderVisibility: true,
                enableReactionPopup: false,
                enableDoubleTapToLike: true,
                enableSwipeToReply: true,
              ),
              repliedMessageConfig: RepliedMessageConfiguration(
                backgroundColor: AppColors.surface.withValues(alpha: 0.72),
                verticalBarColor: AppColors.mint,
                textStyle: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: context.responsiveFontSize(13),
                ),
                replyTitleTextStyle: TextStyle(
                  color: AppColors.mint,
                  fontSize: context.responsiveFontSize(11),
                  fontWeight: FontWeight.w700,
                ),
                repliedMsgAutoScrollConfig: const RepliedMsgAutoScrollConfig(
                  enableHighlightRepliedMsg: true,
                  enableScrollToRepliedMsg: true,
                  highlightColor: AppColors.iris,
                ),
              ),
              replyPopupConfig: ReplyPopupConfiguration(
                backgroundColor: AppColors.surface,
                topBorderColor: AppColors.border,
                replyPopupBuilder: (message, sentByCurrentUser) {
                  return MessageQuickPopup(
                    isMine: sentByCurrentUser,
                    onEmojiTap: (emoji) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      _chatController.setReaction(
                        emoji: emoji,
                        messageId: message.id,
                        userId: _currentUserId,
                      );
                      _syncReactionToFirestore(message, emoji);
                    },
                    onReply: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      _startReply(message);
                    },
                    onMiddleAction: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      if (sentByCurrentUser) {
                        Future.microtask(() => _deleteMessage(message));
                      } else {
                        Future.microtask(() => _showMessageInfo(message));
                      }
                    },
                    onMore: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      Future.microtask(
                        () => _openMoreActions(message, sentByCurrentUser),
                      );
                    },
                  );
                },
              ),
              chatBackgroundConfig: ChatBackgroundConfiguration(
                backgroundColor: AppColors.bg,
                padding: EdgeInsets.only(bottom: context.responsiveSize(18)),
                messageTimeTextStyle: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: context.responsiveFontSize(11),
                ),
                messageTimeIconColor: AppColors.mint,
                defaultGroupSeparatorConfig: DefaultGroupSeparatorConfiguration(
                  textStyle: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: context.responsiveFontSize(12),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              chatBubbleConfig: ChatBubbleConfiguration(
                outgoingChatBubbleConfig: ChatBubble(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(context.responsiveSize(20)),
                    topRight: Radius.circular(context.responsiveSize(20)),
                    bottomLeft: Radius.circular(context.responsiveSize(20)),
                    bottomRight: Radius.circular(context.responsiveSize(6)),
                  ),
                  textStyle: TextStyle(
                    color: AppColors.onMint,
                    fontSize: context.responsiveFontSize(15),
                    fontWeight: FontWeight.w500,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: context.responsiveSize(14),
                    vertical: context.responsiveSize(10),
                  ),
                  receiptsWidgetConfig: ReceiptsWidgetConfig(
                    showReceiptsIn: ShowReceiptsIn.all,
                    receiptsBuilder: _buildReceiptIcon,
                    lastSeenAgoBuilder: (message, _) {
                      return ValueListenableBuilder<int>(
                        valueListenable: _seenTickNotifier,
                        builder: (context, _, __) {
                          final seenAt = _seenTimes[message.id];
                          return Padding(
                            padding: EdgeInsets.only(top: context.responsiveSize(3), right: context.responsiveSize(6)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formatSeenAgo(seenAt),
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: context.responsiveFontSize(11),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                inComingChatBubbleConfig: ChatBubble(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(context.responsiveSize(20)),
                    topRight: Radius.circular(context.responsiveSize(20)),
                    bottomRight: Radius.circular(context.responsiveSize(20)),
                    bottomLeft: Radius.circular(context.responsiveSize(6)),
                  ),
                  textStyle: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: context.responsiveFontSize(15),
                  ),
                  senderNameTextStyle: TextStyle(
                    color: AppColors.iris,
                    fontSize: context.responsiveFontSize(11),
                    fontWeight: FontWeight.w600,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: context.responsiveSize(14),
                    vertical: context.responsiveSize(10),
                  ),
                ),
              ),
              chatViewStateConfig: ChatViewStateConfiguration(
                loadingWidgetConfig: const ChatViewStateWidgetConfiguration(
                  loadingIndicatorColor: AppColors.mint,
                ),
                noMessageWidgetConfig: ChatViewStateWidgetConfiguration(
                  title: "No messages yet. Say hi!",
                  titleTextStyle: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: context.responsiveFontSize(16),
                    fontWeight: FontWeight.w600,
                  ),
                  showDefaultReloadButton: false,
                ),
                errorWidgetConfig: ChatViewStateWidgetConfiguration(
                  title: "Couldn't load messages",
                  titleTextStyle: TextStyle(
                    color: AppColors.coral,
                    fontSize: context.responsiveFontSize(16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              sendMessageConfig: SendMessageConfiguration(
                allowRecordingVoice: false,
                enableCameraImagePicker: true,
                enableGalleryImagePicker: true,
                textFieldBackgroundColor: AppColors.surfaceAlt,
                defaultSendButtonColor: AppColors.mint,
                replyDialogColor: AppColors.surface,
                replyTitleColor: AppColors.mint,
                replyMessageColor: AppColors.textSecondary,
                closeIconColor: AppColors.textSecondary,
                imagePickerIconsConfig: const ImagePickerIconsConfiguration(
                  cameraIconColor: AppColors.cyan,
                  galleryIconColor: AppColors.iris,
                ),
                textFieldConfig: TextFieldConfiguration(
                  hintText: 'Write a message...',
                  hintStyle: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: context.responsiveFontSize(14),
                  ),
                  textStyle: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: context.responsiveFontSize(15),
                  ),
                  borderRadius: BorderRadius.circular(context.responsiveSize(24)),
                ),
                imagePickerConfiguration: const ImagePickerConfiguration(
                  maxWidth: 800,
                  maxHeight: 800,
                  imageQuality: 55,
                ),
              ),
              messageConfig: MessageConfiguration(
                customMessageBuilder: _buildCallBubble,
                imageMessageConfig: ImageMessageConfiguration(
                  hideShareIcon: true,
                  borderRadius: BorderRadius.circular(context.responsiveSize(18)),
                  onTap: (message) {
                    final src = message.message;
                    Widget? viewer;
                    if (src.startsWith('http://') ||
                        src.startsWith('https://')) {
                      viewer = Image.network(src);
                    } else if (src.startsWith('data:image')) {
                      final comma = src.indexOf(',');
                      if (comma != -1) {
                        viewer = Image.memory(
                          base64Decode(src.substring(comma + 1)),
                        );
                      }
                    } else {
                      final file = File(src);
                      if (file.existsSync()) {
                        viewer = Image.file(file);
                      }
                    }

                    if (viewer == null) return;
                    Get.dialog(
                      Dialog(
                        backgroundColor: AppColors.surface,
                        insetPadding: EdgeInsets.all(context.responsiveSize(16)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                          child: InteractiveViewer(child: viewer),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
