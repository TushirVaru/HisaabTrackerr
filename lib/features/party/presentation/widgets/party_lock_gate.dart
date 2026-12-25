import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/services/app_logger.dart';
import '../../../../core/services/email_notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

/// Tracks whether the Party Tracker tab is currently unlocked in this visit.
/// Reset to `false` every time the user leaves the Party tab or backgrounds the app.
final partyLockUnlockedProvider = StateProvider<bool>((ref) => false);

/// Tracks whether the Party tab is the currently visible main branch.
/// Prevents `StatefulNavigationShell`'s background `IndexedStack` from firing
/// the biometric prompt while the user is on Hisaab, Split, or Profile.
final partyTabActiveProvider = StateProvider<bool>((ref) => false);

/// Lock screen protecting the Party Tracker tab on every open.
/// Flow:
/// 1. First time: user sets a physical password (with data-loss warning).
/// 2. After setting password: user is asked if they want to enable biometric unlock.
/// 3. If enabled: directly opens Android biometric prompt ONLY when the Party tab becomes active,
///    with "Enter password manually" and "Forgot password?" options at the bottom.
class PartyLockGate extends ConsumerStatefulWidget {
  const PartyLockGate({super.key});

  @override
  ConsumerState<PartyLockGate> createState() => _PartyLockGateState();
}

