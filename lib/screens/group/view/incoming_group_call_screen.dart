import 'dart:async';

import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/screens/group/view/group_call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class IncomingGroupCallScreen extends StatefulWidget {
  final GroupCallModel call;

  const IncomingGroupCallScreen({super.key, required this.call});

  @override
  State<IncomingGroupCallScreen> createState() =>
      _IncomingGroupCallScreenState();
}

class _IncomingGroupCallScreenState extends State<IncomingGroupCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  StreamSubscription<GroupCallModel?>? _callSub;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    CallService.service.isCallScreenOpen = true;
    _startForegroundRingtone();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);

    _callSub =
        GroupCallService.service.watchCall(widget.call.callId).listen((call) {
      if (!mounted || _closed) return;
      if (call == null || call.status != 'active') {
        _closed = true;
        Notifications.notifications.stopCallRingtone();
        Notifications.notifications.cancelCallNotification(widget.call.callId);
        Get.back();
      }
    });
  }

  Future<void> _startForegroundRingtone() async {
    final started = await Notifications.notifications.startCallRingtone();
    if (started) {
      await Notifications.notifications.cancelCallNotification(widget.call.callId);
    }
  }

  @override
  void dispose() {
    _callSub?.cancel();
    _pulseCtrl.dispose();
    Notifications.notifications.stopCallRingtone();
    if (!_closed) {
      CallService.service.isCallScreenOpen = false;
    }
    super.dispose();
  }

  void _decline() {
    if (_closed) return;
    _closed = true;
    Notifications.notifications.stopCallRingtone();
    Notifications.notifications.cancelCallNotification(widget.call.callId);
    CallService.service.isCallScreenOpen = false;
    Get.back();
  }

  void _join() {
    if (_closed) return;
    _closed = true;
    Notifications.notifications.stopCallRingtone();
    Notifications.notifications.cancelCallNotification(widget.call.callId);
    Get.off(() => GroupCallScreen(call: widget.call, isHost: false));
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(height: context.responsiveSize(52)),
              Container(
                padding:
                    EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(6)),
                decoration: BoxDecoration(
                  color: AppColors.mint.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                  border: Border.all(
                    color: AppColors.mint.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      call.isVideo
                          ? Icons.videocam_rounded
                          : Icons.call_rounded,
                      color: AppColors.mint,
                      size: context.responsiveSize(16),
                    ),
                    SizedBox(width: context.responsiveSize(6)),
                    Text(
                      call.isVideo
                          ? 'Incoming Group Video Call'
                          : 'Incoming Group Voice Call',
                      style: TextStyle(
                        color: AppColors.mint,
                        fontSize: context.responsiveFontSize(12.5),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (context, child) {
                  final scale = 0.96 + (_pulseCtrl.value * 0.08);
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      padding: EdgeInsets.all(context.responsiveSize(6)),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.auroraGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.mint.withValues(
                              alpha: 0.22 + (_pulseCtrl.value * 0.22),
                            ),
                            blurRadius: 42,
                            spreadRadius: 6,
                          ),
                        ],
                      ),
                      child: child,
                    ),
                  );
                },
                child: GroupAvatar(
                  imageData: call.groupImage,
                  radius: context.responsiveSize(68),
                ),
              ),
              SizedBox(height: context.responsiveSize(28)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(24)),
                child: Text(
                  call.groupName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(28),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(8)),
              Text(
                'Started by ${FireStoreService.formatDisplayName(call.hostName, fallbackId: call.hostId)}',
                style: TextStyle(
                  color: AppColors.textSecondaryOf(context),
                  fontSize: context.responsiveFontSize(15),
                ),
              ),
              SizedBox(height: context.responsiveSize(6)),
              Text(
                '${call.participants.length} joined • ${call.invitedMembers.length} invited',
                style: TextStyle(
                  color: AppColors.textMutedOf(context),
                  fontSize: context.responsiveFontSize(13),
                ),
              ),
              const Spacer(),
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(40), 0, context.responsiveSize(40), context.responsiveSize(56)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RoundCallAction(
                      icon: Icons.call_end_rounded,
                      label: 'Decline',
                      color: AppColors.coral,
                      onTap: _decline,
                    ),
                    _RoundCallAction(
                      icon: call.isVideo
                          ? Icons.videocam_rounded
                          : Icons.call_rounded,
                      label: 'Join',
                      color: AppColors.mint,
                      iconColor: AppColors.onMint,
                      onTap: _join,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundCallAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _RoundCallAction({
    required this.icon,
    required this.label,
    required this.color,
    this.iconColor = const Color(0xFFFFFFFF),
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: context.responsiveSize(72),
            height: context.responsiveSize(72),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.38),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: context.responsiveSize(32)),
          ),
        ),
        SizedBox(height: context.responsiveSize(10)),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textPrimaryOf(context),
            fontSize: context.responsiveFontSize(14),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
