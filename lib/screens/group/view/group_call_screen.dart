import 'dart:async';

import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart' hide navigator;
import 'package:permission_handler/permission_handler.dart';
import 'package:chat_app/helper/context_extensions.dart';

class _RemotePeer {
  final String userId;
  final RTCPeerConnection pc;
  final RTCVideoRenderer renderer = RTCVideoRenderer();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? roomSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? candSub;
  bool rendererReady = false;
  bool remoteDescriptionSet = false;
  bool connected = false;
  final Set<String> addedCandidates = {};

  _RemotePeer({required this.userId, required this.pc});

  Future<void> dispose() async {
    await roomSub?.cancel();
    await candSub?.cancel();
    try {
      await pc.close();
    } catch (_) {}
    if (rendererReady) {
      try {
        await renderer.dispose();
      } catch (_) {}
    }
  }
}

class GroupCallScreen extends StatefulWidget {
  final GroupCallModel call;
  final bool isHost;

  const GroupCallScreen({
    super.key,
    required this.call,
    required this.isHost,
  });

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final Map<String, _RemotePeer> _peers = {};

  MediaStream? _localStream;
  StreamSubscription<GroupCallModel?>? _callSub;
  Timer? _timer;

  late GroupCallModel _call;
  late String _myId;
  late String _myName;