class _PartyLockGateState extends ConsumerState<PartyLockGate> {
  static const _channel = MethodChannel('com.example.unified_hub/native');

  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _isLoading = true;
  bool _hasPassword = false;
  bool _canUseBiometric = false;
  bool _biometricEnabled = false;
  bool _showManualPassword = false;
  bool _isResetMode = false;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isSendingRecovery = false;
  bool _acceptedWarning = false;
  bool _biometricPromptInFlight = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _initLockState(triggerPromptIfActive: ref.read(partyTabActiveProvider));
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _initLockState({required bool triggerPromptIfActive}) async {
    if (!Platform.isAndroid) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _showManualPassword = true;
        });
      }
      return;
    }

    try {
      final hasPwd = await _channel.invokeMethod<bool>('hasPartyPassword') ?? false;
      final canBio = await _channel.invokeMethod<bool>('canUseBiometric') ?? false;
      final bioEnabled = await _channel.invokeMethod<bool>('isPartyBiometricEnabled') ?? false;
      if (!mounted) return;

      final useBioDirectly = hasPwd && canBio && bioEnabled && !_isResetMode;
      setState(() {
        _hasPassword = hasPwd;
        _canUseBiometric = canBio;
        _biometricEnabled = bioEnabled;
        _showManualPassword = !useBioDirectly;
        _isLoading = false;
        _errorMessage = null;
      });

      if (triggerPromptIfActive && ref.read(partyTabActiveProvider)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !ref.read(partyTabActiveProvider)) return;
          if (useBioDirectly) {
            _handleUnlockWithBiometric();
          } else {
            _passwordFocus.requestFocus();
          }
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _showManualPassword = true;
      });
    }
  }

  Future<bool> _askEnableBiometrics() async {
    final p = context.palette;
    final choice = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        title: Row(
          children: [
            Icon(Icons.fingerprint_rounded, color: p.accent, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Enable Biometrics?',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Use your phone\'s registered fingerprint, face unlock, or screen lock to open Party Tracker directly next time. You can always enter your password manually.',
          style: GoogleFonts.inter(fontSize: 13, color: p.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Not Now', style: GoogleFonts.inter(color: p.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.bg,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow Biometrics'),
          ),
        ],
      ),
    );
    return choice == true;
  }

  Future<void> _handleSetPassword() async {
    final pwd = _passwordController.text;
    final confirm = _confirmController.text;

    if (pwd.length < 4) {
      setState(() => _errorMessage = 'Password must be at least 4 characters.');
      return;
    }
    if (pwd != confirm) {
      setState(() => _errorMessage = 'Passwords do not match.');
      return;
    }
    if (!_isResetMode && !_acceptedWarning) {
      setState(
        () => _errorMessage = 'Please confirm that you understand the data loss warning.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final ok = await _channel.invokeMethod<bool>(
            'setPartyPassword',
            {'password': pwd},
          ) ??
          false;
      if (!mounted) return;
      if (ok) {
        AppLogger.instance.log(
          'PARTY',
          _isResetMode ? 'Party password reset' : 'Party password configured',
        );
        if (_canUseBiometric && !_isResetMode) {
          FocusScope.of(context).unfocus();
          final enableBio = await _askEnableBiometrics();
          await _channel.invokeMethod('setPartyBiometricEnabled', {'enabled': enableBio});
        }
        if (!mounted) return;
        ref.read(partyLockUnlockedProvider.notifier).state = true;
      } else {
        setState(() {
          _errorMessage = 'Could not save password. Try again.';
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to save password.';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleUnlockWithPassword() async {
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() => _errorMessage = 'Enter your Party password.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final ok = await _channel.invokeMethod<bool>(
            'verifyPartyPassword',
            {'password': pwd},
          ) ??
          false;
      if (!mounted) return;
      if (ok) {
        AppLogger.instance.log('PARTY', 'Party unlocked via physical password');
        ref.read(partyLockUnlockedProvider.notifier).state = true;
      } else {
        setState(() {
          _errorMessage = 'Incorrect password. Please try again.';
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Verification failed.';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleUnlockWithBiometric() async {
    if (_biometricPromptInFlight || !ref.read(partyTabActiveProvider)) return;
    _biometricPromptInFlight = true;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final ok = await _channel.invokeMethod<bool>('authenticateBiometric') ?? false;
      if (!mounted) return;
      if (ok) {
        if (!_biometricEnabled && _hasPassword) {
          await _channel.invokeMethod('setPartyBiometricEnabled', {'enabled': true});
        }
        AppLogger.instance.log('PARTY', 'Party unlocked via biometric verification');
        ref.read(partyLockUnlockedProvider.notifier).state = true;
      } else {
        setState(() {
          _errorMessage = 'Biometric check canceled or failed.';
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Biometric verification unavailable. Use your password.';
        _isSubmitting = false;
      });
    } finally {
      _biometricPromptInFlight = false;
    }
  }

  Future<void> _handleForgotPassword() async {
    if (_isSendingRecovery) return;
    final authState = ref.read(authControllerProvider);
    final email = authState.email?.trim() ?? '';
    final name = authState.profile?.displayName ?? authState.profile?.username ?? 'User';

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMessage = 'No email address found on your account for password recovery.';
      });
      return;
    }

    setState(() {
      _isSendingRecovery = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final currentPwd =
          await _channel.invokeMethod<String>('getPartyPasswordForRecovery');
      if (!mounted) return;
      if (currentPwd == null || currentPwd.isEmpty) {
        setState(() {
          _isSendingRecovery = false;
          _errorMessage =
              'Recovery password is not stored for this older password. Use biometrics or reset your password.';
        });
        return;
      }

      final sent = await EmailNotificationService.instance.sendPartyPasswordRecoveryEmail(
        toEmail: email,
        recipientName: name,
        currentPassword: currentPwd,
      );
      if (!mounted) return;
      setState(() {
        _isSendingRecovery = false;
        if (sent) {
          _infoMessage = 'Your current Party password was sent to $email.';
        } else {
          _errorMessage =
              'Could not send recovery email right now. Check your connection and try again.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSendingRecovery = false;
        _errorMessage = 'Failed to send recovery email.';
      });
    }
  }

  Future<void> _startResetPassword() async {
    // Require biometric verification (if enabled) before resetting password
    if (_canUseBiometric && _biometricEnabled) {
      FocusScope.of(context).unfocus();
      final ok = await _channel.invokeMethod<bool>('authenticateBiometric') ?? false;
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _errorMessage = 'Verify with biometrics or enter your current password to reset.';
        });
        return;
      }
    }
    setState(() {
      _isResetMode = true;
      _showManualPassword = true;
      _passwordController.clear();
      _confirmController.clear();
      _errorMessage = null;
      _infoMessage = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _passwordFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Crucial fix: ONLY trigger biometric prompt when the Party tab actually becomes active.
    ref.listen<bool>(partyTabActiveProvider, (prev, isActive) {
      if (isActive && prev != true && !_isLoading && !_biometricPromptInFlight) {
        _initLockState(triggerPromptIfActive: true);
      }
    });

    if (_isLoading) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Center(child: CircularProgressIndicator(color: p.accent)),
      );
    }

    final isSettingOrResetting = !_hasPassword || _isResetMode;
    final isBioPrimary =
        !isSettingOrResetting && _canUseBiometric && _biometricEnabled && !_showManualPassword;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isBioPrimary ? Icons.fingerprint_rounded : Icons.lock_outline_rounded,
                          size: 32,
                          color: p.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isResetMode
                          ? 'Reset Party Password'
                          : (!_hasPassword ? 'Protect Party Tracker' : 'Party Tracker Locked'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isSettingOrResetting
                          ? 'Set a new physical password for Party Tracker.'
                          : (isBioPrimary
                              ? 'Use your fingerprint or device biometric to unlock Party Tracker.'
                              : 'Enter your physical password to unlock Party Tracker.'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13, color: p.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 18),

                    // Prominent data-loss warning
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.expense.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.expense.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded, color: p.expense, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'If you forget this password, you will lose access to your Party Tracker data.',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.expense,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (_infoMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.income.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: p.income.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          _infoMessage!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 12.5, color: p.income),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (isBioPrimary) ...[
                      if (_errorMessage != null) ...[
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 12.5, color: p.expense),
                        ),
                        const SizedBox(height: 12),
                      ],
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: p.bg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _handleUnlockWithBiometric,
                        icon: _isSubmitting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: p.bg),
                              )
                            : const Icon(Icons.fingerprint_rounded, size: 22),
                        label: Text(
                          'Unlock with Biometrics',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _showManualPassword = true;
                                  _errorMessage = null;
                                });
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (mounted) _passwordFocus.requestFocus();
                                });
                              },
                        icon: Icon(Icons.password_rounded, size: 18, color: p.textSecondary),
                        label: Text(
                          'Enter password manually',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        obscureText: _obscurePassword,
                        textInputAction:
                            isSettingOrResetting ? TextInputAction.next : TextInputAction.done,
                        onSubmitted: (_) {
                          if (!isSettingOrResetting) _handleUnlockWithPassword();
                        },
                        style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15),
                        decoration: InputDecoration(
                          labelText: isSettingOrResetting ? 'New password' : 'Password',
                          hintText: 'Minimum 4 characters',
                          prefixIcon: Icon(Icons.password_rounded, color: p.accent, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: p.textMuted,
                              size: 20,
                            ),
                            onPressed: () =>
                                setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          filled: true,
                          fillColor: p.bg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: p.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: p.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: p.accent),
                          ),
                        ),
                      ),

                      if (isSettingOrResetting) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _confirmController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handleSetPassword(),
                          style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15),
                          decoration: InputDecoration(
                            labelText: 'Confirm password',
                            prefixIcon: Icon(Icons.lock_reset_rounded, color: p.accent, size: 20),
                            filled: true,
                            fillColor: p.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: p.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: p.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: p.accent),
                            ),
                          ),
                        ),
                        if (!_isResetMode) ...[
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            value: _acceptedWarning,
                            onChanged: (v) => setState(() => _acceptedWarning = v ?? false),
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: p.accent,
                            checkColor: p.bg,
                            title: Text(
                              'I understand forgetting this password may cause loss of Party data.',
                              style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                            ),
                          ),
                        ],
                      ],

                      if (_errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 12.5, color: p.expense),
                        ),
                      ],

                      const SizedBox(height: 16),

                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: p.bg,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : (isSettingOrResetting
                                ? _handleSetPassword
                                : _handleUnlockWithPassword),
                        icon: _isSubmitting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: p.bg),
                              )
                            : const Icon(Icons.lock_open_rounded, size: 18),
                        label: Text(
                          _isResetMode
                              ? 'Save New Password'
                              : (!_hasPassword
                                  ? 'Set Password & Continue'
                                  : 'Unlock with Password'),
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),

                      if (_isResetMode) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isResetMode = false;
                              _errorMessage = null;
                            });
                          },
                          child: Text('Cancel', style: GoogleFonts.inter(color: p.textSecondary)),
                        ),
                      ],

                      if (!isSettingOrResetting && _canUseBiometric) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _isSubmitting ? null : _handleUnlockWithBiometric,
                          icon: Icon(Icons.fingerprint_rounded, color: p.accent, size: 20),
                          label: Text(
                            'Use Biometrics instead',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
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
