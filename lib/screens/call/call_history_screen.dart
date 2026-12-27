import 'dart:async';

import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/screens/group/view/group_call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide navigator;
import 'package:chat_app/helper/context_extensions.dart';

enum _CallFilter { all, missed, voice, video, groups }

class _CallHistoryEntry {
  final String id;
  final bool isGroup;
  final bool isVideo;
  final bool isOutgoing;
  final bool isMissed;
  final bool isOngoing;
  final DateTime createdAt;
  final CallModel? directCall;
  final GroupCallModel? groupCall;

  const _CallHistoryEntry({
    required this.id,
    required this.isGroup,
    required this.isVideo,
    required this.isOutgoing,
    required this.isMissed,
    required this.isOngoing,
    required this.createdAt,
    this.directCall,
    this.groupCall,
  });
}

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  final String _myId = CallService.service.currentUserId;

  StreamSubscription<List<CallModel>>? _outgoingSub;
  StreamSubscription<List<CallModel>>? _receivedSub;
  StreamSubscription<List<GroupCallModel>>? _groupSub;

  List<CallModel> _outgoingCalls = [];
  List<CallModel> _receivedCalls = [];
  List<GroupCallModel> _groupCalls = [];

  bool _outgoingLoaded = false;
  bool _receivedLoaded = false;
  bool _groupLoaded = false;
  bool _startingCall = false;
  bool _clearing = false;

  _CallFilter _filter = _CallFilter.all;

  @override
  void initState() {
    super.initState();
    _subscribeHistory();
  }

  void _subscribeHistory() {
    if (_myId.isEmpty) {
      _outgoingLoaded = true;
      _receivedLoaded = true;
      _groupLoaded = true;
      return;
    }

    _outgoingSub = CallService.service.listenOutgoingCalls(_myId).listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _outgoingCalls = list;
          _outgoingLoaded = true;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _outgoingLoaded = true);
      },
    );

    _receivedSub = CallService.service.listenReceivedCalls(_myId).listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _receivedCalls = list;
          _receivedLoaded = true;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _receivedLoaded = true);
      },
    );

    _groupSub = GroupCallService.service.listenUserGroupCalls(_myId).listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _groupCalls = list;
          _groupLoaded = true;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _groupLoaded = true);
      },
    );
  }

  @override
  void dispose() {
    _outgoingSub?.cancel();
    _receivedSub?.cancel();
    _groupSub?.cancel();
    super.dispose();
  }

  bool get _isLoading => !(_outgoingLoaded && _receivedLoaded && _groupLoaded);

  List<_CallHistoryEntry> get _allEntries {
    final seenDirect = <String>{};
    final items = <_CallHistoryEntry>[];

    for (final call in [..._outgoingCalls, ..._receivedCalls]) {
      if (!seenDirect.add(call.callId)) continue;
      final isOutgoing = call.callerId == _myId;
      final isOngoing = call.status == 'ringing' || call.status == 'accepted';
      final isMissed = call.status == 'missed' ||
          call.status == 'declined' ||
          (call.status == 'ended' && call.answeredAt == null);

      items.add(
        _CallHistoryEntry(
          id: 'direct_${call.callId}',
          isGroup: false,
          isVideo: call.isVideo,
          isOutgoing: isOutgoing,
          isMissed: isMissed && !isOngoing,
          isOngoing: isOngoing,
          createdAt: call.createdAt.toDate(),
          directCall: call,
        ),
      );
    }

    for (final gc in _groupCalls) {
      final isOutgoing = gc.hostId == _myId;
      final isOngoing = gc.status == 'active' && gc.participants.isNotEmpty;
      final joined = gc.participants.contains(_myId);
      final isMissed = !isOngoing && !isOutgoing && !joined;

      items.add(
        _CallHistoryEntry(
          id: 'group_${gc.callId}',
          isGroup: true,
          isVideo: gc.isVideo,
          isOutgoing: isOutgoing,
          isMissed: isMissed,
          isOngoing: isOngoing,
          createdAt: gc.createdAt.toDate(),
          groupCall: gc,
        ),
      );
    }

    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  List<_CallHistoryEntry> _applyFilter(List<_CallHistoryEntry> all) {
    switch (_filter) {
      case _CallFilter.all:
        return all;
      case _CallFilter.missed:
        return all.where((e) => e.isMissed).toList();
      case _CallFilter.voice:
        return all.where((e) => !e.isVideo).toList();
      case _CallFilter.video:
        return all.where((e) => e.isVideo).toList();
      case _CallFilter.groups:
        return all.where((e) => e.isGroup).toList();
    }
  }

  String _formatDateHeader(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String _formatDuration(Duration d) {
    final totalSecs = d.inSeconds < 0 ? 0 : d.inSeconds;
    final h = totalSecs ~/ 3600;
    final m = (totalSecs % 3600) ~/ 60;
    final s = totalSecs % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) return '$h:$mm:$ss';
    return '$mm:$ss';
  }

  String _peerId(CallModel call) =>
      call.callerId == _myId ? call.receiverId : call.callerId;

  String _peerName(CallModel call) {
    final name = call.callerId == _myId ? call.receiverName : call.callerName;
    return FireStoreService.formatDisplayName(name, fallbackId: _peerId(call));
  }

  String _peerImage(CallModel call) =>
      call.callerId == _myId ? call.receiverImage : call.callerImage;

  String _directStatusLabel(CallModel call, bool isOutgoing) {
    if (call.status == 'ringing') {
      return isOutgoing ? 'Ringing...' : 'Incoming...';
    }
    if (call.status == 'accepted') {
      return 'Ongoing';
    }
    if (call.status == 'declined') {
      return isOutgoing ? 'Declined' : 'You declined';
    }
    if (call.status == 'missed') {
      return isOutgoing ? 'No answer' : 'Missed';
    }
    if (call.answeredAt != null && call.endedAt != null) {
      final duration = call.endedAt!.toDate().difference(call.answeredAt!.toDate());
      final label = isOutgoing ? 'Outgoing' : 'Incoming';
      return '$label • ${_formatDuration(duration)}';
    }
    if (call.answeredAt == null) {
      return isOutgoing ? 'No answer' : 'Missed';
    }
    return isOutgoing ? 'Outgoing' : 'Incoming';
  }

  String _groupStatusLabel(GroupCallModel call, bool isOngoing) {
    if (isOngoing) {
      final count = call.participants.length;
      return 'Live • $count ${count == 1 ? 'member' : 'members'}';
    }
    final hostLabel = FireStoreService.formatDisplayName(
      call.hostName,
      fallbackId: call.hostId,
    );
    final starter = call.hostId == _myId ? 'You started' : '$hostLabel started';
    if (call.endedAt != null) {
      final duration = call.endedAt!.toDate().difference(call.createdAt.toDate());
      if (duration.inSeconds >= 1) {
        return '$starter • ${_formatDuration(duration)}';
      }
    }
    return starter;
  }

  Future<void> _deleteEntry(_CallHistoryEntry entry) async {
    try {
      if (entry.isGroup && entry.groupCall != null) {
        await GroupCallService.service.hideGroupCallForUser(
          callId: entry.groupCall!.callId,
          userId: _myId,
        );
      } else if (entry.directCall != null) {
        await CallService.service.hideCallForUser(
          callId: entry.directCall!.callId,
          userId: _myId,
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove call entry')),
      );
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Clear Call History?',
          style: TextStyle(
            color: AppColors.textPrimaryOf(ctx),
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'This removes all voice, video, and group call logs from your history. Other users will keep theirs.',
          style: TextStyle(color: AppColors.textSecondaryOf(ctx), fontSize: context.responsiveFontSize(13.5)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondaryOf(ctx)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: const Color(0xFFFFFFFF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.responsiveSize(14)),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Clear All',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _clearing = true);
    try {
      await Future.wait([
        CallService.service.clearUserCallHistory(_myId),
        GroupCallService.service.clearUserGroupCallHistory(_myId),
      ]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Call history cleared')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to clear call history')),
      );
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  Future<void> _callbackDirect(CallModel oldCall, {required bool isVideo}) async {
    if (_startingCall) return;
    setState(() => _startingCall = true);
    try {
      final peerId = _peerId(oldCall);
      UserModel receiver;

      final doc = await FirebaseFirestore.instance
          .collection('Users')
          .doc(peerId)
          .get();
      if (doc.exists && doc.data() != null) {
        receiver = UserModel.fromMap(data: doc.data()!);
        if (receiver.email.isEmpty && peerId.contains('@')) {
          receiver.email = peerId;
        }
        if (receiver.uid.isEmpty) {
          receiver.uid = doc.id;
        }
      } else {
        receiver = UserModel(
          uid: peerId,
          name: _peerName(oldCall),
          email: peerId.contains('@') ? peerId : '',
          phone: '',
          password: '',
          image: _peerImage(oldCall),
          token: '',
        );
      }

      final newCall = await CallService.service.createCall(
        receiver: receiver,
        isVideo: isVideo,
      );
      if (!mounted) return;
      Get.to(() => CallScreen(call: newCall, isCaller: true));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start call. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _startingCall = false);
    }
  }

  Future<void> _callbackGroup(
    GroupCallModel oldCall, {
    required bool isVideo,
    required bool rejoinIfActive,
  }) async {
    if (_startingCall) return;
    setState(() => _startingCall = true);
    try {
      if (rejoinIfActive &&
          oldCall.status == 'active' &&
          oldCall.participants.isNotEmpty) {
        await GroupCallService.service.joinCall(
          callId: oldCall.callId,
          userId: _myId,
          userName: GroupCallService.service.currentUserName,
        );
        if (!mounted) return;
        Get.to(
          () => GroupCallScreen(
            call: oldCall,
            isHost: oldCall.hostId == _myId,
          ),
        );
        return;
      }

      final doc = await FirebaseFirestore.instance
          .collection('Groups')
          .doc(oldCall.groupId)
          .get();
      if (!doc.exists || doc.data() == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This group is no longer available')),
        );
        return;
      }

      final group = GroupModel.fromMap(id: doc.id, data: doc.data()!);
      final newCall = await GroupCallService.service.startGroupCall(
        group: group,
        isVideo: isVideo,
      );
      if (!mounted) return;
      Get.to(() => GroupCallScreen(call: newCall, isHost: true));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start group call')),
      );
    } finally {
      if (mounted) setState(() => _startingCall = false);
    }
  }

  void _showEntryDetails(_CallHistoryEntry entry) {
    final accent = AppColors.accentOf(context);
    final isDirect = !entry.isGroup && entry.directCall != null;
    final direct = entry.directCall;
    final group = entry.groupCall;

    final title = isDirect ? _peerName(direct!) : (group?.groupName ?? 'Group');
    final typeLabel = entry.isGroup
        ? (entry.isVideo ? 'Group Video Call' : 'Group Voice Call')
        : (entry.isVideo ? 'Video Call' : 'Voice Call');
    final statusLabel = isDirect
        ? _directStatusLabel(direct!, entry.isOutgoing)
        : _groupStatusLabel(group!, entry.isOngoing);
    final dateLabel = '${_formatDateHeader(entry.createdAt)}, ${_formatTime(entry.createdAt)}';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.responsiveSize(24))),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.responsiveSize(20), context.responsiveSize(14), context.responsiveSize(20), context.responsiveSize(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: context.responsiveSize(42),
                height: context.responsiveSize(4),
                decoration: BoxDecoration(
                  color: AppColors.borderOf(ctx),
                  borderRadius: BorderRadius.circular(context.responsiveSize(10)),
                ),
              ),
              SizedBox(height: context.responsiveSize(18)),
              isDirect
                  ? AuroraAvatar(
                      imageUrl: _peerImage(direct!),
                      radius: context.responsiveSize(34),
                      fallbackText: title,
                    )
                  : GroupAvatar(
                      imageData: group?.groupImage,
                      radius: context.responsiveSize(34),
                    ),
              SizedBox(height: context.responsiveSize(12)),
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimaryOf(ctx),
                  fontSize: context.responsiveFontSize(19),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: context.responsiveSize(4)),
              Text(
                typeLabel,
                style: TextStyle(
                  color: entry.isGroup ? AppColors.iris : accent,
                  fontSize: context.responsiveFontSize(13),
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: context.responsiveSize(14)),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(context.responsiveSize(14)),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAltOf(ctx),
                  borderRadius: BorderRadius.circular(context.responsiveSize(16)),
                  border: Border.all(color: AppColors.borderOf(ctx)),
                ),
                child: Column(
                  children: [
                    _DetailRow(label: 'Status', value: statusLabel),
                    SizedBox(height: context.responsiveSize(8)),
                    _DetailRow(label: 'Time', value: dateLabel),
                    if (entry.isGroup && group != null) ...[
                      SizedBox(height: context.responsiveSize(8)),
                      _DetailRow(
                        label: 'Invited',
                        value: '${group.invitedMembers.length} members',
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: context.responsiveSize(16)),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent.withValues(alpha: 0.16),
                        foregroundColor: accent,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: context.responsiveSize(12)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                          side: BorderSide(color: accent.withValues(alpha: 0.45)),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        if (isDirect) {
                          _callbackDirect(direct!, isVideo: false);
                        } else if (group != null) {
                          _callbackGroup(
                            group,
                            isVideo: false,
                            rejoinIfActive: entry.isOngoing && !entry.isVideo,
                          );
                        }
                      },
                      icon: Icon(Icons.call_rounded, size: context.responsiveSize(18)),
                      label: Text(
                        entry.isOngoing && !entry.isVideo ? 'Join' : 'Voice',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cyan.withValues(alpha: 0.16),
                        foregroundColor: AppColors.cyan,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: context.responsiveSize(12)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                          side: BorderSide(
                            color: AppColors.cyan.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        if (isDirect) {
                          _callbackDirect(direct!, isVideo: true);
                        } else if (group != null) {
                          _callbackGroup(
                            group,
                            isVideo: true,
                            rejoinIfActive: entry.isOngoing && entry.isVideo,
                          );
                        }
                      },
                      icon: Icon(Icons.videocam_rounded, size: context.responsiveSize(18)),
                      label: Text(
                        entry.isOngoing && entry.isVideo ? 'Join' : 'Video',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  IconButton(
                    tooltip: 'Delete entry',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.coral.withValues(alpha: 0.14),
                      foregroundColor: AppColors.coral,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                        side: BorderSide(
                          color: AppColors.coral.withValues(alpha: 0.35),
                        ),
                      ),
                      padding: EdgeInsets.all(context.responsiveSize(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _deleteEntry(entry);
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: context.responsiveSize(20)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    final all = _allEntries;
    final filtered = _applyFilter(all);
    final missedCount = all.where((e) => e.isMissed).length;
    final groupCount = all.where((e) => e.isGroup).length;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(12), context.responsiveSize(16), context.responsiveSize(8)),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAltOf(context),
                        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: IconButton(
                        onPressed: () => Get.back(),
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.textPrimaryOf(context),
                          size: context.responsiveSize(18),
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
                              'Call History',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(23),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            all.isEmpty
                                ? 'Voice, video & group calls'
                                : '${all.length} total • $missedCount missed • $groupCount group',
                            style: TextStyle(
                              color: AppColors.textMutedOf(context),
                              fontSize: context.responsiveFontSize(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (all.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.coral.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                          border: Border.all(
                            color: AppColors.coral.withValues(alpha: 0.35),
                          ),
                        ),
                        child: IconButton(
                          tooltip: 'Clear all history',
                          onPressed: _clearing ? null : _confirmClearAll,
                          icon: _clearing
                              ? SizedBox(
                                  width: context.responsiveSize(18),
                                  height: context.responsiveSize(18),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.coral,
                                  ),
                                )
                              : Icon(
                                  Icons.delete_sweep_rounded,
                                  color: AppColors.coral,
                                  size: context.responsiveSize(21),
                                ),
                        ),
                      ),
                  ],
                ),
              ),

              // Filter chips
              SizedBox(
                height: context.responsiveSize(44),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(16)),
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _filter == _CallFilter.all,
                      color: accent,
                      onTap: () => setState(() => _filter = _CallFilter.all),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChip(
                      label: missedCount > 0 ? 'Missed ($missedCount)' : 'Missed',
                      selected: _filter == _CallFilter.missed,
                      color: AppColors.coral,
                      onTap: () => setState(() => _filter = _CallFilter.missed),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChip(
                      label: 'Voice',
                      selected: _filter == _CallFilter.voice,
                      color: accent,
                      onTap: () => setState(() => _filter = _CallFilter.voice),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChip(
                      label: 'Video',
                      selected: _filter == _CallFilter.video,
                      color: AppColors.cyan,
                      onTap: () => setState(() => _filter = _CallFilter.video),
                    ),
                    SizedBox(width: context.responsiveSize(8)),
                    _FilterChip(
                      label: 'Groups',
                      selected: _filter == _CallFilter.groups,
                      color: AppColors.iris,
                      onTap: () => setState(() => _filter = _CallFilter.groups),
                    ),
                  ],
                ),
              ),

              SizedBox(height: context.responsiveSize(8)),

              // Content
              Expanded(
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(color: accent),
                      )
                    : filtered.isEmpty
                        ? _buildEmptyState(context)
                        : _buildHistoryList(filtered),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final String title;
    final String subtitle;
    final IconData icon;

    switch (_filter) {
      case _CallFilter.missed:
        icon = Icons.call_missed_rounded;
        title = 'No missed calls';
        subtitle = 'You are all caught up on your calls.';
        break;
      case _CallFilter.voice:
        icon = Icons.call_rounded;
        title = 'No voice calls yet';
        subtitle = 'Start a voice call from any chat or group.';
        break;
      case _CallFilter.video:
        icon = Icons.videocam_outlined;
        title = 'No video calls yet';
        subtitle = 'Make a video call from any chat or group.';
        break;
      case _CallFilter.groups:
        icon = Icons.groups_outlined;
        title = 'No group calls yet';
        subtitle = 'Start a group voice or video call inside a group.';
        break;
      case _CallFilter.all:
        icon = Icons.history_rounded;
        title = 'No call history yet';
        subtitle = 'Your voice, video, and group calls will appear here.';
        break;
    }

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(36)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(context.responsiveSize(20)),
              decoration: BoxDecoration(
                color: AppColors.surfaceAltOf(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Icon(
                icon,
                size: context.responsiveSize(40),
                color: AppColors.textMutedOf(context),
              ),
            ),
            SizedBox(height: context.responsiveSize(16)),
            Text(
              title,
              style: TextStyle(
                color: AppColors.textPrimaryOf(context),
                fontSize: context.responsiveFontSize(18),
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: context.responsiveSize(6)),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondaryOf(context),
                fontSize: context.responsiveFontSize(13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryList(List<_CallHistoryEntry> entries) {
    final widgets = <Widget>[];
    String? lastHeader;

    for (final entry in entries) {
      final header = _formatDateHeader(entry.createdAt);
      if (header != lastHeader) {
        lastHeader = header;
        widgets.add(
          Padding(
            padding: EdgeInsets.fromLTRB(context.responsiveSize(4), context.responsiveSize(12), context.responsiveSize(4), context.responsiveSize(6)),
            child: Text(
              header,
              style: TextStyle(
                color: AppColors.textMutedOf(context),
                fontSize: context.responsiveFontSize(12.5),
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ),
        );
      }
      widgets.add(_buildEntryCard(entry));
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(context.responsiveSize(16), 0, context.responsiveSize(16), context.responsiveSize(24)),
      children: widgets,
    );
  }

  Widget _buildEntryCard(_CallHistoryEntry entry) {
    final accent = AppColors.accentOf(context);
    final isDirect = !entry.isGroup && entry.directCall != null;
    final direct = entry.directCall;
    final group = entry.groupCall;

    final name = isDirect ? _peerName(direct!) : (group?.groupName ?? 'Group');
    final statusText = isDirect
        ? _directStatusLabel(direct!, entry.isOutgoing)
        : _groupStatusLabel(group!, entry.isOngoing);
    final timeText = _formatTime(entry.createdAt);

    final IconData statusIcon;
    final Color statusColor;
    if (entry.isOngoing) {
      statusIcon = entry.isGroup
          ? Icons.groups_rounded
          : (entry.isVideo ? Icons.videocam_rounded : Icons.call_rounded);
      statusColor = accent;
    } else if (entry.isGroup) {
      statusIcon = Icons.groups_rounded;
      statusColor = entry.isMissed ? AppColors.coral : AppColors.iris;
    } else if (entry.isMissed) {
      statusIcon = entry.isOutgoing
          ? Icons.call_missed_outgoing_rounded
          : Icons.call_missed_rounded;
      statusColor = AppColors.coral;
    } else if (entry.isOutgoing) {
      statusIcon = Icons.call_made_rounded;
      statusColor = AppColors.cyan;
    } else {
      statusIcon = Icons.call_received_rounded;
      statusColor = accent;
    }

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: EdgeInsets.symmetric(vertical: context.responsiveSize(5)),
        padding: EdgeInsets.only(right: context.responsiveSize(22)),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.coral.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          border: Border.all(color: AppColors.coral.withValues(alpha: 0.4)),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.coral),
      ),
      onDismissed: (_) => _deleteEntry(entry),
      child: Container(
        margin: EdgeInsets.symmetric(vertical: context.responsiveSize(5)),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          border: Border.all(
            color: entry.isOngoing
                ? accent.withValues(alpha: 0.55)
                : (entry.isMissed
                    ? AppColors.coral.withValues(alpha: 0.3)
                    : AppColors.borderOf(context)),
          ),
        ),
        child: Material(
          color: const Color(0x00000000),
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(18)),
            onTap: () => _showEntryDetails(entry),
            onLongPress: () => _showEntryDetails(entry),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(12)),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      isDirect
                          ? AuroraAvatar(
                              imageUrl: _peerImage(direct!),
                              radius: context.responsiveSize(25),
                              fallbackText: name,
                            )
                          : GroupAvatar(
                              imageData: group?.groupImage,
                              radius: context.responsiveSize(25),
                            ),
                      if (entry.isOngoing)
                        Positioned(
                          right: -1,
                          bottom: -1,
                          child: Container(
                            width: context.responsiveSize(13),
                            height: context.responsiveSize(13),
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.surfaceOf(context),
                                width: context.responsiveSize(2),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(width: context.responsiveSize(13)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: entry.isMissed
                                      ? AppColors.coral
                                      : AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(15.5),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (entry.isGroup) ...[
                              SizedBox(width: context.responsiveSize(6)),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.responsiveSize(6),
                                  vertical: context.responsiveSize(2),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.iris.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(context.responsiveSize(8)),
                                ),
                                child: Text(
                                  'GROUP',
                                  style: TextStyle(
                                    color: AppColors.iris,
                                    fontSize: context.responsiveFontSize(9.5),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        SizedBox(height: context.responsiveSize(4)),
                        Row(
                          children: [
                            Icon(statusIcon, size: context.responsiveSize(15), color: statusColor),
                            SizedBox(width: context.responsiveSize(5)),
                            Flexible(
                              child: Text(
                                statusText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: entry.isOngoing
                                      ? accent
                                      : (entry.isMissed
                                          ? AppColors.coral
                                          : AppColors.textSecondaryOf(context)),
                                  fontSize: context.responsiveFontSize(12.5),
                                  fontWeight: entry.isOngoing
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            Text(
                              '  •  $timeText',
                              style: TextStyle(
                                color: AppColors.textMutedOf(context),
                                fontSize: context.responsiveFontSize(11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(8)),
                  entry.isOngoing && entry.isGroup && group != null
                      ? TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: accent.withValues(alpha: 0.16),
                            foregroundColor: accent,
                            padding: EdgeInsets.symmetric(
                              horizontal: context.responsiveSize(12),
                              vertical: context.responsiveSize(6),
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                            ),
                          ),
                          onPressed: () => _callbackGroup(
                            group,
                            isVideo: group.isVideo,
                            rejoinIfActive: true,
                          ),
                          child: Text(
                            'Join',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: context.responsiveFontSize(12.5),
                            ),
                          ),
                        )
                      : IconButton(
                          tooltip: entry.isVideo
                              ? 'Call back (Video)'
                              : 'Call back (Voice)',
                          onPressed: _startingCall
                              ? null
                              : () {
                                  if (isDirect) {
                                    _callbackDirect(
                                      direct!,
                                      isVideo: entry.isVideo,
                                    );
                                  } else if (group != null) {
                                    _callbackGroup(
                                      group,
                                      isVideo: group.isVideo,
                                      rejoinIfActive: entry.isOngoing,
                                    );
                                  }
                                },
                          style: IconButton.styleFrom(
                            backgroundColor: (entry.isVideo
                                    ? AppColors.cyan
                                    : accent)
                                .withValues(alpha: 0.14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                            ),
                          ),
                          icon: Icon(
                            entry.isVideo
                                ? Icons.videocam_rounded
                                : Icons.call_rounded,
                            color: entry.isVideo ? AppColors.cyan : accent,
                            size: context.responsiveSize(20),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? color.withValues(alpha: 0.16)
          : AppColors.surfaceAltOf(context),
      borderRadius: BorderRadius.circular(context.responsiveSize(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(7)),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            border: Border.all(
              color: selected ? color : AppColors.borderOf(context),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? color : AppColors.textSecondaryOf(context),
              fontSize: context.responsiveFontSize(12.5),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.textMutedOf(context),
            fontSize: context.responsiveFontSize(13),
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: context.responsiveSize(12)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppColors.textPrimaryOf(context),
              fontSize: context.responsiveFontSize(13),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
