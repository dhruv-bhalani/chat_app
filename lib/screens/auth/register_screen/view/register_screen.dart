import 'package:chat_app/controllers/login_controller.dart';
import 'package:chat_app/controllers/register_controller.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _cPasswordController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final GlobalKey<FormState> _registerKey = GlobalKey<FormState>();
  late final LoginController _loginController;
  late final RegisterController _registerController;

  @override
  void initState() {
    super.initState();
    _loginController = Get.put(LoginController());
    _registerController = Get.put(RegisterController());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _cPasswordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 100,
                    height: 100,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(
                        color: AppColors.iris.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.iris.withValues(alpha: 0.22),
                          blurRadius: 26,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        "assets/image/sign.png",
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Create Account',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Join the conversation in seconds',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 20),
                GlassCard(
                  child: Form(
                    key: _registerKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Username',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _usernameController,
                          style: const TextStyle(color: AppColors.textPrimary),
                          validator: (value) => (value == null || value.isEmpty)
                              ? 'Enter Username'
                              : null,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.person_outline_rounded),
                            hintText: 'Your display name',
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Email',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: AppColors.textPrimary),
                          validator: (value) => (value == null || value.isEmpty)
                              ? "Required Email"
                              : (!value.isVerifyEmail())
                                  ? "Email is not valid"
                                  : null,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                            hintText: 'you@example.com',
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Password',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Obx(() {
                          return TextFormField(
                            obscureText:
                                !_registerController.isPasswordVisible.value,
                            controller: _passwordController,
                            style:
                                const TextStyle(color: AppColors.textPrimary),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                    ? 'Required Password'
                                    : null,
                            decoration: InputDecoration(
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: _registerController
                                    .changePasswordVisibility,
                                icon: Icon(
                                  _registerController.isPasswordVisible.value
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                ),
                              ),
                              hintText: 'Create a password',
                            ),
                          );
                        }),
                        const SizedBox(height: 14),
                        const Text(
                          'Confirm Password',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Obx(() {
                          return TextFormField(
                            obscureText: !_registerController
                                .isConfirmPasswordVisible.value,
                            controller: _cPasswordController,
                            style:
                                const TextStyle(color: AppColors.textPrimary),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                    ? 'Required Confirm Password'
                                    : null,
                            decoration: InputDecoration(
                              prefixIcon:
                                  const Icon(Icons.verified_user_outlined),
                              suffixIcon: IconButton(
                                onPressed: _registerController
                                    .changeConfirmPasswordVisibility,
                                icon: Icon(
                                  _registerController
                                          .isConfirmPasswordVisible.value
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                ),
                              ),
                              hintText: 'Re-enter password',
                            ),
                          );
                        }),
                        const SizedBox(height: 20),
                        AuroraButton(
                          label: 'Sign Up',
                          icon: Icons.rocket_launch_rounded,
                          onPressed: () async {
                            if (_registerKey.currentState!.validate()) {
                              final username = _usernameController.text.trim();
                              final email = _emailController.text.trim();
                              final password = _passwordController.text.trim();
                              final cPassword =
                                  _cPasswordController.text.trim();
                              if (password == cPassword) {
                                await _registerController.registerNewUser(
                                  email: email,
                                  password: password,
                                  username: username,
                                  image: "",
                                );
                              } else {
                                Get.snackbar("Error", "Password doesn't match");
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Row(
                  children: [
                    Expanded(child: Divider(color: AppColors.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        "Or sign up with",
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: AppColors.border)),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    SocialAuthButton(
                      assetPath: "assets/image/google.png",
                      label: "Google",
                      onTap: _loginController.googleLogin,
                    ),
                    const SizedBox(width: 10),
                    SocialAuthButton(
                      assetPath: "assets/image/facebook.png",
                      label: "Facebook",
                      onTap: _loginController.facebookLogin,
                    ),
                    const SizedBox(width: 10),
                    SocialAuthButton(
                      assetPath: "assets/image/github.png",
                      label: "GitHub",
                      onTap: _loginController.githubLogin,
                    ),
                    const SizedBox(width: 10),
                    SocialAuthButton(
                      assetPath: "assets/image/guest.png",
                      label: "Guest",
                      onTap: _loginController.anonymousLogin,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      "Already have an account? ",
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    GestureDetector(
                      onTap: () => Get.offNamed(Routes.login),
                      child: const Text(
                        "Login Now",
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
    );
  }
}
