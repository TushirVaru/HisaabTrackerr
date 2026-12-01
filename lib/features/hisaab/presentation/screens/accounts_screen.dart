import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/account.dart';
import '../controllers/accounts_controller.dart';

void showAddAccountDialog(BuildContext context, WidgetRef ref, [Account? existingAccount]) {
  final p = context.palette;
  final nameController = TextEditingController(text: existingAccount?.name ?? '');
  final balanceController = TextEditingController(
    text: existingAccount != null ? existingAccount.openingBalanceInRupees.toStringAsFixed(0) : '0',
  );
  final sendersController = TextEditingController(text: existingAccount?.senderIds ?? '');
  String selectedType = existingAccount?.icon ?? 'bank';

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        title: Text(
          existingAccount == null ? 'Add account' : 'Edit account',
          style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Account name',
                hint: 'e.g. HDFC Salary, Cash, Paytm',
                prefixIcon: Icons.account_balance_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: balanceController,
                label: 'Opening balance (₹)',
                hint: '0',
                keyboardType: TextInputType.number,
                prefixIcon: Icons.currency_rupee_rounded,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: sendersController,
                label: 'SMS senders / keywords',
                hint: 'e.g. HDFCBK, Paytm, SBIINB',
                prefixIcon: Icons.sms_outlined,
              ),
              const SizedBox(height: 14),
              Text('Account type', style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in ['bank', 'wallet', 'cash', 'card'])
                    ChoiceChip(
                      label: Text(t[0].toUpperCase() + t.substring(1)),
                      selected: selectedType == t,
                      selectedColor: p.accentSoft,
                      side: BorderSide(color: selectedType == t ? p.accent : p.border),
                      labelStyle: GoogleFonts.inter(
                        color: selectedType == t ? p.accent : p.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setDialogState(() => selectedType = t),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              final balDouble = double.tryParse(balanceController.text.trim()) ?? 0;
              final balPaise = (balDouble * 100).toInt();
              final senders = sendersController.text.trim();

              if (existingAccount == null) {
                ref.read(accountsControllerProvider.notifier).createAccount(
                      name: name,
                      icon: selectedType,
                      openingBalance: balPaise,
                      senderIds: senders.isEmpty ? null : senders,
                    );
              } else {
                ref.read(accountsControllerProvider.notifier).updateAccount(
                      existingAccount.copyWith(
                        name: name,
                        icon: selectedType,
                        openingBalance: balPaise,
                        senderIds: senders.isEmpty ? null : senders,
                      ),
                    );
              }
              Navigator.pop(ctx);
            },
            child: Text(existingAccount == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    ),
  );
}

/// Swiss-Editorial Accounts Screen: open-canvas net balance + horizontal wallet cards + grouped details.
class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(accountsControllerProvider.notifier).loadAccounts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accountsState = ref.watch(accountsControllerProvider);

    double totalBalance = 0;
    for (final account in accountsState.accounts) {
      final balance = accountsState.balances[account.id] ?? 0;
      totalBalance += (balance / 100.0) + account.openingBalanceInRupees;
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: accountsState.isLoading
          ? Center(child: CircularProgressIndicator(color: p.accent, strokeWidth: 2))
          : RefreshIndicator(
              color: p.accent,
              onRefresh: () async => ref.read(accountsControllerProvider.notifier).loadAccounts(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Accounts',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: p.textMuted),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => showAddAccountDialog(context, ref),
                            icon: Icon(Icons.add_rounded, size: 17, color: p.accent),
                            label: Text('Add', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.accent)),
                          ),
                        ],
                      ),
                    ),
                    // Open-canvas Net Worth
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total balance',
                            style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${totalBalance >= 0 ? '' : '-'}₹${NumberFormat('#,##0.00', 'en_IN').format(totalBalance.abs())}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: totalBalance >= 0 ? p.textPrimary : p.expense,
                              letterSpacing: -1.0,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (accountsState.accounts.isEmpty)
                      _buildEmptyState(p)
                    else ...[
                      // Horizontal Wallet Cards
                      SizedBox(
                        height: 146,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: accountsState.accounts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final account = accountsState.accounts[index];
                            final balancePaise = accountsState.balances[account.id] ?? 0;
                            final currentBalance = (balancePaise / 100.0) + account.openingBalanceInRupees;
                            return _buildWalletCard(p, account, currentBalance, index);
                          },
                        ),
                      ),
                      const SizedBox(height: 28),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Text(
                          'Account details & SMS mapping',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0; i < accountsState.accounts.length; i++) ...[
                              _buildAccountDetailRow(p, accountsState.accounts[i]),
                              if (i < accountsState.accounts.length - 1)
                                Divider(height: 1, indent: 16, endIndent: 16, color: p.border),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildWalletCard(AppPalette p, Account account, double balance, int index) {
    final isPrimary = index == 0;
    final bg = isPrimary ? p.textPrimary : p.surface;
    final fg = isPrimary ? p.bg : p.textPrimary;
    final muted = isPrimary ? p.bg.withValues(alpha: 0.65) : p.textSecondary;

    return InkWell(
      onTap: () => showAddAccountDialog(context, ref, account),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 210,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: isPrimary ? null : Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(_getAccountIcon(account.icon), color: fg, size: 20),
                Text(
                  (account.icon ?? 'bank').toUpperCase(),
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: muted, letterSpacing: 0.6),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: muted),
                ),
                const SizedBox(height: 4),
                Text(
                  '${balance >= 0 ? '' : '-'}₹${NumberFormat('#,##0.00', 'en_IN').format(balance.abs())}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountDetailRow(AppPalette p, Account account) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: p.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Opening ₹${account.openingBalanceInRupees.toStringAsFixed(0)} · SMS: ${account.senderIds?.isNotEmpty == true ? account.senderIds : 'None'}',
                  style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.edit_outlined, size: 18, color: p.textSecondary),
            onPressed: () => showAddAccountDialog(context, ref, account),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.expense),
            onPressed: () => _confirmDeleteAccount(p, account),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(AppPalette p, Account account) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text('Delete account', style: GoogleFonts.plusJakartaSans(color: p.textPrimary)),
        content: Text('Are you sure you want to delete ${account.name}?', style: GoogleFonts.inter(color: p.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.expense),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(accountsControllerProvider.notifier).deleteAccount(account.id!);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  IconData _getAccountIcon(String? iconType) {
    switch (iconType) {
      case 'wallet':
        return Icons.account_balance_wallet_outlined;
      case 'cash':
        return Icons.payments_outlined;
      case 'card':
        return Icons.credit_card_outlined;
      case 'bank':
      default:
        return Icons.account_balance_outlined;
    }
  }

  Widget _buildEmptyState(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.account_balance_wallet_outlined, size: 36, color: p.textMuted),
            const SizedBox(height: 12),
            Text('No accounts yet', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w600, color: p.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Add your bank accounts, wallets, or cash.',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
