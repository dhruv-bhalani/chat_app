import 'dart:convert';

import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/screens/group/view/group_chat_screen.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:chat_app/helper/context_extensions.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final Map<String, UserModel> _selectedUsers = {};
  final ImagePicker _picker = ImagePicker();

  String _groupImage = '';
  String _searchQuery = '';
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _userKey(UserModel u) => u.email.isNotEmpty ? u.email : u.uid;

  void _toggleUser(UserModel u) {
    final key = _userKey(u);
    if (key.isEmpty) return;
    setState(() {
      if (_selectedUsers.containsKey(key)) {
        _selectedUsers.remove(key);
      } else {
        _selectedUsers[key] = u;
      }
    });
  }

  Future<void> _pickGroupPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.responsiveSize(24))),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(12), context.responsiveSize(16), context.responsiveSize(18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.camera_alt_rounded,
                    color: AppColors.accentOf(ctx)),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded,
                    color: AppColors.iris),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              if (_groupImage.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.coral),
                  title: const Text(
                    'Remove Photo',
                    style: TextStyle(color: AppColors.coral),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _groupImage = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _groupImage = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick photo: $e')),
      );
    }
  }

  Future<void> _createGroup() async {
    final groupName = _nameController.text.trim();
    if (groupName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }
    if (_selectedUsers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least 1 member')),
      );
      return;
    }

    setState(() => _creating = true);
    try {
      final group = await FireStoreService.service.createGroup(
        name: groupName,
        description: _descController.text.trim(),
        image: _groupImage,
        selectedMembers: _selectedUsers.values.toList(),
      );
      if (!mounted) return;
      Get.off(() => GroupChatScreen(group: group));
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create group: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header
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
                          size: context.responsiveSize(18),
                          color: AppColors.textPrimaryOf(context),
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
                              'New Group',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(23),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            '${_selectedUsers.length} member${_selectedUsers.length == 1 ? '' : 's'} selected',
                            style: TextStyle(
                              color: AppColors.textMutedOf(context),
                              fontSize: context.responsiveFontSize(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Group Photo, Name & Description Card
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(6), context.responsiveSize(16), context.responsiveSize(10)),
                child: GlassCard(
                  padding: EdgeInsets.all(context.responsiveSize(14)),
                  borderRadius: 22,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _pickGroupPhoto,
                            child: Stack(
                              children: [
                                GroupAvatar(
                                  imageData: _groupImage,
                                  radius: context.responsiveSize(30),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: EdgeInsets.all(context.responsiveSize(5)),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.surfaceOf(context),
                                        width: context.responsiveSize(2),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.camera_alt_rounded,
                                      size: context.responsiveSize(13),
                                      color: AppColors.isDark(context)
                                          ? AppColors.onMint
                                          : const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: context.responsiveSize(12)),
                          Expanded(
                            child: TextField(
                              controller: _nameController,
                              style: TextStyle(
                                color: AppColors.textPrimaryOf(context),
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Group name (e.g. Weekend Trip)',
                                prefixIcon: Icon(Icons.groups_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: context.responsiveSize(10)),
                      TextField(
                        controller: _descController,
                        style: TextStyle(
                          color: AppColors.textPrimaryOf(context),
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Description (optional)',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Selected chips row
              if (_selectedUsers.isNotEmpty)
                SizedBox(
                  height: context.responsiveSize(46),
                  child: ListView.separated(
                    padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(16)),
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedUsers.length,
                    separatorBuilder: (_, __) => SizedBox(width: context.responsiveSize(8)),
                    itemBuilder: (context, idx) {
                      final u = _selectedUsers.values.elementAt(idx);
                      return Chip(
                        backgroundColor: accent.withValues(alpha: 0.16),
                        side: BorderSide(color: accent.withValues(alpha: 0.5)),
                        label: Text(
                          u.name.isNotEmpty ? u.name : u.email,
                          style: TextStyle(
                            color: accent,
                            fontSize: context.responsiveFontSize(12.5),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        deleteIcon: Icon(
                          Icons.close_rounded,
                          size: context.responsiveSize(16),
                          color: accent,
                        ),
                        onDeleted: () => _toggleUser(u),
                      );
                    },
                  ),
                ),

              // Search bar
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(10), context.responsiveSize(16), context.responsiveSize(8)),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) =>
                      setState(() => _searchQuery = v.trim().toLowerCase()),
                  style: TextStyle(color: AppColors.textPrimaryOf(context)),
                  decoration: const InputDecoration(
                    hintText: 'Search members to add...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),

              // Member list
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FireStoreService.service.fetchUsers(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Error: ${snapshot.error}',
                          style: const TextStyle(color: AppColors.coral),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final users = snapshot.data!.docs
                        .map((d) => UserModel.fromMap(data: d.data()))
                        .where((u) {
                      if (_searchQuery.isEmpty) return true;
                      return u.name.toLowerCase().contains(_searchQuery) ||
                          u.email.toLowerCase().contains(_searchQuery);
                    }).toList();

                    if (users.isEmpty) {
                      return Center(
                        child: Text(
                          'No matching users found',
                          style: TextStyle(
                            color: AppColors.textMutedOf(context),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(4), context.responsiveSize(16), context.responsiveSize(16)),
                      itemCount: users.length,
                      separatorBuilder: (_, __) => SizedBox(height: context.responsiveSize(8)),
                      itemBuilder: (context, idx) {
                        final u = users[idx];
                        final key = _userKey(u);
                        final isSelected = _selectedUsers.containsKey(key);

                        return Material(
                          color: isSelected
                              ? accent.withValues(alpha: 0.12)
                              : AppColors.surfaceOf(context),
                          borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                            onTap: () => _toggleUser(u),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: context.responsiveSize(14),
                                vertical: context.responsiveSize(10),
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                                border: Border.all(
                                  color: isSelected
                                      ? accent
                                      : AppColors.borderOf(context),
                                ),
                              ),
                              child: Row(
                                children: [
                                  AuroraAvatar(
                                    imageUrl: u.image,
                                    radius: context.responsiveSize(22),
                                    fallbackText:
                                        u.name.isNotEmpty ? u.name : u.email,
                                  ),
                                  SizedBox(width: context.responsiveSize(12)),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          u.name.isNotEmpty ? u.name : 'User',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.textPrimaryOf(
                                                context),
                                            fontSize: context.responsiveFontSize(15),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          u.email,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.textSecondaryOf(
                                                context),
                                            fontSize: context.responsiveFontSize(12.5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: context.responsiveSize(26),
                                    height: context.responsiveSize(26),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSelected
                                          ? accent
                                          : const Color(0x00000000),
                                      border: Border.all(
                                        color: isSelected
                                            ? accent
                                            : AppColors.borderOf(context),
                                        width: context.responsiveSize(2),
                                      ),
                                    ),
                                    child: isSelected
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: context.responsiveSize(16),
                                            color: AppColors.isDark(context)
                                                ? AppColors.onMint
                                                : const Color(0xFFFFFFFF),
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              // Create Button
              Padding(
                padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(8), context.responsiveSize(16), context.responsiveSize(16)),
                child: _creating
                    ? const Center(child: CircularProgressIndicator())
                    : AuroraButton(
                        label: 'Create Group',
                        icon: Icons.group_add_rounded,
                        onPressed: _createGroup,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
