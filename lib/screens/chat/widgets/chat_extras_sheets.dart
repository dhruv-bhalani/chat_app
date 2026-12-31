import 'dart:convert';

import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/link_helper.dart';
import 'package:chat_app/helper/media_helper.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Result returned from [ChatWallpaperPickerSheet].
class ChatWallpaperSelection {
  final String wallpaperId;
  final String? customImageBase64;
  final bool resetToDefault;

  const ChatWallpaperSelection({
    required this.wallpaperId,
    this.customImageBase64,
    this.resetToDefault = false,
  });
}

/// Renders either the user's custom photo wallpaper (with readability scrim)
/// or the selected [ChatWallpaper] gradient preset.
class ChatWallpaperBackground extends StatelessWidget {
  final String wallpaperId;
  final String? customImageBase64;
  final Widget child;

  const ChatWallpaperBackground({
    super.key,
    required this.wallpaperId,
    this.customImageBase64,
    required this.child,
  });

  Uint8List? _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decode(customImageBase64);
    final preset = ChatWallpaper.byId(wallpaperId);
    final dark = AppColors.isDark(context);

    if (bytes == null) {
      return Container(
        decoration: BoxDecoration(gradient: preset.gradientFor(context)),
        child: child,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
        // Subtle overlay so text bubbles stay sharp & readable on any photo.
        Container(
          color: (dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF))
              .withValues(alpha: dark ? 0.42 : 0.48),
        ),
        child,
      ],
    );
  }
}

/// Luxury visual grid picker for custom photo wallpapers + 6 curated presets.
class ChatWallpaperPickerSheet extends StatefulWidget {
  final String selectedId;
  final String? customImageBase64;
  final String? title;
  final bool hasPerChatOverride;

  const ChatWallpaperPickerSheet({
    super.key,
    required this.selectedId,
    this.customImageBase64,
    this.title,
    this.hasPerChatOverride = false,
  });

  @override
  State<ChatWallpaperPickerSheet> createState() =>
      _ChatWallpaperPickerSheetState();
}

class _ChatWallpaperPickerSheetState extends State<ChatWallpaperPickerSheet> {
  final ImagePicker _picker = ImagePicker();
  bool _picking = false;

