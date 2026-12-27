import 'package:chat_app/controllers/login_controller.dart';
import 'package:chat_app/controllers/register_controller.dart';
import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/screens/auth/widgets/auth_curved_shell.dart';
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
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _cPasswordController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final GlobalKey<FormState> _registerKey = GlobalKey<FormState>();

  late final LoginController _loginController;
  late final RegisterController _registerController;
  bool _submitting = false;
  double _passwordStrength = 0;

  @override
  void initState() {
    super.initState();
    _loginController = Get.put(LoginController());
    _registerController = Get.put(RegisterController());
    _passwordController.addListener(_updateStrength);
  }

  void _updateStrength() {
    final pwd = _passwordController.text;
    double score = 0;
    if (pwd.length >= 6) score += 0.35;
    if (pwd.length >= 10) score += 0.2;
    if (RegExp(r'[A-Z]').hasMatch(pwd)) score += 0.15;
    if (RegExp(r'[0-9]').hasMatch(pwd)) score += 0.15;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(pwd)) score += 0.15;
    final clamped = score.clamp(0.0, 1.0);
    if (clamped != _passwordStrength && mounted) {
      setState(() => _passwordStrength = clamped);
    }
  }

  @override
  void dispose() {
    _passwordController.removeListener(_updateStrength);
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _cPasswordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (_submitting) return;
    if (!(_registerKey.currentState?.validate() ?? false)) return;
    final password = _passwordController.text.trim();
    final cPassword = _cPasswordController.text.trim();
    if (password != cPassword) {
      Get.snackbar('Error', "Password doesn't match");
      return;
    }

    setState(() => _submitting = true);
    try {
      await _registerController.registerNewUser(
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: password,
        username: _usernameController.text.trim(),
        image: '',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);
    final Color strengthColor = _passwordStrength < 0.4
        ? AppColors.coral
        : (_passwordStrength < 0.75 ? gold : accent);
    final String strengthLabel = _passwordStrength < 0.4
        ? 'Weak'
        : (_passwordStrength < 0.75 ? 'Good' : 'Strong');

    return AuthCurvedShell(
      isLogin: false,
      headline: 'Create\naccount.',
      subtitle: 'Private chats, group calls & custom wallpapers await.',
      child: Form(
        key: _registerKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: context.responsiveSize(6)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _usernameController,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                    validator: (value) =>
                        (value == null || value.isEmpty) ? 'Enter name' : null,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      labelStyle:
                          TextStyle(color: AppColors.textSecondaryOf(context)),
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        color: gold,
                        size: context.responsiveSize(19),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: context.responsiveSize(10)),
                Expanded(
                  child: TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                    validator: (value) {
                      final digits =
                          (value ?? '').replaceAll(RegExp(r'\D'), '');
                      if (value == null || value.trim().isEmpty) {
                        return 'Required';
                      }
                      if (digits.length < 10) return 'Invalid';
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'Phone',
                      labelStyle:
                          TextStyle(color: AppColors.textSecondaryOf(context)),
                      prefixIcon: Icon(
                        Icons.phone_outlined,
                        color: gold,
                        size: context.responsiveSize(19),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.responsiveSize(14)),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                color: AppColors.textPrimaryOf(context),
                fontWeight: FontWeight.w500,
              ),
              validator: (value) => (value == null || value.isEmpty)
                  ? 'Required Email'
                  : (!value.isVerifyEmail())
                      ? 'Email is not valid'
                      : null,
              decoration: InputDecoration(
                labelText: 'Email Address',
                labelStyle:
                    TextStyle(color: AppColors.textSecondaryOf(context)),
                hintText: 'you@example.com',
                prefixIcon: Icon(
                  Icons.alternate_email_rounded,
                  color: gold,
                  size: context.responsiveSize(20),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            Obx(
              () => TextFormField(
                controller: _passwordController,
                obscureText: !_registerController.isPasswordVisible.value,
                textInputAction: TextInputAction.next,
                style: TextStyle(
                  color: AppColors.textPrimaryOf(context),
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) => (value == null || value.isEmpty)
                    ? 'Required Password'
                    : (value.length < 6)
                        ? 'Min 6 characters'
                        : null,
                decoration: InputDecoration(
                  labelText: 'Password',
                  labelStyle:
                      TextStyle(color: AppColors.textSecondaryOf(context)),
                  prefixIcon: Icon(
                    Icons.lock_outline_rounded,
                    color: gold,
                    size: context.responsiveSize(20),
                  ),
                  suffixIcon: IconButton(
                    onPressed: _registerController.changePasswordVisibility,
                    icon: Icon(
                      _registerController.isPasswordVisible.value
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: context.responsiveSize(20),
                    ),
                  ),
                ),
              ),
            ),
            if (_passwordController.text.isNotEmpty) ...[
              SizedBox(height: context.responsiveSize(8)),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        context.responsiveSize(6),
                      ),
                      child: LinearProgressIndicator(
                        value: _passwordStrength,
                        minHeight: context.responsiveSize(4),
                        backgroundColor: AppColors.surfaceAltOf(context),
                        color: strengthColor,
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(10)),
                  Text(
                    strengthLabel,
                    style: TextStyle(
                      color: strengthColor,
                      fontSize: context.responsiveFontSize(11),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: context.responsiveSize(14)),
            Obx(
              () => TextFormField(
                controller: _cPasswordController,
                obscureText:
                    !_registerController.isConfirmPasswordVisible.value,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _handleRegister(),
                style: TextStyle(
                  color: AppColors.textPrimaryOf(context),
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) => (value == null || value.isEmpty)
                    ? 'Confirm your password'
                    : null,
                decoration: InputDecoration(
                  labelText: 'Confirm Password',
                  labelStyle:
                      TextStyle(color: AppColors.textSecondaryOf(context)),
                  prefixIcon: Icon(
                    Icons.verified_user_outlined,
                    color: gold,
                    size: context.responsiveSize(20),
                  ),
                  suffixIcon: IconButton(
                    onPressed:
                        _registerController.changeConfirmPasswordVisibility,
                    icon: Icon(
                      _registerController.isConfirmPasswordVisible.value
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: context.responsiveSize(20),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(22)),
            AuthActionPill(
              label: 'Slide to Register',
              loading: _submitting,
              validateBeforeSlide: () {
                if (!(_registerKey.currentState?.validate() ?? false)) {
                  return false;
                }
                if (_passwordController.text.trim() !=
                    _cPasswordController.text.trim()) {
                  Get.snackbar('Error', "Password doesn't match");
                  return false;
                }
                return true;
              },
              onPressed: _handleRegister,
            ),
            SizedBox(height: context.responsiveSize(24)),
            AuthSocialDock(
              onGoogle: _loginController.googleLogin,
              onGuest: _loginController.anonymousLogin,
            ),
          ],
        ),
      ),
    );
  }
}
