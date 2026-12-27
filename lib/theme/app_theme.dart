import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:chat_app/helper/context_extensions.dart';

class AppColors {
  AppColors._();

  // Dark palette (Midnight Aurora).
  static const Color bg = Color(0xFF0A0E17);
  static const Color bgDeep = Color(0xFF070A12);
  static const Color surface = Color(0xFF121926);
  static const Color surfaceAlt = Color(0xFF1A2334);
  static const Color border = Color(0xFF25324A);

  // Light palette (Daylight Aurora).
  static const Color lightBg = Color(0xFFF3F6FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFE9EFF8);
  static const Color lightBorder = Color(0xFFD2DCEB);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF64748B);
  static const Color lightMintAccent = Color(0xFF00A887);

  // Distinctive electric mint + aurora iris + warm coral palette.
  static const Color mint = Color(0xFF00E5B4);
  static const Color cyan = Color(0xFF19C3FF);
  static const Color iris = Color(0xFF7C6BFF);
  static const Color coral = Color(0xFFFF6B8A);

  // Crisp high-contrast text hierarchy (dark defaults).
  static const Color textPrimary = Color(0xFFF2F6FF);
  static const Color textSecondary = Color(0xFF93A3BE);
  static const Color textMuted = Color(0xFF63738E);
  static const Color onMint = Color(0xFF06201A);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [mint, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient auroraGradient = LinearGradient(
    colors: [iris, cyan, mint],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    colors: [mint, iris],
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
      isDark(context) ? mint : lightMintAccent;
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.mint,
      secondary: AppColors.iris,
      tertiary: AppColors.coral,
      surface: AppColors.surface,
      onPrimary: AppColors.onMint,
      onSecondary: Color(0xFFFFFFFF),
      onSurface: AppColors.textPrimary,
      outline: AppColors.border,
      error: AppColors.coral,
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
        prefixIconColor: AppColors.mint,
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
          borderSide: const BorderSide(color: AppColors.mint, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.coral, width: 1.5),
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
          side: const BorderSide(color: AppColors.border),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.mint,
      ),
    );
  }

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: AppColors.lightMintAccent,
      secondary: AppColors.iris,
      tertiary: AppColors.coral,
      surface: AppColors.lightSurface,
      onPrimary: Color(0xFFFFFFFF),
      onSecondary: Color(0xFFFFFFFF),
      onSurface: AppColors.lightTextPrimary,
      outline: AppColors.lightBorder,
      error: AppColors.coral,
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
        prefixIconColor: AppColors.lightMintAccent,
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
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.coral, width: 1.5),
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

/// Atmospheric background with subtle mint & iris aurora glows (adapts to Light & Dark).
class AuroraBackground extends StatelessWidget {
  final Widget child;

  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    final orbAlpha = dark ? 0.16 : 0.12;
    return Container(
      color: AppColors.bgOf(context),
      child: Stack(
        children: [
          Positioned(
            top: -110,
            right: -90,
            child: _GlowOrb(
              size: context.responsiveSize(290),
              color: AppColors.mint.withValues(alpha: orbAlpha),
            ),
          ),
          Positioned(
            top: 220,
            left: -130,
            child: _GlowOrb(
              size: context.responsiveSize(310),
              color: AppColors.iris.withValues(alpha: dark ? 0.16 : 0.10),
            ),
          ),
          Positioned(
            bottom: -120,
            right: -60,
            child: _GlowOrb(
              size: context.responsiveSize(260),
              color: AppColors.cyan.withValues(alpha: dark ? 0.12 : 0.09),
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

/// Translucent card with a crisp hairline border (adapts to Light & Dark).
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
        color: AppColors.surfaceOf(context).withValues(alpha: dark ? 0.88 : 0.96),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: AppColors.borderOf(context).withValues(alpha: 0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: (dark ? const Color(0xFF000000) : const Color(0xFF334155))
                .withValues(alpha: dark ? 0.32 : 0.08),
            blurRadius: dark ? 28 : 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Primary gradient pill button with soft mint glow.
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
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(context.responsiveSize(18)),
        boxShadow: [
          BoxShadow(
            color: AppColors.mint.withValues(alpha: 0.30),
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
                Icon(icon, color: AppColors.onMint, size: context.responsiveSize(20)),
                SizedBox(width: context.responsiveSize(8)),
              ],
              Text(
                label,
                style: TextStyle(
                  color: AppColors.onMint,
                  fontSize: context.responsiveFontSize(16),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular avatar framed with a mint-to-iris gradient ring.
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
                  color: AppColors.accentOf(context),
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
    final accent = AppColors.accentOf(context);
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
