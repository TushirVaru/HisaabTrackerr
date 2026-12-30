import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unified_app/core/router/app_router.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/validators.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

/// New user account registration screen.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _isResending = false;
  bool _awaitingConfirmation = false;
  String? _pendingEmail;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Passwords do not match');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final email = _emailController.text.trim();
    final success = await ref.read(authControllerProvider.notifier).signUp(
          email: email,
          password: _passwordController.text,
          username: _usernameController.text.trim(),
          displayName: _displayNameController.text.trim(),
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      final authState = ref.read(authControllerProvider);
      if (authState.needsEmailConfirmation) {
        setState(() {
          _awaitingConfirmation = true;
          _pendingEmail = authState.email ?? email;
          _infoMessage =
              'We sent a confirmation link to ${_pendingEmail!}. Check your inbox and spam folder, confirm your email, then sign in.';
        });
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created! Welcome to HisaabTrackerr.'),
          backgroundColor: AppColors.secondary,
        ),
      );
      context.go(Routes.hisaab);
    } else {
      final error = ref.read(authControllerProvider).error;
      setState(() {
        _errorMessage = error ?? 'Sign up failed. Please try again.';
      });
    }
  }

  Future<void> _resendConfirmation() async {
    final targetEmail = _pendingEmail ?? _emailController.text.trim();
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resendConfirmationEmail(targetEmail);
    if (!mounted) return;
    setState(() {
      _isResending = false;
      if (ok) {
        _infoMessage = 'Confirmation email resent to $targetEmail. Check your inbox and spam folder.';
      } else {
        _errorMessage = ref.read(authControllerProvider).error ?? 'Could not resend confirmation email.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text('Create Account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Join Split & HisaabTrackerr',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Open signup for Split expenses and group tracking',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14),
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
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: AppColors.error, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (_infoMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      border: Border.all(color: AppColors.secondary.withOpacity(0.35)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.mark_email_read_outlined, color: AppColors.secondary, size: 20),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _infoMessage!,
                            style: const TextStyle(color: AppColors.text, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (_awaitingConfirmation) ...[
                  AppButton(
                    label: 'Resend confirmation email',
                    variant: AppButtonVariant.outline,
                    isLoading: _isResending,
                    onPressed: _isResending ? null : _resendConfirmation,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Back to Sign In',
                    onPressed: () => context.pop(),
                  ),
                ] else ...[
                // Email
                AppTextField(
                  controller: _emailController,
                  label: 'Email',
                  hint: 'you@example.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.email,
                ),
                const SizedBox(height: AppSpacing.md),

                // Username
                AppTextField(
                  controller: _usernameController,
                  label: 'Username',
                  hint: 'alphanumeric, 3-20 chars',
                  prefixIcon: Icons.alternate_email,
                  validator: Validators.username,
                ),
                const SizedBox(height: AppSpacing.md),

                // Display Name
                AppTextField(
                  controller: _displayNameController,
                  label: 'Display Name',
                  hint: 'Your Name or Nickname',
                  prefixIcon: Icons.badge_outlined,
                  validator: (val) => Validators.required(val, 'Display Name'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Password
                AppTextField(
                  controller: _passwordController,
                  label: 'Password',
                  hint: 'Min 8 characters',
                  prefixIcon: Icons.lock_outline,
                  isPassword: true,
                  validator: Validators.password,
                ),
                const SizedBox(height: AppSpacing.md),

                // Confirm Password
                AppTextField(
                  controller: _confirmPasswordController,
                  label: 'Confirm Password',
                  hint: 'Re-enter password',
                  prefixIcon: Icons.lock_reset_outlined,
                  isPassword: true,
                  validator: (val) {
                    if (val == null || val.isEmpty) return 'Please confirm password';
                    if (val != _passwordController.text) return 'Passwords do not match';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.xl),

                // Submit button
                AppButton(
                  label: 'Sign Up',
                  isLoading: _isLoading,
                  onPressed: _signUp,
                ),
                const SizedBox(height: AppSpacing.md),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already have an account? ',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                    ),
                    GestureDetector(
                      onTap: () => context.pop(),
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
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
