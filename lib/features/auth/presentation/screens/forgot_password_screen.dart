import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/validators.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();

  bool _codeSent = false;
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final emailErr = Validators.email(_emailController.text);
    if (emailErr != null) {
      setState(() => _errorMessage = emailErr);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.sendPasswordResetEmail(_emailController.text.trim());
      setState(() {
        _codeSent = true;
        _successMessage = 'A 6-digit verification code was sent to ${_emailController.text.trim()}';
      });
    } on AuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Failed to send reset code: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyAndReset() async {
    final otp = _otpController.text.trim();
    final passErr = Validators.password(_newPasswordController.text);

    if (otp.length != 6) {
      setState(() => _errorMessage = 'Please enter the 6-digit verification code');
      return;
    }
    if (passErr != null) {
      setState(() => _errorMessage = passErr);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.verifyEmailOtp(
        email: _emailController.text.trim(),
        token: otp,
        type: OtpType.recovery,
      );

      // Now update the password
      await authService.updatePassword(_newPasswordController.text);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully! Please sign in.'),
          backgroundColor: AppColors.secondary,
        ),
      );
      context.go('/login');
    } on AuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Password reset failed: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Reset Password'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Password Recovery',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _codeSent
                    ? 'Enter the 6-digit OTP sent to your email and your new password.'
                    : 'Enter your email address to receive a 6-digit recovery OTP.',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
              const SizedBox(height: AppSpacing.lg),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                    border: Border.all(color: AppColors.error.withOpacity(0.3)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              if (_successMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                    border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
                  ),
                  child: Text(
                    _successMessage!,
                    style: const TextStyle(color: AppColors.secondary, fontSize: 13),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              AppTextField(
                controller: _emailController,
                label: 'Email Address',
                hint: 'you@example.com',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                readOnly: _codeSent,
              ),
              const SizedBox(height: AppSpacing.md),

              if (_codeSent) ...[
                AppTextField(
                  controller: _otpController,
                  label: '6-digit OTP Code',
                  hint: '123456',
                  prefixIcon: Icons.pin_outlined,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.md),

                AppTextField(
                  controller: _newPasswordController,
                  label: 'New Password',
                  hint: 'Min 8 characters',
                  prefixIcon: Icons.lock_outline,
                  isPassword: true,
                ),
                const SizedBox(height: AppSpacing.xl),

                AppButton(
                  label: 'Reset Password',
                  isLoading: _isLoading,
                  onPressed: _verifyAndReset,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Resend Code',
                  variant: AppButtonVariant.text,
                  onPressed: _sendOtp,
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Send Recovery Code',
                  isLoading: _isLoading,
                  onPressed: _sendOtp,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
