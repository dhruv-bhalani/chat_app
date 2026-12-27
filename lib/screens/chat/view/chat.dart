import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chat_app/helper/link_helper.dart';
import 'package:chat_app/helper/media_helper.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/screens/chat/widgets/chat_action_sheet.dart';
import 'package:chat_app/screens/chat/widgets/chat_extras_sheets.dart';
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
  String _wallpaperId = 'obsidian';
  String? _wallpaperImage;
  Color? _wallpaperSeedColor;
  String? _extractedForWallpaper;
  bool _hasWallpaperOverride = false;
  int _disappearAfterHours = 0;

  ChatScreenPalette _activePalette(BuildContext context) =>
      ChatScreenPalette.resolve(
        context,
        wallpaperId: _wallpaperId,
        customSeed: _wallpaperImage != null ? _wallpaperSeedColor : null,
      );

  Future<void> _syncWallpaperSeedColor(String? base64Image) async {
    if (base64Image == null || base64Image.trim().isEmpty) {
      if (_wallpaperSeedColor != null || _extractedForWallpaper != null) {
        _extractedForWallpaper = null;
        if (mounted) {
          setState(() => _wallpaperSeedColor = null);
        } else {
          _wallpaperSeedColor = null;
        }
      }
      return;
    }
    if (_extractedForWallpaper == base64Image) return;
    _extractedForWallpaper = base64Image;
    final extracted = await ChatScreenPalette.extractDominantColor(base64Image);
    if (!mounted || _extractedForWallpaper != base64Image) return;
    if (extracted != _wallpaperSeedColor) {
      setState(() => _wallpaperSeedColor = extracted);
    }
  }

  String get _wallpaperChatKey =>
      'dm_${FireStoreService.service.createDocId(sender: _currentUserId, receiver: _receiverId)}';
  bool _isPeerOnline = false;
  DateTime? _peerLastSeen;
  bool _isPeerTyping = false;
  bool _isSearching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  Timer? _typingIdleTimer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _presenceSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _roomMetaSubscription;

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
      final prefs = ShrHelper();
      _readReceiptsEnabled = await prefs.getReadReceiptsEnabled();
      _hasWallpaperOverride =
          await prefs.hasChatWallpaperOverride(_wallpaperChatKey);
      _wallpaperId = await prefs.getChatWallpaperId(chatKey: _wallpaperChatKey);
      _wallpaperImage =
          await prefs.getChatWallpaperImage(chatKey: _wallpaperChatKey);
      if (!_hasWallpaperOverride) {
        final remoteWp = await FireStoreService.service.fetchDefaultWallpaper();
        if (remoteWp != null) {
          final rId = remoteWp['wallpaperId']?.toString().trim() ?? '';
          final rImg = remoteWp['customImage']?.toString();
          if (rId.isNotEmpty) {
            _wallpaperId = rId;
            await prefs.setChatWallpaperId(rId);
          }
          _wallpaperImage = (rImg != null && rImg.isNotEmpty) ? rImg : null;
          await prefs.setChatWallpaperImage(_wallpaperImage);
        }
      }
      unawaited(_syncWallpaperSeedColor(_wallpaperImage));
      if (mounted) setState(() {});
    } catch (_) {
      _readReceiptsEnabled = true;
    }
    if (!mounted) return;
    _listenToPresenceAndRoom();
    _listenToChats();
  }

  void _listenToPresenceAndRoom() {
    _presenceSubscription =
        FireStoreService.service.streamUserPresence(_receiverId).listen((doc) {
      final data = doc.data();
      if (!mounted || data == null) return;
      final online = data['isOnline'] == true;
      final ls = data['lastSeen'] is Timestamp
          ? (data['lastSeen'] as Timestamp).toDate()
          : null;
      if (online != _isPeerOnline || ls != _peerLastSeen) {
        setState(() {
          _isPeerOnline = online;
          _peerLastSeen = ls;
        });
      }
    });

    _roomMetaSubscription =
        FireStoreService.service.streamRoomMetadata(_receiverId).listen((doc) {
      final data = doc.data();
      if (!mounted || data == null) return;
      final typingMap = data['typing'];
      final peerTyping = typingMap is Map && typingMap[_receiverId] == true;
      final timerHours = data['disappearAfterHours'] is int
          ? data['disappearAfterHours'] as int
          : int.tryParse(data['disappearAfterHours']?.toString() ?? '') ?? 0;

      // Sync permanent Firestore room wallpaper live (survives uninstall/reinstall).
      final wpMap = data['wallpaper'];
      String? nextWpId;
      String? nextWpImg;
      bool nextOverride = false;
      if (wpMap is Map) {
        final rawId = wpMap['wallpaperId']?.toString().trim() ?? '';
        final rawImg = wpMap['customImage']?.toString();
        if (rawId.isNotEmpty || (rawImg != null && rawImg.isNotEmpty)) {
          nextOverride = true;
          nextWpId = rawId.isNotEmpty ? rawId : _wallpaperId;
          nextWpImg = (rawImg != null && rawImg.isNotEmpty) ? rawImg : null;
        }
      }

      final wpChanged = nextOverride &&
          (nextWpId != _wallpaperId ||
              nextWpImg != _wallpaperImage ||
              nextOverride != _hasWallpaperOverride);

      if (peerTyping != _isPeerTyping ||
          timerHours != _disappearAfterHours ||
          wpChanged) {
        setState(() {
          _isPeerTyping = peerTyping;
          _disappearAfterHours = timerHours;
          if (nextOverride) {
            _hasWallpaperOverride = true;
            _wallpaperId = nextWpId!;
            _wallpaperImage = nextWpImg;
          }
        });
        if (wpChanged && nextWpId != null) {
          final prefs = ShrHelper();
          prefs.setChatWallpaperId(nextWpId, chatKey: _wallpaperChatKey);
          prefs.setChatWallpaperImage(nextWpImg, chatKey: _wallpaperChatKey);
          unawaited(_syncWallpaperSeedColor(nextWpImg));
        }
      }
    }, onError: (Object e) {
      debugPrint('roomMeta stream error: $e');
    });
  }

  String _formatPresenceStatus() {
    if (_isPeerTyping) return 'typing...';
    if (_isPeerOnline) return 'Online';
    if (_peerLastSeen != null) {
      final diff = DateTime.now().difference(_peerLastSeen!);
      if (diff.inMinutes < 1) return 'Last seen just now';
      if (diff.inMinutes < 60) return 'Last seen ${diff.inMinutes}m ago';
      if (diff.inHours < 24) return 'Last seen ${diff.inHours}h ago';
      return 'Last seen ${diff.inDays}d ago';
    }
    return 'Tap for contact info';
  }

  void _onLocalTyping(String value) {
    final active = value.trim().isNotEmpty;
    FireStoreService.service.setTypingStatus(
      otherUserId: _receiverId,
      isTyping: active,
    );
    _typingIdleTimer?.cancel();
    if (active) {
      _typingIdleTimer = Timer(const Duration(seconds: 3), () {
        FireStoreService.service.setTypingStatus(
          otherUserId: _receiverId,
          isTyping: false,
        );
      });
    }
  }

  Future<void> _openWallpaperPicker() async {
    final peerName = _receiver.name.isNotEmpty ? _receiver.name : 'This Chat';
    final picked = await showModalBottomSheet<ChatWallpaperSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ChatWallpaperPickerSheet(
        selectedId: _wallpaperId,
        customImageBase64: _wallpaperImage,
        title: 'Wallpaper • $peerName',
        hasPerChatOverride: _hasWallpaperOverride,
      ),
    );
    if (picked == null) return;
    final prefs = ShrHelper();
    if (picked.resetToDefault) {
      await prefs.clearChatWallpaperOverride(_wallpaperChatKey);
      final defId = await prefs.getChatWallpaperId();
      final defImg = await prefs.getChatWallpaperImage();
      await FireStoreService.service.saveRoomWallpaper(
        otherUserId: _receiverId,
        wallpaperId: defId,
        resetToDefault: true,
      );
      if (mounted) {
        setState(() {
          _hasWallpaperOverride = false;
          _wallpaperId = defId;
          _wallpaperImage = defImg;
        });
      }
      unawaited(_syncWallpaperSeedColor(defImg));
      return;
    }
    await prefs.setChatWallpaperId(
      picked.wallpaperId,
      chatKey: _wallpaperChatKey,
    );
    await prefs.setChatWallpaperImage(
      picked.customImageBase64,
      chatKey: _wallpaperChatKey,
    );
    await FireStoreService.service.saveRoomWallpaper(
      otherUserId: _receiverId,
      wallpaperId: picked.wallpaperId,
      customImageBase64: picked.customImageBase64,
      wallpaperName: ChatWallpaper.byId(picked.wallpaperId).name,
    );
    if (mounted) {
      setState(() {
        _hasWallpaperOverride = true;
        _wallpaperId = picked.wallpaperId;
        _wallpaperImage = picked.customImageBase64;
      });
    }
    unawaited(_syncWallpaperSeedColor(picked.customImageBase64));
  }

  Future<void> _openDisappearingSheet() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (_) => DisappearingMessagesSheet(
        currentHours: _disappearAfterHours,
      ),
    );
    if (picked == null) return;
    await FireStoreService.service.setDisappearingTimer(
      otherUserId: _receiverId,
      hours: picked,
    );
    if (!mounted) return;
    final label = switch (picked) {
      24 => '24 hours',
      168 => '7 days',
      _ => 'Off',
    };
    Get.snackbar('Disappearing Messages', 'Timer set to $label');
  }

  void _openSharedMediaSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => SharedMediaLinksSheet(
        title: _receiver.name.isNotEmpty ? _receiver.name : 'Chat',
        messages: _rawChats.values.toList(),
      ),
    );
  }

  Future<void> _toggleStar(Message message) async {
    final raw = _rawChats[message.id];
    if (raw == null) return;
    final next = !raw.isStarred;
    try {
      await FireStoreService.service.toggleStarChat(
        sender: _currentUserId,
        receiver: _receiverId,
        id: message.id,
        isStarred: next,
        msg: raw.msg,
        type: raw.type,
        time: raw.time,
        peerId: _receiverId,
        peerName: _receiver.name.isNotEmpty ? _receiver.name : _receiverId,
      );
      Get.snackbar(
        next ? 'Starred' : 'Unstarred',
        next ? 'Saved to Starred Messages' : 'Removed from Starred Messages',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar('Error', 'Could not update star: $e');
    }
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
    // Text, call, and system bubbles render ticks cleanly INSIDE the bubble
    // (WhatsApp style: "ok  11:21 am ✓✓"). Return empty here to avoid duplicate ticks.
    return const SizedBox.shrink();
  }

  String _formatInlineTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'pm' : 'am';
    return '$hour:$min $period';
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

        final now = DateTime.now();
        for (final doc in snapshot.docs) {
          final chat = ChatModal.fromMap(data: doc.data());
          if (chat.expiresAt != null &&
              chat.expiresAt!.toDate().isBefore(now)) {
            continue;
          }
          nextRawChats[doc.id] = chat;

          final isSeen = chat.status == 'seen';
          final messageStatus =
              isSeen ? MessageStatus.read : MessageStatus.delivered;

          if (isSeen && chat.seenAt != null) {
            _seenTimes[doc.id] = chat.seenAt!.toDate();
          }

          if (chat.sender == _receiverId &&
              chat.type != 'system' &&
              !isSeen &&
              !_markingSeenIds.contains(doc.id)) {
            toMarkSeen.add(doc.id);
            _markingSeenIds.add(doc.id);
          }

          final isSystem = chat.type == 'system';
          final isCall = chat.type == 'call';
          final isImage = !isCall &&
              !isSystem &&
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

          final msgType = isImage ? MessageType.image : MessageType.custom;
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

        if (messages.isNotEmpty &&
            _chatViewState == ChatViewState.hasMessages) {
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
    final isText = raw != null
        ? raw.type == 'text'
        : (message.messageType.isText || message.messageType.isCustom);
    final isPinned = raw?.isPinned ?? false;
    final isStarred = raw?.isStarred ?? false;
    final preview = isText ? message.message : 'Photo';

    final action = await showModalBottomSheet<ChatMessageAction>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ChatActionsBottomSheet(
        previewText: preview,
        isMine: sentByCurrentUser,
        isText: isText,
        isPinned: isPinned,
        isStarred: isStarred,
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
      case ChatMessageAction.starToggle:
        await _toggleStar(message);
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
    if (raw == null &&
        isImage &&
        !payloadMsg.startsWith('data:image') &&
        !payloadMsg.startsWith('http')) {
      final file = File(payloadMsg);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final isPng = bytes.length > 3 &&
            bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47;
        payloadMsg =
            'data:image/${isPng ? 'png' : 'jpeg'};base64,${base64Encode(bytes)}';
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

      final expiresAt = _disappearAfterHours > 0
          ? Timestamp.fromDate(
              DateTime.now().add(Duration(hours: _disappearAfterHours)),
            )
          : null;

      await FireStoreService.service.sentChat(
        chatModal: ChatModal(
          msg: payload,
          sender: _currentUserId,
          receiver: _receiverId,
          time: Timestamp.now(),
          status: 'unseen',
          type: type,
          expiresAt: expiresAt,
          replyMessage: replyPayload,
        ),
      );
      _typingIdleTimer?.cancel();
      FireStoreService.service.setTypingStatus(
        otherUserId: _receiverId,
        isTyping: false,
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
    final palette = _activePalette(context);
    final rawChat = _rawChats[message.id];
    if (rawChat?.type == 'system') {
      return Padding(
        padding: EdgeInsets.symmetric(
          vertical: context.responsiveSize(6),
          horizontal: context.responsiveSize(16),
        ),
        child: Center(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.responsiveSize(12),
              vertical: context.responsiveSize(6),
            ),
            decoration: BoxDecoration(
              color: palette.appBarBg.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(context.responsiveSize(14)),
              border: Border.all(
                color: palette.secondaryAccent.withValues(alpha: 0.40),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wallpaper_rounded,
                  size: context.responsiveSize(13),
                  color: palette.secondaryAccent,
                ),
                SizedBox(width: context.responsiveSize(6)),
                Flexible(
                  child: Text(
                    message.message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(11.5),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (rawChat != null && rawChat.type != 'call') {
      final isMine = rawChat.sender == _currentUserId;
      final isSeen = rawChat.status == 'seen';
      final bubbleBg = isMine ? palette.outgoingBubble : palette.incomingBubble;
      final textColor = isMine ? palette.outgoingText : palette.incomingText;
      final metaColor = isMine ? palette.outgoingMeta : palette.incomingMeta;
      final tickColor = isSeen ? palette.seenTick : palette.outgoingMeta;
      final maxW = MediaQuery.sizeOf(context).width * 0.76;

      return Container(
        constraints: BoxConstraints(maxWidth: maxW),
        margin: EdgeInsets.only(
          left: isMine ? 0 : context.responsiveSize(6),
          right: isMine ? context.responsiveSize(8) : 0,
          bottom: context.responsiveSize(4),
        ),
        padding: EdgeInsets.fromLTRB(
          context.responsiveSize(12),
          context.responsiveSize(7),
          context.responsiveSize(10),
          context.responsiveSize(6),
        ),
        decoration: BoxDecoration(
          color: bubbleBg,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(context.responsiveSize(16)),
            topRight: Radius.circular(context.responsiveSize(16)),
            bottomLeft:
                Radius.circular(context.responsiveSize(isMine ? 16 : 4)),
            bottomRight:
                Radius.circular(context.responsiveSize(isMine ? 4 : 16)),
          ),
          border: isMine
              ? null
              : Border.all(
                  color: palette.incomingBorder.withValues(alpha: 0.75),
                ),
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: context.responsiveSize(8),
          runSpacing: context.responsiveSize(2),
          children: [
            buildLinkifiedText(
              text: message.message,
              context: context,
              linkColor: isMine ? palette.secondaryAccent : palette.accent,
              style: TextStyle(
                color: textColor,
                fontSize: context.responsiveFontSize(15),
                fontWeight: FontWeight.w500,
                height: 1.32,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: context.responsiveSize(1)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (rawChat.isPinned) ...[
                    Icon(
                      Icons.push_pin_rounded,
                      size: context.responsiveSize(11),
                      color: metaColor,
                    ),
                    SizedBox(width: context.responsiveSize(3)),
                  ],
                  if (rawChat.isStarred) ...[
                    Icon(
                      Icons.star_rounded,
                      size: context.responsiveSize(12),
                      color: palette.secondaryAccent,
                    ),
                    SizedBox(width: context.responsiveSize(3)),
                  ],
                  if (rawChat.isEdited) ...[
                    Text(
                      'edited ',
                      style: TextStyle(
                        color: metaColor,
                        fontSize: context.responsiveFontSize(10),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  Text(
                    _formatInlineTime(rawChat.time.toDate()),
                    style: TextStyle(
                      color: metaColor,
                      fontSize: context.responsiveFontSize(10.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (isMine) ...[
                    SizedBox(width: context.responsiveSize(3.5)),
                    Icon(
                      isSeen ? Icons.done_all_rounded : Icons.done_rounded,
                      size: context.responsiveSize(15.5),
                      color: tickColor,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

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
      accent = palette.accent;
    } else if (status == 'accepted') {
      title = isVideo ? 'Video call' : 'Voice call';
      subtitle = 'Ongoing...';
      icon = isVideo ? Icons.videocam_rounded : Icons.call_rounded;
      accent = palette.accent;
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
      subtitle =
          durationSec > 0 ? '$dir • ${_formatCallDuration(durationSec)}' : dir;
      icon = isOutgoing ? Icons.call_made_rounded : Icons.call_received_rounded;
      accent = isOutgoing ? palette.secondaryAccent : palette.accent;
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
          color: palette.incomingBubble.withValues(alpha: isDark ? 0.96 : 1),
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
                          : palette.incomingText,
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
                      color: palette.incomingMeta,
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
                color: palette.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.responsiveSize(10)),
              ),
              child: Icon(
                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                color: palette.accent,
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
    _typingIdleTimer?.cancel();
    FireStoreService.service.setTypingStatus(
      otherUserId: _receiverId,
      isTyping: false,
    );
    _presenceSubscription?.cancel();
    _roomMetaSubscription?.cancel();
    _searchController.dispose();
    _seenAgoTimer?.cancel();
    _seenTickNotifier.dispose();
    _chatSubscription?.cancel();
    // ChatController.dispose() already disposes the attached _scrollController.
    _chatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _activePalette(context);
    final statusText = _formatPresenceStatus();
    final statusColor = _isPeerTyping
        ? palette.secondaryAccent
        : (_isPeerOnline ? palette.accent : AppColors.textMutedOf(context));

    final searchMatches = _searchQuery.trim().isEmpty
        ? <MapEntry<String, ChatModal>>[]
        : _rawChats.entries
            .where((e) =>
                e.value.type == 'text' &&
                e.value.msg
                    .toLowerCase()
                    .contains(_searchQuery.trim().toLowerCase()))
            .toList()
            .reversed
            .toList();

    return Scaffold(
      backgroundColor: palette.composerBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          decoration: BoxDecoration(
            color: palette.appBarBg,
            border: Border(
              bottom: BorderSide(color: palette.appBarBorder),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(10),
                  vertical: context.responsiveSize(8)),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: palette.actionButtonBg,
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(14)),
                      border: Border.all(color: palette.appBarBorder),
                    ),
                    child: IconButton(
                      onPressed: () => Get.back(),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: context.responsiveSize(18),
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: InkWell(
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(14)),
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
                                      color: AppColors.textPrimaryOf(context),
                                      fontSize: context.responsiveFontSize(16),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: context.responsiveSize(2)),
                                  Text(
                                    statusText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: context.responsiveFontSize(11),
                                      fontWeight: _isPeerTyping || _isPeerOnline
                                          ? FontWeight.w700
                                          : FontWeight.w500,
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
                      color: palette.actionButtonBg,
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(12)),
                      border: Border.all(color: palette.appBarBorder),
                    ),
                    child: IconButton(
                      onPressed: () => _startCall(isVideo: false),
                      icon: Icon(
                        Icons.call_rounded,
                        size: context.responsiveSize(20),
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(6)),
                  Container(
                    decoration: BoxDecoration(
                      color: palette.actionButtonBg,
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(12)),
                      border: Border.all(color: palette.appBarBorder),
                    ),
                    child: IconButton(
                      onPressed: () => _startCall(isVideo: true),
                      icon: Icon(
                        Icons.videocam_rounded,
                        size: context.responsiveSize(22),
                        color: palette.accent,
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(4)),
                  PopupMenuButton<String>(
                    color: palette.appBarBg,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.textPrimaryOf(context),
                      size: context.responsiveSize(22),
                    ),
                    onSelected: (val) {
                      switch (val) {
                        case 'search':
                          setState(() {
                            _isSearching = !_isSearching;
                            if (!_isSearching) {
                              _searchQuery = '';
                              _searchController.clear();
                            }
                          });
                        case 'media':
                          _openSharedMediaSheet();
                        case 'disappear':
                          _openDisappearingSheet();
                        case 'wallpaper':
                          _openWallpaperPicker();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'search',
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Search messages'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'media',
                        child: Row(
                          children: [
                            Icon(Icons.collections_outlined, size: 19),
                            SizedBox(width: 10),
                            Text('Media & Links'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'disappear',
                        child: Row(
                          children: [
                            Icon(
                              Icons.timelapse_rounded,
                              size: 19,
                              color: AppColors.goldOf(context),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _disappearAfterHours > 0
                                  ? 'Disappearing (${_disappearAfterHours == 24 ? "24h" : "7d"})'
                                  : 'Disappearing messages',
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'wallpaper',
                        child: Row(
                          children: [
                            Icon(Icons.wallpaper_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Chat wallpaper'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ChatWallpaperBackground(
        wallpaperId: _wallpaperId,
        customImageBase64: _wallpaperImage,
        child: Column(
          children: [
            if (_isSearching)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(12),
                  vertical: context.responsiveSize(8),
                ),
                decoration: BoxDecoration(
                  color: palette.appBarBg,
                  border: Border(
                    bottom: BorderSide(color: palette.appBarBorder),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _searchController,
                      autofocus: true,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: TextStyle(color: AppColors.textPrimaryOf(context)),
                      decoration: InputDecoration(
                        hintText: 'Search in chat...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() {
                            _isSearching = false;
                            _searchQuery = '';
                            _searchController.clear();
                          }),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: context.responsiveSize(12),
                          vertical: context.responsiveSize(10),
                        ),
                      ),
                    ),
                    if (_searchQuery.trim().isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: context.responsiveSize(170),
                        ),
                        child: searchMatches.isEmpty
                            ? Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: context.responsiveSize(12),
                                ),
                                child: Text(
                                  'No matching messages',
                                  style: TextStyle(
                                    color: AppColors.textMutedOf(context),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: searchMatches.length,
                                itemBuilder: (_, i) {
                                  final entry = searchMatches[i];
                                  return ListTile(
                                    dense: true,
                                    leading: Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: context.responsiveSize(16),
                                      color: palette.secondaryAccent,
                                    ),
                                    title: Text(
                                      entry.value.msg,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryOf(context),
                                        fontSize:
                                            context.responsiveFontSize(13),
                                      ),
                                    ),
                                    onTap: () {
                                      setState(() => _isSearching = false);
                                      _scrollToMessage(entry.key);
                                    },
                                  );
                                },
                              ),
                      ),
                  ],
                ),
              ),
            if (_disappearAfterHours > 0)
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(14),
                  vertical: context.responsiveSize(6),
                ),
                color: palette.secondaryAccent.withValues(alpha: 0.14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.timelapse_rounded,
                      size: context.responsiveSize(14),
                      color: palette.secondaryAccent,
                    ),
                    SizedBox(width: context.responsiveSize(6)),
                    Text(
                      'Disappearing messages on (${_disappearAfterHours == 24 ? "24 hours" : "7 days"})',
                      style: TextStyle(
                        color: palette.secondaryAccent,
                        fontSize: context.responsiveFontSize(11.5),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            if (_pinnedDocId != null && _pinnedPreview != null)
              PinnedMessageBanner(
                preview: _pinnedPreview!,
                accentColor: palette.accent,
                backgroundColor: palette.appBarBg,
                borderColor: palette.appBarBorder,
                onTap: () => _scrollToMessage(_pinnedDocId!),
                onUnpin: () => _togglePin(_pinnedDocId!),
              ),
            if (_pendingReply != null && _pendingReplyPreview != null)
              Container(
                padding: EdgeInsets.symmetric(
                    horizontal: context.responsiveSize(14),
                    vertical: context.responsiveSize(8)),
                decoration: BoxDecoration(
                  color: palette.composerBg,
                  border: Border(
                    bottom: BorderSide(color: palette.appBarBorder),
                    left: BorderSide(
                        color: palette.accent,
                        width: context.responsiveSize(3)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.reply_rounded,
                      size: context.responsiveSize(17),
                      color: palette.accent,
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
                              color: palette.accent,
                              fontSize: context.responsiveFontSize(11),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _pendingReplyPreview!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(context),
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
                        color: AppColors.textMutedOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            if (_isSendingImage)
              LinearProgressIndicator(
                color: palette.accent,
                backgroundColor: palette.inputBg,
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
                  backgroundColor:
                      palette.incomingBubble.withValues(alpha: 0.78),
                  verticalBarColor: palette.accent,
                  textStyle: TextStyle(
                    color: palette.incomingMeta,
                    fontSize: context.responsiveFontSize(13),
                  ),
                  replyTitleTextStyle: TextStyle(
                    color: palette.accent,
                    fontSize: context.responsiveFontSize(11),
                    fontWeight: FontWeight.w700,
                  ),
                  repliedMsgAutoScrollConfig: RepliedMsgAutoScrollConfig(
                    enableHighlightRepliedMsg: true,
                    enableScrollToRepliedMsg: true,
                    highlightColor: palette.secondaryAccent,
                  ),
                ),
                replyPopupConfig: ReplyPopupConfiguration(
                  backgroundColor: palette.appBarBg,
                  topBorderColor: palette.appBarBorder,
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
                  backgroundColor: const Color(0x00000000),
                  padding: EdgeInsets.only(bottom: context.responsiveSize(18)),
                  messageTimeTextStyle: TextStyle(
                    color: AppColors.textMutedOf(context),
                    fontSize: context.responsiveFontSize(11),
                  ),
                  messageTimeIconColor: palette.accent,
                  defaultGroupSeparatorConfig:
                      DefaultGroupSeparatorConfiguration(
                    textStyle: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(12),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                chatBubbleConfig: ChatBubbleConfiguration(
                  outgoingChatBubbleConfig: ChatBubble(
                    color: palette.outgoingBubble,
                    margin: EdgeInsets.only(
                      left: context.responsiveSize(6),
                      right: context.responsiveSize(2),
                      bottom: context.responsiveSize(2),
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(context.responsiveSize(20)),
                      topRight: Radius.circular(context.responsiveSize(20)),
                      bottomLeft: Radius.circular(context.responsiveSize(20)),
                      bottomRight: Radius.circular(context.responsiveSize(6)),
                    ),
                    textStyle: TextStyle(
                      color: palette.outgoingText,
                      fontSize: context.responsiveFontSize(15),
                      fontWeight: FontWeight.w500,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.responsiveSize(14),
                      vertical: context.responsiveSize(10),
                    ),
                    linkPreviewConfig: LinkPreviewConfiguration(
                      backgroundColor: palette.appBarBg,
                      borderRadius: context.responsiveSize(14),
                      errorBody: 'Tap to open link in browser',
                      titleStyle: TextStyle(
                        color: palette.outgoingText,
                        fontSize: context.responsiveFontSize(13.5),
                        fontWeight: FontWeight.w700,
                      ),
                      bodyStyle: TextStyle(
                        color: palette.outgoingMeta,
                        fontSize: context.responsiveFontSize(12),
                      ),
                      linkStyle: TextStyle(
                        color: palette.secondaryAccent,
                        fontSize: context.responsiveFontSize(14.5),
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: palette.secondaryAccent,
                      ),
                      loadingColor: palette.secondaryAccent,
                      onUrlDetect: (url) => openChatLink(url, context: context),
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
                              padding: EdgeInsets.only(
                                top: context.responsiveSize(2),
                                right: context.responsiveSize(4),
                              ),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.responsiveSize(6),
                                  vertical: context.responsiveSize(1.5),
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      palette.appBarBg.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(
                                    context.responsiveSize(8),
                                  ),
                                ),
                                child: Text(
                                  _formatSeenAgo(seenAt),
                                  style: TextStyle(
                                    color: palette.secondaryAccent,
                                    fontSize: context.responsiveFontSize(10),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  inComingChatBubbleConfig: ChatBubble(
                    color: palette.incomingBubble,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(context.responsiveSize(20)),
                      topRight: Radius.circular(context.responsiveSize(20)),
                      bottomRight: Radius.circular(context.responsiveSize(20)),
                      bottomLeft: Radius.circular(context.responsiveSize(6)),
                    ),
                    textStyle: TextStyle(
                      color: palette.incomingText,
                      fontSize: context.responsiveFontSize(15),
                    ),
                    senderNameTextStyle: TextStyle(
                      color: palette.accent,
                      fontSize: context.responsiveFontSize(11),
                      fontWeight: FontWeight.w600,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.responsiveSize(14),
                      vertical: context.responsiveSize(10),
                    ),
                    linkPreviewConfig: LinkPreviewConfiguration(
                      backgroundColor: palette.appBarBg,
                      borderRadius: context.responsiveSize(14),
                      errorBody: 'Tap to open link in browser',
                      titleStyle: TextStyle(
                        color: palette.incomingText,
                        fontSize: context.responsiveFontSize(13.5),
                        fontWeight: FontWeight.w700,
                      ),
                      bodyStyle: TextStyle(
                        color: palette.incomingMeta,
                        fontSize: context.responsiveFontSize(12),
                      ),
                      linkStyle: TextStyle(
                        color: palette.accent,
                        fontSize: context.responsiveFontSize(14.5),
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: palette.accent,
                      ),
                      loadingColor: palette.accent,
                      onUrlDetect: (url) => openChatLink(url, context: context),
                    ),
                  ),
                ),
                chatViewStateConfig: ChatViewStateConfiguration(
                  loadingWidgetConfig: ChatViewStateWidgetConfiguration(
                    loadingIndicatorColor: palette.accent,
                  ),
                  noMessageWidgetConfig: ChatViewStateWidgetConfiguration(
                    title: "No messages yet. Say hi!",
                    titleTextStyle: TextStyle(
                      color: AppColors.textSecondaryOf(context),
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
                  textFieldBackgroundColor: palette.inputBg,
                  defaultSendButtonColor: palette.accent,
                  replyDialogColor: palette.composerBg,
                  replyTitleColor: palette.accent,
                  replyMessageColor: palette.incomingMeta,
                  closeIconColor: palette.incomingMeta,
                  imagePickerIconsConfig: ImagePickerIconsConfiguration(
                    cameraIconColor: palette.secondaryAccent,
                    galleryIconColor: palette.accent,
                  ),
                  textFieldConfig: TextFieldConfiguration(
                    hintText: 'Write a message...',
                    onMessageTyping: (status) => _onLocalTyping(
                        status == TypeWriterStatus.typing ? 'x' : ''),
                    hintStyle: TextStyle(
                      color: palette.incomingMeta,
                      fontSize: context.responsiveFontSize(14),
                    ),
                    textStyle: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontSize: context.responsiveFontSize(15),
                    ),
                    borderRadius:
                        BorderRadius.circular(context.responsiveSize(24)),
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
                    borderRadius:
                        BorderRadius.circular(context.responsiveSize(18)),
                    onTap: (message) {
                      final raw = _rawChats[message.id];
                      final title = raw?.sender == _currentUserId
                          ? 'You'
                          : (_receiver.name.isNotEmpty
                              ? _receiver.name
                              : 'Photo');
                      openChatImageViewer(
                        context: context,
                        imageSource: message.message,
                        title: title,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
