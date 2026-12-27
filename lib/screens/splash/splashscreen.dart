import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/notification.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class Splashscreen extends StatefulWidget {
  const Splashscreen({super.key});

  @override
  State<Splashscreen> createState() => _SplashscreenState();
}

class _SplashscreenState extends State<Splashscreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startupFlow();
    });
  }

  Future<void> _startupFlow() async {
    final minDelay = Future<void>.delayed(const Duration(seconds: 3));
    await Future.wait([minDelay, permissions()]);
    if (!mounted || _navigated) return;
    _navigated = true;
    if (AuthService.authServices.currentUser == null) {
      Get.offNamed(Routes.welcome);
    } else {
      Get.offNamed(Routes.home);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 0.96 + (_pulseController.value * 0.08);
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      padding: EdgeInsets.all(context.responsiveSize(6)),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.auroraGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.mint.withValues(
                              alpha: 0.22 + (_pulseController.value * 0.22),
                            ),
                            blurRadius: 36,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: child,
                    ),
                  );
                },
                child: Container(
                  width: context.responsiveSize(148),
                  height: context.responsiveSize(148),
                  padding: EdgeInsets.all(context.responsiveSize(22)),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surface,
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/image/logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(30)),
              ShaderMask(
                shaderCallback: (bounds) =>
                    AppColors.primaryGradient.createShader(bounds),
                child: Text(
                  'Chat App',
                  style: TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: context.responsiveFontSize(34),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              SizedBox(height: context.responsiveSize(8)),
              Text(
                'Fast. Private. Expressive.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: context.responsiveFontSize(14),
                  letterSpacing: 0.8,
                ),
              ),
              SizedBox(height: context.responsiveSize(36)),
              SizedBox(
                width: context.responsiveSize(28),
                height: context.responsiveSize(28),
                child: const CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppColors.mint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
