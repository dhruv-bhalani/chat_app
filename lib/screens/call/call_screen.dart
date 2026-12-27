import 'dart:async';

import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart' hide navigator;
import 'package:permission_handler/permission_handler.dart';

class CallScreen extends StatefulWidget {
  final CallModel call;
  final bool isCaller;

  const CallScreen({
    super.key,
    required this.call,
    required this.isCaller,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  StreamSubscription<CallModel?>? _callSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _candidatesSub;
  final Set<String> _addedCandidateIds = {};

  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  bool _hasRemoteVideo = false;
  bool _hasLocalVideo = false;
  bool _isEnding = false;
  bool _remoteDescriptionSet = false;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  String _statusText = 'Connecting...';
  Timer? _durationTimer;
  Timer? _ringTimeout;
  int _elapsedSeconds = 0;

  String get _peerName =>
      widget.isCaller ? widget.call.receiverName : widget.call.callerName;

  String get _peerImage =>
      widget.isCaller ? widget.call.receiverImage : widget.call.callerImage;

  @override
  void initState() {
    super.initState();
    CallService.service.isCallScreenOpen = true;
    _isSpeakerOn = widget.call.isVideo;
    _statusText = widget.isCaller ? 'Calling...' : 'Connecting...';
    _initCall();
  }

  Future<bool> _ensurePermissions() async {
    final permissions = <Permission>[
      Permission.microphone,
      if (widget.call.isVideo) Permission.camera,
    ];
    final statuses = await permissions.request();
    final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
    final camGranted =
        !widget.call.isVideo || (statuses[Permission.camera]?.isGranted ?? false);

    if (!micGranted || !camGranted) {
      Get.snackbar(
        'Permission Required',
        widget.call.isVideo
            ? 'Please allow Camera and Microphone access to make video calls.'
            : 'Please allow Microphone access to make voice calls.',
      );
      return false;
    }
    return true;
  }

  Future<void> _initCall() async {
    try {
      await _localRenderer.initialize();
      await _remoteRenderer.initialize();

      final allowed = await _ensurePermissions();
      if (!allowed) {
        await _endCall(remoteStatus: widget.isCaller ? 'ended' : 'declined');
        return;
      }

      // Open local audio (and video if requested).
      final mediaConstraints = <String, dynamic>{
        'audio': true,
        'video': widget.call.isVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 640},
                'height': {'ideal': 480},
              }
            : false,
      };
      _localStream =
          await navigator.mediaDevices.getUserMedia(mediaConstraints);
      _localRenderer.srcObject = _localStream;
      if (mounted && widget.call.isVideo) {
        setState(() => _hasLocalVideo = true);
      }

      try {
        await Helper.setSpeakerphoneOn(_isSpeakerOn);
      } catch (_) {}

      _peerConnection =
          await createPeerConnection(CallService.rtcConfiguration);

      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }

      _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
        if (candidate.candidate == null) return;
        CallService.service.addCandidate(
          callId: widget.call.callId,
          isCaller: widget.isCaller,
          candidate: {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        );
      };

      _peerConnection!.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          _remoteRenderer.srcObject = event.streams.first;
          if (mounted) {
            setState(() {
              _hasRemoteVideo = widget.call.isVideo;
            });
            _startTimerIfNeeded();
          }
        }
      };

      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
        if (!mounted) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _startTimerIfNeeded();
        } else if (state ==
                RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
          if (!_isEnding) {
            _endCall(remoteStatus: 'ended');
          }
        }
      };

      _listenRemoteCandidates();

      if (widget.isCaller) {
        await _setupCaller();
      } else {
        await _setupCallee();
      }
    } catch (e) {
      if (mounted) {
        Get.snackbar('Call Error', 'Unable to connect call: $e');
      }
      await _endCall(remoteStatus: 'ended');
    }
  }

  Future<void> _setupCaller() async {
    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': widget.call.isVideo ? 1 : 0,
    });
    await _peerConnection!.setLocalDescription(offer);
    await CallService.service.setOffer(widget.call.callId, {
      'type': offer.type,
      'sdp': offer.sdp,
    });

    if (mounted) setState(() => _statusText = 'Ringing...');

    // Auto-timeout after 45s if unanswered.
    _ringTimeout = Timer(const Duration(seconds: 45), () {
      if (mounted && _durationTimer == null && !_isEnding) {
        _endCall(remoteStatus: 'missed');
      }
    });

    _callSub = CallService.service.watchCall(widget.call.callId).listen(
      (call) async {
        if (!mounted || _isEnding) return;
        if (call == null) {
          await _endCall(updateRemote: false);
          return;
        }
        if (call.status == 'declined') {
          setState(() => _statusText = 'Call declined');
          await _endCall(updateRemote: false);
          return;
        }
        if (call.status == 'ended' || call.status == 'missed') {
          await _endCall(updateRemote: false);
          return;
        }
        if (call.answer != null && !_remoteDescriptionSet) {
          _ringTimeout?.cancel();
          final answer = RTCSessionDescription(
            call.answer!['sdp']?.toString(),
            call.answer!['type']?.toString(),
          );
          await _peerConnection!.setRemoteDescription(answer);
          _remoteDescriptionSet = true;
          await _flushPendingCandidates();
          _startTimerIfNeeded();
        }
      },
    );
  }

  Future<void> _setupCallee() async {
    // Wait until offer arrives if not yet written.
    CallModel? latest = widget.call;
    if (latest.offer == null) {
      final doc = await CallService.service.callDoc(widget.call.callId).get();
      if (doc.data() != null) {
        latest = CallModel.fromMap(doc.id, doc.data()!);
      }
    }

    if (latest.offer != null) {
      await _acceptOffer(latest.offer!);
    }

    _callSub = CallService.service.watchCall(widget.call.callId).listen(
      (call) async {
        if (!mounted || _isEnding) return;
        if (call == null ||
            call.status == 'ended' ||
            call.status == 'declined' ||
            call.status == 'missed') {
          await _endCall(updateRemote: false);
          return;
        }
        if (call.offer != null && !_remoteDescriptionSet) {
          await _acceptOffer(call.offer!);
        }
      },
    );
  }

  Future<void> _acceptOffer(Map<String, dynamic> offerMap) async {
    final offer = RTCSessionDescription(
      offerMap['sdp']?.toString(),
      offerMap['type']?.toString(),
    );
    await _peerConnection!.setRemoteDescription(offer);
    _remoteDescriptionSet = true;
    await _flushPendingCandidates();

    final answer = await _peerConnection!.createAnswer();
    await _peerConnection!.setLocalDescription(answer);
    await CallService.service.setAnswer(widget.call.callId, {
      'type': answer.type,
      'sdp': answer.sdp,
    });
    _startTimerIfNeeded();
  }

  void _listenRemoteCandidates() {
    _candidatesSub = CallService.service
        .listenRemoteCandidates(
          callId: widget.call.callId,
          isCaller: widget.isCaller,
        )
        .listen((snapshot) async {
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        if (_addedCandidateIds.contains(change.doc.id)) continue;
        final data = change.doc.data();
        if (data == null || data['candidate'] == null) continue;
        _addedCandidateIds.add(change.doc.id);

        final candidate = RTCIceCandidate(
          data['candidate']?.toString(),
          data['sdpMid']?.toString(),
          data['sdpMLineIndex'] is int
              ? data['sdpMLineIndex'] as int
              : int.tryParse(data['sdpMLineIndex']?.toString() ?? ''),
        );

        if (_remoteDescriptionSet && _peerConnection != null) {
          try {
            await _peerConnection!.addCandidate(candidate);
          } catch (_) {}
        } else {
          _pendingRemoteCandidates.add(candidate);
        }
      }
    });
  }

  Future<void> _flushPendingCandidates() async {
    if (_peerConnection == null) return;
    for (final candidate in _pendingRemoteCandidates) {
      try {
        await _peerConnection!.addCandidate(candidate);
      } catch (_) {}
    }
    _pendingRemoteCandidates.clear();
  }

  void _startTimerIfNeeded() {
    if (_durationTimer != null || !mounted) return;
    _ringTimeout?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        _statusText = _formatDuration(_elapsedSeconds);
      });
    });
    setState(() {
      _statusText = _formatDuration(_elapsedSeconds);
    });
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _toggleMute() {
    final tracks = _localStream?.getAudioTracks() ?? const [];
    final nextMuted = !_isMuted;
    for (final track in tracks) {
      track.enabled = !nextMuted;
    }
    setState(() => _isMuted = nextMuted);
  }

  void _toggleCamera() {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    final nextOff = !_isCameraOff;
    for (final track in tracks) {
      track.enabled = !nextOff;
    }
    setState(() => _isCameraOff = nextOff);
  }

  Future<void> _switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isEmpty) return;
    try {
      await Helper.switchCamera(tracks.first);
    } catch (_) {}
  }

  Future<void> _toggleSpeaker() async {
    final next = !_isSpeakerOn;
    try {
      await Helper.setSpeakerphoneOn(next);
    } catch (_) {}
    if (mounted) setState(() => _isSpeakerOn = next);
  }

  Future<void> _endCall({
    bool updateRemote = true,
    String remoteStatus = 'ended',
  }) async {
    if (_isEnding) return;
    _isEnding = true;
    _ringTimeout?.cancel();
    _durationTimer?.cancel();
    await _callSub?.cancel();
    await _candidatesSub?.cancel();

    if (updateRemote) {
      try {
        await CallService.service.updateStatus(widget.call.callId, remoteStatus);
      } catch (_) {}
    }

    try {
      _localStream?.getTracks().forEach((t) => t.stop());
      await _localStream?.dispose();
    } catch (_) {}

    try {
      await _peerConnection?.close();
      await _peerConnection?.dispose();
    } catch (_) {}

    CallService.service.isCallScreenOpen = false;
    if (mounted) Get.back();
  }

  @override
  void dispose() {
    _ringTimeout?.cancel();
    _durationTimer?.cancel();
    _callSub?.cancel();
    _candidatesSub?.cancel();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    if (!_isEnding) {
      _localStream?.getTracks().forEach((t) => t.stop());
      _localStream?.dispose();
      _peerConnection?.close();
      _peerConnection?.dispose();
      CallService.service.isCallScreenOpen = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.call.isVideo;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _endCall();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (isVideo && _hasRemoteVideo)
              RTCVideoView(
                _remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              AuroraBackground(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AuroraAvatar(
                        imageUrl: _peerImage,
                        radius: 64,
                        fallbackText: _peerName,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        _peerName,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusText,
                        style: const TextStyle(
                          color: AppColors.mint,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Top bar for active video call.
            if (isVideo && _hasRemoteVideo)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          AuroraAvatar(
                            imageUrl: _peerImage,
                            radius: 18,
                            fallbackText: _peerName,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _peerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _statusText,
                                  style: const TextStyle(
                                    color: AppColors.mint,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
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
              ),
            // Local camera PiP preview.
            if (isVideo && _hasLocalVideo && !_isCameraOff)
              Positioned(
                right: 16,
                bottom: 128,
                width: 112,
                height: 156,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.mint, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: RTCVideoView(
                      _localRenderer,
                      mirror: true,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  ),
                ),
              ),
            // Floating control dock.
            Positioned(
              left: 16,
              right: 16,
              bottom: 30,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ControlButton(
                        icon: _isMuted
                            ? Icons.mic_off_rounded
                            : Icons.mic_rounded,
                        isActive: _isMuted,
                        onTap: _toggleMute,
                      ),
                      _ControlButton(
                        icon: _isSpeakerOn
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded,
                        isActive: _isSpeakerOn,
                        activeColor: AppColors.cyan,
                        onTap: _toggleSpeaker,
                      ),
                      if (isVideo) ...[
                        _ControlButton(
                          icon: _isCameraOff
                              ? Icons.videocam_off_rounded
                              : Icons.videocam_rounded,
                          isActive: _isCameraOff,
                          onTap: _toggleCamera,
                        ),
                        _ControlButton(
                          icon: Icons.cameraswitch_rounded,
                          onTap: _switchCamera,
                        ),
                      ],
                      GestureDetector(
                        onTap: () => _endCall(),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.coral,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.call_end_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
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
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final Color activeColor;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    this.isActive = false,
    this.activeColor = AppColors.iris,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: isActive
              ? activeColor.withValues(alpha: 0.25)
              : AppColors.surfaceAlt,
          shape: BoxShape.circle,
          border: Border.all(
            color: isActive ? activeColor : AppColors.border,
          ),
        ),
        child: Icon(
          icon,
          color: isActive ? activeColor : AppColors.textPrimary,
          size: 23,
        ),
      ),
    );
  }
}
