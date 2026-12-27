import 'package:chat_app/controllers/login_controller.dart';
import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/screens/auth/widgets/auth_curved_shell.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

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
  bool _submitting = false;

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

  Future<void> _handleEmailLogin() async {
    if (_submitting) return;
    if (!(_loginKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await _controller.loginNewUser(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _openForgotPassword() {
    showDialog<void>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);

    return AuthCurvedShell(
      isLogin: true,
      headline: 'Hello\nagain.',
      subtitle: 'Sign in to jump back into your chats & calls.',
      child: Form(
        key: _loginKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: context.responsiveSize(6)),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                color: AppColors.textPrimaryOf(context),
                fontWeight: FontWeight.w500,
              ),
              validator: (value) => (value == null || value.isEmpty)
                  ? 'Email is required'
                  : (!value.isVerifyEmail())
                      ? 'Enter a valid email'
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
            SizedBox(height: context.responsiveSize(16)),
            Obx(
              () => TextFormField(
                controller: _passwordController,
                obscureText: !_controller.isPasswordVisible.value,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _handleEmailLogin(),
                style: TextStyle(
                  color: AppColors.textPrimaryOf(context),
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) => (value == null || value.isEmpty)
                    ? 'Password is required'
                    : null,
                decoration: InputDecoration(
                  labelText: 'Password',
                  labelStyle:
                      TextStyle(color: AppColors.textSecondaryOf(context)),
                  hintText: 'Enter your password',
                  prefixIcon: Icon(
                    Icons.lock_outline_rounded,
                    color: gold,
                    size: context.responsiveSize(20),
                  ),
                  suffixIcon: IconButton(
                    onPressed: _controller.changePasswordVisibility,
                    icon: Icon(
                      _controller.isPasswordVisible.value
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: context.responsiveSize(20),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _openForgotPassword,
                child: Text(
                  'Forgot password?',
                  style: TextStyle(
                    color: accent,
                    fontSize: context.responsiveFontSize(12.5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(12)),
            AuthActionPill(
              label: 'Slide to Sign In',
              loading: _submitting,
              validateBeforeSlide: () =>
                  _loginKey.currentState?.validate() ?? false,
              onPressed: _handleEmailLogin,
            ),
            SizedBox(height: context.responsiveSize(28)),
            AuthSocialDock(
              onGoogle: _controller.googleLogin,
              onGuest: _controller.anonymousLogin,
            ),
          ],
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;

  const _ForgotPasswordDialog({required this.initialEmail});

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _emailCtrl;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.isVerifyEmail()) {
      setState(() => _error = 'Please enter a valid email address');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final res = await AuthService.authServices.sendPasswordResetEmail(email);
    if (!mounted) return;
    if (res == 'Success') {
      Navigator.pop(context);
      Get.snackbar(
        'Reset Link Sent',
        'Check your email inbox to reset your password.',
      );
    } else {
      setState(() {
        _sending = false;
        _error = res;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        side: BorderSide(color: AppColors.borderOf(context)),
      ),
      title: Text(
        'Reset Password',
        style: TextStyle(
          color: AppColors.textPrimaryOf(context),
          fontSize: context.responsiveFontSize(19),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your registered email and we will send you a password reset link.',
              style: TextStyle(
                color: AppColors.textSecondaryOf(context),
                fontSize: context.responsiveFontSize(13),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              style: TextStyle(color: AppColors.textPrimaryOf(context)),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.alternate_email_rounded),
                hintText: 'you@example.com',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondaryOf(context)),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accentOf(context),
            foregroundColor: const Color(0xFFFFFFFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            ),
          ),
          onPressed: _sending ? null : _submit,
          child: _sending
              ? SizedBox(
                  width: context.responsiveSize(16),
                  height: context.responsiveSize(16),
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFFFFFFF),
                  ),
                )
              : const Text(
                  'Send Link',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
        ),
      ],
    );
  }
}
