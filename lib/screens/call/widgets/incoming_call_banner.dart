import 'dart:async';

import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/screens/call/incoming_call_screen.dart';
import 'package:chat_app/screens/group/view/group_call_screen.dart';
import 'package:chat_app/screens/group/view/incoming_group_call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Displays incoming 1-to-1 and group calls as a compact floating side banner
/// instead of hijacking the entire screen immediately. Tapping the banner
/// expands to the full-screen incoming call screen.
class IncomingCallBanner {
  IncomingCallBanner._();

  static OverlayEntry? _activeEntry;
  static String? _activeCallId;

  static void dismiss({bool stopRingtone = false}) {
    _activeEntry?.remove();
    _activeEntry = null;
    _activeCallId = null;
    if (stopRingtone) {
      Notifications.notifications.stopCallRingtone();
    }
  }

  static void showDirectCall(CallModel call) {
    if (_activeCallId == call.callId) return;
    final overlay = Get.overlayContext != null
        ? Overlay.maybeOf(Get.overlayContext!)
        : null;
    if (overlay == null) {
      Get.to(() => IncomingCallScreen(call: call));
      return;
    }

    dismiss();
    _activeCallId = call.callId;
    Notifications.notifications.startCallRingtone();

    final entry = OverlayEntry(
      builder: (_) => _IncomingBannerOverlay(
        title: FireStoreService.formatDisplayName(
          call.callerName,
          fallbackId: call.callerId,
        ),
        subtitle: call.isVideo ? 'Incoming video call' : 'Incoming voice call',
        isVideo: call.isVideo,
        callId: call.callId,
        isGroup: false,
        onExpand: () {
          dismiss();
          Get.to(() => IncomingCallScreen(call: call));
        },
        onAccept: () async {
          dismiss(stopRingtone: true);
          await Notifications.notifications.cancelCallNotification(call.callId);
          Get.to(() => CallScreen(call: call, isCaller: false));
        },
        onDecline: () async {
          dismiss(stopRingtone: true);
          await Notifications.notifications.cancelCallNotification(call.callId);
          await CallService.service.updateStatus(call.callId, 'declined');
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  static void showGroupCall(GroupCallModel call) {
    if (_activeCallId == call.callId) return;
    final overlay = Get.overlayContext != null
        ? Overlay.maybeOf(Get.overlayContext!)
        : null;
    if (overlay == null) {
      Get.to(() => IncomingGroupCallScreen(call: call));
      return;
    }

    dismiss();
    _activeCallId = call.callId;
    Notifications.notifications.startCallRingtone();

    final hostName = FireStoreService.formatDisplayName(
      call.hostName,
      fallbackId: call.hostId,
    );
    final entry = OverlayEntry(
      builder: (_) => _IncomingBannerOverlay(
        title: call.groupName,
        subtitle:
            '$hostName • ${call.isVideo ? "Group video call" : "Group voice call"}',
        isVideo: call.isVideo,
        callId: call.callId,
        isGroup: true,
        onExpand: () {
          dismiss();
          Get.to(() => IncomingGroupCallScreen(call: call));
        },
        onAccept: () async {
          dismiss(stopRingtone: true);
          await Notifications.notifications.cancelCallNotification(call.callId);
          Get.to(() => GroupCallScreen(call: call, isHost: false));
        },
        onDecline: () async {
          dismiss(stopRingtone: true);
          await Notifications.notifications.cancelCallNotification(call.callId);
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _IncomingBannerOverlay extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isVideo;
  final String callId;
  final bool isGroup;
  final VoidCallback onExpand;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _IncomingBannerOverlay({
    required this.title,
    required this.subtitle,
    required this.isVideo,
    required this.callId,
    required this.isGroup,
    required this.onExpand,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  State<_IncomingBannerOverlay> createState() => _IncomingBannerOverlayState();
}

class _IncomingBannerOverlayState extends State<_IncomingBannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideCtrl;
  StreamSubscription<CallModel?>? _directSub;
  StreamSubscription<GroupCallModel?>? _groupSub;

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..forward();

    if (widget.isGroup) {
      _groupSub = GroupCallService.service
          .watchCall(widget.callId)
          .listen((call) {
        if (call == null || call.status != 'active') {
          Notifications.notifications.cancelCallNotification(widget.callId);
          IncomingCallBanner.dismiss(stopRingtone: true);
        }
      });
    } else {
      _directSub = CallService.service.watchCall(widget.callId).listen((call) {
        if (call == null || call.status != 'ringing') {
          Notifications.notifications.cancelCallNotification(widget.callId);
          IncomingCallBanner.dismiss(stopRingtone: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _directSub?.cancel();
    _groupSub?.cancel();
    _slideCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);
    final slideAnim = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic),
    );

    return Positioned(
      top: MediaQuery.paddingOf(context).top + context.responsiveSize(10),
      right: context.responsiveSize(12),
      left: context.responsiveSize(28),
      child: SlideTransition(
        position: slideAnim,
        child: Material(
          color: const Color(0x00000000),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(22)),
            onTap: widget.onExpand,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: context.responsiveSize(12),
                vertical: context.responsiveSize(10),
              ),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                border: Border.all(
                  color: gold.withValues(alpha: 0.55),
                  width: 1.3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF000000).withValues(alpha: 0.50),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: accent.withValues(alpha: 0.18),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: Row(
                children: [
                  AuroraAvatar(
                    radius: context.responsiveSize(20),
                    fallbackText: widget.title,
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: context.responsiveFontSize(14),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(2)),
                        Text(
                          '${widget.subtitle} • Tap to expand',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: gold,
                            fontSize: context.responsiveFontSize(10.5),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(6)),
                  _BannerCircleAction(
                    icon: Icons.call_end_rounded,
                    color: AppColors.coral,
                    tooltip: 'Decline',
                    onTap: widget.onDecline,
                  ),
                  SizedBox(width: context.responsiveSize(8)),
                  _BannerCircleAction(
                    icon: widget.isVideo
                        ? Icons.videocam_rounded
                        : Icons.call_rounded,
                    color: AppColors.emerald,
                    tooltip: 'Answer',
                    onTap: widget.onAccept,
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

class _BannerCircleAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _BannerCircleAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: context.responsiveSize(36),
            height: context.responsiveSize(36),
            child: Icon(
              icon,
              color: const Color(0xFFFFFFFF),
              size: context.responsiveSize(18),
            ),
          ),
        ),
      ),
    );
  }
}
