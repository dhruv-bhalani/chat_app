import 'dart:convert';

import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/screens/chat/widgets/chat_action_sheet.dart';
import 'package:chat_app/screens/group/view/group_call_screen.dart';
import 'package:chat_app/screens/profile/view/user_profile_screen.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/services/group_call_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:chat_app/helper/context_extensions.dart';

class GroupInfoScreen extends StatefulWidget {
  final GroupModel group;

  const GroupInfoScreen({super.key, required this.group});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  final ImagePicker _picker = ImagePicker();
  late GroupModel _group;
  late String _currentUserId;
  bool _updatingPhoto = false;

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    final user = AuthService.authServices.currentUser;
    _currentUserId =
        (user?.email?.isNotEmpty ?? false) ? user!.email! : (user?.uid ?? '');
  }

  bool get _isAdmin => _group.admins.contains(_currentUserId);

  String _formatDate(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day}/${dt.month}/${dt.year} • $hour:$min $period';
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

  Uint8List? _decodeBase64(String raw) {
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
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

  Future<void> _changeGroupPhoto() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.responsiveSize(24))),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              context.responsiveSize(16),
              context.responsiveSize(12),
              context.responsiveSize(16),
              context.responsiveSize(18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.camera_alt_rounded,
                  color: AppColors.accentOf(ctx),
                ),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppColors.iris,
                ),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (_group.image.isNotEmpty)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.coral,
                  ),
                  title: const Text(
                    'Remove Group Photo',
                    style: TextStyle(color: AppColors.coral),
                  ),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );

    if (choice == null) return;

    if (choice == 'remove') {
      setState(() => _updatingPhoto = true);
      try {
        await FireStoreService.service.updateGroupImage(
          groupId: _group.id,
          image: '',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Group photo removed')),
        );
      } finally {
        if (mounted) setState(() => _updatingPhoto = false);
      }
      return;
    }

    final source =
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (picked == null) return;

      setState(() => _updatingPhoto = true);
      final bytes = await picked.readAsBytes();
      final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      await FireStoreService.service.updateGroupImage(
        groupId: _group.id,
        image: b64,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group photo updated')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update photo: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _sendGroupInvite() async {
    final inviteMsg = 'Join my group "${_group.name}"!\nGroup ID: ${_group.id}';
    final targetUser = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => ForwardMessageSheet(previewText: inviteMsg),
    );
    if (targetUser == null) return;

    final receiverId =
        targetUser.email.isNotEmpty ? targetUser.email : targetUser.uid;
    await FireStoreService.service.sentChat(
      chatModal: ChatModal(
        msg: inviteMsg,
        sender: _currentUserId,
        receiver: receiverId,
        time: Timestamp.now(),
        status: 'unseen',
        type: 'text',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Invite sent to ${targetUser.name.isNotEmpty ? targetUser.name : receiverId}',
        ),
      ),
    );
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

  Future<void> _showEditGroupDialog() async {
    final result = await showDialog<({String name, String desc})>(
      context: context,
      builder: (_) => _EditGroupDialog(
        initialName: _group.name,
        initialDesc: _group.description,
      ),
    );
    if (result != null) {
      await FireStoreService.service.updateGroupInfo(
        groupId: _group.id,
        name: result.name,
        description: result.desc,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group info updated')),
      );
    }
  }

  Future<void> _openAddMembersSheet() async {
    final picked = await showModalBottomSheet<List<UserModel>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0x00000000),
      builder: (_) => _AddMembersSheet(existingMemberIds: _group.members),
    );
    if (picked != null && picked.isNotEmpty) {
      await FireStoreService.service.addGroupMembers(
        groupId: _group.id,
        users: picked,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added ${picked.length} member${picked.length == 1 ? '' : 's'}',
          ),
        ),
      );
    }
  }

  Future<void> _confirmRemoveMember(String memberId, String memberName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove $memberName?'),
        content: const Text(
          'They will no longer be able to see new group messages.',
        ),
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
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FireStoreService.service.removeGroupMember(
        groupId: _group.id,
        memberId: memberId,
      );
    }
  }

  Future<void> _confirmLeaveGroup() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave group?'),
        content: Text('Leave "${_group.name}"?'),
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
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FireStoreService.service.leaveGroup(
        groupId: _group.id,
        currentUserId: _currentUserId,
      );
      Get.offAllNamed(Routes.home);
    }
  }

  Future<void> _confirmDeleteGroup() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete group?'),
        content: Text(
          'This will permanently delete "${_group.name}" and all its messages for everyone.',
        ),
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
    if (ok == true) {
      await FireStoreService.service.deleteGroup(_group.id);
      Get.offAllNamed(Routes.home);
    }
  }

  Future<void> _confirmClearGroupChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear group chat?'),
        content: Text(
          'All messages in "${_group.name}" will be cleared for everyone.',
        ),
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
            child: const Text('Clear Chat'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FireStoreService.service.clearGroupMessages(_group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group chat cleared')),
      );
    }
  }

  Future<void> _togglePermission({
    bool? onlyAdminsCanSend,
    bool? onlyAdminsCanEditInfo,
    bool? allowMembersToAdd,
    bool? allowJoinByLink,
    bool? requireAdminApproval,
  }) async {
    try {
      await FireStoreService.service.updateGroupPermissions(
        groupId: _group.id,
        onlyAdminsCanSend: onlyAdminsCanSend,
        onlyAdminsCanEditInfo: onlyAdminsCanEditInfo,
        allowMembersToAdd: allowMembersToAdd,
        allowJoinByLink: allowJoinByLink,
        requireAdminApproval: requireAdminApproval,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update setting: $e')),
      );
    }
  }

  void _openMemberProfile(String memberId, String name) {
    Get.to(
      () => UserProfileScreen(
        user: UserModel(
          uid: memberId,
          name: name,
          email: memberId.contains('@') ? memberId : '',
          phone: '',
          password: '',
          image: '',
          token: '',
        ),
        openedFromChat: false,
      ),
    );
  }

  Future<void> _openMemberActionsSheet({
    required String memberId,
    required String name,
    required bool isMemberAdmin,
  }) async {
    final isCreator = memberId == _group.createdBy;
    final canDismissAdmin =
        isMemberAdmin && !isCreator && _group.admins.length > 1;
    final canRemove = !isCreator;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.responsiveSize(24)),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.responsiveSize(16),
            context.responsiveSize(14),
            context.responsiveSize(16),
            context.responsiveSize(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimaryOf(ctx),
                  fontSize: context.responsiveFontSize(17),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: context.responsiveSize(10)),
              ListTile(
                leading: Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.accentOf(ctx),
                ),
                title: const Text('View Profile'),
                onTap: () => Navigator.pop(ctx, 'profile'),
              ),
              if (!isMemberAdmin)
                ListTile(
                  leading: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: AppColors.cyan,
                  ),
                  title: const Text('Make Group Admin'),
                  onTap: () => Navigator.pop(ctx, 'promote'),
                ),
              if (canDismissAdmin)
                ListTile(
                  leading: const Icon(
                    Icons.remove_moderator_outlined,
                    color: AppColors.iris,
                  ),
                  title: const Text('Dismiss as Admin'),
                  onTap: () => Navigator.pop(ctx, 'dismiss'),
                ),
              if (canRemove)
                ListTile(
                  leading: const Icon(
                    Icons.person_remove_outlined,
                    color: AppColors.coral,
                  ),
                  title: const Text(
                    'Remove from Group',
                    style: TextStyle(color: AppColors.coral),
                  ),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
              if (isCreator)
                Padding(
                  padding: EdgeInsets.only(top: context.responsiveSize(6)),
                  child: Text(
                    'Group creator cannot be removed or dismissed',
                    style: TextStyle(
                      color: AppColors.textMutedOf(ctx),
                      fontSize: context.responsiveFontSize(12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (action == null || !mounted) return;
    switch (action) {
      case 'profile':
        _openMemberProfile(memberId, name);
        break;
      case 'promote':
        await FireStoreService.service.promoteGroupAdmin(
          groupId: _group.id,
          memberId: memberId,
          memberName: name,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name is now a group admin')),
        );
        break;
      case 'dismiss':
        await FireStoreService.service.dismissGroupAdmin(
          groupId: _group.id,
          memberId: memberId,
          memberName: name,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name is no longer an admin')),
        );
        break;
      case 'remove':
        await _confirmRemoveMember(memberId, name);
        break;
    }
  }

  Widget _permissionSwitch({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.responsiveSize(14),
        vertical: context.responsiveSize(2),
      ),
      secondary: Container(
        padding: EdgeInsets.all(context.responsiveSize(8)),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(context.responsiveSize(12)),
        ),
        child: Icon(icon, color: iconColor, size: context.responsiveSize(19)),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: AppColors.textPrimaryOf(context),
          fontSize: context.responsiveFontSize(14),
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: AppColors.textMutedOf(context),
          fontSize: context.responsiveFontSize(11.5),
        ),
      ),
      value: value,
      activeTrackColor: AppColors.accentOf(context),
      onChanged: onChanged,
    );
  }

  Widget _permissionSummaryRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.responsiveSize(14),
        vertical: context.responsiveSize(11),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: context.responsiveSize(18)),
          SizedBox(width: context.responsiveSize(12)),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textPrimaryOf(context),
                fontSize: context.responsiveFontSize(13.5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textSecondaryOf(context),
              fontSize: context.responsiveFontSize(12),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FireStoreService.service.streamGroup(_group.id),
      builder: (context, snap) {
        if (snap.hasData && snap.data!.data() != null) {
          _group = GroupModel.fromMap(id: _group.id, data: snap.data!.data()!);
        }

        final createdByName =
            _group.memberNames[_group.createdBy] ?? _group.createdBy;

        return Scaffold(
          body: AuroraBackground(
            child: SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        context.responsiveSize(16),
                        context.responsiveSize(12),
                        context.responsiveSize(16),
                        context.responsiveSize(6)),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAltOf(context),
                            borderRadius: BorderRadius.circular(
                                context.responsiveSize(14)),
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
                            'Group Info',
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(context),
                              fontSize: context.responsiveFontSize(21),
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        if (_isAdmin || !_group.onlyAdminsCanEditInfo)
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceAltOf(context),
                              borderRadius: BorderRadius.circular(
                                  context.responsiveSize(14)),
                              border: Border.all(
                                color: AppColors.borderOf(context),
                              ),
                            ),
                            child: IconButton(
                              tooltip: 'Edit Group',
                              onPressed: _showEditGroupDialog,
                              icon: Icon(Icons.edit_outlined, color: accent),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FireStoreService.service
                          .fetchGroupMessages(_group.id),
                      builder: (context, msgSnap) {
                        final canEditInfo =
                            _isAdmin || !_group.onlyAdminsCanEditInfo;
                        final canAddMembers =
                            _isAdmin || _group.allowMembersToAdd;
                        final docs = msgSnap.data?.docs ?? [];
                        final totalMsgs = docs.length;
                        final pinnedDocs = docs
                            .where((d) => d.data()['isPinned'] == true)
                            .toList();
                        final photos = docs
                            .where((d) => d.data()['type'] == 'image')
                            .map((d) => d.data()['msg']?.toString() ?? '')
                            .where((s) => s.isNotEmpty)
                            .toList()
                            .reversed
                            .toList();

                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                              context.responsiveSize(16),
                              context.responsiveSize(12),
                              context.responsiveSize(16),
                              context.responsiveSize(28)),
                          children: [
                            // Hero Group Avatar with camera edit badge
                            Center(
                              child: Stack(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      if (_group.image.trim().isEmpty) {
                                        if (canEditInfo) {
                                          _changeGroupPhoto();
                                        }
                                        return;
                                      }
                                      if (_group.image.startsWith('http')) {
                                        _openFullImage(
                                          url: _group.image,
                                          title: _group.name,
                                        );
                                      } else {
                                        final bytes =
                                            _decodeBase64(_group.image);
                                        if (bytes != null) {
                                          _openFullImage(
                                            bytes: bytes,
                                            title: _group.name,
                                          );
                                        }
                                      }
                                    },
                                    child: GroupAvatar(
                                      imageData: _group.image,
                                      radius: context.responsiveSize(56),
                                    ),
                                  ),
                                  if (canEditInfo)
                                    Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: GestureDetector(
                                        onTap: _updatingPhoto
                                            ? null
                                            : _changeGroupPhoto,
                                        child: Container(
                                          width: context.responsiveSize(36),
                                          height: context.responsiveSize(36),
                                          decoration: BoxDecoration(
                                            color: accent,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.bgOf(context),
                                              width: context.responsiveSize(3),
                                            ),
                                          ),
                                          child: _updatingPhoto
                                              ? Padding(
                                                  padding: EdgeInsets.all(
                                                      context
                                                          .responsiveSize(8)),
                                                  child:
                                                      const CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: AppColors.onMint,
                                                  ),
                                                )
                                              : Icon(
                                                  Icons.camera_alt_rounded,
                                                  size: context
                                                      .responsiveSize(17),
                                                  color: AppColors.isDark(
                                                          context)
                                                      ? AppColors.onMint
                                                      : const Color(0xFFFFFFFF),
                                                ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(16)),
                            Text(
                              _group.name,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimaryOf(context),
                                fontSize: context.responsiveFontSize(25),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(4)),
                            Text(
                              'Group • ${_group.members.length} member${_group.members.length == 1 ? '' : 's'}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: accent,
                                fontSize: context.responsiveFontSize(13.5),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_group.description.isNotEmpty) ...[
                              SizedBox(height: context.responsiveSize(8)),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: context.responsiveSize(12)),
                                child: Text(
                                  _group.description,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondaryOf(context),
                                    fontSize: context.responsiveFontSize(13.5),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                            SizedBox(height: context.responsiveSize(20)),

                            // Quick actions row (matches UserProfileScreen)
                            Row(
                              children: [
                                _GroupActionPill(
                                  icon: Icons.chat_bubble_rounded,
                                  label: 'Message',
                                  color: accent,
                                  onTap: () => Get.back(),
                                ),
                                SizedBox(width: context.responsiveSize(10)),
                                _GroupActionPill(
                                  icon: Icons.call_rounded,
                                  label: 'Voice Call',
                                  color: AppColors.cyan,
                                  onTap: () => _startGroupCall(isVideo: false),
                                ),
                                SizedBox(width: context.responsiveSize(10)),
                                _GroupActionPill(
                                  icon: Icons.videocam_rounded,
                                  label: 'Video',
                                  color: AppColors.iris,
                                  onTap: () => _startGroupCall(isVideo: true),
                                ),
                              ],
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Live Stats row (matches UserProfileScreen)
                            Container(
                              padding: EdgeInsets.symmetric(
                                  vertical: context.responsiveSize(14)),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(20)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _GroupStatCell(
                                    value: '$totalMsgs',
                                    label: 'Messages',
                                    color: accent,
                                  ),
                                  _GroupStatDivider(),
                                  _GroupStatCell(
                                    value: '${photos.length}',
                                    label: 'Photos',
                                    color: AppColors.cyan,
                                  ),
                                  _GroupStatDivider(),
                                  _GroupStatCell(
                                    value: '${pinnedDocs.length}',
                                    label: 'Pinned',
                                    color: AppColors.iris,
                                  ),
                                  _GroupStatDivider(),
                                  _GroupStatCell(
                                    value: '${_group.members.length}',
                                    label: 'Members',
                                    color: AppColors.coral,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Group Details card
                            _sectionLabel('DETAILS'),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(22)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: Column(
                                children: [
                                  _GroupDetailTile(
                                    icon: Icons.notes_rounded,
                                    iconColor: accent,
                                    label: 'Description',
                                    value: _group.description.isNotEmpty
                                        ? _group.description
                                        : 'No description added',
                                  ),
                                  _detailDivider(),
                                  _GroupDetailTile(
                                    icon: Icons.workspace_premium_outlined,
                                    iconColor: AppColors.iris,
                                    label: 'Created By',
                                    value: createdByName,
                                  ),
                                  _detailDivider(),
                                  _GroupDetailTile(
                                    icon: Icons.calendar_today_outlined,
                                    iconColor: AppColors.cyan,
                                    label: 'Created On',
                                    value:
                                        _formatDate(_group.createdAt.toDate()),
                                  ),
                                  _detailDivider(),
                                  _GroupDetailTile(
                                    icon: Icons.tag_rounded,
                                    iconColor: AppColors.textSecondary,
                                    label: 'Group ID (Share to invite)',
                                    value: _group.id,
                                    onCopy: () =>
                                        _copyValue('Group ID', _group.id),
                                    onShare: _sendGroupInvite,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Pinned Messages preview (if any)
                            if (pinnedDocs.isNotEmpty) ...[
                              _sectionLabel(
                                'PINNED MESSAGES (${pinnedDocs.length})',
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(
                                      context.responsiveSize(22)),
                                  border: Border.all(
                                    color: AppColors.borderOf(context),
                                  ),
                                ),
                                child: Column(
                                  children: pinnedDocs.take(3).map((d) {
                                    final data = d.data();
                                    final preview = data['type'] == 'image'
                                        ? '📷 Photo'
                                        : (data['msg']?.toString() ?? '');
                                    final sender =
                                        data['senderName']?.toString() ??
                                            'Member';
                                    return ListTile(
                                      leading: Icon(
                                        Icons.push_pin_rounded,
                                        color: accent,
                                        size: context.responsiveSize(18),
                                      ),
                                      title: Text(
                                        preview,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color:
                                              AppColors.textPrimaryOf(context),
                                          fontWeight: FontWeight.w600,
                                          fontSize:
                                              context.responsiveFontSize(14),
                                        ),
                                      ),
                                      subtitle: Text(
                                        sender,
                                        style: TextStyle(
                                          color: AppColors.textMutedOf(context),
                                          fontSize:
                                              context.responsiveFontSize(12),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(20)),
                            ],

                            // Shared Media gallery (zoomable)
                            _sectionLabel('SHARED MEDIA (${photos.length})'),
                            if (photos.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(
                                  vertical: context.responsiveSize(24),
                                  horizontal: context.responsiveSize(16),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(
                                      context.responsiveSize(22)),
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
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding:
                                    EdgeInsets.all(context.responsiveSize(10)),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(
                                      context.responsiveSize(22)),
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
                                  itemCount:
                                      photos.length > 9 ? 9 : photos.length,
                                  itemBuilder: (context, idx) {
                                    final raw = photos[idx];
                                    final isHttp = raw.startsWith('http');
                                    final bytes =
                                        isHttp ? null : _decodeBase64(raw);
                                    return GestureDetector(
                                      onTap: () => _openFullImage(
                                        url: isHttp ? raw : null,
                                        bytes: bytes,
                                        title: _group.name,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                            context.responsiveSize(14)),
                                        child: isHttp
                                            ? Image.network(raw,
                                                fit: BoxFit.cover)
                                            : (bytes != null
                                                ? Image.memory(bytes,
                                                    fit: BoxFit.cover)
                                                : Container(
                                                    color:
                                                        AppColors.surfaceAltOf(
                                                            context),
                                                  )),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Pending Join Requests (Admin only)
                            if (_isAdmin &&
                                _group.pendingRequests.isNotEmpty) ...[
                              _sectionLabel(
                                'PENDING REQUESTS (${_group.pendingRequests.length})',
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(
                                      context.responsiveSize(22)),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Column(
                                  children: _group.pendingRequests.map((reqId) {
                                    final reqName =
                                        _group.pendingRequestNames[reqId] ??
                                            FireStoreService.formatDisplayName(
                                              reqId,
                                            );
                                    return ListTile(
                                      leading: AuroraAvatar(
                                        radius: context.responsiveSize(19),
                                        fallbackText: reqName,
                                      ),
                                      title: Text(
                                        reqName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color:
                                              AppColors.textPrimaryOf(context),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        'Requested to join',
                                        style: TextStyle(
                                          color: AppColors.textMutedOf(context),
                                          fontSize:
                                              context.responsiveFontSize(12),
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Reject',
                                            icon: Icon(
                                              Icons.close_rounded,
                                              color: AppColors.coral,
                                              size: context.responsiveSize(20),
                                            ),
                                            onPressed: () => FireStoreService
                                                .service
                                                .rejectJoinRequest(
                                              groupId: _group.id,
                                              userId: reqId,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Approve',
                                            icon: Icon(
                                              Icons.check_circle_rounded,
                                              color: accent,
                                              size: context.responsiveSize(22),
                                            ),
                                            onPressed: () => FireStoreService
                                                .service
                                                .approveJoinRequest(
                                              groupId: _group.id,
                                              userId: reqId,
                                              userName: reqName,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(20)),
                            ],

                            // Group Permissions (WhatsApp-style admin controls)
                            _sectionLabel('GROUP PERMISSIONS'),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(22)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: _isAdmin
                                  ? Column(
                                      children: [
                                        _permissionSwitch(
                                          icon:
                                              Icons.chat_bubble_outline_rounded,
                                          iconColor: accent,
                                          title: 'Send Messages (Admins Only)',
                                          subtitle:
                                              'Only admins can send messages or photos',
                                          value: _group.onlyAdminsCanSend,
                                          onChanged: (v) => _togglePermission(
                                              onlyAdminsCanSend: v),
                                        ),
                                        _detailDivider(),
                                        _permissionSwitch(
                                          icon: Icons.edit_outlined,
                                          iconColor: AppColors.cyan,
                                          title:
                                              'Edit Group Info (Admins Only)',
                                          subtitle:
                                              'Restrict name, photo and description edits',
                                          value: _group.onlyAdminsCanEditInfo,
                                          onChanged: (v) => _togglePermission(
                                              onlyAdminsCanEditInfo: v),
                                        ),
                                        _detailDivider(),
                                        _permissionSwitch(
                                          icon: Icons.person_add_alt_1_outlined,
                                          iconColor: AppColors.iris,
                                          title: 'Allow Members to Add Others',
                                          subtitle:
                                              'Members can invite new participants',
                                          value: _group.allowMembersToAdd,
                                          onChanged: (v) => _togglePermission(
                                              allowMembersToAdd: v),
                                        ),
                                        _detailDivider(),
                                        _permissionSwitch(
                                          icon: Icons.link_rounded,
                                          iconColor: const Color(0xFFFFB84D),
                                          title: 'Join via Group ID',
                                          subtitle:
                                              'Allow joining using the shared Group ID',
                                          value: _group.allowJoinByLink,
                                          onChanged: (v) => _togglePermission(
                                              allowJoinByLink: v),
                                        ),
                                        _detailDivider(),
                                        _permissionSwitch(
                                          icon: Icons.verified_user_outlined,
                                          iconColor: AppColors.coral,
                                          title: 'Approve New Members',
                                          subtitle:
                                              'Admins must approve Group ID join requests',
                                          value: _group.requireAdminApproval,
                                          onChanged: (v) => _togglePermission(
                                              requireAdminApproval: v),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        _permissionSummaryRow(
                                          icon:
                                              Icons.chat_bubble_outline_rounded,
                                          iconColor: accent,
                                          label: 'Send Messages',
                                          value: _group.onlyAdminsCanSend
                                              ? 'Admins only'
                                              : 'Everyone',
                                        ),
                                        _detailDivider(),
                                        _permissionSummaryRow(
                                          icon: Icons.edit_outlined,
                                          iconColor: AppColors.cyan,
                                          label: 'Edit Group Info',
                                          value: _group.onlyAdminsCanEditInfo
                                              ? 'Admins only'
                                              : 'Everyone',
                                        ),
                                        _detailDivider(),
                                        _permissionSummaryRow(
                                          icon: Icons.person_add_alt_1_outlined,
                                          iconColor: AppColors.iris,
                                          label: 'Add Members',
                                          value: _group.allowMembersToAdd
                                              ? 'Everyone'
                                              : 'Admins only',
                                        ),
                                        _detailDivider(),
                                        _permissionSummaryRow(
                                          icon: Icons.link_rounded,
                                          iconColor: const Color(0xFFFFB84D),
                                          label: 'Join via Group ID',
                                          value: _group.allowJoinByLink
                                              ? (_group.requireAdminApproval
                                                  ? 'Needs approval'
                                                  : 'Enabled')
                                              : 'Disabled',
                                        ),
                                      ],
                                    ),
                            ),
                            SizedBox(height: context.responsiveSize(20)),

                            // Members section
                            Row(
                              children: [
                                Expanded(
                                  child: _sectionLabel(
                                    'MEMBERS (${_group.members.length})',
                                  ),
                                ),
                                if (canAddMembers)
                                  TextButton.icon(
                                    onPressed: _openAddMembersSheet,
                                    icon: Icon(
                                      Icons.person_add_alt_1_rounded,
                                      size: context.responsiveSize(18),
                                      color: accent,
                                    ),
                                    label: Text(
                                      'Add',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(22)),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              child: Column(
                                children: _group.members.map((memberId) {
                                  final name =
                                      _group.memberNames[memberId] ?? memberId;
                                  final isMe = memberId == _currentUserId;
                                  final isMemberAdmin =
                                      _group.admins.contains(memberId);
                                  final isCreator =
                                      memberId == _group.createdBy;

                                  return ListTile(
                                    leading: AuroraAvatar(
                                      radius: context.responsiveSize(20),
                                      fallbackText: name,
                                    ),
                                    title: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            isMe ? '$name (You)' : name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.textPrimaryOf(
                                                  context),
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (isMemberAdmin) ...[
                                          SizedBox(
                                              width: context.responsiveSize(8)),
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal:
                                                  context.responsiveSize(8),
                                              vertical:
                                                  context.responsiveSize(2),
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent.withValues(
                                                  alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(context
                                                      .responsiveSize(10)),
                                              border: Border.all(
                                                color: accent.withValues(
                                                    alpha: 0.4),
                                              ),
                                            ),
                                            child: Text(
                                              isCreator ? 'Creator' : 'Admin',
                                              style: TextStyle(
                                                color: accent,
                                                fontSize: context
                                                    .responsiveFontSize(10),
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    subtitle: Text(
                                      FireStoreService.formatDisplayName(
                                        memberId,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textMutedOf(context),
                                        fontSize:
                                            context.responsiveFontSize(12),
                                      ),
                                    ),
                                    trailing: (_isAdmin && !isMe)
                                        ? IconButton(
                                            tooltip: 'Member options',
                                            icon: Icon(
                                              Icons.more_vert_rounded,
                                              color: AppColors.textSecondaryOf(
                                                  context),
                                              size: context.responsiveSize(20),
                                            ),
                                            onPressed: () =>
                                                _openMemberActionsSheet(
                                              memberId: memberId,
                                              name: name,
                                              isMemberAdmin: isMemberAdmin,
                                            ),
                                          )
                                        : null,
                                    onTap: isMe
                                        ? null
                                        : () {
                                            if (_isAdmin) {
                                              _openMemberActionsSheet(
                                                memberId: memberId,
                                                name: name,
                                                isMemberAdmin: isMemberAdmin,
                                              );
                                            } else {
                                              _openMemberProfile(
                                                  memberId, name);
                                            }
                                          },
                                  );
                                }).toList(),
                              ),
                            ),
                            SizedBox(height: context.responsiveSize(22)),

                            // Leave Group
                            Material(
                              color: AppColors.coral.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                  context.responsiveSize(18)),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(18)),
                                onTap: _confirmLeaveGroup,
                                child: Container(
                                  height: context.responsiveSize(52),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                        context.responsiveSize(18)),
                                    border: Border.all(
                                      color: AppColors.coral
                                          .withValues(alpha: 0.42),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.exit_to_app_rounded,
                                        color: AppColors.coral,
                                        size: context.responsiveSize(20),
                                      ),
                                      SizedBox(
                                          width: context.responsiveSize(8)),
                                      const Text(
                                        'Leave Group',
                                        style: TextStyle(
                                          color: AppColors.coral,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            if (_isAdmin) ...[
                              SizedBox(height: context.responsiveSize(10)),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  TextButton.icon(
                                    onPressed: _confirmClearGroupChat,
                                    icon: const Icon(
                                      Icons.cleaning_services_outlined,
                                      color: AppColors.iris,
                                    ),
                                    label: const Text(
                                      'Clear Chat',
                                      style: TextStyle(
                                        color: AppColors.iris,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: context.responsiveSize(12)),
                                  TextButton.icon(
                                    onPressed: _confirmDeleteGroup,
                                    icon: const Icon(
                                      Icons.delete_forever_rounded,
                                      color: AppColors.coral,
                                    ),
                                    label: const Text(
                                      'Delete Group',
                                      style: TextStyle(
                                        color: AppColors.coral,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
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

  Widget _detailDivider() {
    return Divider(
      height: context.responsiveSize(1),
      indent: 62,
      endIndent: 16,
      color: AppColors.borderOf(context),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(
          left: context.responsiveSize(6), bottom: context.responsiveSize(8)),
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

class _GroupActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _GroupActionPill({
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

class _GroupStatCell extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _GroupStatCell({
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
              fontSize: context.responsiveFontSize(19),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: context.responsiveSize(2)),
          Text(
            label,
            style: TextStyle(
              color: AppColors.textMutedOf(context),
              fontSize: context.responsiveFontSize(11.5),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupStatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: context.responsiveSize(1),
      height: context.responsiveSize(28),
      color: AppColors.borderOf(context),
    );
  }
}

class _GroupDetailTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback? onCopy;
  final VoidCallback? onShare;

  const _GroupDetailTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.onCopy,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(14),
          vertical: context.responsiveSize(12)),
      child: Row(
        children: [
          Container(
            width: context.responsiveSize(38),
            height: context.responsiveSize(38),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(context.responsiveSize(12)),
            ),
            child:
                Icon(icon, color: iconColor, size: context.responsiveSize(19)),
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(14),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Copy ID',
              icon: Icon(
                Icons.copy_rounded,
                size: context.responsiveSize(18),
                color: AppColors.accentOf(context),
              ),
              onPressed: onCopy,
            ),
          if (onShare != null)
            IconButton(
              tooltip: 'Send Invite',
              icon: Icon(
                Icons.send_rounded,
                size: context.responsiveSize(18),
                color: AppColors.iris,
              ),
              onPressed: onShare,
            ),
        ],
      ),
    );
  }
}

class _EditGroupDialog extends StatefulWidget {
  final String initialName;
  final String initialDesc;

  const _EditGroupDialog({
    required this.initialName,
    required this.initialDesc,
  });

  @override
  State<_EditGroupDialog> createState() => _EditGroupDialogState();
}

class _EditGroupDialogState extends State<_EditGroupDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _descCtrl = TextEditingController(text: widget.initialDesc);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Group Info'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Group name'),
            ),
            SizedBox(height: context.responsiveSize(12)),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(hintText: 'Description'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, (name: name, desc: _descCtrl.text.trim()));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddMembersSheet extends StatefulWidget {
  final List<String> existingMemberIds;

  const _AddMembersSheet({required this.existingMemberIds});

  @override
  State<_AddMembersSheet> createState() => _AddMembersSheetState();
}

class _AddMembersSheetState extends State<_AddMembersSheet> {
  final Map<String, UserModel> _selected = {};

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.responsiveSize(26))),
      ),
      child: Column(
        children: [
          SizedBox(height: context.responsiveSize(12)),
          Container(
            width: context.responsiveSize(42),
            height: context.responsiveSize(4),
            decoration: BoxDecoration(
              color: AppColors.borderOf(context),
              borderRadius: BorderRadius.circular(context.responsiveSize(4)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                context.responsiveSize(20),
                context.responsiveSize(14),
                context.responsiveSize(20),
                context.responsiveSize(10)),
            child: Row(
              children: [
                Text(
                  'Add Members',
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(19),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, _selected.values.toList()),
                  child: Text(
                    'Add (${_selected.length})',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FireStoreService.service.fetchUsers(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final candidates = snap.data!.docs
                    .map((d) => UserModel.fromMap(data: d.data()))
                    .where((u) {
                  final key = u.email.isNotEmpty ? u.email : u.uid;
                  return !widget.existingMemberIds.contains(key);
                }).toList();

                if (candidates.isEmpty) {
                  return Center(
                    child: Text(
                      'All users are already in this group',
                      style: TextStyle(color: AppColors.textMutedOf(context)),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: candidates.length,
                  itemBuilder: (context, idx) {
                    final u = candidates[idx];
                    final key = u.email.isNotEmpty ? u.email : u.uid;
                    final checked = _selected.containsKey(key);
                    return CheckboxListTile(
                      activeColor: accent,
                      secondary: AuroraAvatar(
                        imageUrl: u.image,
                        radius: context.responsiveSize(20),
                        fallbackText: u.name.isNotEmpty ? u.name : u.email,
                      ),
                      title: Text(
                        u.name.isNotEmpty ? u.name : 'User',
                        style: TextStyle(
                          color: AppColors.textPrimaryOf(context),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        u.email,
                        style: TextStyle(
                          color: AppColors.textSecondaryOf(context),
                          fontSize: context.responsiveFontSize(12),
                        ),
                      ),
                      value: checked,
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selected[key] = u;
                          } else {
                            _selected.remove(key);
                          }
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
