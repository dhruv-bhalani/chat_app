import 'dart:convert';

import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/call/call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class UserProfileScreen extends StatefulWidget {
  final UserModel user;
  final bool openedFromChat;

  const UserProfileScreen({
    super.key,
    required this.user,
    this.openedFromChat = true,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late UserModel _user;
  late String _currentUserId;
  late String _otherUserId;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    final current = AuthService.authServices.currentUser;
    _currentUserId = (current?.email?.isNotEmpty ?? false)
        ? current!.email!
        : (current?.uid ?? '');
    _otherUserId = _user.email.isNotEmpty ? _user.email : _user.uid;
  }

  void _copyValue(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.accentOf(context),
              size: context.responsiveSize(18),
            ),
            SizedBox(width: context.responsiveSize(8)),
            Text('$label copied'),
          ],
        ),
      ),
    );
  }

  Future<void> _startCall({required bool isVideo}) async {
    try {
      final call = await CallService.service.createCall(
        receiver: _user,
        isVideo: isVideo,
      );
      if (!mounted) return;
      await Get.to(() => CallScreen(call: call, isCaller: true));
    } catch (e) {
      Get.snackbar('Call Error', 'Could not start call: $e');
    }
  }

  void _openFullImage({String? url, Uint8List? bytes, String title = 'Photo'}) {
    if ((url == null || url.isEmpty) && bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog.fullscreen(
        backgroundColor: const Color(0xFF000000),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                maxScale: 4,
                child: bytes != null
                    ? Image.memory(bytes, fit: BoxFit.contain)
                    : Image.network(url!, fit: BoxFit.contain),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.all(context.responsiveSize(14)),
                child: Row(
                  children: [
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0x8A000000),
                      ),
                      onPressed: () => Navigator.pop(dialogCtx),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFFFFFFFF),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(12)),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFFFFFFF),
                          fontSize: context.responsiveFontSize(16),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearChat() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          'Clear chat history?',
          style: TextStyle(
            color: AppColors.textPrimaryOf(dialogCtx),
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'All messages and photos in this conversation will be permanently removed from Firestore.',
          style: TextStyle(color: AppColors.textSecondaryOf(dialogCtx)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondaryOf(dialogCtx)),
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
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text(
              'Clear',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FireStoreService.service.clearChatHistory(
        sender: _currentUserId,
        receiver: _otherUserId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat history cleared')),
      );
    }
  }

  Uint8List? _decodeBase64Image(String raw) {
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    final docId = _user.email.isNotEmpty ? _user.email : _user.uid;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FireStoreService.service.fireStore
                .collection(FireStoreService.service.userCollection)
                .doc(docId)
                .snapshots(),
            builder: (context, userSnap) {
              if (userSnap.hasData && userSnap.data!.data() != null) {
                _user = UserModel.fromMap(data: userSnap.data!.data()!);
              }

              final displayName =
                  _user.name.isNotEmpty ? _user.name : 'User';

              return Column(
                children: [
                  // Header
                  Padding(
                    padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(12), context.responsiveSize(16), context.responsiveSize(6)),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAltOf(context),
                            borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                            border:
                                Border.all(color: AppColors.borderOf(context)),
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
                        SizedBox(width: context.responsiveSize(14)),
                        Expanded(
                          child: Text(
                            'Contact Info',
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(context),
                              fontSize: context.responsiveFontSize(21),
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FireStoreService.service.fetchChats(
                        sender: _currentUserId,
                        receiver: _otherUserId,
                      ),
                      builder: (context, chatSnap) {
                        final docs = chatSnap.data?.docs ?? [];
                        final totalMsgs = docs.length;
                        final pinnedCount = docs
                            .where((d) => d.data()['isPinned'] == true)
                            .length;
                        final imageEntries = docs
                            .where((d) => d.data()['type'] == 'image')
                            .map((d) => d.data()['msg']?.toString() ?? '')
                            .where((s) => s.isNotEmpty)
                            .toList()
                            .reversed
                            .toList();

                        return ListView(
                          padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(12), context.responsiveSize(16), context.responsiveSize(28)),
                          children: [
                            // Hero Avatar + Name
                            Center(
                              child: GestureDetector(
                                onTap: () {
                                  if (_user.image.trim().isNotEmpty) {
                                    _openFullImage(
                                      url: _user.image,
                                      title: displayName,
                                    );
                                  }
                                },
                                child: Hero(
                                  tag: 'avatar_$_otherUserId',
                                  child: AuroraAvatar(
                                    imageUrl: _user.image,
                                    radius: context.responsiveSize(56),
                                    fallbackText: displayName,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(16)),
                            Text(
                              displayName,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimaryOf(context),
                                fontSize: context.responsiveFontSize(25),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (_user.email.isNotEmpty) ...[
                              SizedBox(height: context.responsiveSize(4)),
                              Text(
                                _user.email,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: context.responsiveFontSize(13.5),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            SizedBox(height: context.responsiveSize(20)),

                            // Quick actions row
                            Row(
                              children: [
                                _ActionPill(
                                  icon: Icons.chat_bubble_rounded,
                                  label: 'Message',
                                  color: accent,
                                  onTap: () => widget.openedFromChat
                                      ? Get.back()
                                      : Get.toNamed('/chat', arguments: _user),
                                ),
                                SizedBox(width: context.responsiveSize(10)),
                                _ActionPill(
                                  icon: Icons.call_rounded,
                                  label: 'Voice Call',
                                  color: AppColors.cyan,
                                  onTap: () => _startCall(isVideo: false),
                                ),
                                SizedBox(width: context.responsiveSize(10)),
                                _ActionPill(
                                  icon: Icons.videocam_rounded,
                                  label: 'Video',
                                  color: AppColors.iris,
                                  onTap: () => _startCall(isVideo: true),
                                ),
                              ],
                            ),
                            SizedBox(height: context.responsiveSize(22)),

                            // Stats row
                            Container(
                              padding: EdgeInsets.symmetric(vertical: context.responsiveSize(14)),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _StatCell(
                                    value: '$totalMsgs',
                                    label: 'Messages',
                                    color: accent,
                                  ),
                                  _StatDivider(),
                                  _StatCell(
                                    value: '${imageEntries.length}',
                                    label: 'Photos',
                                    color: AppColors.cyan,
                                  ),
                                  _StatDivider(),
                                  _StatCell(
                                    value: '$pinnedCount',
                                    label: 'Pinned',
                                    color: AppColors.iris,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Contact details card
                            _sectionLabel('DETAILS'),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: Column(
                                children: [
                                  _DetailTile(
                                    icon: Icons.alternate_email_rounded,
                                    iconColor: accent,
                                    label: 'Email',
                                    value: _user.email.isNotEmpty
                                        ? _user.email
                                        : 'Not available',
                                    onCopy: _user.email.isNotEmpty
                                        ? () =>
                                            _copyValue('Email', _user.email)
                                        : null,
                                  ),
                                  Divider(
                                    height: context.responsiveSize(1),
                                    indent: 62,
                                    endIndent: 16,
                                    color: AppColors.borderOf(context),
                                  ),
                                  _DetailTile(
                                    icon: Icons.phone_outlined,
                                    iconColor: AppColors.cyan,
                                    label: 'Phone Number',
                                    value: _user.phone.isNotEmpty
                                        ? _user.phone
                                        : 'Not added yet',
                                    onCopy: _user.phone.isNotEmpty
                                        ? () =>
                                            _copyValue('Phone', _user.phone)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Shared Media gallery
                            _sectionLabel(
                              'SHARED MEDIA (${imageEntries.length})',
                            ),
                            if (imageEntries.isEmpty)
                              Container(
                                padding: EdgeInsets.symmetric(
                                  vertical: context.responsiveSize(26),
                                  horizontal: context.responsiveSize(16),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                                  border: Border.all(
                                    color: AppColors.borderOf(context),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.photo_library_outlined,
                                      size: context.responsiveSize(32),
                                      color: AppColors.textMutedOf(context),
                                    ),
                                    SizedBox(height: context.responsiveSize(8)),
                                    Text(
                                      'No shared photos yet',
                                      style: TextStyle(
                                        color:
                                            AppColors.textSecondaryOf(context),
                                        fontSize: context.responsiveFontSize(13.5),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: EdgeInsets.all(context.responsiveSize(10)),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(context.responsiveSize(22)),
                                  border: Border.all(
                                    color: AppColors.borderOf(context),
                                  ),
                                ),
                                child: GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                  ),
                                  itemCount: imageEntries.length > 9
                                      ? 9
                                      : imageEntries.length,
                                  itemBuilder: (context, idx) {
                                    final raw = imageEntries[idx];
                                    final isHttp = raw.startsWith('http');
                                    final bytes =
                                        isHttp ? null : _decodeBase64Image(raw);
                                    return GestureDetector(
                                      onTap: () => _openFullImage(
                                        url: isHttp ? raw : null,
                                        bytes: bytes,
                                        title: 'Shared with $displayName',
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                                        child: isHttp
                                            ? Image.network(
                                                raw,
                                                fit: BoxFit.cover,
                                              )
                                            : (bytes != null
                                                ? Image.memory(
                                                    bytes,
                                                    fit: BoxFit.cover,
                                                  )
                                                : Container(
                                                    color: AppColors
                                                        .surfaceAltOf(context),
                                                    child: const Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                    ),
                                                  )),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            SizedBox(height: context.responsiveSize(24)),

                            // Clear chat action
                            Material(
                              color: AppColors.coral.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                                onTap: totalMsgs == 0 ? null : _confirmClearChat,
                                child: Container(
                                  height: context.responsiveSize(54),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                                    border: Border.all(
                                      color: AppColors.coral
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.delete_sweep_rounded,
                                        color: AppColors.coral,
                                        size: context.responsiveSize(20),
                                      ),
                                      SizedBox(width: context.responsiveSize(8)),
                                      Text(
                                        'Clear Chat History',
                                        style: TextStyle(
                                          color: AppColors.coral,
                                          fontWeight: FontWeight.w800,
                                          fontSize: context.responsiveFontSize(14.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(left: context.responsiveSize(6), bottom: context.responsiveSize(8)),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.textMutedOf(context),
          fontSize: context.responsiveFontSize(11.5),
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(context.responsiveSize(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: context.responsiveSize(14)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(context.responsiveSize(18)),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Column(
              children: [
                Icon(icon, color: color, size: context.responsiveSize(22)),
                SizedBox(height: context.responsiveSize(6)),
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(12.5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatCell({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: context.responsiveFontSize(20),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: context.responsiveSize(2)),
          Text(
            label,
            style: TextStyle(
              color: AppColors.textMutedOf(context),
              fontSize: context.responsiveFontSize(12),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: context.responsiveSize(1),
      height: context.responsiveSize(30),
      color: AppColors.borderOf(context),
    );
  }
}

class _DetailTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback? onCopy;

  const _DetailTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(12)),
      child: Row(
        children: [
          Container(
            width: context.responsiveSize(38),
            height: context.responsiveSize(38),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(context.responsiveSize(12)),
            ),
            child: Icon(icon, color: iconColor, size: context.responsiveSize(19)),
          ),
          SizedBox(width: context.responsiveSize(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textMutedOf(context),
                    fontSize: context.responsiveFontSize(11.5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: context.responsiveSize(2)),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(14.5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null)
            IconButton(
              icon: Icon(
                Icons.copy_rounded,
                size: context.responsiveSize(18),
                color: AppColors.accentOf(context),
              ),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}
