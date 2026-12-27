import 'dart:io';

import 'package:chat_app/controllers/home_controller.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:chat_app/helper/context_extensions.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ShrHelper _prefs = ShrHelper();
  final HomeController _homeController = HomeController();

  bool _isLoadingProfile = true;
  String _name = 'User';
  String _email = '';
  String _phone = '';
  String _photoUrl = '';

  bool _isDarkMode = true;
  String _textSize = 'Normal';
  bool _notificationsEnabled = true;
  bool _readReceiptsEnabled = true;
  bool _lastSeenEnabled = true;
  bool _enterToSendEnabled = false;
  bool _callAlertsEnabled = true;
  bool _autoDownloadEnabled = true;

  bool _isClearingCache = false;
  int _cacheFileCount = 0;
  int _cacheBytes = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final user = AuthService.authServices.currentUser;
    String name = user?.displayName ?? 'User';
    String email = user?.email ?? '';
    String phone = user?.phoneNumber ?? '';
    String photo = user?.photoURL ?? '';

    try {
      final doc = await FireStoreService.service.fetchSingleUser();
      final data = doc.data();
      if (data != null) {
        final dbName = data['name']?.toString().trim() ?? '';
        final dbEmail = data['email']?.toString().trim() ?? '';
        final dbPhone = data['phone']?.toString().trim() ?? '';
        final dbImage = data['image']?.toString().trim() ?? '';
        if (dbName.isNotEmpty) name = dbName;
        if (dbEmail.isNotEmpty) email = dbEmail;
        if (dbPhone.isNotEmpty) phone = dbPhone;
        if (photo.isEmpty && dbImage.isNotEmpty) photo = dbImage;
      }
    } catch (_) {
      // Fallback to FirebaseAuth values if Firestore read fails.
    }

    final isDarkMode = await _prefs.getIsDarkMode();
    final textSize = await _prefs.getTextSize();
    final notifications = await _prefs.getNotificationsEnabled();
    final readReceipts = await _prefs.getReadReceiptsEnabled();
    final lastSeen = await _prefs.getLastSeenEnabled();
    final enterToSend = await _prefs.getEnterToSendEnabled();
    final callAlerts = await _prefs.getCallAlertsEnabled();
    final autoDownload = await _prefs.getAutoDownloadEnabled();
    final cacheStats = await _calculateAllCache();

    if (!mounted) return;
    setState(() {
      _name = name;
      _email = email;
      _phone = phone;
      _photoUrl = photo;
      _isDarkMode = isDarkMode;
      _textSize = textSize;
      _notificationsEnabled = notifications;
      _readReceiptsEnabled = readReceipts;
      _lastSeenEnabled = lastSeen;
      _enterToSendEnabled = enterToSend;
      _callAlertsEnabled = callAlerts;
      _autoDownloadEnabled = autoDownload;
      _cacheFileCount = cacheStats.$1;
      _cacheBytes = cacheStats.$2;
      _isLoadingProfile = false;
    });
  }

  Future<(int, int)> _calculateAllCache() async {
    int count = 0;
    int bytes = 0;
    try {
      final tempDir = Directory.systemTemp;
      if (tempDir.existsSync()) {
        await for (final entity in tempDir.list(recursive: true)) {
          if (entity is File) {
            try {
              count++;
              bytes += await entity.length();
            } catch (_) {}
          }
        }
      }
      final imgCacheBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
      bytes += imgCacheBytes;
    } catch (_) {
      // Ignore unreadable system entries.
    }
    return (count, bytes);
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _clearAllCache() async {
    if (_isClearingCache) return;
    setState(() => _isClearingCache = true);

    int deleted = 0;
    int freedBytes = PaintingBinding.instance.imageCache.currentSizeBytes;

    // Clear in-memory decoded image cache.
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    // Clear all temporary files (cached chat images, downloads, etc.).
    try {
      final tempDir = Directory.systemTemp;
      if (tempDir.existsSync()) {
        final entries = await tempDir.list(recursive: false).toList();
        for (final entity in entries) {
          try {
            if (entity is File) {
              freedBytes += await entity.length();
              await entity.delete();
              deleted++;
            } else if (entity is Directory) {
              await for (final sub in entity.list(recursive: true)) {
                if (sub is File) {
                  try {
                    freedBytes += await sub.length();
                    deleted++;
                  } catch (_) {}
                }
              }
              await entity.delete(recursive: true);
            }
          } catch (_) {
            // Skip any file currently held open by the OS.
          }
        }
      }
    } catch (_) {
      // Ignore unreadable system temp entries.
    }

    final remaining = await _calculateAllCache();
    if (!mounted) return;
    setState(() {
      _cacheFileCount = remaining.$1;
      _cacheBytes = remaining.$2;
      _isClearingCache = false;
    });

    _showMessage(
      freedBytes > 0 || deleted > 0
          ? 'Cleared all cache ($deleted file${deleted == 1 ? '' : 's'}, ${_formatBytes(freedBytes)} freed)'
          : 'Cache is already clean',
    );
  }

  Future<void> _setThemeMode(bool isDark) async {
    setState(() => _isDarkMode = isDark);
    await _prefs.setIsDarkMode(isDark);
    Get.changeThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
    _showMessage(
      isDark ? 'Dark theme (Midnight Aurora) enabled' : 'Light theme enabled',
    );
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    final accent = AppColors.accentOf(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: isError ? AppColors.coral : accent,
              size: context.responsiveSize(20),
            ),
            SizedBox(width: context.responsiveSize(10)),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditProfileDialog() async {
    final result = await showDialog<({String name, String phone})>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: _name,
        initialPhone: _phone,
        onSave: (newName, newPhone) => FireStoreService.service
            .updateUserProfile(name: newName, phone: newPhone),
        onError: (msg) => _showMessage(msg, isError: true),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _name = result.name;
        _phone = result.phone;
      });
      _showMessage('Profile updated in Firebase');
    }
  }

  void _showAccountInfoSheet(String providerLabel) {
    final uid = AuthService.authServices.currentUser?.uid ?? '-';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.responsiveSize(26))),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.responsiveSize(20), context.responsiveSize(14), context.responsiveSize(20), context.responsiveSize(22)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: context.responsiveSize(42),
                  height: context.responsiveSize(4),
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
                    borderRadius: BorderRadius.circular(context.responsiveSize(4)),
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(16)),
              Text(
                'Account Details',
                style: TextStyle(
                  color: AppColors.textPrimaryOf(context),
                  fontSize: context.responsiveFontSize(19),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: context.responsiveSize(14)),
              _infoRow(sheetCtx, 'Display Name', _name.isNotEmpty ? _name : '-'),
              _infoRow(sheetCtx, 'Email', _email.isNotEmpty ? _email : '-'),
              _infoRow(
                sheetCtx,
                'Phone Number',
                _phone.isNotEmpty ? _phone : 'Not added',
                copyable: _phone.isNotEmpty,
              ),
              _infoRow(sheetCtx, 'Sign-in Method', providerLabel),
              _infoRow(sheetCtx, 'User ID', uid, copyable: uid != '-'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(
    BuildContext context,
    String label,
    String value, {
    bool copyable = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: context.responsiveSize(10)),
      padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(11)),
      decoration: BoxDecoration(
        color: AppColors.surfaceAltOf(context),
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textMutedOf(context),
                    fontSize: context.responsiveFontSize(11),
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
                    fontSize: context.responsiveFontSize(14),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (copyable)
            IconButton(
              icon: Icon(
                Icons.copy_rounded,
                size: context.responsiveSize(18),
                color: AppColors.accentOf(context),
              ),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                Navigator.pop(context);
                _showMessage('$label copied');
              },
            ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.help_outline_rounded,
                color: AppColors.accentOf(dialogCtx)),
            SizedBox(width: context.responsiveSize(10)),
            Text(
              'Help & Tips',
              style: TextStyle(
                color: AppColors.textPrimaryOf(dialogCtx),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Text(
          '• Long-press any message to react with emojis, reply, edit, copy, cut, forward, pin, view info, or delete.\n\n'
          '• Swipe right on a message for quick reply.\n\n'
          '• Tap the phone or video icon inside any chat to start a WebRTC call.\n\n'
          '• Edit your name and phone number anytime from Profile — changes sync to Firebase.',
          style: TextStyle(
            color: AppColors.textSecondaryOf(dialogCtx),
            fontSize: context.responsiveFontSize(13.5),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Got it',
              style: TextStyle(
                color: AppColors.accentOf(dialogCtx),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPrivacyDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.privacy_tip_outlined, color: AppColors.iris),
            SizedBox(width: context.responsiveSize(10)),
            Text(
              'Privacy Policy',
              style: TextStyle(
                color: AppColors.textPrimaryOf(dialogCtx),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Text(
          'Your account details, messages, and read receipts are stored securely in your Firebase project.\n\n'
          '• Voice and video calls use peer-to-peer WebRTC connections via Google STUN servers.\n'
          '• Cached media lives temporarily on your device and can be wiped anytime using Clear All Cache.\n'
          '• You control read receipts, last seen status, and device permissions directly from Settings.',
          style: TextStyle(
            color: AppColors.textSecondaryOf(dialogCtx),
            fontSize: context.responsiveFontSize(13.5),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Close',
              style: TextStyle(
                color: AppColors.accentOf(dialogCtx),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(context.responsiveSize(4)),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.auroraGradient,
              ),
              child: Container(
                width: context.responsiveSize(68),
                height: context.responsiveSize(68),
                padding: EdgeInsets.all(context.responsiveSize(10)),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceOf(dialogCtx),
                ),
                child: ClipOval(
                  child: Image.asset('assets/image/logo.png', fit: BoxFit.cover),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            ShaderMask(
              shaderCallback: (bounds) =>
                  AppColors.primaryGradient.createShader(bounds),
              child: Text(
                'Chat App',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: context.responsiveFontSize(22),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(6)),
            Text(
              'Version 1.0.0  •  ${_isDarkMode ? "Midnight Aurora" : "Daylight Aurora"}',
              style: TextStyle(
                color: AppColors.textSecondaryOf(dialogCtx),
                fontSize: context.responsiveFontSize(13),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            Text(
              'Real-time messaging, read receipts, emoji reactions, image sharing, and peer-to-peer WebRTC voice & video calls powered by Firebase.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMutedOf(dialogCtx),
                fontSize: context.responsiveFontSize(13),
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Close',
              style: TextStyle(
                color: AppColors.accentOf(dialogCtx),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          'Log out?',
          style: TextStyle(
            color: AppColors.textPrimaryOf(dialogCtx),
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'You will need to sign in again to access your messages and calls.',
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
              'Log out',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await _homeController.singOut();
      Get.offAllNamed(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.authServices.currentUser;
    final accent = AppColors.accentOf(context);
    final providerLabel = user == null
        ? 'Guest'
        : user.isAnonymous
            ? 'Guest Account'
            : user.providerData.isNotEmpty
                ? _formatProvider(user.providerData.first.providerId)
                : 'Email Account';

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top header bar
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
                              'Settings',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(24),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            'Manage your profile & preferences',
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
              Expanded(
                child: _isLoadingProfile
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(context.responsiveSize(16), context.responsiveSize(10), context.responsiveSize(16), context.responsiveSize(28)),
                        children: [
                          _buildProfileCard(providerLabel),
                          SizedBox(height: context.responsiveSize(22)),

                          _buildSectionHeader('ACCOUNT'),
                          _buildSectionCard([
                            _SettingsActionTile(
                              icon: Icons.person_outline_rounded,
                              iconColor: accent,
                              title: 'Edit Profile',
                              subtitle: 'Update display name and phone number',
                              onTap: _showEditProfileDialog,
                            ),
                            _buildDivider(),
                            _SettingsActionTile(
                              icon: Icons.badge_outlined,
                              iconColor: AppColors.iris,
                              title: 'Account Details',
                              subtitle: 'View email, phone, sign-in method & ID',
                              onTap: () => _showAccountInfoSheet(providerLabel),
                            ),
                          ]),
                          SizedBox(height: context.responsiveSize(20)),

                          _buildSectionHeader('APPEARANCE'),
                          _buildSectionCard([
                            _buildThemeSelector(),
                            _buildDivider(),
                            _buildTextSizeSelector(),
                          ]),
                          SizedBox(height: context.responsiveSize(20)),

                          _buildSectionHeader('CHATS & PRIVACY'),
                          _buildSectionCard([
                            _SettingsSwitchTile(
                              icon: Icons.done_all_rounded,
                              iconColor: accent,
                              title: 'Read Receipts',
                              subtitle:
                                  'Show double ticks and seen time in chats',
                              value: _readReceiptsEnabled,
                              onChanged: (value) async {
                                setState(() => _readReceiptsEnabled = value);
                                await _prefs.setReadReceiptsEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsSwitchTile(
                              icon: Icons.visibility_outlined,
                              iconColor: AppColors.iris,
                              title: 'Last Seen Status',
                              subtitle: 'Allow contacts to see your activity',
                              value: _lastSeenEnabled,
                              onChanged: (value) async {
                                setState(() => _lastSeenEnabled = value);
                                await _prefs.setLastSeenEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsSwitchTile(
                              icon: Icons.keyboard_return_rounded,
                              iconColor: AppColors.cyan,
                              title: 'Enter to Send',
                              subtitle: 'Press keyboard enter to send messages',
                              value: _enterToSendEnabled,
                              onChanged: (value) async {
                                setState(() => _enterToSendEnabled = value);
                                await _prefs.setEnterToSendEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsSwitchTile(
                              icon: Icons.image_outlined,
                              iconColor: accent,
                              title: 'Auto-download Media',
                              subtitle: 'Load shared photos automatically',
                              value: _autoDownloadEnabled,
                              onChanged: (value) async {
                                setState(() => _autoDownloadEnabled = value);
                                await _prefs.setAutoDownloadEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsActionTile(
                              icon: Icons.cleaning_services_rounded,
                              iconColor: AppColors.coral,
                              title: 'Clear All Cache',
                              subtitle: _cacheBytes == 0 && _cacheFileCount == 0
                                  ? 'Cache is clean'
                                  : '$_cacheFileCount file${_cacheFileCount == 1 ? '' : 's'} • ${_formatBytes(_cacheBytes)}',
                              trailing: _isClearingCache
                                  ? SizedBox(
                                      width: context.responsiveSize(18),
                                      height: context.responsiveSize(18),
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : null,
                              onTap: _clearAllCache,
                            ),
                          ]),
                          SizedBox(height: context.responsiveSize(20)),

                          _buildSectionHeader('NOTIFICATIONS & CALLS'),
                          _buildSectionCard([
                            _SettingsSwitchTile(
                              icon: Icons.notifications_active_outlined,
                              iconColor: accent,
                              title: 'Push Notifications',
                              subtitle: 'Alerts for new messages and replies',
                              value: _notificationsEnabled,
                              onChanged: (value) async {
                                setState(() => _notificationsEnabled = value);
                                await _prefs.setNotificationsEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsSwitchTile(
                              icon: Icons.ring_volume_outlined,
                              iconColor: AppColors.cyan,
                              title: 'Call Sound & Alerts',
                              subtitle:
                                  'Ringtone alerts for incoming voice & video calls',
                              value: _callAlertsEnabled,
                              onChanged: (value) async {
                                setState(() => _callAlertsEnabled = value);
                                await _prefs.setCallAlertsEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _SettingsActionTile(
                              icon: Icons.security_rounded,
                              iconColor: AppColors.iris,
                              title: 'App Permissions',
                              subtitle: 'Camera, microphone & notification access',
                              onTap: () => openAppSettings(),
                            ),
                          ]),
                          SizedBox(height: context.responsiveSize(20)),

                          _buildSectionHeader('SUPPORT & ABOUT'),
                          _buildSectionCard([
                            _SettingsActionTile(
                              icon: Icons.help_outline_rounded,
                              iconColor: accent,
                              title: 'Help & Tips',
                              subtitle: 'Quick guide to reactions, replies & calls',
                              onTap: _showHelpDialog,
                            ),
                            _buildDivider(),
                            _SettingsActionTile(
                              icon: Icons.privacy_tip_outlined,
                              iconColor: AppColors.iris,
                              title: 'Privacy Policy',
                              subtitle: 'How your data and calls are handled',
                              onTap: _showPrivacyDialog,
                            ),
                            _buildDivider(),
                            _SettingsActionTile(
                              icon: Icons.info_outline_rounded,
                              iconColor: AppColors.cyan,
                              title: 'About Chat App',
                              subtitle: 'Version 1.0.0',
                              onTap: _showAboutDialog,
                            ),
                          ]),
                          SizedBox(height: context.responsiveSize(24)),

                          // Log out button
                          Material(
                            color: AppColors.coral.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                              onTap: _confirmLogout,
                              child: Container(
                                height: context.responsiveSize(56),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                                  border: Border.all(
                                    color:
                                        AppColors.coral.withValues(alpha: 0.42),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.logout_rounded,
                                      color: AppColors.coral,
                                      size: context.responsiveSize(20),
                                    ),
                                    SizedBox(width: context.responsiveSize(10)),
                                    Text(
                                      'Log out',
                                      style: TextStyle(
                                        color: AppColors.coral,
                                        fontSize: context.responsiveFontSize(15),
                                        fontWeight: FontWeight.w800,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeSelector() {
    final accent = AppColors.accentOf(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(13)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: context.responsiveSize(40),
                height: context.responsiveSize(40),
                decoration: BoxDecoration(
                  color: AppColors.iris.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(context.responsiveSize(13)),
                ),
                child: Icon(
                  _isDarkMode
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  color: AppColors.iris,
                  size: context.responsiveSize(20),
                ),
              ),
              SizedBox(width: context.responsiveSize(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App Theme',
                      style: TextStyle(
                        color: AppColors.textPrimaryOf(context),
                        fontSize: context.responsiveFontSize(15),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: context.responsiveSize(2)),
                    Text(
                      _isDarkMode ? 'Midnight Aurora (Dark)' : 'Daylight Aurora (Light)',
                      style: TextStyle(
                        color: AppColors.textSecondaryOf(context),
                        fontSize: context.responsiveFontSize(12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.responsiveSize(12)),
          Row(
            children: [
              Expanded(
                child: _ThemeOptionPill(
                  icon: Icons.light_mode_rounded,
                  label: 'Light',
                  selected: !_isDarkMode,
                  accent: accent,
                  onTap: () => _setThemeMode(false),
                ),
              ),
              SizedBox(width: context.responsiveSize(10)),
              Expanded(
                child: _ThemeOptionPill(
                  icon: Icons.dark_mode_rounded,
                  label: 'Dark',
                  selected: _isDarkMode,
                  accent: accent,
                  onTap: () => _setThemeMode(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextSizeSelector() {
    final accent = AppColors.accentOf(context);
    const sizes = ['Small', 'Normal', 'Large'];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(13)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: context.responsiveSize(40),
                height: context.responsiveSize(40),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(context.responsiveSize(13)),
                ),
                child: Icon(
                  Icons.text_fields_rounded,
                  color: AppColors.cyan,
                  size: context.responsiveSize(20),
                ),
              ),
              SizedBox(width: context.responsiveSize(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Message Text Size',
                      style: TextStyle(
                        color: AppColors.textPrimaryOf(context),
                        fontSize: context.responsiveFontSize(15),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: context.responsiveSize(2)),
                    Text(
                      'Current: $_textSize',
                      style: TextStyle(
                        color: AppColors.textSecondaryOf(context),
                        fontSize: context.responsiveFontSize(12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.responsiveSize(12)),
          Row(
            children: sizes.map((size) {
              final selected = _textSize == size;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: size == sizes.last ? 0 : 8),
                  child: Material(
                    color: selected
                        ? accent.withValues(alpha: 0.18)
                        : AppColors.surfaceAltOf(context),
                    borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                      onTap: () async {
                        setState(() => _textSize = size);
                        await _prefs.setTextSize(size);
                      },
                      child: Container(
                        height: context.responsiveSize(38),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(context.responsiveSize(12)),
                          border: Border.all(
                            color: selected
                                ? accent
                                : AppColors.borderOf(context),
                          ),
                        ),
                        child: Text(
                          size,
                          style: TextStyle(
                            color: selected
                                ? accent
                                : AppColors.textSecondaryOf(context),
                            fontSize: context.responsiveFontSize(13),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(String providerLabel) {
    final dark = AppColors.isDark(context);
    final accent = AppColors.accentOf(context);
    return Container(
      padding: EdgeInsets.all(context.responsiveSize(18)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.iris.withValues(alpha: dark ? 0.26 : 0.14),
            AppColors.surfaceOf(context).withValues(alpha: dark ? 0.94 : 1.0),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(context.responsiveSize(26)),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: (dark ? const Color(0xFF000000) : const Color(0xFF334155))
                .withValues(alpha: dark ? 0.3 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          AuroraAvatar(
            imageUrl: _photoUrl,
            radius: context.responsiveSize(34),
            fallbackText: _name.isNotEmpty ? _name : _email,
          ),
          SizedBox(width: context.responsiveSize(16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name.isNotEmpty ? _name : 'User',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(19),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (_email.isNotEmpty) ...[
                  SizedBox(height: context.responsiveSize(3)),
                  Text(
                    _email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(13),
                    ),
                  ),
                ],
                if (_phone.isNotEmpty) ...[
                  SizedBox(height: context.responsiveSize(2)),
                  Text(
                    _phone,
                    style: TextStyle(
                      color: AppColors.textMutedOf(context),
                      fontSize: context.responsiveFontSize(12),
                    ),
                  ),
                ],
                SizedBox(height: context.responsiveSize(8)),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: context.responsiveSize(10), vertical: context.responsiveSize(4)),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(context.responsiveSize(20)),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    providerLabel,
                    style: TextStyle(
                      color: accent,
                      fontSize: context.responsiveFontSize(11),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: context.responsiveSize(8)),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceAltOf(context),
              borderRadius: BorderRadius.circular(context.responsiveSize(14)),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: IconButton(
              tooltip: 'Edit Profile',
              onPressed: _showEditProfileDialog,
              icon: Icon(
                Icons.edit_outlined,
                color: accent,
                size: context.responsiveSize(20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.only(left: context.responsiveSize(6), bottom: context.responsiveSize(8)),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.textMutedOf(context),
          fontSize: context.responsiveFontSize(11.5),
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSectionCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context)
            .withValues(alpha: AppColors.isDark(context) ? 0.92 : 1.0),
        borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: context.responsiveSize(1),
      indent: 64,
      endIndent: 16,
      color: AppColors.borderOf(context).withValues(alpha: 0.65),
    );
  }

  String _formatProvider(String providerId) {
    switch (providerId) {
      case 'google.com':
        return 'Google Account';
      case 'facebook.com':
        return 'Facebook Account';
      case 'github.com':
        return 'GitHub Account';
      case 'password':
        return 'Email Account';
      default:
        return 'Connected Account';
    }
  }
}

class _ThemeOptionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ThemeOptionPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.16)
          : AppColors.surfaceAltOf(context),
      borderRadius: BorderRadius.circular(context.responsiveSize(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        onTap: onTap,
        child: Container(
          height: context.responsiveSize(44),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            border: Border.all(
              color: selected ? accent : AppColors.borderOf(context),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: context.responsiveSize(18),
                color: selected ? accent : AppColors.textSecondaryOf(context),
              ),
              SizedBox(width: context.responsiveSize(8)),
              Text(
                label,
                style: TextStyle(
                  color: selected ? accent : AppColors.textSecondaryOf(context),
                  fontSize: context.responsiveFontSize(13.5),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _SettingsActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(context.responsiveSize(20)),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(13)),
        child: Row(
          children: [
            Container(
              width: context.responsiveSize(40),
              height: context.responsiveSize(40),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.responsiveSize(13)),
              ),
              child: Icon(icon, color: iconColor, size: context.responsiveSize(20)),
            ),
            SizedBox(width: context.responsiveSize(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontSize: context.responsiveFontSize(15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(2)),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(12.5),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.responsiveSize(8)),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                  size: context.responsiveSize(20),
                ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(context.responsiveSize(20)),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(14), vertical: context.responsiveSize(11)),
        child: Row(
          children: [
            Container(
              width: context.responsiveSize(40),
              height: context.responsiveSize(40),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.responsiveSize(13)),
              ),
              child: Icon(icon, color: iconColor, size: context.responsiveSize(20)),
            ),
            SizedBox(width: context.responsiveSize(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontSize: context.responsiveFontSize(15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(2)),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: context.responsiveFontSize(12.5),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.responsiveSize(8)),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor:
                  AppColors.isDark(context) ? AppColors.onMint : const Color(0xFFFFFFFF),
              activeTrackColor: accent,
              inactiveThumbColor: AppColors.textSecondaryOf(context),
              inactiveTrackColor: AppColors.surfaceAltOf(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final Future<void> Function(String name, String phone) onSave;
  final ValueChanged<String> onError;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialPhone,
    required this.onSave,
    required this.onError,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final newName = _nameController.text.trim();
    final newPhone = _phoneController.text.trim();
    try {
      await widget.onSave(newName, newPhone);
      if (!mounted) return;
      Navigator.pop(context, (name: newName, phone: newPhone));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onError('Could not update profile: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentOf(context);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.edit_rounded, color: accent, size: context.responsiveSize(22)),
          SizedBox(width: context.responsiveSize(10)),
          Text(
            'Edit Profile',
            style: TextStyle(
              color: AppColors.textPrimaryOf(context),
              fontSize: context.responsiveFontSize(20),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Display Name',
                style: TextStyle(
                  color: AppColors.textSecondaryOf(context),
                  fontSize: context.responsiveFontSize(12),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: context.responsiveSize(6)),
              TextFormField(
                controller: _nameController,
                style: TextStyle(color: AppColors.textPrimaryOf(context)),
                decoration: const InputDecoration(
                  hintText: 'Your display name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a name';
                  }
                  return null;
                },
              ),
              SizedBox(height: context.responsiveSize(14)),
              Text(
                'Phone Number',
                style: TextStyle(
                  color: AppColors.textSecondaryOf(context),
                  fontSize: context.responsiveFontSize(12),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: context.responsiveSize(6)),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: AppColors.textPrimaryOf(context)),
                decoration: const InputDecoration(
                  hintText: 'Optional phone number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondaryOf(context)),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor:
                AppColors.isDark(context) ? AppColors.onMint : const Color(0xFFFFFFFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            ),
          ),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? SizedBox(
                  width: context.responsiveSize(16),
                  height: context.responsiveSize(16),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.isDark(context)
                        ? AppColors.onMint
                        : const Color(0xFFFFFFFF),
                  ),
                )
              : const Text(
                  'Save',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
        ),
      ],
    );
  }
}
