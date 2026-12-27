import 'dart:convert';
import 'dart:ui' as ui;

import 'package:chat_app/helper/context_extensions.dart';
import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Dark palette (Obsidian Gold & Emerald).
  static const Color bg = Color(0xFF0B0D10);
  static const Color bgDeep = Color(0xFF060709);
  static const Color surface = Color(0xFF12151B);
  static const Color surfaceAlt = Color(0xFF1A1E26);
  static const Color border = Color(0xFF282E3A);

  // Light palette (Warm Ivory Gold & Emerald).
  static const Color lightBg = Color(0xFFF7F4EE);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEFEAE0);
  static const Color lightBorder = Color(0xFFDCD4C4);
  static const Color lightTextPrimary = Color(0xFF181612);
  static const Color lightTextSecondary = Color(0xFF57524A);
  static const Color lightTextMuted = Color(0xFF827B70);
  static const Color lightMintAccent = Color(0xFF047857);
  static const Color lightGoldAccent = Color(0xFFB4842B);

  // Brand accents: Emerald + Champagne Gold + Jewel Teal + Ruby Rose.
  static const Color emerald = Color(0xFF10B981);
  static const Color gold = Color(0xFFE8B85A);
  static const Color teal = Color(0xFF2DD4BF);
  static const Color ruby = Color(0xFFF43F5E);

  // Preserved semantic aliases so every screen adopts the new palette seamlessly.
  static const Color mint = emerald;
  static const Color cyan = gold;
  static const Color iris = teal;
  static const Color coral = ruby;

  // High-contrast warm typography (dark defaults).
  static const Color textPrimary = Color(0xFFF5F3EE);
  static const Color textSecondary = Color(0xFFA6A29A);
  static const Color textMuted = Color(0xFF6E6A63);
  static const Color onMint = Color(0xFF041F15);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [emerald, Color(0xFF059669)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldGradient = LinearGradient(
    colors: [gold, Color(0xFFC99235)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient auroraGradient = LinearGradient(
    colors: [gold, emerald, teal],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    colors: [gold, emerald],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Adaptive helpers for Light & Dark mode.
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) => isDark(context) ? bg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? surface : lightSurface;

  static Color surfaceAltOf(BuildContext context) =>
      isDark(context) ? surfaceAlt : lightSurfaceAlt;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? border : lightBorder;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? textPrimary : lightTextPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? textSecondary : lightTextSecondary;

  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? textMuted : lightTextMuted;

  static Color accentOf(BuildContext context) =>
      isDark(context) ? emerald : lightMintAccent;

  static Color goldOf(BuildContext context) =>
      isDark(context) ? gold : lightGoldAccent;
}

/// Curated chat wallpaper presets shared between 1-to-1 chat, group chat & settings.
class ChatWallpaper {
  final String id;
  final String name;
  final List<Color> darkColors;
  final List<Color> lightColors;
  final Color previewAccent;

  const ChatWallpaper({
    required this.id,
    required this.name,
    required this.darkColors,
    required this.lightColors,
    required this.previewAccent,
  });

  LinearGradient gradientFor(BuildContext context) {
    final colors = AppColors.isDark(context) ? darkColors : lightColors;
    return LinearGradient(
      colors: colors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  static const List<ChatWallpaper> presets = [
    ChatWallpaper(
      id: 'obsidian',
      name: 'Obsidian Luxe',
      darkColors: [Color(0xFF0B0D10), Color(0xFF10151C), Color(0xFF0D1412)],
      lightColors: [Color(0xFFF7F4EE), Color(0xFFF2ECE0), Color(0xFFEAF3EE)],
      previewAccent: AppColors.gold,
    ),
    ChatWallpaper(
      id: 'emerald_mist',
      name: 'Emerald Mist',
      darkColors: [Color(0xFF071510), Color(0xFF0C231B), Color(0xFF091318)],
      lightColors: [Color(0xFFECFDF5), Color(0xFFD1FAE5), Color(0xFFF0FDFA)],
      previewAccent: AppColors.emerald,
    ),
    ChatWallpaper(
      id: 'champagne',
      name: 'Champagne Dusk',
      darkColors: [Color(0xFF17120A), Color(0xFF21180E), Color(0xFF0E1014)],
      lightColors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7), Color(0xFFF7F4EE)],
      previewAccent: Color(0xFFE8B85A),
    ),
    ChatWallpaper(
      id: 'royal_teal',
      name: 'Royal Teal',
      darkColors: [Color(0xFF061517), Color(0xFF0A2428), Color(0xFF0B1218)],
      lightColors: [Color(0xFFF0FDFA), Color(0xFFCCFBF1), Color(0xFFEFF6FF)],
      previewAccent: AppColors.teal,
    ),
    ChatWallpaper(
      id: 'velvet_rose',
      name: 'Velvet Noir',
      darkColors: [Color(0xFF160B10), Color(0xFF1F0F17), Color(0xFF0D0E12)],
      lightColors: [Color(0xFFFFF1F2), Color(0xFFFFE4E6), Color(0xFFF8F4F5)],
      previewAccent: AppColors.ruby,
    ),
    ChatWallpaper(
      id: 'midnight_slate',
      name: 'Slate Carbon',
      darkColors: [Color(0xFF0F1218), Color(0xFF171C26), Color(0xFF0B0D10)],
      lightColors: [Color(0xFFF8FAFC), Color(0xFFE2E8F0), Color(0xFFF1F5F9)],
      previewAccent: Color(0xFF94A3B8),
    ),
  ];

  static ChatWallpaper byId(String? id) {
    return presets.firstWhere(
      (w) => w.id == id,
      orElse: () => presets.first,
    );
  }
}

/// Dynamic chat screen color scheme derived from either a [ChatWallpaper] preset
/// or the dominant color extracted from a user's custom photo wallpaper.
class ChatScreenPalette {
  final Color accent;
  final Color secondaryAccent;
  final Color onAccent;
  final Color appBarBg;
  final Color appBarBorder;
  final Color actionButtonBg;
  final Color composerBg;
  final Color inputBg;
  final Color outgoingBubble;
  final Color outgoingText;
  final Color outgoingMeta;
  final Color incomingBubble;
  final Color incomingBorder;
  final Color incomingText;
  final Color incomingMeta;
  final Color seenTick;

  const ChatScreenPalette({
    required this.accent,
    required this.secondaryAccent,
    required this.onAccent,
    required this.appBarBg,
    required this.appBarBorder,
    required this.actionButtonBg,
    required this.composerBg,
    required this.inputBg,
    required this.outgoingBubble,
    required this.outgoingText,
    required this.outgoingMeta,
    required this.incomingBubble,
    required this.incomingBorder,
    required this.incomingText,
    required this.incomingMeta,
    required this.seenTick,
  });

  static final Map<String, Color> _dominantColorCache = {};

  /// Extracts a vibrant, representative seed color from a base64 wallpaper image
  /// using a tiny 24x24 software decode (cached in memory, zero extra packages).
  static Future<Color?> extractDominantColor(String? base64Image) async {
    if (base64Image == null || base64Image.trim().isEmpty) return null;
    final clean =
        base64Image.contains(',') ? base64Image.split(',').last : base64Image;
    final cacheKey =
        '${clean.length}_${clean.substring(0, clean.length > 32 ? 32 : clean.length)}';
    final cached = _dominantColorCache[cacheKey];
    if (cached != null) return cached;

    ui.Codec? codec;
    ui.Image? image;
    try {
      final bytes = base64Decode(clean);
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 24,
        targetHeight: 24,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return null;

      final pixels = data.buffer.asUint8List();
      double rSum = 0, gSum = 0, bSum = 0, weightSum = 0;
      double rFallback = 0, gFallback = 0, bFallback = 0, countFallback = 0;

      for (int i = 0; i + 3 < pixels.length; i += 4) {
        final r = pixels[i];
        final g = pixels[i + 1];
        final b = pixels[i + 2];
        final a = pixels[i + 3];
        if (a < 180) continue;

        rFallback += r;
        gFallback += g;
        bFallback += b;
        countFallback += 1;

        final hsl = HSLColor.fromColor(Color.fromARGB(255, r, g, b));
        // Prefer mid-tone, colorful pixels so dark corners or bright skies don't dominate.
        if (hsl.lightness < 0.08 || hsl.lightness > 0.92) continue;
        final w = (0.18 + hsl.saturation * 1.8) *
            (1.0 - (hsl.lightness - 0.5).abs() * 1.1);
        if (w <= 0) continue;
        rSum += r * w;
        gSum += g * w;
        bSum += b * w;
        weightSum += w;
      }

      Color result;
      if (weightSum > 0.01) {
        result = Color.fromARGB(
          255,
          (rSum / weightSum).round().clamp(0, 255),
          (gSum / weightSum).round().clamp(0, 255),
          (bSum / weightSum).round().clamp(0, 255),
        );
      } else if (countFallback > 0) {
        result = Color.fromARGB(
          255,
          (rFallback / countFallback).round().clamp(0, 255),
          (gFallback / countFallback).round().clamp(0, 255),
          (bFallback / countFallback).round().clamp(0, 255),
        );
      } else {
        return null;
      }

      // Keep cache bounded.
      if (_dominantColorCache.length > 24) {
        _dominantColorCache.remove(_dominantColorCache.keys.first);
      }
      _dominantColorCache[cacheKey] = result;
      return result;
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  /// Generates a balanced, high-contrast chat screen palette from any seed color.
  factory ChatScreenPalette.fromSeed(Color seed, {required bool isDark}) {
    final base = HSLColor.fromColor(seed);
    final hue = base.hue;
    final sat =
        base.saturation < 0.14 ? 0.18 : base.saturation.clamp(0.32, 0.85);
    final secHue = (hue + 34.0) % 360.0;
    final isCyanBlue = hue >= 175 && hue <= 225;

    if (isDark) {
      final accent =
          HSLColor.fromAHSL(1, hue, sat.clamp(0.45, 0.82), 0.62).toColor();
      final secondaryAccent =
          HSLColor.fromAHSL(1, secHue, (sat * 0.85).clamp(0.35, 0.78), 0.72)
              .toColor();
      final onAccent = accent.computeLuminance() > 0.38
          ? const Color(0xFF0A0D10)
          : const Color(0xFFFFFFFF);
      final appBarBg =
          HSLColor.fromAHSL(0.94, hue, (sat * 0.45).clamp(0.14, 0.38), 0.09)
              .toColor();
      final appBarBorder =
          HSLColor.fromAHSL(1, hue, (sat * 0.42).clamp(0.16, 0.38), 0.21)
              .toColor();
      final actionButtonBg =
          HSLColor.fromAHSL(1, hue, (sat * 0.40).clamp(0.14, 0.36), 0.15)
              .toColor();
      final composerBg =
          HSLColor.fromAHSL(0.96, hue, (sat * 0.42).clamp(0.14, 0.36), 0.09)
              .toColor();
      final inputBg =
          HSLColor.fromAHSL(1, hue, (sat * 0.38).clamp(0.14, 0.32), 0.16)
              .toColor();
      final outgoingBubble =
          HSLColor.fromAHSL(1, hue, sat.clamp(0.36, 0.62), 0.24).toColor();
      final incomingBubble =
          HSLColor.fromAHSL(1, hue, (sat * 0.30).clamp(0.12, 0.28), 0.14)
              .toColor();
      final incomingBorder =
          HSLColor.fromAHSL(1, hue, (sat * 0.34).clamp(0.14, 0.30), 0.24)
              .toColor();
      final incomingMeta =
          HSLColor.fromAHSL(1, hue, (sat * 0.18).clamp(0.06, 0.18), 0.62)
              .toColor();
      final outgoingMeta =
          HSLColor.fromAHSL(1, hue, (sat * 0.28).clamp(0.12, 0.28), 0.78)
              .toColor();
      final seenTick =
          isCyanBlue ? const Color(0xFFFDE68A) : const Color(0xFF53BDEB);

      return ChatScreenPalette(
        accent: accent,
        secondaryAccent: secondaryAccent,
        onAccent: onAccent,
        appBarBg: appBarBg,
        appBarBorder: appBarBorder,
        actionButtonBg: actionButtonBg,
        composerBg: composerBg,
        inputBg: inputBg,
        outgoingBubble: outgoingBubble,
        outgoingText: const Color(0xFFF6F7F8),
        outgoingMeta: outgoingMeta,
        incomingBubble: incomingBubble,
        incomingBorder: incomingBorder,
        incomingText: const Color(0xFFF4F3F1),
        incomingMeta: incomingMeta,
        seenTick: seenTick,
      );
    }

    final accent =
        HSLColor.fromAHSL(1, hue, sat.clamp(0.45, 0.80), 0.34).toColor();
    final secondaryAccent =
        HSLColor.fromAHSL(1, secHue, (sat * 0.85).clamp(0.35, 0.75), 0.40)
            .toColor();
    final appBarBg =
        HSLColor.fromAHSL(0.96, hue, (sat * 0.45).clamp(0.14, 0.40), 0.96)
            .toColor();
    final appBarBorder =
        HSLColor.fromAHSL(1, hue, (sat * 0.38).clamp(0.14, 0.36), 0.84)
            .toColor();
    final actionButtonBg =
        HSLColor.fromAHSL(1, hue, (sat * 0.42).clamp(0.16, 0.38), 0.91)
            .toColor();
    final composerBg =
        HSLColor.fromAHSL(0.97, hue, (sat * 0.40).clamp(0.14, 0.36), 0.96)
            .toColor();
    final inputBg =
        HSLColor.fromAHSL(1, hue, (sat * 0.36).clamp(0.14, 0.34), 0.91)
            .toColor();
    final outgoingBubble =
        HSLColor.fromAHSL(1, hue, sat.clamp(0.36, 0.62), 0.86).toColor();
    final outgoingText =
        HSLColor.fromAHSL(1, hue, (sat * 0.45).clamp(0.16, 0.40), 0.13)
            .toColor();
    final outgoingMeta =
        HSLColor.fromAHSL(1, hue, (sat * 0.32).clamp(0.12, 0.30), 0.36)
            .toColor();
    final incomingBubble =
        HSLColor.fromAHSL(1, hue, (sat * 0.25).clamp(0.08, 0.22), 0.99)
            .toColor();
    final incomingBorder =
        HSLColor.fromAHSL(1, hue, (sat * 0.32).clamp(0.12, 0.28), 0.85)
            .toColor();
    final incomingText =
        HSLColor.fromAHSL(1, hue, (sat * 0.24).clamp(0.08, 0.22), 0.13)
            .toColor();
    final incomingMeta =
        HSLColor.fromAHSL(1, hue, (sat * 0.18).clamp(0.06, 0.18), 0.42)
            .toColor();
    final seenTick =
        isCyanBlue ? const Color(0xFF0F766E) : const Color(0xFF0284C7);

    return ChatScreenPalette(
      accent: accent,
      secondaryAccent: secondaryAccent,
      onAccent: const Color(0xFFFFFFFF),
      appBarBg: appBarBg,
      appBarBorder: appBarBorder,
      actionButtonBg: actionButtonBg,
      composerBg: composerBg,
      inputBg: inputBg,
      outgoingBubble: outgoingBubble,
      outgoingText: outgoingText,
      outgoingMeta: outgoingMeta,
      incomingBubble: incomingBubble,
      incomingBorder: incomingBorder,
      incomingText: incomingText,
      incomingMeta: incomingMeta,
      seenTick: seenTick,
    );
  }

  /// Resolves the curated palette for a preset ID, or derives one from a custom
  /// photo's extracted [customSeed] color.
  static ChatScreenPalette resolve(
    BuildContext context, {
    required String wallpaperId,
    Color? customSeed,
  }) {
    final dark = AppColors.isDark(context);
    if (customSeed != null) {
      return ChatScreenPalette.fromSeed(customSeed, isDark: dark);
    }
    return forPreset(wallpaperId, isDark: dark);
  }

  static ChatScreenPalette forPreset(String id, {required bool isDark}) {
    switch (id) {
      case 'emerald_mist':
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFF34D399),
                secondaryAccent: Color(0xFF6EE7B7),
                onAccent: Color(0xFF042116),
                appBarBg: Color(0xF00B1F17),
                appBarBorder: Color(0xFF1C4031),
                actionButtonBg: Color(0xFF122E23),
                composerBg: Color(0xF50B1D16),
                inputBg: Color(0xFF123024),
                outgoingBubble: Color(0xFF0F5C3F),
                outgoingText: Color(0xFFF0FDF7),
                outgoingMeta: Color(0xFF9ED3BE),
                incomingBubble: Color(0xFF10261D),
                incomingBorder: Color(0xFF1E4434),
                incomingText: Color(0xFFECFDF5),
                incomingMeta: Color(0xFF7EB39E),
                seenTick: Color(0xFF67E8F9),
              )
            : const ChatScreenPalette(
                accent: Color(0xFF059669),
                secondaryAccent: Color(0xFF0D9488),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5ECFDF5),
                appBarBorder: Color(0xFFBCEAD4),
                actionButtonBg: Color(0xFFD8F5E7),
                composerBg: Color(0xF7ECFDF5),
                inputBg: Color(0xFFD8F5E7),
                outgoingBubble: Color(0xFFBBF7D0),
                outgoingText: Color(0xFF06281A),
                outgoingMeta: Color(0xFF3D6E59),
                incomingBubble: Color(0xFFF7FFFB),
                incomingBorder: Color(0xFFC1EBD7),
                incomingText: Color(0xFF0B251B),
                incomingMeta: Color(0xFF527B6A),
                seenTick: Color(0xFF0284C7),
              );
      case 'champagne':
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFFF0C165),
                secondaryAccent: Color(0xFFFDE68A),
                onAccent: Color(0xFF241804),
                appBarBg: Color(0xF01D160B),
                appBarBorder: Color(0xFF3E3018),
                actionButtonBg: Color(0xFF291F10),
                composerBg: Color(0xF51A140B),
                inputBg: Color(0xFF291F11),
                outgoingBubble: Color(0xFF5B3E14),
                outgoingText: Color(0xFFFFFBF0),
                outgoingMeta: Color(0xFFE0C596),
                incomingBubble: Color(0xFF231C12),
                incomingBorder: Color(0xFF42341E),
                incomingText: Color(0xFFFBF4E6),
                incomingMeta: Color(0xFFB39E7C),
                seenTick: Color(0xFF7DD3FC),
              )
            : const ChatScreenPalette(
                accent: Color(0xFFB45309),
                secondaryAccent: Color(0xFFD97706),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5FFFBEB),
                appBarBorder: Color(0xFFF1DEB0),
                actionButtonBg: Color(0xFFFAF0CE),
                composerBg: Color(0xF7FFFBEB),
                inputBg: Color(0xFFF9ECC3),
                outgoingBubble: Color(0xFFFDE68A),
                outgoingText: Color(0xFF2D1B04),
                outgoingMeta: Color(0xFF785B26),
                incomingBubble: Color(0xFFFFFEF9),
                incomingBorder: Color(0xFFEFE0B8),
                incomingText: Color(0xFF261B0A),
                incomingMeta: Color(0xFF856F49),
                seenTick: Color(0xFF0369A1),
              );
      case 'royal_teal':
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFF2DD4BF),
                secondaryAccent: Color(0xFF7DD3FC),
                onAccent: Color(0xFF042124),
                appBarBg: Color(0xF0081C20),
                appBarBorder: Color(0xFF183E45),
                actionButtonBg: Color(0xFF0F2B30),
                composerBg: Color(0xF5081A1E),
                inputBg: Color(0xFF102D33),
                outgoingBubble: Color(0xFF0E4E5E),
                outgoingText: Color(0xFFF0FDFA),
                outgoingMeta: Color(0xFF9CD0DB),
                incomingBubble: Color(0xFF0D252A),
                incomingBorder: Color(0xFF1B424A),
                incomingText: Color(0xFFE8FBFB),
                incomingMeta: Color(0xFF7AAEB8),
                seenTick: Color(0xFFFDE68A),
              )
            : const ChatScreenPalette(
                accent: Color(0xFF0F766E),
                secondaryAccent: Color(0xFF0284C7),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5F0FDFA),
                appBarBorder: Color(0xFFB8E9E2),
                actionButtonBg: Color(0xFFD9F7F2),
                composerBg: Color(0xF7F0FDFA),
                inputBg: Color(0xFFD9F7F2),
                outgoingBubble: Color(0xFFCCFBF1),
                outgoingText: Color(0xFF082F2C),
                outgoingMeta: Color(0xFF3C6E6A),
                incomingBubble: Color(0xFFF7FFFE),
                incomingBorder: Color(0xFFBFEAE4),
                incomingText: Color(0xFF0C2A28),
                incomingMeta: Color(0xFF507C79),
                seenTick: Color(0xFF0284C7),
              );
      case 'velvet_rose':
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFFFB7185),
                secondaryAccent: Color(0xFFFDA4AF),
                onAccent: Color(0xFF2A0610),
                appBarBg: Color(0xF01F0E15),
                appBarBorder: Color(0xFF421F2D),
                actionButtonBg: Color(0xFF2B141E),
                composerBg: Color(0xF51C0D14),
                inputBg: Color(0xFF2A141E),
                outgoingBubble: Color(0xFF5F1E37),
                outgoingText: Color(0xFFFFF1F3),
                outgoingMeta: Color(0xFFE3B0C0),
                incomingBubble: Color(0xFF26131C),
                incomingBorder: Color(0xFF472233),
                incomingText: Color(0xFFFCEEF1),
                incomingMeta: Color(0xFFB68C9B),
                seenTick: Color(0xFF67E8F9),
              )
            : const ChatScreenPalette(
                accent: Color(0xFFBE123C),
                secondaryAccent: Color(0xFFE11D48),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5FFF1F2),
                appBarBorder: Color(0xFFF6CDD3),
                actionButtonBg: Color(0xFFFDE0E4),
                composerBg: Color(0xF7FFF1F2),
                inputBg: Color(0xFFFCE0E5),
                outgoingBubble: Color(0xFFFECDD3),
                outgoingText: Color(0xFF330A14),
                outgoingMeta: Color(0xFF854655),
                incomingBubble: Color(0xFFFFFAFB),
                incomingBorder: Color(0xFFF4D0D6),
                incomingText: Color(0xFF2E0F18),
                incomingMeta: Color(0xFF8D5C69),
                seenTick: Color(0xFF0284C7),
              );
      case 'midnight_slate':
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFF60A5FA),
                secondaryAccent: Color(0xFF93C5FD),
                onAccent: Color(0xFF061428),
                appBarBg: Color(0xF0111620),
                appBarBorder: Color(0xFF283347),
                actionButtonBg: Color(0xFF1A2232),
                composerBg: Color(0xF510151E),
                inputBg: Color(0xFF1A2232),
                outgoingBubble: Color(0xFF223A5E),
                outgoingText: Color(0xFFF1F5F9),
                outgoingMeta: Color(0xFFA9BFD8),
                incomingBubble: Color(0xFF171E2A),
                incomingBorder: Color(0xFF2B374C),
                incomingText: Color(0xFFE8EEF7),
                incomingMeta: Color(0xFF8898AE),
                seenTick: Color(0xFF5EEAD4),
              )
            : const ChatScreenPalette(
                accent: Color(0xFF2563EB),
                secondaryAccent: Color(0xFF475569),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5F1F5F9),
                appBarBorder: Color(0xFFCBD5E1),
                actionButtonBg: Color(0xFFE2E8F0),
                composerBg: Color(0xF7F1F5F9),
                inputBg: Color(0xFFE2E8F0),
                outgoingBubble: Color(0xFFDBEAFE),
                outgoingText: Color(0xFF0F2342),
                outgoingMeta: Color(0xFF4B678A),
                incomingBubble: Color(0xFFFFFFFF),
                incomingBorder: Color(0xFFCBD5E1),
                incomingText: Color(0xFF0F172A),
                incomingMeta: Color(0xFF64748B),
                seenTick: Color(0xFF0284C7),
              );
      case 'obsidian':
      default:
        return isDark
            ? const ChatScreenPalette(
                accent: Color(0xFF10B981),
                secondaryAccent: Color(0xFFE8B85A),
                onAccent: Color(0xFF041F15),
                appBarBg: Color(0xF512151B),
                appBarBorder: Color(0xFF282E3A),
                actionButtonBg: Color(0xFF1A1E26),
                composerBg: Color(0xF512151B),
                inputBg: Color(0xFF1A1E26),
                outgoingBubble: Color(0xFF144D37),
                outgoingText: Color(0xFFF5F7F6),
                outgoingMeta: Color(0xFFAEC8BC),
                incomingBubble: Color(0xFF1A1E26),
                incomingBorder: Color(0xFF282E3A),
                incomingText: Color(0xFFF5F3EE),
                incomingMeta: Color(0xFF8A8E96),
                seenTick: Color(0xFF53BDEB),
              )
            : const ChatScreenPalette(
                accent: Color(0xFF047857),
                secondaryAccent: Color(0xFFB4842B),
                onAccent: Color(0xFFFFFFFF),
                appBarBg: Color(0xF5F7F4EE),
                appBarBorder: Color(0xFFDCD4C4),
                actionButtonBg: Color(0xFFEFEAE0),
                composerBg: Color(0xF7F7F4EE),
                inputBg: Color(0xFFEFEAE0),
                outgoingBubble: Color(0xFFD9FDD3),
                outgoingText: Color(0xFF111B21),
                outgoingMeta: Color(0xFF5D6B62),
                incomingBubble: Color(0xFFFFFFFF),
                incomingBorder: Color(0xFFDCD4C4),
                incomingText: Color(0xFF181612),
                incomingMeta: Color(0xFF7A746A),
                seenTick: Color(0xFF0284C7),
              );
    }
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.emerald,
      secondary: AppColors.gold,
      tertiary: AppColors.teal,
      surface: AppColors.surface,
      onPrimary: AppColors.onMint,
      onSecondary: Color(0xFF1A1205),
      onSurface: AppColors.textPrimary,
      outline: AppColors.border,
      error: AppColors.ruby,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0x00000000),
        surfaceTintColor: Color(0x00000000),
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Color(0x00000000),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        prefixIconColor: AppColors.gold,
        suffixIconColor: AppColors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.ruby),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.ruby, width: 1.5),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(color: AppColors.textSecondary),
        bodySmall: TextStyle(color: AppColors.textMuted),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceAlt,
        contentTextStyle: const TextStyle(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.gold.withValues(alpha: 0.4)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.gold,
      ),
    );
  }

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: AppColors.lightMintAccent,
      secondary: AppColors.lightGoldAccent,
      tertiary: AppColors.teal,
      surface: AppColors.lightSurface,
      onPrimary: Color(0xFFFFFFFF),
      onSecondary: Color(0xFFFFFFFF),
      onSurface: AppColors.lightTextPrimary,
      outline: AppColors.lightBorder,
      error: AppColors.ruby,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.lightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0x00000000),
        surfaceTintColor: Color(0x00000000),
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.lightTextPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.lightTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.lightSurface,
        surfaceTintColor: Color(0x00000000),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        hintStyle:
            const TextStyle(color: AppColors.lightTextMuted, fontSize: 14),
        prefixIconColor: AppColors.lightGoldAccent,
        suffixIconColor: AppColors.lightTextSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide:
              const BorderSide(color: AppColors.lightMintAccent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.ruby),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.ruby, width: 1.5),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.lightTextPrimary,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: AppColors.lightTextPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: AppColors.lightTextPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(color: AppColors.lightTextSecondary),
        bodySmall: TextStyle(color: AppColors.lightTextMuted),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.lightSurface,
        contentTextStyle: const TextStyle(color: AppColors.lightTextPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.lightMintAccent,
      ),
    );
  }
}

