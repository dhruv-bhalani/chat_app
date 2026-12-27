import 'dart:async';
import 'dart:convert';

import 'package:chat_app/helper/link_helper.dart';
import 'package:chat_app/helper/media_helper.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/chat/widgets/chat_action_sheet.dart';
import 'package:chat_app/screens/chat/widgets/chat_extras_sheets.dart';
import 'package:chat_app/screens/group/view/group_call_screen.dart';
import 'package:chat_app/screens/group/view/group_info_screen.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:chat_app/helper/context_extensions.dart';

class GroupChatScreen extends StatefulWidget {
  final GroupModel group;

  const GroupChatScreen({super.key, required this.group});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final Set<String> _markingSeen = {};

  late GroupModel _group;
  late String _currentUserId;
  late String _currentUserName;

  bool _isSendingImage = false;
  bool _readReceiptsEnabled = true;
  bool _enterToSendEnabled = false;
  double _messageFontSize = 15;
  String _wallpaperId = 'obsidian';
  String? _wallpaperImage;
  Color? _wallpaperSeedColor;
  String? _extractedForWallpaper;
  bool _hasWallpaperOverride = false;

  String get _wallpaperChatKey => 'group_${_group.id}';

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

  GroupMessageModel? _replyingTo;
  String? _pinnedDocId;
  String? _pinnedPreview;

  static const List<Color> _senderPalette = [
    AppColors.mint,
    AppColors.cyan,
    AppColors.iris,
    AppColors.coral,
    Color(0xFFFFB84D),
    Color(0xFF4CD964),
  ];

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    final user = AuthService.authServices.currentUser;
    _currentUserId =
        (user?.email?.isNotEmpty ?? false) ? user!.email! : (user?.uid ?? '');
    _currentUserName = FireStoreService.formatDisplayName(
      user?.displayName,
      fallbackId: _currentUserId,
    );
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final resolvedName = await FireStoreService.service.resolveUserName(
      _currentUserId,
      fallbackName: _currentUserName,
    );
    if (mounted) {
      _currentUserName = resolvedName;
    }
    final prefs = ShrHelper();
    final rr = await prefs.getReadReceiptsEnabled();
    final enter = await prefs.getEnterToSendEnabled();
    final size = await prefs.getTextSize();
    final hasOverride = await prefs.hasChatWallpaperOverride(_wallpaperChatKey);
    var wallpaperId =
        await prefs.getChatWallpaperId(chatKey: _wallpaperChatKey);
    var wallpaperImage =
        await prefs.getChatWallpaperImage(chatKey: _wallpaperChatKey);
    if (!hasOverride) {
      try {
        final remoteWp = await FireStoreService.service.fetchDefaultWallpaper();
        if (remoteWp != null) {
          final rId = remoteWp['wallpaperId']?.toString().trim() ?? '';
          final rImg = remoteWp['customImage']?.toString();
          if (rId.isNotEmpty) {
            wallpaperId = rId;
            await prefs.setChatWallpaperId(rId);
          }
          wallpaperImage = (rImg != null && rImg.isNotEmpty) ? rImg : null;
          await prefs.setChatWallpaperImage(wallpaperImage);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _readReceiptsEnabled = rr;
      _enterToSendEnabled = enter;
      _hasWallpaperOverride = hasOverride;
      _wallpaperId = wallpaperId;
      _wallpaperImage = wallpaperImage;
      _messageFontSize = switch (size) {
        'Small' => 13.5,
        'Large' => 17.5,
        _ => 15.0,
      };
    });
    unawaited(_syncWallpaperSeedColor(wallpaperImage));
  }

