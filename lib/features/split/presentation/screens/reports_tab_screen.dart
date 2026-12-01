import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

/// Split Account / Reports Tab Screen.
class ReportsTabScreen extends ConsumerWidget {
  const ReportsTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    final userName = authState.profile?.displayName ?? authState.profile?.username ?? 'Account';
    final userEmail = authState.email ?? 'Signed in';

    return Scaffold(
      backgroundColor: p.bg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Split Account',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: p.incomeSoft,
                    child: Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.income,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          userEmail,
                          style: GoogleFonts.inter(fontSize: 13, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Quick actions',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.receipt_long_outlined, color: p.income),
                    title: Text('Add group expense', style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500)),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                    onTap: () => context.push(Routes.splitAddExpense),
                  ),
                  Divider(height: 1, color: p.border),
                  ListTile(
                    leading: Icon(Icons.payments_outlined, color: p.accent),
                    title: Text('Settle up balances', style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500)),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                    onTap: () => context.push(Routes.splitSettleUp),
                  ),
                  Divider(height: 1, color: p.border),
                  ListTile(
                    leading: Icon(Icons.group_add_outlined, color: p.textSecondary),
                    title: Text('Join group with invite code', style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500)),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
                    onTap: () => context.push(Routes.splitJoin),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
