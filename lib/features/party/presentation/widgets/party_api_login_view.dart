import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import '../controllers/party_session_controller.dart';

/// PartyTracker website account sign-in shown after the local `PartyLockGate`
/// when no PartyTracker JWT is stored (or after a 401 expiry).
class PartyApiLoginView extends ConsumerStatefulWidget {
  const PartyApiLoginView({super.key});

  @override
  ConsumerState<PartyApiLoginView> createState() => _PartyApiLoginViewState();
}

enum _PartyLoginMode { login, forgot, reset }

class _PartyApiLoginViewState extends ConsumerState<PartyApiLoginView> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  _PartyLoginMode _mode = _PartyLoginMode.login;
  bool _obscure = true;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final notifier = ref.read(partySessionProvider.notifier);
    final username = _usernameCtrl.text.trim();
    if (username.isEmpty) return;

    if (_mode == _PartyLoginMode.login) {
      await notifier.signIn(username: username, password: _passwordCtrl.text);
    } else if (_mode == _PartyLoginMode.forgot) {
      final ok = await notifier.requestPasswordReset(username: username);
      if (ok && mounted) setState(() => _mode = _PartyLoginMode.reset);
    } else {
      final ok = await notifier.confirmPasswordReset(
        username: username,
        code: _codeCtrl.text.trim(),
        newPassword: _newPasswordCtrl.text,
      );
      if (ok && mounted) {
        setState(() {
          _mode = _PartyLoginMode.login;
          _codeCtrl.clear();
          _newPasswordCtrl.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final session = ref.watch(partySessionProvider);

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.celebration_rounded, color: p.accent, size: 36),
                    const SizedBox(height: 12),
                    Text(
                      _mode == _PartyLoginMode.login
                          ? 'Sign in to Party Tracker'
                          : _mode == _PartyLoginMode.forgot
                              ? 'Reset Party Password'
                              : 'Enter Reset Code',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _mode == _PartyLoginMode.login
                          ? 'Use your PartyTracker website username and password.'
                          : _mode == _PartyLoginMode.forgot
                              ? 'We will email a 6-digit code to your registered address.'
                              : 'Enter the code from your email and choose a new password.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13, color: p.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _usernameCtrl,
                      textInputAction: TextInputAction.next,
                      style: TextStyle(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Username',
                        prefixIcon: const Icon(Icons.person_outline),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    if (_mode == _PartyLoginMode.login) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        onSubmitted: (_) => _submit(),
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                    if (_mode == _PartyLoginMode.reset) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _codeCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: '6-digit code',
                          prefixIcon: const Icon(Icons.pin_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newPasswordCtrl,
                        obscureText: _obscure,
                        onSubmitted: (_) => _submit(),
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'New password',
                          prefixIcon: const Icon(Icons.lock_reset_rounded),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                    if (session.error != null && session.error!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        session.error!,
                        style: GoogleFonts.inter(fontSize: 12, color: Colors.redAccent),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (session.infoMessage != null && session.infoMessage!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        session.infoMessage!,
                        style: GoogleFonts.inter(fontSize: 12, color: p.accent),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 18),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.bg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: session.isSubmitting ? null : _submit,
                      child: session.isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _mode == _PartyLoginMode.login
                                  ? 'Sign In'
                                  : _mode == _PartyLoginMode.forgot
                                      ? 'Send Reset Code'
                                      : 'Set New Password',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _mode = _mode == _PartyLoginMode.login
                              ? _PartyLoginMode.forgot
                              : _PartyLoginMode.login;
                        });
                      },
                      child: Text(
                        _mode == _PartyLoginMode.login ? 'Forgot password?' : 'Back to sign in',
                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
                      ),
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
