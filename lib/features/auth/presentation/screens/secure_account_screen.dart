import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/validators.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

/// Party first-login flow (Secure Account) - Part 4.1
/// Forced when must_change_credentials = true.
/// User must set:
/// 1. New username (4-20 chars)
/// 2. New password (8+ chars)
/// 3. Email address
/// 4. 6-digit email OTP to verify
class SecureAccountScreen extends ConsumerStatefulWidget {
  const SecureAccountScreen({super.key});

  @override
  ConsumerState<SecureAccountScreen> createState() => _SecureAccountScreenState();
}

class _SecureAccountScreenState extends ConsumerState<SecureAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpSent = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).profile;
    if (profile != null) {
      _usernameController.text = profile.username;
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Passwords do not match');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      // Update email/password on auth user (triggers verification email)
      await authService.updateUser(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      setState(() {
        _otpSent = true;
      });
    } on AuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Failed to send OTP: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyAndComplete() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      setState(() => _errorMessage = 'Please enter the 6-digit verification code');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final profileService = ref.read(profileServiceProvider);

      // Verify email OTP
      await authService.verifyEmailOtp(
        email: _emailController.text.trim(),
        token: otp,
        type: OtpType.emailChange,
      );

      // Update profile username and clear mustChangeCredentials flag
      await profileService.updateProfile(
        username: _usernameController.text.trim(),
        mustChangeCredentials: false,
      );

      // Refresh auth controller state
      await ref.read(authControllerProvider.notifier).refreshProfile();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account secured successfully! Welcome to Party Tracker.'),
          backgroundColor: AppColors.secondary,
        ),
      );
      context.go('/');
    } on AuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Verification failed: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Secure Account'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.shield_outlined, color: AppColors.primary, size: 28),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          'First-Time Login Security Setup\nPlease update your temporary credentials to protect your Party slot.',
                          style: TextStyle(color: AppColors.text, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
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

                // Username (4-20 chars)
                AppTextField(
                  controller: _usernameController,
                  label: 'Personal Username',
                  hint: '4 to 20 characters',
                  prefixIcon: Icons.alternate_email,
                  validator: (val) {
                    if (val == null || val.trim().length < 4 || val.trim().length > 20) {
                      return 'Username must be between 4 and 20 characters';
                    }
                    return null;
                  },
                  readOnly: _otpSent,
                ),
                const SizedBox(height: AppSpacing.md),

                // Email
                AppTextField(
                  controller: _emailController,
                  label: 'Your Personal Email',
                  hint: 'you@example.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.email,
                  readOnly: _otpSent,
                ),
                const SizedBox(height: AppSpacing.md),

                // Password (8+ chars)
                AppTextField(
                  controller: _passwordController,
                  label: 'New Password (8+ chars)',
                  hint: '••••••••',
                  prefixIcon: Icons.lock_outline,
                  isPassword: true,
                  validator: Validators.password,
                  readOnly: _otpSent,
                ),
                const SizedBox(height: AppSpacing.md),

                // Confirm Password
                AppTextField(
                  controller: _confirmPasswordController,
                  label: 'Confirm New Password',
                  hint: '••••••••',
                  prefixIcon: Icons.lock_reset_outlined,
                  isPassword: true,
                  validator: (val) {
                    if (val == null || val.isEmpty) return 'Please confirm password';
                    if (val != _passwordController.text) return 'Passwords do not match';
                    return null;
                  },
                  readOnly: _otpSent,
                ),
                const SizedBox(height: AppSpacing.lg),

                if (_otpSent) ...[
                  AppTextField(
                    controller: _otpController,
                    label: '6-Digit Email OTP',
                    hint: '123456',
                    prefixIcon: Icons.pin_outlined,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Verify OTP & Finish',
                    isLoading: _isLoading,
                    onPressed: _verifyAndComplete,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Resend Code',
                    variant: AppButtonVariant.text,
                    onPressed: _sendOtp,
                  ),
                ] else ...[
                  AppButton(
                    label: 'Continue & Send Verification OTP',
                    isLoading: _isLoading,
                    onPressed: _sendOtp,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