  Future<void> _openWallpaperPicker() async {
    final picked = await showModalBottomSheet<ChatWallpaperSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ChatWallpaperPickerSheet(
        selectedId: _wallpaperId,
        customImageBase64: _wallpaperImage,
        title: 'Wallpaper • ${_group.name}',
        hasPerChatOverride: _hasWallpaperOverride,
      ),
    );
    if (picked == null) return;
    final prefs = ShrHelper();
    if (picked.resetToDefault) {
      await prefs.clearChatWallpaperOverride(_wallpaperChatKey);
      final defId = await prefs.getChatWallpaperId();
      final defImg = await prefs.getChatWallpaperImage();
      await FireStoreService.service.saveGroupWallpaper(
        groupId: _group.id,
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
    await FireStoreService.service.saveGroupWallpaper(
      groupId: _group.id,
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

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Color _colorForSender(String sender) {
    final idx = sender.hashCode.abs() % _senderPalette.length;
    return _senderPalette[idx];
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String _formatFullTimestamp(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} ${_formatTime(dt)}';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendTextMessage() async {
    final isAdmin = _group.admins.contains(_currentUserId);
    if (_group.onlyAdminsCanSend && !isAdmin) return;

    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    final reply = _replyingTo;
    _msgController.clear();
    if (_replyingTo != null) {
      setState(() => _replyingTo = null);
    }

    final message = GroupMessageModel(
      id: '',
      msg: text,
      sender: _currentUserId,
      senderName: _currentUserName,
      type: 'text',
      time: Timestamp.now(),
      seenBy: [_currentUserId],
      replyMessage: reply == null
          ? null
          : {
              'messageId': reply.id,
              'message': reply.type == 'image' ? '📷 Photo' : reply.msg,
              'replyBy': reply.sender,
              'replyByName': reply.senderName,
              'type': reply.type,
            },
    );

    await FireStoreService.service.sendGroupMessage(
      groupId: _group.id,
      message: message,
    );
    _scrollToBottom();

    Notifications.notifications.sendToGroupMembers(
      members: _group.members,
      excludeUserId: _currentUserId,
      title: _group.name,
      body: '$_currentUserName: $text',
      data: {
        'type': 'group_chat',
        'groupId': _group.id,
      },
    );
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 900,
        maxHeight: 900,
      );
      if (picked == null) return;

      setState(() => _isSendingImage = true);
      final bytes = await picked.readAsBytes();
      final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      final message = GroupMessageModel(
        id: '',
        msg: b64,
        sender: _currentUserId,
        senderName: _currentUserName,
        type: 'image',
        time: Timestamp.now(),
        seenBy: [_currentUserId],
      );

      await FireStoreService.service.sendGroupMessage(
        groupId: _group.id,
        message: message,
      );
      _scrollToBottom();

      Notifications.notifications.sendToGroupMembers(
        members: _group.members,
        excludeUserId: _currentUserId,
        title: _group.name,
        body: '$_currentUserName: 📷 Sent a photo',
        data: {
          'type': 'group_chat',
          'groupId': _group.id,
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send photo: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSendingImage = false);
    }
  }

  Uint8List? _decodeBase64(String raw) {
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  void _openFullImage(Uint8List bytes, String senderName) {
    openChatImageViewer(
      context: context,
      bytes: bytes,
      title: senderName,
    );
  }

  Future<void> _reactToMessage(GroupMessageModel msg, String emoji) async {
    final existing = msg.reaction ?? {};
    final reactions = (existing['reactions'] is List)
        ? (existing['reactions'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final users = (existing['reactedUserIds'] is List)
        ? (existing['reactedUserIds'] as List).map((e) => e.toString()).toList()
        : <String>[];

    final idx = users.indexOf(_currentUserId);
    if (idx >= 0) {
      if (reactions[idx] == emoji) {
        reactions.removeAt(idx);
        users.removeAt(idx);
      } else {
        reactions[idx] = emoji;
      }
    } else {
      reactions.add(emoji);
      users.add(_currentUserId);
    }

    await FireStoreService.service.updateGroupReaction(
      groupId: _group.id,
      messageId: msg.id,
      reaction: {
        'reactions': reactions,
        'reactedUserIds': users,
      },
    );
  }

  Future<void> _editMessage(GroupMessageModel msg) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => EditMessageDialog(initialText: msg.msg),
    );
    if (updated != null && updated.trim().isNotEmpty && updated != msg.msg) {
      await FireStoreService.service.editGroupMessage(
        groupId: _group.id,
        messageId: msg.id,
        newMsg: updated.trim(),
      );
    }
  }

  Future<void> _deleteMessage(GroupMessageModel msg) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text(
            'This message will be removed for everyone in the group.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FireStoreService.service.deleteGroupMessage(
        groupId: _group.id,
        messageId: msg.id,
      );
    }
  }

  Future<void> _forwardMessage(GroupMessageModel msg) async {
    final preview = msg.type == 'image' ? '📷 Photo' : msg.msg;
    final targetUser = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ForwardMessageSheet(previewText: preview),
    );
    if (targetUser == null) return;

    final receiverId =
        targetUser.email.isNotEmpty ? targetUser.email : targetUser.uid;
    await FireStoreService.service.sentChat(
      chatModal: ChatModal(
        msg: msg.msg,
        sender: _currentUserId,
        receiver: receiverId,
        time: Timestamp.now(),
        status: 'unseen',
        type: msg.type,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Forwarded to ${targetUser.name.isNotEmpty ? targetUser.name : receiverId}',
        ),
      ),
    );
  }

  Future<void> _togglePin(GroupMessageModel msg) async {
    await FireStoreService.service.togglePinGroupMessage(
      groupId: _group.id,
      messageId: msg.id,
      isPinned: !msg.isPinned,
    );
  }

  void _showMessageInfo(GroupMessageModel msg) {
    final otherMembers = _group.members.where((id) => id != msg.sender).toSet();
    final seenOtherIds =
        otherMembers.where((id) => msg.seenBy.contains(id)).toList();
    final seenNames =
        seenOtherIds.map((id) => _group.memberNames[id] ?? id).toList();
    final seenByAll =
        otherMembers.isNotEmpty && seenOtherIds.length >= otherMembers.length;

    final String statusText;
    if (otherMembers.isEmpty) {
      statusText = 'Sent';
    } else if (seenByAll) {
      statusText =
          'Seen by everyone (${seenOtherIds.length}/${otherMembers.length})';
    } else if (seenOtherIds.isNotEmpty) {
      statusText =
          'Seen by ${seenOtherIds.length}/${otherMembers.length} (${seenNames.take(3).join(", ")}${seenNames.length > 3 ? "..." : ""})';
    } else {
      statusText = 'Delivered (0/${otherMembers.length} seen)';
    }

    showDialog<void>(
      context: context,
      builder: (_) => MessageInfoDialog(
        senderLabel: msg.senderName,
        typeLabel: msg.type == 'image' ? 'Image' : 'Text',
        statusLabel: statusText,
        sentAtLabel: _formatFullTimestamp(msg.time.toDate()),
        isEdited: msg.isEdited,
        isPinned: msg.isPinned,
      ),
    );
  }

  Future<void> _openMessageOptions(GroupMessageModel msg) async {
    final isMine = msg.sender == _currentUserId;
    final isAdmin = _group.admins.contains(_currentUserId);
    final canDelete = isMine || isAdmin;
    final preview = msg.type == 'image' ? '📷 Photo' : msg.msg;
    const emojis = ['❤️', '😂', '😮', '😢', '😠', '👍', '🔥'];

    final action = await showModalBottomSheet<ChatMessageAction>(
      context: context,
      backgroundColor: const Color(0x00000000),
      builder: (sheetCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: EdgeInsets.fromLTRB(context.responsiveSize(16), 0,
                context.responsiveSize(16), context.responsiveSize(10)),
            padding: EdgeInsets.symmetric(
                horizontal: context.responsiveSize(10),
                vertical: context.responsiveSize(8)),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.responsiveSize(28)),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: emojis.map((emoji) {
                return InkWell(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(20)),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _reactToMessage(msg, emoji);
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: context.responsiveSize(7),
                        vertical: context.responsiveSize(4)),
                    child: Text(emoji,
                        style: TextStyle(
                            fontSize: context.responsiveFontSize(24))),
                  ),
                );
              }).toList(),
            ),
          ),
          ChatActionsBottomSheet(
            previewText: preview,
            isMine: canDelete,
            isText: msg.type == 'text',
            isPinned: msg.isPinned,
          ),
        ],
      ),
    );

    if (action == null) return;
    switch (action) {
      case ChatMessageAction.reply:
        setState(() => _replyingTo = msg);
        break;
      case ChatMessageAction.edit:
        if (isMine && msg.type == 'text') await _editMessage(msg);
        break;
      case ChatMessageAction.copy:
        if (msg.type == 'text') {
          await Clipboard.setData(ClipboardData(text: msg.msg));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Message copied')),
            );
          }
        }
        break;
      case ChatMessageAction.cut:
        if (msg.type == 'text') {
          await Clipboard.setData(ClipboardData(text: msg.msg));
          if (canDelete) {
            await FireStoreService.service.deleteGroupMessage(
              groupId: _group.id,
              messageId: msg.id,
            );
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(canDelete ? 'Message cut' : 'Message copied'),
              ),
            );
          }
        }
        break;
      case ChatMessageAction.forward:
        await _forwardMessage(msg);
        break;
      case ChatMessageAction.starToggle:
        await FirebaseFirestore.instance
            .collection(FireStoreService.service.userCollection)
            .doc(_currentUserId)
            .collection('Starred')
            .doc('group_${_group.id}_${msg.id}')
            .set({
          'msg': msg.msg,
          'type': msg.type,
          'sender': msg.sender,
          'peerId': _group.id,
          'peerName': _group.name,
          'time': msg.time,
          'starredAt': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Saved to Starred Messages')),
          );
        }
        break;
      case ChatMessageAction.pinToggle:
        await _togglePin(msg);
        break;
      case ChatMessageAction.info:
        _showMessageInfo(msg);
        break;
      case ChatMessageAction.delete:
        if (canDelete) await _deleteMessage(msg);
        break;
    }
  }

  Future<void> _startGroupCall({required bool isVideo}) async {
    try {
      final call = await GroupCallService.service.startGroupCall(
        group: _group,
        isVideo: isVideo,
      );
      if (!mounted) return;
      await Get.to(() => GroupCallScreen(call: call, isHost: true));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start group call: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FireStoreService.service.streamGroup(_group.id),
      builder: (context, groupSnap) {
        if (groupSnap.hasData && groupSnap.data!.data() != null) {
          final groupData = groupSnap.data!.data()!;
          _group = GroupModel.fromMap(
            id: _group.id,
            data: groupData,
          );
          final wpMap = groupData['wallpaper'];
          if (wpMap is Map) {
            final rId = wpMap['wallpaperId']?.toString().trim() ?? '';
            final rImg = wpMap['customImage']?.toString();
            if (rId.isNotEmpty || (rImg != null && rImg.isNotEmpty)) {
              _hasWallpaperOverride = true;
              _wallpaperId = rId.isNotEmpty ? rId : _wallpaperId;
              final nextImg = (rImg != null && rImg.isNotEmpty) ? rImg : null;
              _wallpaperImage = nextImg;
              if (_extractedForWallpaper != nextImg) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _syncWallpaperSeedColor(nextImg);
                });
              }
            }
          }
        }

        final palette = _activePalette(context);
        final isAdmin = _group.admins.contains(_currentUserId);
        final canSend = !_group.onlyAdminsCanSend || isAdmin;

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
                            () => GroupInfoScreen(group: _group),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: context.responsiveSize(4),
                              vertical: context.responsiveSize(4),
                            ),
                            child: Row(
                              children: [
                                GroupAvatar(
                                  imageData: _group.image,
                                  radius: context.responsiveSize(20),
                                ),
                                SizedBox(width: context.responsiveSize(11)),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _group.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color:
                                              AppColors.textPrimaryOf(context),
                                          fontSize:
                                              context.responsiveFontSize(16),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(
                                          height: context.responsiveSize(2)),
                                      Text(
                                        '${_group.members.length} members • Tap for group info',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontSize:
                                              context.responsiveFontSize(11),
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
                      Container(
                        decoration: BoxDecoration(
                          color: palette.actionButtonBg,
                          borderRadius:
                              BorderRadius.circular(context.responsiveSize(12)),
                          border: Border.all(color: palette.appBarBorder),
                        ),
                        child: IconButton(
                          tooltip: 'Group Voice Call',
                          onPressed: () => _startGroupCall(isVideo: false),
                          icon: Icon(
                            Icons.call_rounded,
                            size: context.responsiveSize(19),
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
                          tooltip: 'Group Video Call',
                          onPressed: () => _startGroupCall(isVideo: true),
                          icon: Icon(
                            Icons.videocam_rounded,
                            size: context.responsiveSize(21),
                            color: palette.accent,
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
                          tooltip: 'Group Wallpaper',
                          onPressed: _openWallpaperPicker,
                          icon: Icon(
                            Icons.wallpaper_rounded,
                            size: context.responsiveSize(19),
                            color: palette.secondaryAccent,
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
              // Live active group call banner (tap to join ongoing call)
              StreamBuilder<GroupCallModel?>(
                stream: GroupCallService.service
                    .listenActiveCallForGroup(_group.id),
                builder: (context, callSnap) {
                  final activeCall = callSnap.data;
                  if (activeCall == null) return const SizedBox.shrink();
                  return Material(
                    color: AppColors.mint.withValues(alpha: 0.14),
                    child: InkWell(
                      onTap: () => Get.to(
                        () => GroupCallScreen(
                          call: activeCall,
                          isHost: activeCall.hostId == _currentUserId,
                        ),
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.responsiveSize(14),
                          vertical: context.responsiveSize(10),
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: AppColors.mint.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              activeCall.isVideo
                                  ? Icons.videocam_rounded
                                  : Icons.call_rounded,
                              color: accent,
                              size: context.responsiveSize(20),
                            ),
                            SizedBox(width: context.responsiveSize(10)),
                            Expanded(
                              child: Text(
                                'Active ${activeCall.isVideo ? "video" : "voice"} call • ${activeCall.participants.length} joined',
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(13),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: context.responsiveSize(12),
                                vertical: context.responsiveSize(5),
                              ),
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(14)),
                              ),
                              child: Text(
                                'Join',
                                style: TextStyle(
                                  color: AppColors.onMint,
                                  fontSize: context.responsiveFontSize(12),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (_pinnedDocId != null && _pinnedPreview != null)
                PinnedMessageBanner(
                  preview: _pinnedPreview!,
                  accentColor: palette.accent,
                  backgroundColor: palette.appBarBg,
                  borderColor: palette.appBarBorder,
                  onTap: () {},
                  onUnpin: () {
                    FireStoreService.service.togglePinGroupMessage(
                      groupId: _group.id,
                      messageId: _pinnedDocId!,
                      isPinned: false,
                    );
                  },
                ),
              if (_isSendingImage)
                LinearProgressIndicator(
                  color: palette.accent,
                  backgroundColor: palette.inputBg,
                ),
              Expanded(
                child: ChatWallpaperBackground(
                  wallpaperId: _wallpaperId,
                  customImageBase64: _wallpaperImage,
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream:
                        FireStoreService.service.fetchGroupMessages(_group.id),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Error: ${snapshot.error}',
                            style: const TextStyle(color: AppColors.coral),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final docs = snapshot.data!.docs;
                      final messages = docs
                          .map((d) => GroupMessageModel.fromMap(
                              id: d.id, data: d.data()))
                          .toList();

                      // Track latest pinned message
                      String? latestPinId;
                      String? latestPinPreview;
                      final toMarkSeen = <String>[];
                      for (final m in messages) {
                        if (m.isPinned) {
                          latestPinId = m.id;
                          latestPinPreview =
                              m.type == 'image' ? '📷 Photo' : m.msg;
                        }
                        if (_readReceiptsEnabled &&
                            m.sender != _currentUserId &&
                            !m.seenBy.contains(_currentUserId) &&
                            !_markingSeen.contains(m.id)) {
                          toMarkSeen.add(m.id);
                        }
                      }

                      if (toMarkSeen.isNotEmpty) {
                        _markingSeen.addAll(toMarkSeen);
                        FireStoreService.service
                            .markGroupMessagesSeen(
                          groupId: _group.id,
                          currentUserId: _currentUserId,
                          messageIds: toMarkSeen,
                        )
                            .catchError((_) {
                          _markingSeen.removeAll(toMarkSeen);
                        });
                      }

                      if (latestPinId != _pinnedDocId ||
                          latestPinPreview != _pinnedPreview) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _pinnedDocId = latestPinId;
                              _pinnedPreview = latestPinPreview;
                            });
                          }
                        });
                      }

                      if (messages.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding:
                                    EdgeInsets.all(context.responsiveSize(20)),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.borderOf(context),
                                  ),
                                ),
                                child: Icon(
                                  Icons.groups_rounded,
                                  size: context.responsiveSize(42),
                                  color: accent,
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(12)),
                              Text(
                                'Say hello to ${_group.name}!',
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(16),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(4)),
                              Text(
                                'Send a message or photo to start chatting',
                                style: TextStyle(
                                  color: AppColors.textMutedOf(context),
                                  fontSize: context.responsiveFontSize(13),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.fromLTRB(
                            context.responsiveSize(12),
                            context.responsiveSize(12),
                            context.responsiveSize(12),
                            context.responsiveSize(12)),
                        itemCount: messages.length,
                        itemBuilder: (context, idx) {
                          final msg = messages[idx];
                          final isMine = msg.sender == _currentUserId;
                          return _buildMessageBubble(msg, isMine);
                        },
                      );
                    },
                  ),
                ),
              ),

              // Reply banner
              if (_replyingTo != null && canSend)
                Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: context.responsiveSize(14),
                      vertical: context.responsiveSize(8)),
                  decoration: BoxDecoration(
                    color: palette.composerBg,
                    border: Border(
                      top: BorderSide(color: palette.appBarBorder),
                      left: BorderSide(
                          color: palette.accent,
                          width: context.responsiveSize(3)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.reply_rounded,
                          size: context.responsiveSize(17),
                          color: palette.accent),
                      SizedBox(width: context.responsiveSize(10)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _replyingTo!.sender == _currentUserId
                                  ? 'Replying to yourself'
                                  : 'Replying to ${_replyingTo!.senderName}',
                              style: TextStyle(
                                color: palette.accent,
                                fontSize: context.responsiveFontSize(11),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _replyingTo!.type == 'image'
                                  ? '📷 Photo'
                                  : _replyingTo!.msg,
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
                        onPressed: () => setState(() => _replyingTo = null),
                        icon: Icon(
                          Icons.close_rounded,
                          size: context.responsiveSize(18),
                          color: AppColors.textMutedOf(context),
                        ),
                      ),
                    ],
                  ),
                ),

              // Composer bar (or locked banner when only admins can send)
              if (!canSend)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: context.responsiveSize(16),
                    vertical: context.responsiveSize(14),
                  ),
                  decoration: BoxDecoration(
                    color: palette.composerBg,
                    border: Border(
                      top: BorderSide(color: palette.appBarBorder),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.admin_panel_settings_outlined,
                          size: context.responsiveSize(18),
                          color: AppColors.textSecondaryOf(context),
                        ),
                        SizedBox(width: context.responsiveSize(8)),
                        Flexible(
                          child: Text(
                            'Only admins can send messages',
                            style: TextStyle(
                              color: AppColors.textSecondaryOf(context),
                              fontSize: context.responsiveFontSize(13.5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  padding: EdgeInsets.fromLTRB(
                      context.responsiveSize(12),
                      context.responsiveSize(8),
                      context.responsiveSize(12),
                      context.responsiveSize(10)),
                  decoration: BoxDecoration(
                    color: palette.composerBg,
                    border: Border(
                      top: BorderSide(color: palette.appBarBorder),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Camera',
                          onPressed: () =>
                              _pickAndSendImage(ImageSource.camera),
                          icon: Icon(
                            Icons.camera_alt_outlined,
                            color: palette.secondaryAccent,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Gallery',
                          onPressed: () =>
                              _pickAndSendImage(ImageSource.gallery),
                          icon: Icon(
                            Icons.photo_outlined,
                            color: palette.accent,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            textInputAction: _enterToSendEnabled
                                ? TextInputAction.send
                                : TextInputAction.newline,
                            onSubmitted: _enterToSendEnabled
                                ? (_) => _sendTextMessage()
                                : null,
                            minLines: 1,
                            maxLines: 4,
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(context),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Message ${_group.name}...',
                              filled: true,
                              fillColor: palette.inputBg,
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(22)),
                                borderSide:
                                    BorderSide(color: palette.appBarBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(22)),
                                borderSide: BorderSide(
                                  color: palette.accent,
                                  width: 1.4,
                                ),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: context.responsiveSize(16),
                                vertical: context.responsiveSize(11),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: context.responsiveSize(8)),
                        Container(
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            onPressed: _sendTextMessage,
                            icon: Icon(
                              Icons.send_rounded,
                              color: palette.onAccent,
                              size: context.responsiveSize(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble(GroupMessageModel msg, bool isMine) {
    final palette = _activePalette(context);
    if (msg.type == 'system') {
      return Center(
        child: Container(
          margin: EdgeInsets.symmetric(
            vertical: context.responsiveSize(6),
            horizontal: context.responsiveSize(24),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: context.responsiveSize(12),
            vertical: context.responsiveSize(5),
          ),
          decoration: BoxDecoration(
            color: palette.appBarBg.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(context.responsiveSize(12)),
            border: Border.all(
              color: palette.secondaryAccent.withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            msg.msg,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondaryOf(context),
              fontSize: context.responsiveFontSize(11.5),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final senderColor = _colorForSender(msg.sender);
    final otherMembers = _group.members.where((id) => id != msg.sender).toSet();
    final seenOtherCount =
        otherMembers.where((id) => msg.seenBy.contains(id)).length;
    final seenByAll =
        otherMembers.isNotEmpty && seenOtherCount >= otherMembers.length;
    final reactions = (msg.reaction?['reactions'] is List)
        ? (msg.reaction!['reactions'] as List).map((e) => e.toString()).toList()
        : <String>[];

    final isImage = msg.type == 'image';
    final imgBytes = isImage ? _decodeBase64(msg.msg) : null;

    return GestureDetector(
      onLongPress: () => _openMessageOptions(msg),
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.76,
          ),
          margin: EdgeInsets.only(bottom: context.responsiveSize(10)),
          child: Column(
            crossAxisAlignment:
                isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (!isMine)
                Padding(
                  padding: EdgeInsets.only(
                      left: context.responsiveSize(10),
                      bottom: context.responsiveSize(3)),
                  child: Text(
                    msg.senderName,
                    style: TextStyle(
                      color: senderColor,
                      fontSize: context.responsiveFontSize(11.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: isImage
                        ? EdgeInsets.all(context.responsiveSize(5))
                        : EdgeInsets.symmetric(
                            horizontal: context.responsiveSize(14),
                            vertical: context.responsiveSize(10),
                          ),
                    decoration: BoxDecoration(
                      color: isMine
                          ? palette.outgoingBubble
                          : palette.incomingBubble,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(context.responsiveSize(18)),
                        topRight: Radius.circular(context.responsiveSize(18)),
                        bottomLeft: Radius.circular(isMine ? 18 : 4),
                        bottomRight: Radius.circular(isMine ? 4 : 18),
                      ),
                      border: isMine
                          ? null
                          : Border.all(
                              color:
                                  palette.incomingBorder.withValues(alpha: 0.8),
                            ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (msg.replyMessage != null)
                          Container(
                            margin: EdgeInsets.only(
                                bottom: context.responsiveSize(6)),
                            padding: EdgeInsets.symmetric(
                              horizontal: context.responsiveSize(10),
                              vertical: context.responsiveSize(6),
                            ),
                            decoration: BoxDecoration(
                              color: isMine
                                  ? const Color(0xFF000000)
                                      .withValues(alpha: 0.14)
                                  : palette.inputBg,
                              borderRadius: BorderRadius.circular(
                                  context.responsiveSize(10)),
                              border: Border(
                                left: BorderSide(
                                  color: isMine
                                      ? palette.secondaryAccent
                                      : palette.accent,
                                  width: context.responsiveSize(3),
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg.replyMessage!['replyByName']
                                          ?.toString() ??
                                      'Reply',
                                  style: TextStyle(
                                    color: isMine
                                        ? palette.secondaryAccent
                                        : palette.accent,
                                    fontSize: context.responsiveFontSize(10.5),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  msg.replyMessage!['message']?.toString() ??
                                      '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isMine
                                        ? palette.outgoingMeta
                                        : palette.incomingMeta,
                                    fontSize: context.responsiveFontSize(12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (isImage && imgBytes != null)
                          GestureDetector(
                            onTap: () =>
                                _openFullImage(imgBytes, msg.senderName),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                  context.responsiveSize(14)),
                              child: Image.memory(
                                imgBytes,
                                width: context.responsiveSize(220),
                                height: context.responsiveSize(220),
                                fit: BoxFit.cover,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.end,
                            spacing: context.responsiveSize(8),
                            runSpacing: context.responsiveSize(2),
                            children: [
                              buildLinkifiedText(
                                text: msg.msg,
                                context: context,
                                linkColor: isMine
                                    ? palette.secondaryAccent
                                    : palette.accent,
                                style: TextStyle(
                                  color: isMine
                                      ? palette.outgoingText
                                      : palette.incomingText,
                                  fontSize: _messageFontSize,
                                  fontWeight: FontWeight.w500,
                                  height: 1.32,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: context.responsiveSize(1),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (msg.isPinned) ...[
                                      Icon(
                                        Icons.push_pin_rounded,
                                        size: context.responsiveSize(11),
                                        color: isMine
                                            ? palette.outgoingMeta
                                            : palette.accent,
                                      ),
                                      SizedBox(
                                          width: context.responsiveSize(3)),
                                    ],
                                    if (msg.isEdited) ...[
                                      Text(
                                        'edited ',
                                        style: TextStyle(
                                          color: isMine
                                              ? palette.outgoingMeta
                                              : palette.incomingMeta,
                                          fontSize:
                                              context.responsiveFontSize(10),
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                    Text(
                                      _formatTime(msg.time.toDate())
                                          .toLowerCase(),
                                      style: TextStyle(
                                        color: isMine
                                            ? palette.outgoingMeta
                                            : palette.incomingMeta,
                                        fontSize:
                                            context.responsiveFontSize(10.5),
                                      ),
                                    ),
                                    if (isMine) ...[
                                      SizedBox(
                                          width: context.responsiveSize(3)),
                                      Icon(
                                        seenByAll
                                            ? Icons.done_all_rounded
                                            : Icons.done_rounded,
                                        size: context.responsiveSize(15),
                                        color: seenByAll
                                            ? palette.seenTick
                                            : palette.outgoingMeta,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        if (isImage) ...[
                          SizedBox(height: context.responsiveSize(4)),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (msg.isPinned) ...[
                                Icon(
                                  Icons.push_pin_rounded,
                                  size: context.responsiveSize(11),
                                  color: isMine
                                      ? palette.outgoingMeta
                                      : palette.accent,
                                ),
                                SizedBox(width: context.responsiveSize(4)),
                              ],
                              Text(
                                _formatTime(msg.time.toDate()).toLowerCase(),
                                style: TextStyle(
                                  color: isMine
                                      ? palette.outgoingMeta
                                      : palette.incomingMeta,
                                  fontSize: context.responsiveFontSize(10.5),
                                ),
                              ),
                              if (isMine) ...[
                                SizedBox(width: context.responsiveSize(3)),
                                Icon(
                                  seenByAll
                                      ? Icons.done_all_rounded
                                      : Icons.done_rounded,
                                  size: context.responsiveSize(15),
                                  color: seenByAll
                                      ? palette.seenTick
                                      : palette.outgoingMeta,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (reactions.isNotEmpty)
                    Positioned(
                      bottom: -10,
                      right: isMine ? 8 : null,
                      left: isMine ? null : 8,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.responsiveSize(6),
                          vertical: context.responsiveSize(2),
                        ),
                        decoration: BoxDecoration(
                          color: palette.inputBg,
                          borderRadius:
                              BorderRadius.circular(context.responsiveSize(12)),
                          border: Border.all(
                            color: palette.accent.withValues(alpha: 0.50),
                          ),
                        ),
                        child: Text(
                          reactions.toSet().join(' '),
                          style: TextStyle(
                              fontSize: context.responsiveFontSize(12)),
                        ),
                      ),
                    ),
                ],
              ),
              if (reactions.isNotEmpty)
                SizedBox(height: context.responsiveSize(10)),
            ],
          ),
        ),
      ),
    );
  }
}
