import 'dart:async';
import 'dart:convert';

import 'package:chat_app/controllers/home_controller.dart';
import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/screens/call/widgets/incoming_call_banner.dart';
import 'package:chat_app/screens/group/view/group_chat_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

enum _HomeTab { all, chats, groups }

class _HomeState extends State<Home> {
  final HomeController _homeController = HomeController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  _HomeTab _selectedTab = _HomeTab.all;
  StreamSubscription<CallModel?>? _incomingCallSub;
  StreamSubscription<GroupCallModel?>? _incomingGroupCallSub;
  StreamSubscription<List<CallModel>>? _missedCallAlertSub;
  StreamSubscription<List<CallModel>>? _declinedCallAlertSub;
  String? _lastShownCallId;
  String? _lastShownGroupCallId;
  bool _receivedCallsSeeded = false;
  bool _outgoingCallsSeeded = false;
  final Set<String> _notifiedCallStatusIds = {};
  final Set<String> _notifiedMsgIds = {};
  final Set<String> _seededPeerChats = {};
  Timer? _seenTickTimer;

  String get _currentUserId {
    final u = AuthService.authServices.currentUser;
    if (u == null) return '';
    return (u.email?.isNotEmpty ?? false) ? u.email! : u.uid;
  }

  @override
  void initState() {
    super.initState();
    _listenForIncomingCalls();
    Notifications.notifications.saveCurrentUserToken();
    _syncDefaultWallpaperFromCloud();
    _seenTickTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) setState(() {});
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Notifications.notifications.consumePendingNotification();
    });
  }

  /// Restores the user's global default wallpaper from Firestore after reinstall.
  Future<void> _syncDefaultWallpaperFromCloud() async {
    try {
      final wp = await FireStoreService.service.fetchDefaultWallpaper();
      if (wp == null) return;
      final prefs = ShrHelper();
      final rId = wp['wallpaperId']?.toString().trim() ?? '';
      final rImg = wp['customImage']?.toString();
      if (rId.isNotEmpty) {
        await prefs.setChatWallpaperId(rId);
      }
      await prefs.setChatWallpaperImage(
        (rImg != null && rImg.isNotEmpty) ? rImg : null,
      );
    } catch (_) {}
  }

  void _listenForIncomingCalls() {
    final myId = CallService.service.currentUserId;
    if (myId.isEmpty) return;

    _incomingCallSub =
        CallService.service.listenIncomingCalls(myId).listen((call) {
      if (!mounted || call == null) return;
      if (CallService.service.isCallScreenOpen) return;
      if (_lastShownCallId == call.callId) return;

      _lastShownCallId = call.callId;
      final callerLabel = FireStoreService.formatDisplayName(
        call.callerName,
        fallbackId: call.callerId,
      );
      Notifications.notifications.showLocalNotification(
        id: call.callId.hashCode & 0x7FFFFFFF,
        title: call.isVideo
            ? 'Incoming video call from $callerLabel'
            : 'Incoming voice call from $callerLabel',
        body: 'Tap to answer',
        isCall: true,
        payload: jsonEncode({
          'type': 'call',
          'callId': call.callId,
          'isVideo': '${call.isVideo}',
        }),
      );
      IncomingCallBanner.showDirectCall(call);
    });

    _incomingGroupCallSub =
        GroupCallService.service.listenIncomingGroupCalls(myId).listen((call) {
      if (!mounted || call == null) return;
      if (CallService.service.isCallScreenOpen) return;
      if (_lastShownGroupCallId == call.callId) return;

      _lastShownGroupCallId = call.callId;
      final hostLabel = FireStoreService.formatDisplayName(
        call.hostName,
        fallbackId: call.hostId,
      );
      Notifications.notifications.showLocalNotification(
        id: call.callId.hashCode & 0x7FFFFFFF,
        title: call.isVideo
            ? 'Group Video Call • ${call.groupName}'
            : 'Group Voice Call • ${call.groupName}',
        body: '$hostLabel started a call • Tap to join',
        isCall: true,
        payload: jsonEncode({
          'type': 'group_call',
          'callId': call.callId,
          'groupId': call.groupId,
          'isVideo': '${call.isVideo}',
        }),
      );
      IncomingCallBanner.showGroupCall(call);
    });

    // Live local alerts for missed incoming calls (even when FCM key isn't active).
    _missedCallAlertSub =
        CallService.service.listenReceivedCalls(myId).listen((calls) {
      if (!_receivedCallsSeeded) {
        _receivedCallsSeeded = true;
        for (final c in calls) {
          if (c.status == 'missed' || c.status == 'declined') {
            _notifiedCallStatusIds.add('missed_${c.callId}');
          }
        }
        return;
      }
      for (final c in calls) {
        final key = 'missed_${c.callId}';
        if (c.status == 'missed' && _notifiedCallStatusIds.add(key)) {
          final kind = c.isVideo ? 'video call' : 'voice call';
          final callerLabel = FireStoreService.formatDisplayName(
            c.callerName,
            fallbackId: c.callerId,
          );
          Notifications.notifications.showLocalNotification(
            id: key.hashCode & 0x7FFFFFFF,
            title: 'Missed $kind',
            body: 'You missed a $kind from $callerLabel',
            isCall: false,
            payload: jsonEncode({'type': 'chat', 'senderId': c.callerId}),
          );
        }
      }
    });

    // Live local alerts when receiver cuts/declines your outgoing call.
    _declinedCallAlertSub =
        CallService.service.listenOutgoingCalls(myId).listen((calls) {
      if (!_outgoingCallsSeeded) {
        _outgoingCallsSeeded = true;
        for (final c in calls) {
          if (c.status == 'declined') {
            _notifiedCallStatusIds.add('declined_${c.callId}');
          }
        }
        return;
      }
      for (final c in calls) {
        final key = 'declined_${c.callId}';
        if (c.status == 'declined' && _notifiedCallStatusIds.add(key)) {
          final kind = c.isVideo ? 'video call' : 'voice call';
          final receiverLabel = FireStoreService.formatDisplayName(
            c.receiverName,
            fallbackId: c.receiverId,
          );
          Notifications.notifications.showLocalNotification(
            id: key.hashCode & 0x7FFFFFFF,
            title: 'Call declined',
            body: '$receiverLabel cut your $kind',
            isCall: false,
            payload: jsonEncode({'type': 'chat', 'senderId': c.receiverId}),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _seenTickTimer?.cancel();
    _searchDebounce?.cancel();
    _incomingCallSub?.cancel();
    _incomingGroupCallSub?.cancel();
    _missedCallAlertSub?.cancel();
    _declinedCallAlertSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _formatSeenAgoShort(DateTime? seenAt) {
    if (seenAt == null) return 'Seen';
    final diff = DateTime.now().difference(seenAt);
    if (diff.inSeconds < 60) return 'Seen just now';
    if (diff.inMinutes < 60) return 'Seen ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Seen ${diff.inHours}h ago';
    return 'Seen ${seenAt.day}/${seenAt.month}';
  }

  void _openHiddenPeekSheet({
    required UserModel user,
    required String myId,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  }) {
    HapticFeedback.mediumImpact();
    // Strictly read-only peek: NEVER calls markMessagesAsSeen / seenChat.
    final lastThree = docs.take(3).toList().reversed.toList();
    final displayName = FireStoreService.formatDisplayName(
      user.name,
      fallbackId: user.email.isNotEmpty ? user.email : user.uid,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (sheetCtx) {
        final gold = AppColors.goldOf(sheetCtx);
        final accent = AppColors.accentOf(sheetCtx);
        return Container(
          margin: EdgeInsets.all(context.responsiveSize(12)),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(sheetCtx),
            borderRadius: BorderRadius.circular(context.responsiveSize(28)),
            border: Border.all(
              color: gold.withValues(alpha: 0.42),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF000000).withValues(alpha: 0.45),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          padding: EdgeInsets.fromLTRB(
            context.responsiveSize(18),
            context.responsiveSize(16),
            context.responsiveSize(18),
            context.responsiveSize(18),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AuroraAvatar(
                      imageUrl: user.image,
                      radius: context.responsiveSize(22),
                      fallbackText: displayName,
                    ),
                    SizedBox(width: context.responsiveSize(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(sheetCtx),
                              fontSize: context.responsiveFontSize(16.5),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(3)),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: context.responsiveSize(8),
                              vertical: context.responsiveSize(2),
                            ),
                            decoration: BoxDecoration(
                              color: gold.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                context.responsiveSize(10),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.visibility_off_outlined,
                                  size: context.responsiveSize(12),
                                  color: gold,
                                ),
                                SizedBox(width: context.responsiveSize(4)),
                                Text(
                                  'Peek mode • Seen hidden',
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: context.responsiveFontSize(10.5),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.textMutedOf(sheetCtx),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.responsiveSize(14)),
                Divider(
                  height: 1,
                  color: AppColors.borderOf(sheetCtx),
                ),
                SizedBox(height: context.responsiveSize(14)),
                if (lastThree.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: context.responsiveSize(22),
                    ),
                    child: Text(
                      'No messages yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMutedOf(sheetCtx),
                        fontSize: context.responsiveFontSize(13.5),
                      ),
                    ),
                  )
                else
                  ...lastThree.map((d) {
                    final data = d.data();
                    final sender = data['sender']?.toString() ?? '';
                    final isMine = sender == myId;
                    final type = data['type']?.toString() ?? 'text';
                    final rawMsg = data['msg']?.toString() ?? '';
                    final ts = data['time'] is Timestamp
                        ? (data['time'] as Timestamp).toDate()
                        : null;
                    final msgTime = ts != null ? _formatChatTime(ts) : '';
                    final isSeen = data['status']?.toString() == 'seen';
                    final seenAt = data['seenAt'] is Timestamp
                        ? (data['seenAt'] as Timestamp).toDate()
                        : null;

                    Uint8List? imgBytes;
                    if (type == 'image' && rawMsg.startsWith('data:image')) {
                      try {
                        final comma = rawMsg.indexOf(',');
                        if (comma != -1) {
                          imgBytes = base64Decode(rawMsg.substring(comma + 1));
                        }
                      } catch (_) {}
                    }

                    final displayBody = type == 'call'
                        ? _formatCallPreview(rawMsg, isMine)
                        : (type == 'image' ? '📷 Photo' : rawMsg);

                    return Align(
                      alignment:
                          isMine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(sheetCtx).width * 0.72,
                        ),
                        margin:
                            EdgeInsets.only(bottom: context.responsiveSize(10)),
                        padding: EdgeInsets.symmetric(
                          horizontal: context.responsiveSize(13),
                          vertical: context.responsiveSize(9),
                        ),
                        decoration: BoxDecoration(
                          gradient: isMine ? AppColors.primaryGradient : null,
                          color:
                              isMine ? null : AppColors.surfaceAltOf(sheetCtx),
                          borderRadius: BorderRadius.only(
                            topLeft:
                                Radius.circular(context.responsiveSize(16)),
                            topRight:
                                Radius.circular(context.responsiveSize(16)),
                            bottomLeft: Radius.circular(
                                context.responsiveSize(isMine ? 16 : 4)),
                            bottomRight: Radius.circular(
                                context.responsiveSize(isMine ? 4 : 16)),
                          ),
                          border: isMine
                              ? null
                              : Border.all(
                                  color: AppColors.borderOf(sheetCtx),
                                ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (imgBytes != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  context.responsiveSize(10),
                                ),
                                child: Image.memory(
                                  imgBytes,
                                  height: context.responsiveSize(110),
                                  width: context.responsiveSize(180),
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              Text(
                                displayBody,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isMine
                                      ? const Color(0xFFFFFFFF)
                                      : AppColors.textPrimaryOf(sheetCtx),
                                  fontSize: context.responsiveFontSize(13.5),
                                  fontWeight: isMine
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            SizedBox(height: context.responsiveSize(4)),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (msgTime.isNotEmpty)
                                  Text(
                                    msgTime,
                                    style: TextStyle(
                                      color: isMine
                                          ? const Color(0xCCFFFFFF)
                                          : AppColors.textMutedOf(sheetCtx),
                                      fontSize:
                                          context.responsiveFontSize(10.5),
                                    ),
                                  ),
                                if (isMine) ...[
                                  SizedBox(width: context.responsiveSize(4)),
                                  Icon(
                                    isSeen
                                        ? Icons.done_all_rounded
                                        : Icons.done_rounded,
                                    size: context.responsiveSize(13),
                                    color:
                                        isSeen ? gold : const Color(0xCCFFFFFF),
                                  ),
                                  if (isSeen) ...[
                                    SizedBox(width: context.responsiveSize(4)),
                                    Text(
                                      _formatSeenAgoShort(seenAt),
                                      style: TextStyle(
                                        color: const Color(0xE6FFFFFF),
                                        fontSize:
                                            context.responsiveFontSize(10),
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                SizedBox(height: context.responsiveSize(8)),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.borderOf(sheetCtx)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              context.responsiveSize(14),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            vertical: context.responsiveSize(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: Text(
                          'Keep Hidden',
                          style: TextStyle(
                            color: AppColors.textSecondaryOf(sheetCtx),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(10)),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFFFFFFFF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              context.responsiveSize(14),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            vertical: context.responsiveSize(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          Get.toNamed(Routes.chat, arguments: user);
                        },
                        icon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: context.responsiveSize(17),
                        ),
                        label: const Text(
                          'Open Chat',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openJoinGroupDialog() async {
    final result = await showDialog<({GroupModel group, bool alreadyMember})>(
      context: context,
      builder: (_) => const _JoinGroupDialog(),
    );
    if (result == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.alreadyMember
              ? 'You are already in "${result.group.name}"'
              : 'Joined "${result.group.name}"!',
        ),
      ),
    );
    Get.to(() => GroupChatScreen(group: result.group));
  }

  String _formatChatTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(msgDay).inDays;

    if (diffDays == 0) {
      final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final min = dt.minute.toString().padLeft(2, '0');
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$min $period';
    }
    if (diffDays == 1) return 'Yesterday';
    return '${dt.day}/${dt.month}';
  }

  String _formatCallPreview(String rawJson, bool sentByMe) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        final isVideo = decoded['isVideo'] == true;
        final status = decoded['status']?.toString() ?? 'ended';
        final durationSec = decoded['durationSec'] is int
            ? decoded['durationSec'] as int
            : int.tryParse(decoded['durationSec']?.toString() ?? '') ?? 0;
        final icon = isVideo ? '📹' : '📞';
        final kind = isVideo ? 'Video call' : 'Voice call';

        if (status == 'ringing') {
          return '$icon ${sentByMe ? 'Calling...' : 'Incoming $kind'}';
        }
        if (status == 'accepted') return '$icon Ongoing $kind';
        if (status == 'declined') {
          return '$icon ${sentByMe ? 'Call declined' : 'Declined $kind'}';
        }
        if (status == 'missed') {
          return '$icon ${sentByMe ? 'No answer' : 'Missed $kind'}';
        }
        if (durationSec > 0) {
          final m = (durationSec ~/ 60).toString().padLeft(2, '0');
          final s = (durationSec % 60).toString().padLeft(2, '0');
          return '$icon $kind • $m:$s';
        }
        return '$icon $kind';
      }
    } catch (_) {}
    return '📞 Call';
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = AuthService.authServices.currentUser;
    final accent = AppColors.accentOf(context);
    final myId = _currentUserId;

    return Scaffold(
      drawer: Drawer(
        child: Column(
          children: [
            FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: FireStoreService.service.fetchSingleUser(),
              builder: (context, snapshot) {
                final data = snapshot.data?.data();
                final name = (data?['name'] as String?)?.isNotEmpty == true
                    ? data!['name'] as String
                    : (currentUser?.displayName ?? 'User');
                final email = (data?['email'] as String?)?.isNotEmpty == true
                    ? data!['email'] as String
                    : (currentUser?.email ?? '');
                final phone = (data?['phone'] as String?)?.trim() ?? '';
                final photo =
                    currentUser?.photoURL ?? (data?['image'] as String? ?? '');
                final dark = AppColors.isDark(context);

                return Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                      context.responsiveSize(20),
                      context.responsiveSize(56),
                      context.responsiveSize(20),
                      context.responsiveSize(24)),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.iris.withValues(alpha: dark ? 0.45 : 0.18),
                        AppColors.surfaceAltOf(context),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border(
                      bottom: BorderSide(color: AppColors.borderOf(context)),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AuroraAvatar(
                        imageUrl: photo,
                        radius: context.responsiveSize(34),
                        fallbackText: name,
                      ),
                      SizedBox(height: context.responsiveSize(16)),
                      Text(
                        name,
                        style: TextStyle(
                          color: AppColors.textPrimaryOf(context),
                          fontSize: context.responsiveFontSize(20),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (email.isNotEmpty) ...[
                        SizedBox(height: context.responsiveSize(4)),
                        Text(
                          email,
                          style: TextStyle(
                            color: AppColors.textSecondaryOf(context),
                            fontSize: context.responsiveFontSize(13),
                          ),
                        ),
                      ],
                      if (phone.isNotEmpty) ...[
                        SizedBox(height: context.responsiveSize(2)),
                        Text(
                          phone,
                          style: TextStyle(
                            color: AppColors.textMutedOf(context),
                            fontSize: context.responsiveFontSize(12.5),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            SizedBox(height: context.responsiveSize(12)),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                ),
                tileColor: AppColors.surfaceAltOf(context),
                leading: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: accent,
                ),
                title: Text(
                  "Messages",
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.pop(context),
              ),
            ),
            SizedBox(height: context.responsiveSize(8)),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  side: BorderSide(color: AppColors.borderOf(context)),
                ),
                tileColor:
                    AppColors.surfaceAltOf(context).withValues(alpha: 0.55),
                leading: const Icon(
                  Icons.history_rounded,
                  color: AppColors.cyan,
                ),
                title: Text(
                  "Call History",
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                  size: context.responsiveSize(18),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(Routes.callHistory);
                },
              ),
            ),
            SizedBox(height: context.responsiveSize(8)),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  side: BorderSide(color: AppColors.borderOf(context)),
                ),
                tileColor:
                    AppColors.surfaceAltOf(context).withValues(alpha: 0.55),
                leading: const Icon(
                  Icons.group_add_rounded,
                  color: AppColors.iris,
                ),
                title: Text(
                  "New Group",
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                  size: context.responsiveSize(18),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(Routes.createGroup);
                },
              ),
            ),
            SizedBox(height: context.responsiveSize(8)),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  side: BorderSide(color: AppColors.borderOf(context)),
                ),
                tileColor:
                    AppColors.surfaceAltOf(context).withValues(alpha: 0.55),
                leading: Icon(
                  Icons.login_rounded,
                  color: accent,
                ),
                title: Text(
                  "Join Group by ID",
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                  size: context.responsiveSize(18),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _openJoinGroupDialog();
                },
              ),
            ),
            SizedBox(height: context.responsiveSize(8)),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  side: BorderSide(color: AppColors.borderOf(context)),
                ),
                tileColor:
                    AppColors.surfaceAltOf(context).withValues(alpha: 0.55),
                leading: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.cyan,
                ),
                title: Text(
                  "Settings",
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                  size: context.responsiveSize(18),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  await Get.toNamed(Routes.settings);
                  if (mounted) setState(() {});
                },
              ),
            ),
            const Spacer(),
            Padding(
              padding: EdgeInsets.all(context.responsiveSize(16)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  side: BorderSide(
                    color: AppColors.coral.withValues(alpha: 0.4),
                  ),
                ),
                tileColor: AppColors.coral.withValues(alpha: 0.12),
                leading: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.coral,
                ),
                title: const Text(
                  "Log out",
                  style: TextStyle(
                    color: AppColors.coral,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  _homeController.singOut();
                  Get.offNamed(Routes.login);
                },
              ),
            ),
          ],
        ),
      ),
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar
              Padding(
                padding: EdgeInsets.fromLTRB(
                    context.responsiveSize(16),
                    context.responsiveSize(12),
                    context.responsiveSize(16),
                    context.responsiveSize(8)),
                child: Row(
                  children: [
                    Builder(
                      builder: (ctx) => Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAltOf(context),
                          borderRadius:
                              BorderRadius.circular(context.responsiveSize(14)),
                          border:
                              Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: IconButton(
                          onPressed: () => Scaffold.of(ctx).openDrawer(),
                          icon: Icon(
                            Icons.menu_rounded,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(14)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) =>
                                AppColors.primaryGradient.createShader(bounds),
                            child: Text(
                              'Messages',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(24),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            'Chats, unread alerts & groups',
                            style: TextStyle(
                              color: AppColors.textMutedOf(context),
                              fontSize: context.responsiveFontSize(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: EdgeInsets.only(right: context.responsiveSize(8)),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAltOf(context),
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(14)),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: IconButton(
                        tooltip: 'Call History',
                        onPressed: () => Get.toNamed(Routes.callHistory),
                        icon: Icon(
                          Icons.call,
                          color: accent,
                          size: context.responsiveSize(21),
                        ),
                      ),
                    ),
                    Container(
                      margin:
                          EdgeInsets.only(right: context.responsiveSize(10)),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAltOf(context),
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(14)),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: IconButton(
                        tooltip: 'New Group',
                        onPressed: () => Get.toNamed(Routes.createGroup),
                        icon: Icon(
                          Icons.group_add_rounded,
                          color: accent,
                          size: context.responsiveSize(21),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        await Get.toNamed(Routes.settings);
                        if (mounted) setState(() {});
                      },
                      child: Tooltip(
                        message: 'Settings',
                        child: AuroraAvatar(
                          imageUrl: currentUser?.photoURL,
                          radius: context.responsiveSize(20),
                          fallbackText: currentUser?.displayName ??
                              currentUser?.email ??
                              'U',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: EdgeInsets.fromLTRB(
                    context.responsiveSize(16),
                    context.responsiveSize(6),
                    context.responsiveSize(16),
                    context.responsiveSize(10)),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    _searchDebounce?.cancel();
                    _searchDebounce =
                        Timer(const Duration(milliseconds: 250), () {
                      if (!mounted) return;
                      final next = value.trim().toLowerCase();
                      if (next != _searchQuery) {
                        setState(() => _searchQuery = next);
                      }
                    });
                  },
                  style: TextStyle(color: AppColors.textPrimaryOf(context)),
                  decoration: InputDecoration(
                    hintText: 'Search people or groups...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: Icon(Icons.close_rounded,
                                size: context.responsiveSize(18)),
                          )
                        : null,
                  ),
                ),
              ),

              // Filter chips: All | Chats | Groups
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), 0,
                    context.responsiveSize(16), context.responsiveSize(10)),
                child: Row(
                  children: [
                    _FilterChipPill(
                      label: 'All',
                      selected: _selectedTab == _HomeTab.all,
                      accent: accent,
                      onTap: () => setState(() => _selectedTab = _HomeTab.all),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChipPill(
                      label: 'Chats',
                      selected: _selectedTab == _HomeTab.chats,
                      accent: accent,
                      onTap: () =>
                          setState(() => _selectedTab = _HomeTab.chats),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChipPill(
                      label: 'Groups',
                      selected: _selectedTab == _HomeTab.groups,
                      accent: accent,
                      onTap: () =>
                          setState(() => _selectedTab = _HomeTab.groups),
                    ),
                    const Spacer(),
                    Material(
                      color: AppColors.iris.withValues(alpha: 0.14),
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(14)),
                      child: InkWell(
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(14)),
                        onTap: _openJoinGroupDialog,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: context.responsiveSize(12),
                            vertical: context.responsiveSize(7),
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                                context.responsiveSize(14)),
                            border: Border.all(
                              color: AppColors.iris.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tag_rounded,
                                size: context.responsiveSize(15),
                                color: AppColors.iris,
                              ),
                              SizedBox(width: context.responsiveSize(4)),
                              Text(
                                'Join ID',
                                style: TextStyle(
                                  color: AppColors.iris,
                                  fontSize: context.responsiveFontSize(12.5),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Combined Users + Groups List
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: myId.isEmpty
                      ? null
                      : FireStoreService.service.fetchUserGroups(myId),
                  builder: (context, groupSnap) {
                    final allGroups = (groupSnap.data?.docs ?? [])
                        .map(
                            (d) => GroupModel.fromMap(id: d.id, data: d.data()))
                        .where((g) {
                      if (_searchQuery.isEmpty) return true;
                      return g.name.toLowerCase().contains(_searchQuery) ||
                          g.description.toLowerCase().contains(_searchQuery);
                    }).toList()
                      ..sort((a, b) {
                        final ta = a.lastMessageTime ?? a.createdAt;
                        final tb = b.lastMessageTime ?? b.createdAt;
                        return tb.compareTo(ta);
                      });

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FireStoreService.service.fetchUsers(),
                      builder: (context, userSnap) {
                        if (userSnap.hasError) {
                          return Center(
                            child: Text(
                              "Error : ${userSnap.error}",
                              style: const TextStyle(color: AppColors.coral),
                            ),
                          );
                        }
                        if (!userSnap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final allUsers = userSnap.data!.docs
                            .map((e) => UserModel.fromMap(data: e.data()))
                            .where((u) {
                          if (_searchQuery.isEmpty) return true;
                          return u.name.toLowerCase().contains(_searchQuery) ||
                              u.email.toLowerCase().contains(_searchQuery);
                        }).toList();

                        final showGroups = _selectedTab == _HomeTab.all ||
                            _selectedTab == _HomeTab.groups;
                        final showChats = _selectedTab == _HomeTab.all ||
                            _selectedTab == _HomeTab.chats;

                        final groupsToShow =
                            showGroups ? allGroups : <GroupModel>[];
                        final usersToShow =
                            showChats ? allUsers : <UserModel>[];

                        if (groupsToShow.isEmpty && usersToShow.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: EdgeInsets.all(
                                      context.responsiveSize(20)),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceOf(context),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: AppColors.borderOf(context)),
                                  ),
                                  child: Icon(
                                    _selectedTab == _HomeTab.groups
                                        ? Icons.groups_outlined
                                        : Icons.forum_outlined,
                                    size: context.responsiveSize(38),
                                    color: AppColors.textMutedOf(context),
                                  ),
                                ),
                                SizedBox(height: context.responsiveSize(14)),
                                Text(
                                  _selectedTab == _HomeTab.groups
                                      ? 'No groups yet'
                                      : 'No users found',
                                  style: TextStyle(
                                    color: AppColors.textPrimaryOf(context),
                                    fontSize: context.responsiveFontSize(16),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: context.responsiveSize(6)),
                                if (_selectedTab == _HomeTab.groups)
                                  TextButton.icon(
                                    onPressed: () =>
                                        Get.toNamed(Routes.createGroup),
                                    icon: Icon(Icons.group_add_rounded,
                                        color: accent),
                                    label: Text(
                                      'Create your first group',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                else
                                  Text(
                                    'Invite friends or try another search',
                                    style: TextStyle(
                                      color: AppColors.textMutedOf(context),
                                      fontSize: context.responsiveFontSize(13),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }

                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                              context.responsiveSize(16),
                              context.responsiveSize(2),
                              context.responsiveSize(16),
                              context.responsiveSize(24)),
                          children: [
                            if (groupsToShow.isNotEmpty) ...[
                              _sectionHeader(
                                'GROUPS (${groupsToShow.length})',
                              ),
                              ...groupsToShow.map(
                                (g) => Padding(
                                  padding: EdgeInsets.only(
                                      bottom: context.responsiveSize(10)),
                                  child: _buildGroupTile(g, myId, accent),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(8)),
                            ],
                            if (usersToShow.isNotEmpty) ...[
                              if (groupsToShow.isNotEmpty)
                                _sectionHeader(
                                  'DIRECT MESSAGES (${usersToShow.length})',
                                ),
                              ...usersToShow.map(
                                (u) => Padding(
                                  padding: EdgeInsets.only(
                                      bottom: context.responsiveSize(10)),
                                  child: _buildUserTile(u, myId, accent),
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String label) {
    return Padding(
      padding: EdgeInsets.only(
          left: context.responsiveSize(6), bottom: context.responsiveSize(8)),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.textMutedOf(context),
          fontSize: context.responsiveFontSize(11),
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildGroupTile(GroupModel group, String myId, Color accent) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FireStoreService.service.fetchGroupUnreadSummary(group.id),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        int unreadCount = 0;
        for (final d in docs) {
          final data = d.data();
          final sender = data['sender']?.toString() ?? '';
          final seenBy = (data['seenBy'] is List)
              ? (data['seenBy'] as List).map((e) => e.toString()).toList()
              : <String>[];
          if (sender != myId && !seenBy.contains(myId)) {
            unreadCount++;
          }
        }

        final hasUnread = unreadCount > 0;
        final preview = group.lastMessage.isNotEmpty
            ? (group.lastMessageType == 'system'
                ? group.lastMessage
                : '${group.lastSender == myId ? "You" : group.lastSenderName}: ${group.lastMessage}')
            : '${group.members.length} members';
        final timeLabel = group.lastMessageTime != null
            ? _formatChatTime(group.lastMessageTime!.toDate())
            : '';

        return Material(
          color: AppColors.surfaceOf(context)
              .withValues(alpha: AppColors.isDark(context) ? 0.92 : 0.98),
          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(22)),
            onTap: () => Get.to(() => GroupChatScreen(group: group)),
            child: Container(
              padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(14),
                  vertical: context.responsiveSize(12)),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                border: Border.all(
                  color: hasUnread
                      ? accent.withValues(alpha: 0.65)
                      : AppColors.borderOf(context),
                  width: hasUnread ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  GroupAvatar(
                    imageData: group.image,
                    radius: context.responsiveSize(25),
                  ),
                  SizedBox(width: context.responsiveSize(14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                group.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(16),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (timeLabel.isNotEmpty)
                              Text(
                                timeLabel,
                                style: TextStyle(
                                  color: hasUnread
                                      ? accent
                                      : AppColors.textMutedOf(context),
                                  fontSize: context.responsiveFontSize(11),
                                  fontWeight: hasUnread
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: context.responsiveSize(4)),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hasUnread
                                      ? AppColors.textPrimaryOf(context)
                                      : AppColors.textSecondaryOf(context),
                                  fontSize: context.responsiveFontSize(13),
                                  fontWeight: hasUnread
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (hasUnread) ...[
                              SizedBox(width: context.responsiveSize(8)),
                              _UnreadBadge(count: unreadCount),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserTile(UserModel user, String myId, Color accent) {
    final otherId = user.email.isNotEmpty ? user.email : user.uid;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: myId.isEmpty
          ? null
          : FireStoreService.service
              .fetchChatSummary(sender: myId, receiver: otherId),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        int unreadCount = 0;
        String preview =
            user.email.isNotEmpty ? user.email : 'Tap to start a conversation';
        String timeLabel = '';
        bool isLastFromMe = false;
        bool isLastSeen = false;
        DateTime? lastSeenAt;

        if (docs.isNotEmpty) {
          final latest = docs.first.data();
          final latestSender = latest['sender']?.toString() ?? '';
          final latestType = latest['type']?.toString() ?? 'text';
          final latestMsg = latest['msg']?.toString() ?? '';
          final isSystem = latestType == 'system';
          isLastFromMe = !isSystem && latestSender == myId;
          isLastSeen = latest['status']?.toString() == 'seen';
          lastSeenAt = latest['seenAt'] is Timestamp
              ? (latest['seenAt'] as Timestamp).toDate()
              : null;
          final prefix = isLastFromMe ? 'You: ' : '';
          if (isSystem) {
            preview = '🖼 $latestMsg';
          } else if (latestType == 'call') {
            preview = _formatCallPreview(latestMsg, isLastFromMe);
          } else if (latestType == 'image') {
            preview = '$prefix📷 Photo';
          } else {
            preview = '$prefix$latestMsg';
          }

          if (latest['time'] is Timestamp) {
            timeLabel = _formatChatTime((latest['time'] as Timestamp).toDate());
          }

          for (final d in docs) {
            final data = d.data();
            final s = data['sender']?.toString() ?? '';
            final status = data['status']?.toString() ?? 'unseen';
            if (s != myId && status != 'seen') {
              unreadCount++;
            }
          }

          // Trigger a live local notification for newly arriving unread messages
          // while the user is not currently viewing this chat.
          if (!_seededPeerChats.contains(otherId)) {
            if (snap.hasData) {
              _seededPeerChats.add(otherId);
              for (final d in docs) {
                _notifiedMsgIds.add(d.id);
              }
            }
          } else if (latestSender != myId &&
              latest['status']?.toString() != 'seen' &&
              latestType != 'call' &&
              Notifications.notifications.activeChatPeerId != otherId) {
            final latestId = docs.first.id;
            if (_notifiedMsgIds.add(latestId)) {
              final body =
                  latestType == 'image' ? '📷 Sent a photo' : latestMsg;
              Notifications.notifications.showLocalNotification(
                id: latestId.hashCode & 0x7FFFFFFF,
                title: FireStoreService.formatDisplayName(
                  user.name,
                  fallbackId: otherId,
                ),
                body: body,
                isCall: false,
                payload: jsonEncode({
                  'type': 'chat',
                  'senderId': otherId,
                  'receiverId': myId,
                }),
              );
            }
          }
        }

        final hasUnread = unreadCount > 0;
        final gold = AppColors.goldOf(context);

        return Material(
          color: AppColors.surfaceOf(context)
              .withValues(alpha: AppColors.isDark(context) ? 0.9 : 0.98),
          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(22)),
            onTap: () => Get.toNamed(Routes.chat, arguments: user),
            onLongPress: () => _openHiddenPeekSheet(
              user: user,
              myId: myId,
              docs: docs,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(14),
                  vertical: context.responsiveSize(12)),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                border: Border.all(
                  color: hasUnread
                      ? accent.withValues(alpha: 0.65)
                      : AppColors.borderOf(context),
                  width: hasUnread ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  AuroraAvatar(
                    imageUrl: user.image,
                    radius: context.responsiveSize(25),
                    fallbackText: user.name.isNotEmpty ? user.name : user.email,
                  ),
                  SizedBox(width: context.responsiveSize(14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                user.name.isNotEmpty ? user.name : 'User',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(16),
                                  fontWeight: hasUnread
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                ),
                              ),
                            ),
                            if (timeLabel.isNotEmpty)
                              Text(
                                timeLabel,
                                style: TextStyle(
                                  color: hasUnread
                                      ? accent
                                      : AppColors.textMutedOf(context),
                                  fontSize: context.responsiveFontSize(11),
                                  fontWeight: hasUnread
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: context.responsiveSize(4)),
                        Row(
                          children: [
                            if (isLastFromMe) ...[
                              Icon(
                                isLastSeen
                                    ? Icons.done_all_rounded
                                    : Icons.done_rounded,
                                size: context.responsiveSize(15),
                                color: isLastSeen
                                    ? accent
                                    : AppColors.textMutedOf(context),
                              ),
                              SizedBox(width: context.responsiveSize(4)),
                            ],
                            Expanded(
                              child: Text(
                                preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: hasUnread
                                      ? AppColors.textPrimaryOf(context)
                                      : AppColors.textSecondaryOf(context),
                                  fontSize: context.responsiveFontSize(13),
                                  fontWeight: hasUnread
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (hasUnread) ...[
                              SizedBox(width: context.responsiveSize(8)),
                              _UnreadBadge(count: unreadCount),
                            ] else if (isLastFromMe && isLastSeen) ...[
                              SizedBox(width: context.responsiveSize(6)),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.responsiveSize(7),
                                  vertical: context.responsiveSize(2),
                                ),
                                decoration: BoxDecoration(
                                  color: gold.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    context.responsiveSize(10),
                                  ),
                                ),
                                child: Text(
                                  _formatSeenAgoShort(lastSeenAt),
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: context.responsiveFontSize(10),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ] else ...[
                              SizedBox(width: context.responsiveSize(8)),
                              Container(
                                padding:
                                    EdgeInsets.all(context.responsiveSize(7)),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                      context.responsiveSize(11)),
                                ),
                                child: Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: context.responsiveSize(13),
                                  color: accent,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  final int count;

  const _UnreadBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 23, minHeight: 23),
      padding: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(6),
          vertical: context.responsiveSize(2)),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        boxShadow: [
          BoxShadow(
            color: AppColors.mint.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.onMint,
          fontSize: context.responsiveFontSize(11.5),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.16)
          : AppColors.surfaceAltOf(context),
      borderRadius: BorderRadius.circular(context.responsiveSize(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
              horizontal: context.responsiveSize(16),
              vertical: context.responsiveSize(7)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            border: Border.all(
              color: selected ? accent : AppColors.borderOf(context),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? accent : AppColors.textSecondaryOf(context),
              fontSize: context.responsiveFontSize(13),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _JoinGroupDialog extends StatefulWidget {
  const _JoinGroupDialog();

  @override
  State<_JoinGroupDialog> createState() => _JoinGroupDialogState();
}

class _JoinGroupDialogState extends State<_JoinGroupDialog> {
  final TextEditingController _idCtrl = TextEditingController();
  bool _joining = false;
  String? _error;

  @override
  void dispose() {
    _idCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      _idCtrl.text = text;
      setState(() => _error = null);
    }
  }

  Future<void> _submit() async {
    final input = _idCtrl.text.trim();
    if (input.isEmpty) {
      setState(() => _error = 'Please enter a Group ID');
      return;
    }

    setState(() {
      _joining = true;
      _error = null;
    });

    try {
      final res = await FireStoreService.service.joinGroupById(input);
      if (!mounted) return;
      Navigator.pop(context, res);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.group_add_rounded, color: accent),
          SizedBox(width: context.responsiveSize(10)),
          Text(
            'Join Group by ID',
            style: TextStyle(
              color: AppColors.textPrimaryOf(context),
              fontSize: context.responsiveFontSize(19),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paste the Group ID (or full invite message) shared by a friend to join automatically.',
              style: TextStyle(
                color: AppColors.textSecondaryOf(context),
                fontSize: context.responsiveFontSize(13),
              ),
            ),
            SizedBox(height: context.responsiveSize(12)),
            TextField(
              controller: _idCtrl,
              autofocus: true,
              style: TextStyle(color: AppColors.textPrimaryOf(context)),
              decoration: InputDecoration(
                hintText: 'Enter Group ID...',
                prefixIcon: const Icon(Icons.tag_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Paste',
                  onPressed: _pasteFromClipboard,
                  icon: Icon(Icons.content_paste_rounded, color: accent),
                ),
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _joining ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondaryOf(context)),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: AppColors.isDark(context)
                ? AppColors.onMint
                : const Color(0xFFFFFFFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            ),
          ),
          onPressed: _joining ? null : _submit,
          child: _joining
              ? SizedBox(
                  width: context.responsiveSize(16),
                  height: context.responsiveSize(16),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.isDark(context)
                        ? AppColors.onMint
                        : const Color(0xFFFFFFFF),
                  ),
                )
              : const Text(
                  'Join',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
        ),
      ],
    );
  }
}
