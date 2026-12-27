import 'package:chat_app/controllers/login_controller.dart';
import 'package:chat_app/controllers/register_controller.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:chat_app/helper/context_extensions.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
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
    _phoneController.dispose();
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
            padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(20), vertical: context.responsiveSize(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: context.responsiveSize(100),
                    height: context.responsiveSize(100),
                    padding: EdgeInsets.all(context.responsiveSize(12)),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(
                        color: AppColors.iris.withValues(alpha: 0.55),
                        width: context.responsiveSize(1.5),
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
                SizedBox(height: context.responsiveSize(16)),
                Text(
                  'Create Account',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: context.responsiveFontSize(28),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                SizedBox(height: context.responsiveSize(6)),
                Text(
                  'Join the conversation in seconds',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: context.responsiveFontSize(14),
                  ),
                ),
                SizedBox(height: context.responsiveSize(20)),
                GlassCard(
                  child: Form(
                    key: _registerKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Username',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: context.responsiveFontSize(13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(8)),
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
                        SizedBox(height: context.responsiveSize(14)),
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
                              ? "Required Email"
                              : (!value.isVerifyEmail())
                                  ? "Email is not valid"
                                  : null,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                            hintText: 'you@example.com',
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(14)),
                        Text(
                          'Phone Number',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: context.responsiveFontSize(13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(8)),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(color: AppColors.textPrimary),
                          validator: (value) {
                            final digits =
                                (value ?? '').replaceAll(RegExp(r'\D'), '');
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter Phone Number';
                            }
                            if (digits.length < 10) {
                              return 'Enter a valid phone number';
                            }
                            return null;
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.phone_outlined),
                            hintText: '+91 9876543210',
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(14)),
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
                        SizedBox(height: context.responsiveSize(14)),
                        Text(
                          'Confirm Password',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: context.responsiveFontSize(13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: context.responsiveSize(8)),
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
                        SizedBox(height: context.responsiveSize(20)),
                        AuroraButton(
                          label: 'Sign Up',
                          icon: Icons.rocket_launch_rounded,
                          onPressed: () async {
                            if (_registerKey.currentState!.validate()) {
                              final username = _usernameController.text.trim();
                              final email = _emailController.text.trim();
                              final phone = _phoneController.text.trim();
                              final password = _passwordController.text.trim();
                              final cPassword =
                                  _cPasswordController.text.trim();
                              if (password == cPassword) {
                                await _registerController.registerNewUser(
                                  email: email,
                                  phone: phone,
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
                SizedBox(height: context.responsiveSize(20)),
                Row(
                  children: [
                    const Expanded(child: Divider(color: AppColors.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.responsiveSize(12)),
                      child: Text(
                        "Or sign up with",
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: context.responsiveFontSize(12),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider(color: AppColors.border)),
                  ],
                ),
                SizedBox(height: context.responsiveSize(14)),
                Row(
                  children: [
                    SocialAuthButton(
                      assetPath: "assets/image/google.png",
                      label: "Google",
                      onTap: _loginController.googleLogin,
                    ),
                    SizedBox(width: context.responsiveSize(10)),
                    SocialAuthButton(
                      assetPath: "assets/image/facebook.png",
                      label: "Facebook",
                      onTap: _loginController.facebookLogin,
                    ),
                    SizedBox(width: context.responsiveSize(10)),
                    SocialAuthButton(
                      assetPath: "assets/image/github.png",
                      label: "GitHub",
                      onTap: _loginController.githubLogin,
                    ),
                    SizedBox(width: context.responsiveSize(10)),
                    SocialAuthButton(
                      assetPath: "assets/image/guest.png",
                      label: "Guest",
                      onTap: _loginController.anonymousLogin,
                    ),
                  ],
                ),
                SizedBox(height: context.responsiveSize(20)),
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
