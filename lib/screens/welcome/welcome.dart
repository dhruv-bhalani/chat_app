import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'package:chat_app/helper/context_extensions.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  Widget _buildHeroImage(BuildContext context, String assetPath) {
    return Container(
      margin: EdgeInsets.only(
        top: context.responsiveSize(32),
        left: context.responsiveSize(16),
        right: context.responsiveSize(16),
      ),
      padding: EdgeInsets.all(context.responsiveSize(18)),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(context.responsiveSize(32)),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.iris.withValues(alpha: 0.16),
            blurRadius: context.responsiveSize(34),
            offset: Offset(0, context.responsiveSize(14)),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageDecoration = PageDecoration(
      pageColor: const Color(0x00000000),
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: context.responsiveFontSize(28),
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      bodyTextStyle: TextStyle(
        color: AppColors.textSecondary,
        fontSize: context.responsiveFontSize(15),
        height: 1.5,
      ),
      imageFlex: 3,
      bodyFlex: 2,
      contentMargin: EdgeInsets.symmetric(horizontal: context.responsiveSize(24)),
      titlePadding: EdgeInsets.only(top: context.responsiveSize(24), bottom: context.responsiveSize(12)),
    );

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: IntroductionScreen(
            globalBackgroundColor: const Color(0x00000000),
            pages: [
              PageViewModel(
                decoration: pageDecoration,
                title: "Welcome to Chat App",
                body:
                    "Real-time conversations wrapped in a sleek, distraction-free experience.",
                image: _buildHeroImage(context, "assets/image/welcome2.png"),
              ),
              PageViewModel(
                decoration: pageDecoration,
                title: "Chat with your friends",
                body:
                    "Share instant messages and photos seamlessly with everyone you care about.",
                image: _buildHeroImage(context, "assets/image/welcome.png"),
              ),
            ],
            showSkipButton: true,
            skip: const Text(
              'Skip',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            next: Container(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(20), vertical: context.responsiveSize(10)),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.mint,
                size: context.responsiveSize(20),
              ),
            ),
            done: Container(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(22), vertical: context.responsiveSize(11)),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.mint.withValues(alpha: 0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Text(
                'Start',
                style: TextStyle(
                  color: AppColors.onMint,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            dotsDecorator: DotsDecorator(
              size: const Size(8, 8),
              activeSize: const Size(26, 8),
              color: AppColors.border,
              activeColor: AppColors.mint,
              activeShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.responsiveSize(8)),
              ),
            ),
            onDone: () {
              ShrHelper s = ShrHelper();
              s.shareIntro();
              Navigator.of(context).pushReplacementNamed('/login');
            },
          ),
        ),
      ),
    );
  }
}
