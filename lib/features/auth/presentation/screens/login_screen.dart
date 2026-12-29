import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/app_notification_banner.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

/// Minimalist fintech login screen with validation and post-login routing.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isResending = false;
  bool _showResendConfirmation = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _showResendConfirmation = false;
    });

    final success = await ref.read(authControllerProvider.notifier).signIn(
          _emailController.text.trim(),
          _passwordController.text,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      final authState = ref.read(authControllerProvider);
      final name = authState.profile?.displayName ?? authState.profile?.username ?? authState.email ?? 'Welcome back';
      AppNotificationBanner.show(
        context,
        title: 'Signed in successfully',
        message: 'Welcome, $name',
        icon: Icons.check_circle_outline_rounded,
        accentColor: context.palette.income,
      );

      if (authState.mustChangeCredentials) {
        context.go(Routes.secureAccount);
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go(Routes.hisaab);
      }
    } else {
      final error = ref.read(authControllerProvider).error ?? 'Sign in failed';
      setState(() => _showResendConfirmation = isEmailNotConfirmedError(error));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: context.palette.expense,
        ),
      );
    }
  }

  Future<void> _resendConfirmation() async {
    final input = _emailController.text.trim();
    if (!input.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Enter your email address above to resend the confirmation link.'),
          backgroundColor: context.palette.expense,
        ),
      );
      return;
    }
    setState(() => _isResending = true);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resendConfirmationEmail(input);
    if (!mounted) return;
    setState(() => _isResending = false);
    if (ok) {
      AppNotificationBanner.show(
        context,
        title: 'Confirmation email sent',
        message: 'Check $input (and spam) to confirm your account.',
        icon: Icons.mark_email_read_outlined,
        accentColor: context.palette.income,
      );
    } else {
      final err = ref.read(authControllerProvider).error ?? 'Could not resend confirmation email.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: context.palette.expense),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.textPrimary, size: 18),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(Routes.hisaab);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AppLogo(size: 68)),
                    const SizedBox(height: 20),
                    Text(
                      'Welcome back',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sign in to sync Split and Party across devices',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 32),
                    AppTextField(
                      controller: _emailController,
                      label: 'Email or username',
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: Icons.email_outlined,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email or username';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hint: 'Enter your password',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: _obscurePassword,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          color: p.textSecondary,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => context.push(Routes.forgotPassword),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Sign in',
                      onPressed: _isLoading ? null : _signIn,
                      isLoading: _isLoading,
                    ),
                    if (_showResendConfirmation) ...[
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'Resend confirmation email',
                        variant: AppButtonVariant.outline,
                        icon: Icons.mark_email_read_outlined,
                        isLoading: _isResending,
                        onPressed: _isResending ? null : _resendConfirmation,
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account?",
                          style: GoogleFonts.inter(color: p.textSecondary, fontSize: 14),
                        ),
                        TextButton(
                          onPressed: () => context.go(Routes.signup),
                          child: const Text('Sign up'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
