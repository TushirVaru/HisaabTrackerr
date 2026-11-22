import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/futuristic_theme.dart';
import '../../../../core/widgets/neon_button.dart';
import '../../../../core/widgets/neon_text.dart';
import '../controllers/auth_controller.dart';

/// Login screen with futuristic neon design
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

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final success = await ref.read(authControllerProvider.notifier).signIn(
          _emailController.text.trim(),
          _passwordController.text,
        );

    setState(() => _isLoading = false);

    if (!success && mounted) {
      final error = ref.read(authControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Sign in failed'),
          backgroundColor: NeonColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: NeonGradients.backgroundGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(NeonSpacing.lg),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo with neon glow
                    _buildLogo(),
                    const SizedBox(height: NeonSpacing.xxl),

                    // Email field
                    _buildNeonTextField(
                      controller: _emailController,
                      label: 'Email',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your email';
                        }
                        if (!value.contains('@')) {
                          return 'Please enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: NeonSpacing.md),

                    // Password field
                    _buildNeonTextField(
                      controller: _passwordController,
                      label: 'Password',
                      icon: Icons.lock_outlined,
                      obscureText: _obscurePassword,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: NeonColors.cyan,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: NeonSpacing.sm),

                    // Forgot password
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _showResetPasswordDialog(),
                        child: NeonText(
                          text: 'Forgot Password?',
                          neonColor: NeonColors.cyan,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: NeonSpacing.lg),

                    // Sign in button
                    NeonButton(
                      text: 'SIGN IN',
                      onPressed: _isLoading ? null : _signIn,
                      neonColor: NeonColors.cyan,
                      isLoading: _isLoading,
                      icon: Icons.login,
                    ),
                    const SizedBox(height: NeonSpacing.md),

                    // Sign up link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "Don't have an account?",
                          style: TextStyle(
                            color: NeonColors.textSecondary,
                            fontFamily: 'Rajdhani',
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/signup'),
                          child: NeonText(
                            text: 'Sign Up',
                            neonColor: NeonColors.magenta,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: NeonColors.cyan.withOpacity(0.5),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: NeonColors.cyan.withOpacity(0.3),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: const Icon(
            Icons.account_balance_wallet,
            size: 50,
            color: NeonColors.cyan,
          ),
        )
            .animate(onPlay: (controller) => controller.repeat(reverse: true))
            .shimmer(
              duration: 2000.ms,
              color: NeonColors.cyan.withOpacity(0.3),
            ),
        const SizedBox(height: NeonSpacing.md),
        AnimatedNeonText(
          text: 'HISAAB',
          neonColor: NeonColors.cyan,
          fontSize: 32,
          fontWeight: FontWeight.w700,
        ),
        const SizedBox(height: NeonSpacing.xs),
        Text(
          'TRACK YOUR FINANCES',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: NeonColors.textMuted,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  Widget _buildNeonTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: NeonColors.textPrimary,
        fontFamily: 'Rajdhani',
      ),
      onFieldSubmitted: (_) => _signIn(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: NeonColors.textSecondary,
          fontFamily: 'Rajdhani',
        ),
        prefixIcon: Icon(icon, color: NeonColors.cyan),
        suffixIcon: suffixIcon,
      ),
      validator: validator,
    );
  }

  void _showResetPasswordDialog() {
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: NeonColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.dialogRadius),
          side: BorderSide(
            color: NeonColors.purple.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(NeonSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NeonText(
                text: 'Reset Password',
                neonColor: NeonColors.purple,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
              const SizedBox(height: NeonSpacing.md),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(
                  color: NeonColors.textPrimary,
                  fontFamily: 'Rajdhani',
                ),
                decoration: const InputDecoration(
                  labelText: 'Email',
                  labelStyle: TextStyle(color: NeonColors.textSecondary),
                  prefixIcon: Icon(Icons.email_outlined, color: NeonColors.purple),
                ),
              ),
              const SizedBox(height: NeonSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const NeonText(
                      text: 'Cancel',
                      neonColor: NeonColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: NeonSpacing.sm),
                  NeonButton(
                    text: 'Send',
                    onPressed: () async {
                      if (emailController.text.isNotEmpty) {
                        final success = await ref
                            .read(authControllerProvider.notifier)
                            .resetPassword(emailController.text);
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(success
                                  ? 'Password reset email sent'
                                  : 'Failed to send reset email'),
                              backgroundColor: success
                                  ? NeonColors.success
                                  : NeonColors.error,
                            ),
                          );
                        }
                      }
                    },
                    neonColor: NeonColors.purple,
                    width: 100,
                    height: 40,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sign up screen with futuristic neon design
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final success = await ref.read(authControllerProvider.notifier).signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          username: _usernameController.text.trim().isNotEmpty
              ? _usernameController.text.trim()
              : null,
          displayName: _displayNameController.text.trim().isNotEmpty
              ? _displayNameController.text.trim()
              : null,
        );

    setState(() => _isLoading = false);

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Account created! Please check your email to verify.'),
          backgroundColor: NeonColors.success,
        ),
      );
      Navigator.pop(context);
    } else if (mounted) {
      final error = ref.read(authControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Sign up failed'),
          backgroundColor: NeonColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: NeonColors.magenta),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: NeonGradients.backgroundGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  AnimatedNeonText(
                    text: 'CREATE ACCOUNT',
                    neonColor: NeonColors.magenta,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                  const SizedBox(height: NeonSpacing.xs),
                  const Text(
                    'Join the future of finance tracking',
                    style: TextStyle(
                      color: NeonColors.textSecondary,
                      fontFamily: 'Rajdhani',
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: NeonSpacing.xl),

                  // Username
                  _buildNeonTextField(
                    controller: _usernameController,
                    label: 'Username',
                    icon: Icons.alternate_email,
                    helperText: 'Optional - used to find you',
                  ),
                  const SizedBox(height: NeonSpacing.md),

                  // Display name
                  _buildNeonTextField(
                    controller: _displayNameController,
                    label: 'Display Name',
                    icon: Icons.person_outlined,
                    helperText: 'Optional - shown to others',
                  ),
                  const SizedBox(height: NeonSpacing.md),

                  // Email
                  _buildNeonTextField(
                    controller: _emailController,
                    label: 'Email',
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!value.contains('@')) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: NeonSpacing.md),

                  // Password
                  _buildNeonTextField(
                    controller: _passwordController,
                    label: 'Password',
                    icon: Icons.lock_outlined,
                    obscureText: _obscurePassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: NeonColors.magenta,
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a password';
                      }
                      if (value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: NeonSpacing.md),

                  // Confirm password
                  _buildNeonTextField(
                    controller: _confirmPasswordController,
                    label: 'Confirm Password',
                    icon: Icons.lock_outlined,
                    obscureText: _obscureConfirmPassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: NeonColors.magenta,
                      ),
                      onPressed: () {
                        setState(() =>
                            _obscureConfirmPassword = !_obscureConfirmPassword);
                      },
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your password';
                      }
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: NeonSpacing.xl),

                  // Sign up button
                  NeonButton(
                    text: 'CREATE ACCOUNT',
                    onPressed: _isLoading ? null : _signUp,
                    neonColor: NeonColors.magenta,
                    isLoading: _isLoading,
                    icon: Icons.person_add,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNeonTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: NeonColors.textPrimary,
        fontFamily: 'Rajdhani',
      ),
      onFieldSubmitted: (_) => _signUp(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: NeonColors.textSecondary,
          fontFamily: 'Rajdhani',
        ),
        helperText: helperText,
        helperStyle: const TextStyle(
          color: NeonColors.textMuted,
          fontSize: 11,
        ),
        prefixIcon: Icon(icon, color: NeonColors.magenta),
        suffixIcon: suffixIcon,
      ),
      validator: validator,
    );
  }
}