  Future<void> _pickCustomImage(ImageSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 1280,
        imageQuality: 50,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final encoded = base64Encode(bytes);
      if (encoded.length > 700 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image is too large. Please choose a smaller photo.'),
          ),
        );
        return;
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        ChatWallpaperSelection(
          wallpaperId: widget.selectedId,
          customImageBase64: encoded,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick wallpaper: $e')),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Uint8List? _decodePreview() {
    final raw = widget.customImageBase64;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);
    final customBytes = _decodePreview();
    final hasCustom = customBytes != null;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.responsiveSize(28)),
        ),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
      ),
      padding: EdgeInsets.fromLTRB(
        context.responsiveSize(20),
        context.responsiveSize(12),
        context.responsiveSize(20),
        context.responsiveSize(24),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: context.responsiveSize(40),
                  height: context.responsiveSize(4),
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
                    borderRadius:
                        BorderRadius.circular(context.responsiveSize(4)),
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(14)),
              Row(
                children: [
                  Icon(
                    Icons.wallpaper_rounded,
                    color: gold,
                    size: context.responsiveSize(22),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: Text(
                      widget.title ?? 'Chat Wallpaper',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimaryOf(context),
                        fontSize: context.responsiveFontSize(18),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (widget.hasPerChatOverride)
                    TextButton(
                      onPressed: () => Navigator.pop(
                        context,
                        ChatWallpaperSelection(
                          wallpaperId: widget.selectedId,
                          resetToDefault: true,
                        ),
                      ),
                      child: Text(
                        'Use Default',
                        style: TextStyle(
                          color: gold,
                          fontSize: context.responsiveFontSize(12),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: context.responsiveSize(14)),

              // Custom photo wallpaper section
              Container(
                padding: EdgeInsets.all(context.responsiveSize(12)),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAltOf(context),
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(18)),
                  border: Border.all(
                    color: hasCustom ? gold : AppColors.borderOf(context),
                    width: hasCustom ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(12)),
                      child: SizedBox(
                        width: context.responsiveSize(48),
                        height: context.responsiveSize(48),
                        child: hasCustom
                            ? Image.memory(customBytes, fit: BoxFit.cover)
                            : Container(
                                color: gold.withValues(alpha: 0.14),
                                child: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: gold,
                                  size: context.responsiveSize(24),
                                ),
                              ),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasCustom ? 'Custom Photo Active' : 'Custom Photo',
                            style: TextStyle(
                              color: AppColors.textPrimaryOf(context),
                              fontSize: context.responsiveFontSize(13.5),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            hasCustom
                                ? 'Tap to change or remove'
                                : 'Choose from gallery or camera',
                            style: TextStyle(
                              color: AppColors.textMutedOf(context),
                              fontSize: context.responsiveFontSize(11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_picking)
                      SizedBox(
                        width: context.responsiveSize(20),
                        height: context.responsiveSize(20),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: gold,
                        ),
                      )
                    else ...[
                      IconButton(
                        tooltip: 'Gallery',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _pickCustomImage(ImageSource.gallery),
                        icon: Icon(
                          Icons.photo_library_outlined,
                          color: accent,
                          size: context.responsiveSize(21),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Camera',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _pickCustomImage(ImageSource.camera),
                        icon: Icon(
                          Icons.camera_alt_outlined,
                          color: gold,
                          size: context.responsiveSize(21),
                        ),
                      ),
                      if (hasCustom)
                        IconButton(
                          tooltip: 'Remove photo',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.pop(
                            context,
                            ChatWallpaperSelection(
                              wallpaperId: widget.selectedId,
                              customImageBase64: null,
                            ),
                          ),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.coral,
                            size: context.responsiveSize(20),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: context.responsiveSize(16)),
              Text(
                'OR PICK A THEME GRADIENT',
                style: TextStyle(
                  color: AppColors.textMutedOf(context),
                  fontSize: context.responsiveFontSize(10.5),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              SizedBox(height: context.responsiveSize(10)),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: ChatWallpaper.presets.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: context.responsiveSize(10),
                  mainAxisSpacing: context.responsiveSize(12),
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (ctx, i) {
                  final preset = ChatWallpaper.presets[i];
                  final presetPalette = ChatScreenPalette.forPreset(
                    preset.id,
                    isDark: AppColors.isDark(ctx),
                  );
                  final active = !hasCustom && preset.id == widget.selectedId;
                  return GestureDetector(
                    onTap: () => Navigator.pop(
                      ctx,
                      ChatWallpaperSelection(
                        wallpaperId: preset.id,
                        customImageBase64: null,
                      ),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        gradient: preset.gradientFor(ctx),
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(18)),
                        border: Border.all(
                          color: active
                              ? presetPalette.accent
                              : presetPalette.appBarBorder
                                  .withValues(alpha: 0.9),
                          width: active ? 2.2 : 1,
                        ),
                      ),
                      padding: EdgeInsets.all(context.responsiveSize(10)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                width: context.responsiveSize(10),
                                height: context.responsiveSize(10),
                                decoration: BoxDecoration(
                                  color: presetPalette.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              if (active)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: presetPalette.accent,
                                  size: context.responsiveSize(16),
                                ),
                            ],
                          ),
                          // Mini chat bubble preview showing actual adaptive colors
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: context.responsiveSize(38),
                                  height: context.responsiveSize(9),
                                  decoration: BoxDecoration(
                                    color: presetPalette.incomingBubble,
                                    borderRadius: BorderRadius.circular(
                                        context.responsiveSize(6)),
                                    border: Border.all(
                                      color: presetPalette.incomingBorder,
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(4)),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  width: context.responsiveSize(44),
                                  height: context.responsiveSize(9),
                                  decoration: BoxDecoration(
                                    color: presetPalette.outgoingBubble,
                                    borderRadius: BorderRadius.circular(
                                        context.responsiveSize(6)),
                                  ),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(8)),
                              Text(
                                preset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(ctx),
                                  fontSize: context.responsiveFontSize(10.5),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              SizedBox(height: context.responsiveSize(12)),
              Row(
                children: [
                  Icon(
                    Icons.palette_outlined,
                    size: context.responsiveSize(14),
                    color: AppColors.textMutedOf(context),
                  ),
                  SizedBox(width: context.responsiveSize(6)),
                  Expanded(
                    child: Text(
                      'App bar, bubbles & accents match your wallpaper automatically.',
                      style: TextStyle(
                        color: AppColors.textMutedOf(context),
                        fontSize: context.responsiveFontSize(11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Disappearing messages timer selector (Off / 24 hours / 7 days).
class DisappearingMessagesSheet extends StatelessWidget {
  final int currentHours;

  const DisappearingMessagesSheet({super.key, required this.currentHours});

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final options = <(int hours, String title, String subtitle)>[
      (0, 'Off', 'Messages stay until deleted manually'),
      (24, '24 hours', 'New messages expire 24 hours after sending'),
      (168, '7 days', 'New messages expire 7 days after sending'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.responsiveSize(28)),
        ),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
      ),
      padding: EdgeInsets.fromLTRB(
        context.responsiveSize(18),
        context.responsiveSize(12),
        context.responsiveSize(18),
        context.responsiveSize(24),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: context.responsiveSize(40),
                height: context.responsiveSize(4),
                decoration: BoxDecoration(
                  color: AppColors.borderOf(context),
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(4)),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            Row(
              children: [
                Icon(
                  Icons.timelapse_rounded,
                  color: gold,
                  size: context.responsiveSize(22),
                ),
                SizedBox(width: context.responsiveSize(10)),
                Text(
                  'Disappearing Messages',
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontSize: context.responsiveFontSize(19),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            SizedBox(height: context.responsiveSize(12)),
            ...options.map((opt) {
              final selected = opt.$1 == currentHours;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                ),
                leading: Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? gold : AppColors.textMutedOf(context),
                ),
                title: Text(
                  opt.$2,
                  style: TextStyle(
                    color: AppColors.textPrimaryOf(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  opt.$3,
                  style: TextStyle(
                    color: AppColors.textMutedOf(context),
                    fontSize: context.responsiveFontSize(12),
                  ),
                ),
                onTap: () => Navigator.pop(context, opt.$1),
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Tabbed Shared Media (Photos) & Shared Links gallery for any conversation.
class SharedMediaLinksSheet extends StatelessWidget {
  final String title;
  final List<ChatModal> messages;

  const SharedMediaLinksSheet({
    super.key,
    required this.title,
    required this.messages,
  });

  static final RegExp _urlRegex = RegExp(
    r'https?://[^\s]+',
    caseSensitive: false,
  );

  Uint8List? _decodeBase64(String raw) {
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);

    final photos = messages
        .where((m) => m.type == 'image' && m.msg.trim().isNotEmpty)
        .toList()
        .reversed
        .toList();

    final links = <({String url, String preview})>[];
    for (final m in messages.reversed) {
      if (m.type != 'text') continue;
      for (final match in _urlRegex.allMatches(m.msg)) {
        final url = match.group(0);
        if (url != null) links.add((url: url, preview: m.msg));
      }
    }

    return DefaultTabController(
      length: 2,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.72,
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.responsiveSize(28)),
          ),
          border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        ),
        child: Column(
          children: [
            SizedBox(height: context.responsiveSize(12)),
            Container(
              width: context.responsiveSize(40),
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
                context.responsiveSize(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.collections_outlined, color: gold),
                  SizedBox(width: context.responsiveSize(10)),
                  Expanded(
                    child: Text(
                      '$title • Media & Links',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimaryOf(context),
                        fontSize: context.responsiveFontSize(17),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TabBar(
              indicatorColor: gold,
              labelColor: gold,
              unselectedLabelColor: AppColors.textMutedOf(context),
              tabs: [
                Tab(text: 'Photos (${photos.length})'),
                Tab(text: 'Links (${links.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  photos.isEmpty
                      ? Center(
                          child: Text(
                            'No shared photos yet',
                            style: TextStyle(
                                color: AppColors.textMutedOf(context)),
                          ),
                        )
                      : GridView.builder(
                          padding: EdgeInsets.all(context.responsiveSize(14)),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: context.responsiveSize(8),
                            mainAxisSpacing: context.responsiveSize(8),
                          ),
                          itemCount: photos.length,
                          itemBuilder: (ctx, i) {
                            final raw = photos[i].msg;
                            final isHttp = raw.startsWith('http');
                            final bytes = isHttp ? null : _decodeBase64(raw);
                            return GestureDetector(
                              onTap: () => openChatImageViewer(
                                context: ctx,
                                bytes: bytes,
                                imageSource: isHttp ? raw : null,
                                title: title,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                    context.responsiveSize(12)),
                                child: isHttp
                                    ? Image.network(raw, fit: BoxFit.cover)
                                    : (bytes != null
                                        ? Image.memory(bytes, fit: BoxFit.cover)
                                        : Container(
                                            color:
                                                AppColors.surfaceAltOf(ctx))),
                              ),
                            );
                          },
                        ),
                  links.isEmpty
                      ? Center(
                          child: Text(
                            'No shared links yet',
                            style: TextStyle(
                                color: AppColors.textMutedOf(context)),
                          ),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.all(context.responsiveSize(14)),
                          itemCount: links.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(height: context.responsiveSize(8)),
                          itemBuilder: (ctx, i) {
                            final item = links[i];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: ChatLinkPreviewCard(
                                    url: item.url,
                                    compact: true,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Copy link',
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    size: context.responsiveSize(18),
                                    color: AppColors.textSecondaryOf(ctx),
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: item.url),
                                    );
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      const SnackBar(
                                        content: Text('Link copied'),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
