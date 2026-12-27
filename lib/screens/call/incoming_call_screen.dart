import 'dart:async';

import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class IncomingCallScreen extends StatefulWidget {
  final CallModel call;

  const IncomingCallScreen({super.key, required this.call});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  StreamSubscription<CallModel?>? _callSub;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    CallService.service.isCallScreenOpen = true;
    _startForegroundRingtone();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _callSub = CallService.service.watchCall(widget.call.callId).listen((call) {
      if (!mounted || _handled) return;
      if (call == null ||
          call.status == 'ended' ||
          call.status == 'missed' ||
          call.status == 'declined') {
        _handled = true;
        Notifications.notifications.stopCallRingtone();
        Notifications.notifications.cancelCallNotification(widget.call.callId);
        CallService.service.isCallScreenOpen = false;
        Get.back();
      }
    });
  }

  Future<void> _startForegroundRingtone() async {
    final started = await Notifications.notifications.startCallRingtone();
    if (started) {
      // Avoid double audio if a ringing notification was already playing.
      await Notifications.notifications.cancelCallNotification(widget.call.callId);
    }
  }

  Future<void> _acceptCall() async {
    if (_handled) return;
    _handled = true;
    await _callSub?.cancel();
    await Notifications.notifications.stopCallRingtone();
    await Notifications.notifications.cancelCallNotification(widget.call.callId);
    Get.off(() => CallScreen(call: widget.call, isCaller: false));
  }

  Future<void> _declineCall() async {
    if (_handled) return;
    _handled = true;
    await _callSub?.cancel();
    await Notifications.notifications.stopCallRingtone();
    await Notifications.notifications.cancelCallNotification(widget.call.callId);
    try {
      await CallService.service.updateStatus(widget.call.callId, 'declined');
    } catch (_) {}
    CallService.service.isCallScreenOpen = false;
    if (mounted) Get.back();
  }

  @override
  void dispose() {
    _callSub?.cancel();
    _pulseController.dispose();
    Notifications.notifications.stopCallRingtone();
    if (!_handled) {
      CallService.service.isCallScreenOpen = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _declineCall();
      },
      child: Scaffold(
        body: AuroraBackground(
          child: SafeArea(
            child: Column(
              children: [
                SizedBox(height: context.responsiveSize(56)),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(6)),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        call.isVideo
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        size: context.responsiveSize(16),
                        color: AppColors.mint,
                      ),
                      SizedBox(width: context.responsiveSize(6)),
                      Text(
                        call.isVideo
                            ? 'Incoming Video Call'
                            : 'Incoming Voice Call',
                        style: TextStyle(
                          color: AppColors.mint,
                          fontSize: context.responsiveFontSize(13),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final spread = 12 + (_pulseController.value * 26);
                    return Container(
                      padding: EdgeInsets.all(context.responsiveSize(6)),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.mint.withValues(
                              alpha: 0.25 + (_pulseController.value * 0.2),
                            ),
                            blurRadius: spread,
                            spreadRadius: spread * 0.3,
                          ),
                        ],
                      ),
                      child: child,
                    );
                  },
                  child: AuroraAvatar(
                    imageUrl: call.callerImage,
                    radius: context.responsiveSize(68),
                    fallbackText: FireStoreService.formatDisplayName(
                      call.callerName,
                      fallbackId: call.callerId,
                    ),
                  ),
                ),
                SizedBox(height: context.responsiveSize(28)),
                Text(
                  FireStoreService.formatDisplayName(
                    call.callerName,
                    fallbackId: call.callerId,
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: context.responsiveFontSize(28),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: context.responsiveSize(8)),
                Text(
                  'Ringing...',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: context.responsiveFontSize(15),
                  ),
                ),
                const Spacer(flex: 2),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(48)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _CallActionCircle(
                        icon: Icons.call_end_rounded,
                        label: 'Decline',
                        color: AppColors.coral,
                        onTap: _declineCall,
                      ),
                      _CallActionCircle(
                        icon: call.isVideo
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        label: 'Accept',
                        color: AppColors.mint,
                        iconColor: AppColors.onMint,
                        onTap: _acceptCall,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.responsiveSize(54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CallActionCircle extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _CallActionCircle({
    required this.icon,
    required this.label,
    required this.color,
    this.iconColor = const Color(0xFFFFFFFF),
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: context.responsiveSize(72),
            height: context.responsiveSize(72),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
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
            color: AppColors.textSecondary,
            fontSize: context.responsiveFontSize(13),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
