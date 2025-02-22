import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:introduction_screen/introduction_screen.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  Widget _buildHeroImage(String assetPath) {
    return Container(
      margin: const EdgeInsets.only(top: 32, left: 16, right: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.iris.withValues(alpha: 0.16),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pageDecoration = PageDecoration(
      pageColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      bodyTextStyle: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 15,
        height: 1.5,
      ),
      imageFlex: 3,
      bodyFlex: 2,
      contentMargin: EdgeInsets.symmetric(horizontal: 24),
      titlePadding: EdgeInsets.only(top: 24, bottom: 12),
    );

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: IntroductionScreen(
            globalBackgroundColor: Colors.transparent,
            pages: [
              PageViewModel(
                decoration: pageDecoration,
                title: "Welcome to Chat App",
                body:
                    "Real-time conversations wrapped in a sleek, distraction-free experience.",
                image: _buildHeroImage("assets/image/welcome2.png"),
              ),
              PageViewModel(
                decoration: pageDecoration,
                title: "Chat with your friends",
                body:
                    "Share instant messages and photos seamlessly with everyone you care about.",
                image: _buildHeroImage("assets/image/welcome.png"),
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.mint,
                size: 20,
              ),
            ),
            done: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(14),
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
                borderRadius: BorderRadius.circular(8),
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