  bool _localReady = false;
  bool _micMuted = false;
  bool _cameraOff = false;
  bool _speakerOn = false;
  bool _leaving = false;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    CallService.service.isCallScreenOpen = true;
    _call = widget.call;
    _myId = GroupCallService.service.currentUserId;
    _myName = GroupCallService.service.currentUserName;
    _speakerOn = _call.isVideo;
    _initCall();
  }

  Future<void> _initCall() async {
    try {
      await [
        Permission.microphone,
        if (_call.isVideo) Permission.camera,
      ].request();

      await _localRenderer.initialize();

      final mediaConstraints = <String, dynamic>{
        'audio': true,
        'video': _call.isVideo
            ? {'facingMode': 'user', 'width': 640, 'height': 480}
            : false,
      };

      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      _localRenderer.srcObject = _localStream;
      await Helper.setSpeakerphoneOn(_speakerOn);

      if (!mounted) return;
      setState(() => _localReady = true);

      // Mark ourselves as joined in Firestore.
      await GroupCallService.service.joinCall(
        callId: _call.callId,
        userId: _myId,
        userName: _myName,
      );

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _elapsedSeconds++);
      });

      _callSub =
          GroupCallService.service.watchCall(_call.callId).listen((updated) {
        if (!mounted || _leaving) return;
        if (updated == null || updated.status != 'active') {
          _closeLocally();
          return;
        }
        setState(() => _call = updated);
        _syncMeshPeers(updated.participants);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not join group call: $e')),
      );
      _leaveCall();
    }
  }

  Future<void> _syncMeshPeers(List<String> activeParticipants) async {
    final remoteIds = activeParticipants.where((id) => id != _myId).toSet();

    // Remove departed peers.
    final toRemove = _peers.keys.where((k) => !remoteIds.contains(k)).toList();
    for (final id in toRemove) {
      final peer = _peers.remove(id);
      await peer?.dispose();
    }
    if (toRemove.isNotEmpty && mounted) setState(() {});

    // Connect to any new peers.
    for (final peerId in remoteIds) {
      if (!_peers.containsKey(peerId)) {
        await _connectToPeer(peerId);
      }
    }
  }

  Future<void> _connectToPeer(String peerId) async {
    if (_localStream == null || _peers.containsKey(peerId)) return;

    final asOfferer = GroupCallService.service.isOfferer(_myId, peerId);
    final pc = await createPeerConnection(CallService.rtcConfiguration);
    final peer = _RemotePeer(userId: peerId, pc: pc);
    _peers[peerId] = peer;

    try {
      await peer.renderer.initialize();
      peer.rendererReady = true;
    } catch (_) {}

    for (final track in _localStream!.getTracks()) {
      await pc.addTrack(track, _localStream!);
    }

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty && peer.rendererReady) {
        peer.renderer.srcObject = event.streams.first;
        peer.connected = true;
        if (mounted) setState(() {});
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        peer.connected = true;
      } else if (state ==
              RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        peer.connected = false;
      }
      if (mounted) setState(() {});
    };

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      GroupCallService.service.addRoomCandidate(
        callId: _call.callId,
        myId: _myId,
        peerId: peerId,
        asOfferer: asOfferer,
        candidate: candidate.toMap(),
      );
    };

    // Listen to remote ICE candidates.
    peer.candSub = GroupCallService.service
        .listenRoomCandidates(
      callId: _call.callId,
      myId: _myId,
      peerId: peerId,
      asOfferer: asOfferer,
    )
        .listen((snap) async {
      for (final change in snap.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final docId = change.doc.id;
        if (peer.addedCandidates.contains(docId)) continue;
        peer.addedCandidates.add(docId);

        final data = change.doc.data();
        if (data == null) continue;
        try {
          await pc.addCandidate(
            RTCIceCandidate(
              data['candidate'] as String?,
              data['sdpMid'] as String?,
              (data['sdpMLineIndex'] as num?)?.toInt(),
            ),
          );
        } catch (_) {}
      }
    });

    final roomRef =
        GroupCallService.service.roomDoc(_call.callId, _myId, peerId);

    if (asOfferer) {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      await GroupCallService.service.setRoomOffer(
        callId: _call.callId,
        myId: _myId,
        peerId: peerId,
        offer: offer.toMap(),
      );

      peer.roomSub = roomRef.snapshots().listen((doc) async {
        final data = doc.data();
        if (data == null || peer.remoteDescriptionSet) return;
        final answerMap = data['answer'];
        if (answerMap is Map) {
          peer.remoteDescriptionSet = true;
          try {
            await pc.setRemoteDescription(
              RTCSessionDescription(
                answerMap['sdp'] as String?,
                answerMap['type'] as String?,
              ),
            );
          } catch (_) {}
        }
      });
    } else {
      peer.roomSub = roomRef.snapshots().listen((doc) async {
        final data = doc.data();
        if (data == null || peer.remoteDescriptionSet) return;
        final offerMap = data['offer'];
        if (offerMap is Map) {
          peer.remoteDescriptionSet = true;
          try {
            await pc.setRemoteDescription(
              RTCSessionDescription(
                offerMap['sdp'] as String?,
                offerMap['type'] as String?,
              ),
            );
            final answer = await pc.createAnswer();
            await pc.setLocalDescription(answer);
            await GroupCallService.service.setRoomAnswer(
              callId: _call.callId,
              myId: _myId,
              peerId: peerId,
              answer: answer.toMap(),
            );
          } catch (_) {}
        }
      });
    }

    if (mounted) setState(() {});
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleMic() {
    if (_localStream == null) return;
    final next = !_micMuted;
    for (final t in _localStream!.getAudioTracks()) {
      t.enabled = !next;
    }
    setState(() => _micMuted = next);
  }

  void _toggleCamera() {
    if (_localStream == null || !_call.isVideo) return;
    final next = !_cameraOff;
    for (final t in _localStream!.getVideoTracks()) {
      t.enabled = !next;
    }
    setState(() => _cameraOff = next);
  }

  Future<void> _switchCamera() async {
    if (_localStream == null || !_call.isVideo) return;
    final tracks = _localStream!.getVideoTracks();
    if (tracks.isEmpty) return;
    await Helper.switchCamera(tracks.first);
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerOn;
    await Helper.setSpeakerphoneOn(next);
    setState(() => _speakerOn = next);
  }

  void _showParticipantsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.responsiveSize(24))),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.responsiveSize(20), context.responsiveSize(14), context.responsiveSize(20), context.responsiveSize(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: context.responsiveSize(40),
                  height: context.responsiveSize(4),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(context.responsiveSize(4)),
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(14)),
              Text(
                'Participants (${_call.participants.length})',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: context.responsiveFontSize(18),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: context.responsiveSize(10)),
              ..._call.participants.map((id) {
                final name = _call.participantNames[id] ?? id;
                final isMe = id == _myId;
                final isHost = id == _call.hostId;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AuroraAvatar(radius: context.responsiveSize(20), fallbackText: name),
                  title: Text(
                    isMe ? '$name (You)' : name,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    isHost ? 'Host' : 'Joined',
                    style: TextStyle(
                      color: AppColors.mint,
                      fontSize: context.responsiveFontSize(12),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _leaveCall({bool endForAll = false}) async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (endForAll) {
        await GroupCallService.service.endCallForAll(_call.callId);
      } else {
        await GroupCallService.service.leaveCall(
          callId: _call.callId,
          userId: _myId,
        );
      }
    } catch (_) {}
    _closeLocally();
  }

  void _closeLocally() {
    if (!mounted) return;
    CallService.service.isCallScreenOpen = false;
    Get.back();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _callSub?.cancel();
    for (final p in _peers.values) {
      p.dispose();
    }
    _peers.clear();
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _localRenderer.dispose();
    CallService.service.isCallScreenOpen = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remotePeers = _peers.values.toList();
    final totalTiles = 1 + remotePeers.length;
    final crossAxisCount = totalTiles <= 2 ? 1 : 2;
    final isHost = _call.hostId == _myId;

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(10), context.responsiveSize(16), context.responsiveSize(10)),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(context.responsiveSize(9)),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        _call.isVideo
                            ? Icons.videocam_rounded
                            : Icons.groups_rounded,
                        color: AppColors.mint,
                        size: context.responsiveSize(20),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _call.groupName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: context.responsiveFontSize(17),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${_call.participants.length} in call • ${_formatDuration(_elapsedSeconds)}',
                            style: TextStyle(
                              color: AppColors.mint,
                              fontSize: context.responsiveFontSize(12),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Participants',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surfaceAlt,
                      ),
                      onPressed: _showParticipantsSheet,
                      icon: const Icon(
                        Icons.people_outline_rounded,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              // Dynamic participant grid
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
                  child: GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: totalTiles == 1
                          ? 0.72
                          : (totalTiles == 2 ? 1.15 : 0.82),
                    ),
                    itemCount: totalTiles,
                    itemBuilder: (context, idx) {
                      if (idx == 0) {
                        return _buildLocalTile();
                      }
                      return _buildRemoteTile(remotePeers[idx - 1]);
                    },
                  ),
                ),
              ),

              // Waiting hint
              if (remotePeers.isEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: context.responsiveSize(10)),
                  child: Text(
                    'Waiting for other group members to join...',
                    style: TextStyle(
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                      fontSize: context.responsiveFontSize(13),
                    ),
                  ),
                ),

              // Bottom call dock
              Container(
                margin: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(6), context.responsiveSize(16), context.responsiveSize(18)),
                padding:
                    EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(12)),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(context.responsiveSize(28)),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _DockBtn(
                      icon: _micMuted
                          ? Icons.mic_off_rounded
                          : Icons.mic_rounded,
                      active: _micMuted,
                      onTap: _toggleMic,
                    ),
                    _DockBtn(
                      icon: _speakerOn
                          ? Icons.volume_up_rounded
                          : Icons.volume_down_rounded,
                      active: _speakerOn,
                      activeColor: AppColors.mint,
                      onTap: _toggleSpeaker,
                    ),
                    if (_call.isVideo) ...[
                      _DockBtn(
                        icon: _cameraOff
                            ? Icons.videocam_off_rounded
                            : Icons.videocam_rounded,
                        active: _cameraOff,
                        onTap: _toggleCamera,
                      ),
                      _DockBtn(
                        icon: Icons.cameraswitch_rounded,
                        active: false,
                        onTap: _switchCamera,
                      ),
                    ],
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _leaveCall(endForAll: false),
                      onLongPress:
                          isHost ? () => _leaveCall(endForAll: true) : null,
                      child: Container(
                        width: context.responsiveSize(54),
                        height: context.responsiveSize(54),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocalTile() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.responsiveSize(24)),
        border: Border.all(color: AppColors.mint.withValues(alpha: 0.45)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.responsiveSize(23)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_call.isVideo && _localReady && !_cameraOff)
              RTCVideoView(
                _localRenderer,
                mirror: true,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AuroraAvatar(radius: context.responsiveSize(40), fallbackText: _myName),
                    SizedBox(height: context.responsiveSize(10)),
                    Text(
                      _micMuted ? 'Muted' : 'Speaking...',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: context.responsiveFontSize(12.5),
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                padding:
                    EdgeInsets.symmetric(horizontal: context.responsiveSize(10), vertical: context.responsiveSize(4)),
                decoration: BoxDecoration(
                  color: const Color(0x8A000000),
                  borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$_myName (You)',
                      style: TextStyle(
                        color: const Color(0xFFFFFFFF),
                        fontSize: context.responsiveFontSize(12),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_micMuted) ...[
                      SizedBox(width: context.responsiveSize(5)),
                      Icon(Icons.mic_off_rounded,
                          size: context.responsiveSize(13), color: AppColors.coral),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteTile(_RemotePeer peer) {
    final name = _call.participantNames[peer.userId] ?? peer.userId;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.responsiveSize(24)),
        border: Border.all(
          color: peer.connected
              ? AppColors.iris.withValues(alpha: 0.55)
              : AppColors.border,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.responsiveSize(23)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_call.isVideo && peer.rendererReady && peer.connected)
              RTCVideoView(
                peer.renderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AuroraAvatar(radius: context.responsiveSize(40), fallbackText: name),
                    SizedBox(height: context.responsiveSize(10)),
                    Text(
                      peer.connected ? 'Connected' : 'Connecting...',
                      style: TextStyle(
                        color: peer.connected
                            ? AppColors.mint
                            : AppColors.textMuted,
                        fontSize: context.responsiveFontSize(12.5),
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                padding:
                    EdgeInsets.symmetric(horizontal: context.responsiveSize(10), vertical: context.responsiveSize(4)),
                decoration: BoxDecoration(
                  color: const Color(0x8A000000),
                  borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                ),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: context.responsiveFontSize(12),
                    fontWeight: FontWeight.w700,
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

class _DockBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  const _DockBtn({
    required this.icon,
    required this.active,
    this.activeColor = AppColors.coral,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: context.responsiveSize(48),
        height: context.responsiveSize(48),
        decoration: BoxDecoration(
          color: active
              ? activeColor.withValues(alpha: 0.22)
              : AppColors.surfaceAlt,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? activeColor : AppColors.border,
          ),
        ),
        child: Icon(
          icon,
          color: active ? activeColor : AppColors.textPrimary,
          size: context.responsiveSize(22),
        ),
      ),
    );
  }
}