/// Atmospheric Obsidian Gold & Emerald background with soft radial glows.
class AuroraBackground extends StatelessWidget {
  final Widget child;

  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    return Container(
      color: AppColors.bgOf(context),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -95,
            child: _GlowOrb(
              size: context.responsiveSize(300),
              color: AppColors.gold.withValues(alpha: dark ? 0.16 : 0.14),
            ),
          ),
          Positioned(
            top: 230,
            left: -135,
            child: _GlowOrb(
              size: context.responsiveSize(320),
              color: AppColors.emerald.withValues(alpha: dark ? 0.15 : 0.10),
            ),
          ),
          Positioned(
            bottom: -120,
            right: -70,
            child: _GlowOrb(
              size: context.responsiveSize(260),
              color: AppColors.teal.withValues(alpha: dark ? 0.10 : 0.08),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, const Color(0x00000000)],
          ),
        ),
      ),
    );
  }
}

/// Translucent Obsidian/Ivory card with a subtle gold-kissed hairline border.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 26,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color:
            AppColors.surfaceOf(context).withValues(alpha: dark ? 0.90 : 0.97),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: dark
              ? AppColors.gold.withValues(alpha: 0.18)
              : AppColors.borderOf(context),
        ),
        boxShadow: [
          BoxShadow(
            color: (dark ? const Color(0xFF000000) : const Color(0xFF423A2E))
                .withValues(alpha: dark ? 0.42 : 0.08),
            blurRadius: dark ? 30 : 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Primary luxury gradient pill button with soft emerald glow.
class AuroraButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final double height;

  const AuroraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(context.responsiveSize(18)),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.35),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: const Color(0x00000000),
        child: InkWell(
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          onTap: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  color: const Color(0xFFFFFFFF),
                  size: context.responsiveSize(20),
                ),
                SizedBox(width: context.responsiveSize(8)),
              ],
              Text(
                label,
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: context.responsiveFontSize(16),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular avatar framed with a champagne-gold-to-emerald gradient ring.
class AuroraAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final String fallbackText;

  const AuroraAvatar({
    super.key,
    this.imageUrl,
    this.radius = 24,
    this.fallbackText = '?',
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    final letter = fallbackText.trim().isNotEmpty
        ? fallbackText.trim()[0].toUpperCase()
        : '?';

    return Container(
      padding: EdgeInsets.all(context.responsiveSize(2.2)),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.avatarRingGradient,
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.surfaceAltOf(context),
        backgroundImage: hasImage ? NetworkImage(imageUrl!) : null,
        child: hasImage
            ? null
            : Text(
                letter,
                style: TextStyle(
                  color: AppColors.goldOf(context),
                  fontSize: radius * 0.78,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}

/// Sleek bordered icon button for social logins.
class SocialAuthButton extends StatelessWidget {
  final String assetPath;
  final String label;
  final VoidCallback onTap;

  const SocialAuthButton({
    super.key,
    required this.assetPath,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: label,
        child: Material(
          color: AppColors.surfaceAltOf(context),
          borderRadius: BorderRadius.circular(context.responsiveSize(18)),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(18)),
            onTap: onTap,
            child: Container(
              height: context.responsiveSize(56),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.responsiveSize(18)),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Center(
                child: ClipOval(
                  child: Image.asset(
                    assetPath,
                    width: context.responsiveSize(28),
                    height: context.responsiveSize(28),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular group avatar supporting base64 data URIs, network URLs, or a fallback group icon.
class GroupAvatar extends StatelessWidget {
  final String? imageData;
  final double radius;

  const GroupAvatar({
    super.key,
    this.imageData,
    this.radius = 24,
  });

  ImageProvider? _resolveProvider() {
    final raw = imageData?.trim() ?? '';
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return NetworkImage(raw);
    }
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return MemoryImage(base64Decode(clean));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _resolveProvider();
    final accent = AppColors.goldOf(context);
    return Container(
      padding: EdgeInsets.all(context.responsiveSize(2.4)),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.auroraGradient,
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.surfaceAltOf(context),
        backgroundImage: provider,
        child: provider == null
            ? Icon(
                Icons.groups_rounded,
                color: accent,
                size: radius * 1.05,
              )
            : null,
      ),
    );
  }
}
