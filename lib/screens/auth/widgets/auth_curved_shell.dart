import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Unique split-curved editorial shell shared by Login and Register:
/// • Top atmospheric emerald-obsidian hero with subtle geometric gold arcs
/// • Floating Sign In | Sign Up segmented toggle
/// • Rising curved sheet with overlapping 3D logo medallion
class AuthCurvedShell extends StatelessWidget {
  final bool isLogin;
  final String headline;
  final String subtitle;
  final Widget child;

  const AuthCurvedShell({
    super.key,
    required this.isLogin,
    required this.headline,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);
    final dark = AppColors.isDark(context);
    final sheetBg = dark ? AppColors.bg : const Color(0xFFFFFFFF);
    final logoSize = context.responsiveSize(74);

    return Scaffold(
      backgroundColor: sheetBg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top dramatic curved hero with overlapping logo medallion
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF071F17),
                              Color(0xFF0D2F23),
                              Color(0xFF0A1014),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: CustomPaint(
                          painter: _HeroArcPainter(),
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                context.responsiveSize(22),
                                context.responsiveSize(14),
                                context.responsiveSize(22),
                                context.responsiveSize(64),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Top segmented switcher: Sign In | Sign Up
                                  Center(
                                    child: Container(
                                      padding: EdgeInsets.all(
                                        context.responsiveSize(4),
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF000000)
                                            .withValues(alpha: 0.34),
                                        borderRadius: BorderRadius.circular(
                                          context.responsiveSize(26),
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFFE8B85A)
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _SwitchTab(
                                            label: 'Sign In',
                                            active: isLogin,
                                            onTap: () {
                                              if (!isLogin) {
                                                Get.offNamed(Routes.login);
                                              }
                                            },
                                          ),
                                          _SwitchTab(
                                            label: 'Sign Up',
                                            active: !isLogin,
                                            onTap: () {
                                              if (isLogin) {
                                                Get.offNamed(Routes.register);
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: context.responsiveSize(26)),
                                  Text(
                                    headline,
                                    style: TextStyle(
                                      color: const Color(0xFFF7F4EE),
                                      fontSize: context.responsiveFontSize(34),
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1.0,
                                      height: 1.05,
                                    ),
                                  ),
                                  SizedBox(height: context.responsiveSize(8)),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      color: const Color(0xFFC5CFC9),
                                      fontSize:
                                          context.responsiveFontSize(13.5),
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Rising curved sheet lip
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        child: Container(
                          height: context.responsiveSize(34),
                          decoration: BoxDecoration(
                            color: sheetBg,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(
                                context.responsiveSize(36),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Overlapping 3D logo medallion on the right edge
                      Positioned(
                        right: context.responsiveSize(26),
                        bottom: -logoSize * 0.16,
                        child: Container(
                          width: logoSize,
                          height: logoSize,
                          padding: EdgeInsets.all(context.responsiveSize(4)),
                          decoration: BoxDecoration(
                            color: sheetBg,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.28),
                                blurRadius: 22,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Container(
                            padding: EdgeInsets.all(context.responsiveSize(2)),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.avatarRingGradient,
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/image/logo.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Clean open form body directly on the curved sheet
                  Container(
                    color: sheetBg,
                    padding: EdgeInsets.fromLTRB(
                      context.responsiveSize(24),
                      context.responsiveSize(18),
                      context.responsiveSize(24),
                      context.responsiveSize(28),
                    ),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: AppColors.textPrimaryOf(context)),
                      child: child,
                    ),
                  ),

                  // Subtle footer dot accent
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: context.responsiveSize(18),
                      ),
                      child: Container(
                        width: context.responsiveSize(42),
                        height: context.responsiveSize(4),
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(
                            context.responsiveSize(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SwitchTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SwitchTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(22),
          vertical: context.responsiveSize(9),
        ),
        decoration: BoxDecoration(
          gradient: active ? AppColors.goldGradient : null,
          borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? const Color(0xFF1A1205) : const Color(0xFFD5D2CA),
            fontSize: context.responsiveFontSize(13),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Draws minimal architectural champagne-gold arcs behind the hero text.
class _HeroArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final arcPaint = Paint()
      ..color = const Color(0xFFE8B85A).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.18),
      size.width * 0.36,
      arcPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.18),
      size.width * 0.54,
      arcPaint..color = const Color(0xFF10B981).withValues(alpha: 0.13),
    );
    canvas.drawCircle(
      Offset(size.width * 0.08, size.height * 0.92),
      size.width * 0.30,
      arcPaint..color = const Color(0xFFE8B85A).withValues(alpha: 0.09),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// iPhone "slide to answer" style swipe slider for Sign In & Create Account.
class AuthActionPill extends StatefulWidget {
  final String label;
  final bool loading;
  final VoidCallback onPressed;
  final bool Function()? validateBeforeSlide;

  const AuthActionPill({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.validateBeforeSlide,
  });

  @override
  State<AuthActionPill> createState() => _AuthActionPillState();
}

class _AuthActionPillState extends State<AuthActionPill>
    with TickerProviderStateMixin {
  late final AnimationController _shimmerController;
  late final AnimationController _resetController;
  Animation<double>? _snapAnim;

  double _progress = 0.0;
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addListener(() {
        if (_snapAnim != null && mounted) {
          setState(() => _progress = _snapAnim!.value);
        }
      });
  }

  @override
  void didUpdateWidget(covariant AuthActionPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If login/register finished with an error, spring the slider back smoothly.
    if (oldWidget.loading && !widget.loading && _unlocked) {
      _unlocked = false;
      _animateTo(0.0);
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _resetController.dispose();
    super.dispose();
  }

  void _animateTo(double target, {Curve curve = Curves.easeOutCubic}) {
    _resetController.stop();
    _snapAnim = Tween<double>(begin: _progress, end: target).animate(
      CurvedAnimation(parent: _resetController, curve: curve),
    );
    _resetController.forward(from: 0.0);
  }

  void _nudgeHint() {
    if (_unlocked || widget.loading) return;
    HapticFeedback.selectionClick();
    _resetController.stop();
    _snapAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.14)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.14, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(_resetController);
    _resetController.forward(from: 0.0);
  }

  void _handleDragEnd() {
    if (_unlocked || widget.loading) return;
    if (_progress >= 0.78) {
      final canProceed = widget.validateBeforeSlide?.call() ?? true;
      if (!canProceed) {
        HapticFeedback.heavyImpact();
        _animateTo(0.0, curve: Curves.elasticOut);
        return;
      }
      HapticFeedback.mediumImpact();
      setState(() {
        _progress = 1.0;
        _unlocked = true;
      });
      widget.onPressed();
    } else {
      HapticFeedback.selectionClick();
      _animateTo(0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackHeight = context.responsiveSize(62);
    final pad = context.responsiveSize(5);
    final knobSize = trackHeight - (pad * 2);
    final gold = AppColors.goldOf(context);
    final dark = AppColors.isDark(context);
    final trackColor = dark ? const Color(0xFF151B1F) : const Color(0xFFE7EDE9);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel =
            (constraints.maxWidth - knobSize - (pad * 2)).clamp(1.0, 9999.0);
        final knobOffset = _progress * maxTravel;
        final isBusy = widget.loading || _unlocked;

        return Container(
          height: trackHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(trackHeight / 2),
            border: Border.all(
              color: isBusy
                  ? AppColors.emerald.withValues(alpha: 0.7)
                  : gold.withValues(alpha: 0.38),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.emerald
                    .withValues(alpha: 0.14 + (_progress * 0.24)),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Expanding emerald-gold progress trail behind the thumb
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: (knobOffset + knobSize + pad * 2)
                    .clamp(0.0, constraints.maxWidth),
                child: Opacity(
                  opacity: (_progress * 1.15).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(trackHeight / 2),
                    ),
                  ),
                ),
              ),

              // Shimmering iPhone-style slide label
              Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity:
                      isBusy ? 1.0 : (1.0 - (_progress * 1.5)).clamp(0.0, 1.0),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: isBusy ? 0 : knobSize * 0.45,
                    ),
                    child: isBusy
                        ? Text(
                            widget.loading ? 'Please wait...' : 'Unlocked!',
                            style: TextStyle(
                              color: const Color(0xFFFFFFFF),
                              fontSize: context.responsiveFontSize(15),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          )
                        : AnimatedBuilder(
                            animation: _shimmerController,
                            builder: (context, child) {
                              final slide =
                                  _shimmerController.value * 2.4 - 0.7;
                              return ShaderMask(
                                shaderCallback: (bounds) => LinearGradient(
                                  begin: Alignment(slide - 0.6, 0),
                                  end: Alignment(slide + 0.6, 0),
                                  colors: [
                                    AppColors.textSecondaryOf(context)
                                        .withValues(alpha: 0.55),
                                    gold,
                                    AppColors.textPrimaryOf(context),
                                    AppColors.textSecondaryOf(context)
                                        .withValues(alpha: 0.55),
                                  ],
                                ).createShader(bounds),
                                child: child,
                              );
                            },
                            child: Text(
                              '${widget.label}  ›››',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(14.5),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                  ),
                ),
              ),

              // Draggable circular slider knob
              Positioned(
                left: pad + knobOffset,
                child: GestureDetector(
                  onTap: _nudgeHint,
                  onHorizontalDragStart: (_) {
                    if (isBusy) return;
                    _resetController.stop();
                    HapticFeedback.lightImpact();
                  },
                  onHorizontalDragUpdate: (details) {
                    if (isBusy) return;
                    setState(() {
                      _progress = (_progress + details.delta.dx / maxTravel)
                          .clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragEnd: (_) => _handleDragEnd(),
                  onHorizontalDragCancel: () => _handleDragEnd(),
                  child: Container(
                    width: knobSize,
                    height: knobSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: isBusy
                          ? const LinearGradient(
                              colors: [Color(0xFFFFFFFF), Color(0xFFEAF7F1)],
                            )
                          : AppColors.goldGradient,
                      boxShadow: [
                        BoxShadow(
                          color: (isBusy ? AppColors.emerald : gold)
                              .withValues(alpha: 0.45),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: widget.loading
                          ? SizedBox(
                              width: context.responsiveSize(22),
                              height: context.responsiveSize(22),
                              child: const CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Color(0xFF047857),
                              ),
                            )
                          : Icon(
                              _unlocked
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_rounded,
                              color: _unlocked
                                  ? const Color(0xFF047857)
                                  : const Color(0xFF1A1205),
                              size: context.responsiveSize(24),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Clean airy social dock (circular Google + Guest buttons with captions).
class AuthSocialDock extends StatelessWidget {
  final VoidCallback onGoogle;
  final VoidCallback onGuest;

  const AuthSocialDock({
    super.key,
    required this.onGoogle,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: AppColors.borderOf(context))),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.responsiveSize(14),
              ),
              child: Text(
                'or continue with',
                style: TextStyle(
                  color: AppColors.textMutedOf(context),
                  fontSize: context.responsiveFontSize(12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: Divider(color: AppColors.borderOf(context))),
          ],
        ),
        SizedBox(height: context.responsiveSize(16)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _DockCircle(
              assetPath: 'assets/image/google.png',
              label: 'Google',
              onTap: onGoogle,
            ),
            SizedBox(width: context.responsiveSize(28)),
            _DockCircle(
              assetPath: 'assets/image/guest.png',
              label: 'Guest',
              onTap: onGuest,
            ),
          ],
        ),
      ],
    );
  }
}

class _DockCircle extends StatelessWidget {
  final String assetPath;
  final String label;
  final VoidCallback onTap;

  const _DockCircle({
    required this.assetPath,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(context.responsiveSize(18)),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.responsiveSize(8),
          vertical: context.responsiveSize(4),
        ),
        child: Column(
          children: [
            Container(
              width: context.responsiveSize(56),
              height: context.responsiveSize(56),
              padding: EdgeInsets.all(context.responsiveSize(12)),
              decoration: BoxDecoration(
                color: AppColors.surfaceAltOf(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: ClipOval(
                child: Image.asset(assetPath, fit: BoxFit.cover),
              ),
            ),
            SizedBox(height: context.responsiveSize(6)),
            Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondaryOf(context),
                fontSize: context.responsiveFontSize(12),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
