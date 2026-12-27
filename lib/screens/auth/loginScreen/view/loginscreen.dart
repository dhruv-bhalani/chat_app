import 'package:chat_app/controllers/login_controller.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _loginKey = GlobalKey<FormState>();
  late final LoginController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(LoginController());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(20), vertical: context.responsiveSize(18)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: context.responsiveSize(112),
                      height: context.responsiveSize(112),
                      padding: EdgeInsets.all(context.responsiveSize(14)),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.surface,
                        border: Border.all(
                          color: AppColors.mint.withValues(alpha: 0.45),
                          width: context.responsiveSize(1.5),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.mint.withValues(alpha: 0.18),
                            blurRadius: 28,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          "assets/image/login.png",
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(20)),
                  Text(
                    'Welcome Back',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: context.responsiveFontSize(30),
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(6)),
                  Text(
                    'Sign in to continue your conversations',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: context.responsiveFontSize(14),
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(24)),
                  GlassCard(
                    child: Form(
                      key: _loginKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Email',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: context.responsiveFontSize(13),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(8)),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            style: const TextStyle(color: AppColors.textPrimary),
                            validator: (value) => (value == null || value.isEmpty)
                                ? "Required email"
                                : (!value.isVerifyEmail())
                                    ? "Email is not valid"
                                    : null,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                              hintText: 'you@example.com',
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(16)),
                          Text(
                            'Password',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: context.responsiveFontSize(13),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(8)),
                          Obx(() {
                            return TextFormField(
                              obscureText: !_controller.isPasswordVisible.value,
                              controller: _passwordController,
                              style:
                                  const TextStyle(color: AppColors.textPrimary),
                              validator: (value) =>
                                  (value == null || value.isEmpty)
                                      ? "Required password"
                                      : null,
                              decoration: InputDecoration(
                                prefixIcon:
                                    const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  onPressed:
                                      _controller.changePasswordVisibility,
                                  icon: Icon(
                                    _controller.isPasswordVisible.value
                                        ? Icons.visibility_rounded
                                        : Icons.visibility_off_rounded,
                                  ),
                                ),
                                hintText: 'Enter your password',
                              ),
                            );
                          }),
                          SizedBox(height: context.responsiveSize(8)),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              "Forgot Password?",
                              style: TextStyle(
                                color: AppColors.mint,
                                fontSize: context.responsiveFontSize(13),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(height: context.responsiveSize(20)),
                          AuroraButton(
                            label: 'Login',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: () {
                              if (_loginKey.currentState!.validate()) {
                                _controller.loginNewUser(
                                  email: _emailController.text.trim(),
                                  password: _passwordController.text.trim(),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: context.responsiveSize(22)),
                  Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
                        child: Text(
                          "Or continue with",
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: context.responsiveFontSize(12),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                  SizedBox(height: context.responsiveSize(16)),
                  Row(
                    children: [
                      SocialAuthButton(
                        assetPath: "assets/image/google.png",
                        label: "Google",
                        onTap: _controller.googleLogin,
                      ),
                      SizedBox(width: context.responsiveSize(10)),
                      SocialAuthButton(
                        assetPath: "assets/image/facebook.png",
                        label: "Facebook",
                        onTap: _controller.facebookLogin,
                      ),
                      SizedBox(width: context.responsiveSize(10)),
                      SocialAuthButton(
                        assetPath: "assets/image/github.png",
                        label: "GitHub",
                        onTap: _controller.githubLogin,
                      ),
                      SizedBox(width: context.responsiveSize(10)),
                      SocialAuthButton(
                        assetPath: "assets/image/guest.png",
                        label: "Guest",
                        onTap: _controller.anonymousLogin,
                      ),
                    ],
                  ),
                  SizedBox(height: context.responsiveSize(22)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "New here? ",
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      GestureDetector(
                        onTap: () => Get.offNamed(Routes.register),
                        child: const Text(
                          "Create account",
                          style: TextStyle(
                            color: AppColors.mint,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
