import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _floatController;
  int _currentIndex = 0;

  static const int _pageCount = 3;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ShrHelper().shareIntro();
    if (!mounted) return;
    Get.offNamed(Routes.login);
  }

  void _onNextTap() {
    if (_currentIndex < _pageCount - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final isLast = _currentIndex == _pageCount - 1;

    final titles = [
      'Luxury Messaging,\nBuilt for Speed.',
      'Voice, Video &\nSmart Groups.',
      'Custom Wallpapers\n& Total Privacy.',
    ];
    final subtitles = [
      'Instant 1-to-1 and group chats with live online status, typing indicators, and disappearing messages.',
      'Upgrade voice calls to video live, host group calls, and control members with admin permissions.',
      'Give every chat its own photo wallpaper, star key messages, and stay protected with Firebase Auth.',
    ];

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top brand & skip bar
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.responsiveSize(20),
                  context.responsiveSize(14),
                  context.responsiveSize(20),
                  context.responsiveSize(6),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(10)),
                      child: Image.asset(
                        'assets/image/logo.png',
                        width: context.responsiveSize(34),
                        height: context.responsiveSize(34),
                        fit: BoxFit.cover,
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(10)),
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          AppColors.goldGradient.createShader(bounds),
                      child: Text(
                        'Chat App',
                        style: TextStyle(
                          color: const Color(0xFFFFFFFF),
                          fontSize: context.responsiveFontSize(18),
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const Spacer(),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: isLast ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: isLast,
                        child: TextButton(
                          onPressed: _finishOnboarding,
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.surfaceAltOf(context)
                                .withValues(alpha: 0.72),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                context.responsiveSize(14),
                              ),
                              side: BorderSide(
                                color: AppColors.borderOf(context),
                              ),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: context.responsiveSize(14),
                              vertical: context.responsiveSize(6),
                            ),
                          ),
                          child: Text(
                            'Skip',
                            style: TextStyle(
                              color: AppColors.textSecondaryOf(context),
                              fontSize: context.responsiveFontSize(13),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Swipeable hero slides
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pageCount,
                  onPageChanged: (index) =>
                      setState(() => _currentIndex = index),
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.responsiveSize(24),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 6,
                            child: Center(
                              child: AnimatedBuilder(
                                animation: _floatController,
                                builder: (_, child) {
                                  final dy =
                                      (0.5 - _floatController.value) * 10;
                                  return Transform.translate(
                                    offset: Offset(0, dy),
                                    child: child,
                                  );
                                },
                                child: switch (index) {
                                  0 => _buildMessagingHero(context),
                                  1 => _buildCallsGroupsHero(context),
                                  _ => _buildPersonalizeHero(context),
                                },
                              ),
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(14)),
                          Expanded(
                            flex: 3,
                            child: Column(
                              children: [
                                ShaderMask(
                                  shaderCallback: (bounds) => AppColors
                                      .auroraGradient
                                      .createShader(bounds),
                                  child: Text(
                                    titles[index],
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: const Color(0xFFFFFFFF),
                                      fontSize: context.responsiveFontSize(30),
                                      fontWeight: FontWeight.w900,
                                      height: 1.12,
                                      letterSpacing: -0.7,
                                    ),
                                  ),
                                ),
                                SizedBox(height: context.responsiveSize(14)),
                                Text(
                                  subtitles[index],
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondaryOf(context),
                                    fontSize: context.responsiveFontSize(14.5),
                                    height: 1.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Bottom control dock
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.responsiveSize(24),
                  context.responsiveSize(6),
                  context.responsiveSize(24),
                  context.responsiveSize(20),
                ),
                child: Column(
                  children: [
                    // Animated pill indicators
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_pageCount, (i) {
                        final active = i == _currentIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          margin: EdgeInsets.symmetric(
                            horizontal: context.responsiveSize(4),
                          ),
                          width: context.responsiveSize(active ? 30 : 8),
                          height: context.responsiveSize(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              context.responsiveSize(8),
                            ),
                            color: active
                                ? gold
                                : AppColors.borderOf(context)
                                    .withValues(alpha: 0.9),
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: gold.withValues(alpha: 0.45),
                                      blurRadius: 10,
                                    ),
                                  ]
                                : null,
                          ),
                        );
                      }),
                    ),
                    SizedBox(height: context.responsiveSize(22)),
                    AuroraButton(
                      label: isLast ? 'Get Started' : 'Continue',
                      icon: isLast
                          ? Icons.rocket_launch_rounded
                          : Icons.arrow_forward_rounded,
                      height: context.responsiveSize(56),
                      onPressed: _onNextTap,
                    ),
                    SizedBox(height: context.responsiveSize(12)),
                    TextButton(
                      onPressed: _finishOnboarding,
                      child: RichText(
                        text: TextSpan(
                          text: 'Already have an account? ',
                          style: TextStyle(
                            color: AppColors.textMutedOf(context),
                            fontSize: context.responsiveFontSize(13),
                          ),
                          children: [
                            TextSpan(
                              text: 'Sign in',
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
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

  /// Slide 1 hero: Glowing 3D brand emblem + live chat/presence floating chips.
  Widget _buildMessagingHero(BuildContext context) {
    final accent = AppColors.accentOf(context);
    final gold = AppColors.goldOf(context);

    return SizedBox(
      width: context.responsiveSize(290),
      height: context.responsiveSize(280),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: context.responsiveSize(196),
            height: context.responsiveSize(196),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.avatarRingGradient,
              boxShadow: [
                BoxShadow(
                  color: gold.withValues(alpha: 0.25),
                  blurRadius: 42,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: accent.withValues(alpha: 0.22),
                  blurRadius: 44,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            padding: EdgeInsets.all(context.responsiveSize(5)),
            child: ClipOval(
              child: Image.asset(
                'assets/image/logo.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          Positioned(
            top: context.responsiveSize(16),
            left: context.responsiveSize(6),
            child: _FloatingBadge(
              icon: Icons.circle,
              iconColor: accent,
              iconSize: 9,
              label: 'Online now',
              borderColor: accent.withValues(alpha: 0.4),
            ),
          ),
          Positioned(
            bottom: context.responsiveSize(22),
            right: context.responsiveSize(4),
            child: _FloatingBadge(
              icon: Icons.done_all_rounded,
              iconColor: gold,
              iconSize: 16,
              label: 'Read & synced',
              borderColor: gold.withValues(alpha: 0.4),
            ),
          ),
          Positioned(
            bottom: context.responsiveSize(68),
            left: 0,
            child: _FloatingBadge(
              icon: Icons.more_horiz_rounded,
              iconColor: gold,
              iconSize: 16,
              label: 'typing...',
              borderColor: AppColors.borderOf(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Slide 2 hero: Glassmorphic voice/video call & smart group admin card.
  Widget _buildCallsGroupsHero(BuildContext context) {
    final accent = AppColors.accentOf(context);
    final gold = AppColors.goldOf(context);

    return GlassCard(
      padding: EdgeInsets.all(context.responsiveSize(22)),
      borderRadius: context.responsiveSize(30),
      child: SizedBox(
        width: context.responsiveSize(248),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const GroupAvatar(radius: 26),
                SizedBox(width: context.responsiveSize(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Design Team',
                        style: TextStyle(
                          color: AppColors.textPrimaryOf(context),
                          fontSize: context.responsiveFontSize(16),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Live call • 6 joined',
                        style: TextStyle(
                          color: accent,
                          fontSize: context.responsiveFontSize(12),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(context.responsiveSize(9)),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.videocam_rounded,
                    color: const Color(0xFFFFFFFF),
                    size: context.responsiveSize(20),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.responsiveSize(18)),
            _MiniFeatureRow(
              icon: Icons.admin_panel_settings_rounded,
              color: gold,
              text: 'Admin send & edit permissions',
            ),
            SizedBox(height: context.responsiveSize(10)),
            _MiniFeatureRow(
              icon: Icons.how_to_reg_rounded,
              color: accent,
              text: 'Approve new group requests',
            ),
            SizedBox(height: context.responsiveSize(10)),
            const _MiniFeatureRow(
              icon: Icons.switch_video_rounded,
              color: AppColors.teal,
              text: 'Upgrade voice call to video live',
            ),
          ],
        ),
      ),
    );
  }

  /// Slide 3 hero: Fanned wallpaper cards + Starred & Disappearing badges.
  Widget _buildPersonalizeHero(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);

    return SizedBox(
      width: context.responsiveSize(290),
      height: context.responsiveSize(265),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.14,
            child: Transform.translate(
              offset: Offset(context.responsiveSize(-46), 0),
              child: _WallpaperPreviewTile(
                preset: ChatWallpaper.presets[1],
              ),
            ),
          ),
          Transform.rotate(
            angle: 0.14,
            child: Transform.translate(
              offset: Offset(context.responsiveSize(46), 0),
              child: _WallpaperPreviewTile(
                preset: ChatWallpaper.presets[2],
              ),
            ),
          ),
          _WallpaperPreviewTile(
            preset: ChatWallpaper.presets[0],
            highlighted: true,
          ),
          Positioned(
            top: context.responsiveSize(10),
            right: context.responsiveSize(18),
            child: _FloatingBadge(
              icon: Icons.star_rounded,
              iconColor: gold,
              iconSize: 16,
              label: 'Starred',
              borderColor: gold.withValues(alpha: 0.45),
            ),
          ),
          Positioned(
            bottom: context.responsiveSize(12),
            left: context.responsiveSize(14),
            child: _FloatingBadge(
              icon: Icons.timelapse_rounded,
              iconColor: accent,
              iconSize: 16,
              label: '24h Timer',
              borderColor: accent.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingBadge extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final double iconSize;
  final String label;
  final Color borderColor;

  const _FloatingBadge({
    required this.icon,
    required this.iconColor,
    required this.iconSize,
    required this.label,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.responsiveSize(12),
        vertical: context.responsiveSize(7),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(context.responsiveSize(20)),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: iconColor,
            size: context.responsiveSize(iconSize),
          ),
          SizedBox(width: context.responsiveSize(6)),
          Text(
            label,
            style: TextStyle(
              color: AppColors.textPrimaryOf(context),
              fontSize: context.responsiveFontSize(12),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniFeatureRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _MiniFeatureRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.responsiveSize(12),
        vertical: context.responsiveSize(10),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceAltOf(context),
        borderRadius: BorderRadius.circular(context.responsiveSize(14)),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: context.responsiveSize(19)),
          SizedBox(width: context.responsiveSize(10)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.textPrimaryOf(context),
                fontSize: context.responsiveFontSize(12.5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WallpaperPreviewTile extends StatelessWidget {
  final ChatWallpaper preset;
  final bool highlighted;

  const _WallpaperPreviewTile({
    required this.preset,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    return Container(
      width: context.responsiveSize(highlighted ? 132 : 112),
      height: context.responsiveSize(highlighted ? 188 : 162),
      padding: EdgeInsets.all(context.responsiveSize(12)),
      decoration: BoxDecoration(
        gradient: preset.gradientFor(context),
        borderRadius: BorderRadius.circular(context.responsiveSize(24)),
        border: Border.all(
          color: highlighted ? gold : AppColors.borderOf(context),
          width: highlighted ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.35),
            blurRadius: highlighted ? 28 : 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: context.responsiveSize(54),
              height: context.responsiveSize(12),
              decoration: BoxDecoration(
                color: AppColors.textPrimaryOf(context).withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(context.responsiveSize(8)),
              ),
            ),
          ),
          SizedBox(height: context.responsiveSize(6)),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: context.responsiveSize(64),
              height: context.responsiveSize(12),
              decoration: BoxDecoration(
                color: preset.previewAccent.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(context.responsiveSize(8)),
              ),
            ),
          ),
          SizedBox(height: context.responsiveSize(12)),
          Text(
            preset.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimaryOf(context),
              fontSize: context.responsiveFontSize(11),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
