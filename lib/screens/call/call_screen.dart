import 'dart:async';

import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart' hide navigator;
import 'package:permission_handler/permission_handler.dart';
import 'package:chat_app/helper/context_extensions.dart';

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

  bool _isVideo = false;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  bool _hasRemoteVideo = false;
  bool _hasLocalVideo = false;
  bool _isEnding = false;
  bool _remoteDescriptionSet = false;
  bool _videoUpgradeInProgress = false;
  bool _videoRequestPending = false;
  bool _videoDialogOpen = false;
  String? _handledDeclineKey;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  String _statusText = 'Connecting...';
  Timer? _durationTimer;
  Timer? _ringTimeout;
  int _elapsedSeconds = 0;
  int _iceRestartAttempts = 0;
  static const int _maxIceRestarts = 3;
  String? _lastOfferSdp;
  String? _lastAnswerSdp;

  String get _peerName => widget.isCaller
      ? FireStoreService.formatDisplayName(
          widget.call.receiverName,
          fallbackId: widget.call.receiverId,
        )
      : FireStoreService.formatDisplayName(
          widget.call.callerName,
          fallbackId: widget.call.callerId,
        );

  String get _peerImage =>
      widget.isCaller ? widget.call.receiverImage : widget.call.callerImage;

  @override
  void initState() {
    super.initState();
    CallService.service.isCallScreenOpen = true;
    _isVideo = widget.call.isVideo;
    _isSpeakerOn = _isVideo;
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
        }
        if (mounted) {
          final isVideoTrack = event.track.kind == 'video' ||
              (_remoteRenderer.srcObject?.getVideoTracks().isNotEmpty ?? false);
          if (isVideoTrack) {
            setState(() {
              _isVideo = true;
              _hasRemoteVideo = true;
            });
          } else if (_isVideo) {
            setState(() {
              _hasRemoteVideo = true;
            });
          }
          _startTimerIfNeeded();
        }
      };

      _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) {
        debugPrint('WebRTC ICE state: $state');
        if (!mounted || _isEnding) return;
        if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
            state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
          _iceRestartAttempts = 0;
          if (_durationTimer != null) {
            setState(() => _statusText = _formatDuration(_elapsedSeconds));
          } else {
            _startTimerIfNeeded();
          }
        }
      };

      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
        debugPrint('WebRTC connection state: $state');
        if (!mounted || _isEnding) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _iceRestartAttempts = 0;
          _startTimerIfNeeded();
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          // Do NOT end the call on transient network drops — keep alive and try reconnecting.
          setState(() => _statusText = 'Reconnecting...');
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          // Never kill the call abruptly at ~15s ICE timeout; attempt ICE restart instead.
          _attemptIceRestart();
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
        _handleVideoUpgradeState(call);
        if (call.answer != null) {
          final answerSdp = call.answer!['sdp']?.toString();
          if (answerSdp != null &&
              answerSdp.isNotEmpty &&
              answerSdp != _lastAnswerSdp) {
            _ringTimeout?.cancel();
            _lastAnswerSdp = answerSdp;
            final answer = RTCSessionDescription(
              answerSdp,
              call.answer!['type']?.toString(),
            );
            await _peerConnection!.setRemoteDescription(answer);
            _remoteDescriptionSet = true;
            await _flushPendingCandidates();
            _startTimerIfNeeded();
          }
        }
      },
    );
  }

  Future<void> _attemptIceRestart() async {
    if (_isEnding || _peerConnection == null) return;
    if (_iceRestartAttempts >= _maxIceRestarts) {
      if (mounted) {
        setState(() => _statusText = 'Weak network • Still connected');
      }
      return;
    }
    _iceRestartAttempts++;
    if (mounted) {
      setState(() => _statusText = 'Reconnecting...');
    }
    try {
      await _peerConnection!.restartIce();
      if (widget.isCaller) {
        final offer = await _peerConnection!.createOffer({
          'iceRestart': true,
          'offerToReceiveAudio': 1,
          'offerToReceiveVideo': _isVideo ? 1 : 0,
        });
        await _peerConnection!.setLocalDescription(offer);
        _lastOfferSdp = offer.sdp;
        await CallService.service.setOffer(widget.call.callId, {
          'type': offer.type,
          'sdp': offer.sdp,
        });
      }
    } catch (e) {
      debugPrint('ICE restart error: $e');
    }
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
        _handleVideoUpgradeState(call);
        if (call.offer != null) {
          final offerSdp = call.offer!['sdp']?.toString();
          if (offerSdp != null &&
              offerSdp.isNotEmpty &&
              offerSdp != _lastOfferSdp) {
            await _acceptOffer(call.offer!);
          }
        }
      },
    );
  }

  Future<void> _acceptOffer(Map<String, dynamic> offerMap) async {
    final offerSdp = offerMap['sdp']?.toString();
    _lastOfferSdp = offerSdp;
    final offer = RTCSessionDescription(
      offerSdp,
      offerMap['type']?.toString(),
    );
    await _peerConnection!.setRemoteDescription(offer);
    _remoteDescriptionSet = true;
    await _flushPendingCandidates();

    final answer = await _peerConnection!.createAnswer();
    await _peerConnection!.setLocalDescription(answer);
    _lastAnswerSdp = answer.sdp;
    await CallService.service.setAnswer(widget.call.callId, {
      'type': answer.type,
      'sdp': answer.sdp,
    });
    _startTimerIfNeeded();
  }

  Future<void> _requestVideoUpgrade() async {
    if (_isVideo || _videoRequestPending || _videoUpgradeInProgress) return;

    final camStatus = await Permission.camera.request();
    if (!camStatus.isGranted) {
      Get.snackbar(
        'Camera Permission',
        'Please allow Camera access to switch to a video call.',
      );
      return;
    }

    setState(() => _videoRequestPending = true);
    try {
      await CallService.service.requestVideoUpgrade(
        callId: widget.call.callId,
        requesterId: CallService.service.currentUserId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Waiting for video call approval...')),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _videoRequestPending = false);
    }
  }

  void _handleVideoUpgradeState(CallModel call) {
    final myId = CallService.service.currentUserId;
    final req = call.videoRequest;
    final reqFrom = req?['from']?.toString() ?? '';
    final reqStatus = req?['status']?.toString() ?? '';

    if (call.isVideo && !_isVideo && !_videoUpgradeInProgress) {
      _enableVideoUpgrade(sendRenegotiationOffer: widget.isCaller);
      return;
    }

    if (reqStatus == 'pending' &&
        reqFrom.isNotEmpty &&
        reqFrom != myId &&
        !_isVideo &&
        !_videoDialogOpen) {
      _showVideoUpgradePrompt();
      return;
    }

    if (reqStatus == 'declined' && reqFrom == myId && _videoRequestPending) {
      final key = '${call.callId}_${req?['requestedAt']}';
      if (_handledDeclineKey != key) {
        _handledDeclineKey = key;
        if (mounted) {
          setState(() => _videoRequestPending = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$_peerName declined the video call')),
          );
        }
      }
    }
  }

  Future<void> _showVideoUpgradePrompt() async {
    if (!mounted || _videoDialogOpen) return;
    _videoDialogOpen = true;

    final accept = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceOf(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.responsiveSize(22)),
          side: BorderSide(color: AppColors.borderOf(ctx)),
        ),
        title: Row(
          children: [
            Icon(
              Icons.videocam_rounded,
              color: AppColors.accentOf(ctx),
              size: ctx.responsiveSize(24),
            ),
            SizedBox(width: ctx.responsiveSize(10)),
            Expanded(
              child: Text(
                'Switch to Video Call?',
                style: TextStyle(
                  color: AppColors.textPrimaryOf(ctx),
                  fontSize: ctx.responsiveFontSize(18),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '$_peerName wants to switch this voice call to a video call.',
          style: TextStyle(
            color: AppColors.textSecondaryOf(ctx),
            fontSize: ctx.responsiveFontSize(14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Decline',
              style: TextStyle(
                color: AppColors.coral,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentOf(ctx),
              foregroundColor: AppColors.onMint,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ctx.responsiveSize(14)),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: Icon(Icons.videocam_rounded, size: ctx.responsiveSize(18)),
            label: const Text(
              'Accept',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    _videoDialogOpen = false;
    if (accept != true) {
      await CallService.service.respondVideoUpgrade(
        callId: widget.call.callId,
        accept: false,
      );
      return;
    }

    final camStatus = await Permission.camera.request();
    if (!camStatus.isGranted) {
      await CallService.service.respondVideoUpgrade(
        callId: widget.call.callId,
        accept: false,
      );
      Get.snackbar(
        'Camera Permission',
        'Please allow Camera access to accept the video call.',
      );
      return;
    }

    await _enableVideoUpgrade(sendRenegotiationOffer: widget.isCaller);
    await CallService.service.respondVideoUpgrade(
      callId: widget.call.callId,
      accept: true,
    );
  }

  Future<void> _enableVideoUpgrade({
    required bool sendRenegotiationOffer,
  }) async {
    if (_videoUpgradeInProgress || _peerConnection == null || _isEnding) return;
    _videoUpgradeInProgress = true;

    try {
      final hasLocalVideoTrack =
          _localStream?.getVideoTracks().isNotEmpty ?? false;
      if (!hasLocalVideoTrack) {
        final videoStream = await navigator.mediaDevices.getUserMedia({
          'audio': false,
          'video': {
            'facingMode': 'user',
            'width': {'ideal': 640},
            'height': {'ideal': 480},
          },
        });
        final videoTrack = videoStream.getVideoTracks().first;
        await _localStream?.addTrack(videoTrack);
        await _peerConnection!.addTrack(videoTrack, _localStream!);
        _localRenderer.srcObject = _localStream;
      }

      _isSpeakerOn = true;
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isVideo = true;
          _hasLocalVideo = true;
          _isCameraOff = false;
          _videoRequestPending = false;
        });
      }

      // Caller always sends the renegotiation offer to avoid glare.
      if (sendRenegotiationOffer) {
        final offer = await _peerConnection!.createOffer({
          'offerToReceiveAudio': 1,
          'offerToReceiveVideo': 1,
        });
        await _peerConnection!.setLocalDescription(offer);
        _lastOfferSdp = offer.sdp;
        await CallService.service.setOffer(widget.call.callId, {
          'type': offer.type,
          'sdp': offer.sdp,
        });
      }
    } catch (e) {
      debugPrint('Video upgrade error: $e');
      if (mounted) {
        setState(() => _videoRequestPending = false);
      }
    } finally {
      _videoUpgradeInProgress = false;
    }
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
    final isVideo = _isVideo;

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
                        radius: context.responsiveSize(64),
                        fallbackText: _peerName,
                      ),
                      SizedBox(height: context.responsiveSize(24)),
                      Text(
                        _peerName,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: context.responsiveFontSize(28),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: context.responsiveSize(8)),
                      Text(
                        _statusText,
                        style: TextStyle(
                          color: AppColors.mint,
                          fontSize: context.responsiveFontSize(16),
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
                    padding: EdgeInsets.symmetric(
                      horizontal: context.responsiveSize(18),
                      vertical: context.responsiveSize(12),
                    ),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.responsiveSize(16),
                        vertical: context.responsiveSize(10),
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(context.responsiveSize(18)),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          AuroraAvatar(
                            imageUrl: _peerImage,
                            radius: context.responsiveSize(18),
                            fallbackText: _peerName,
                          ),
                          SizedBox(width: context.responsiveSize(10)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _peerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: context.responsiveFontSize(15),
                                  ),
                                ),
                                Text(
                                  _statusText,
                                  style: TextStyle(
                                    color: AppColors.mint,
                                    fontSize: context.responsiveFontSize(12),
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
                width: context.responsiveSize(112),
                height: context.responsiveSize(156),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(context.responsiveSize(18)),
                    border: Border.all(color: AppColors.mint, width: context.responsiveSize(1.8)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF000000).withValues(alpha: 0.45),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(context.responsiveSize(16)),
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
                  padding: EdgeInsets.symmetric(
                    horizontal: context.responsiveSize(14),
                    vertical: context.responsiveSize(12),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(context.responsiveSize(28)),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF000000).withValues(alpha: 0.4),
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
                      ] else ...[
                        _ControlButton(
                          icon: _videoRequestPending
                              ? Icons.hourglass_top_rounded
                              : Icons.videocam_rounded,
                          isActive: _videoRequestPending,
                          activeColor: AppColors.mint,
                          onTap: _requestVideoUpgrade,
                        ),
                      ],
                      GestureDetector(
                        onTap: () => _endCall(),
                        child: Container(
                          width: context.responsiveSize(56),
                          height: context.responsiveSize(56),
                          decoration: const BoxDecoration(
                            color: AppColors.coral,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.call_end_rounded,
                            color: const Color(0xFFFFFFFF),
                            size: context.responsiveSize(26),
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
        width: context.responsiveSize(50),
        height: context.responsiveSize(50),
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
          size: context.responsiveSize(23),
        ),
      ),
    );
  }
}
