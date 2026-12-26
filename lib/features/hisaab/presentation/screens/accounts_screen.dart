import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/app_logger.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/account.dart';
import '../controllers/accounts_controller.dart';
import '../widgets/hisaab_icon_helper.dart';

/// Opens a modal dialog to create or edit a Hisaab [Account].
void showAddAccountDialog(BuildContext context, WidgetRef ref, [Account? existingAccount]) {
  final p = context.palette;
  final nameController = TextEditingController(text: existingAccount?.name ?? '');
  final balanceController = TextEditingController(
    text: existingAccount != null ? existingAccount.openingBalanceInRupees.toStringAsFixed(0) : '0',
  );
  final sendersController = TextEditingController(text: existingAccount?.senderIds ?? '');

  const validTypes = ['bank', 'credit_card', 'debit_card', 'wallet', 'cash'];
  String selectedType = validTypes.contains(existingAccount?.icon)
      ? existingAccount!.icon!
      : 'bank';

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
          existingAccount == null ? 'Add bank or card' : 'Edit account',
          style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Bank / Card name',
                hint: 'e.g. HDFC Bank, SBI Credit Card, Cash',
                prefixIcon: Icons.account_balance_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: balanceController,
                label: 'Opening balance (₹)',
                hint: '0',
                keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                prefixIcon: Icons.currency_rupee_rounded,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: sendersController,
                label: 'SMS senders / keywords',
                hint: 'e.g. HDFCBK, SBIINB, CANBNK',
                prefixIcon: Icons.sms_outlined,
              ),
              const SizedBox(height: 14),
              Text(
                'Account type',
                style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in validTypes)
                    ChoiceChip(
                      avatar: Icon(
                        HisaabIconHelper.accountIcon(t),
                        size: 15,
                        color: selectedType == t ? p.accent : p.textSecondary,
                      ),
                      label: Text(HisaabIconHelper.accountTypeLabel(t)),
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
              final balPaise = (balDouble * 100).round();
              final senders = sendersController.text.trim();

              if (existingAccount == null) {
                AppLogger.instance.log('ACCOUNT', 'Added account', details: {'name': name, 'type': selectedType});
                ref.read(accountsControllerProvider.notifier).createAccount(
                      name: name,
                      icon: selectedType,
                      openingBalance: balPaise,
                      senderIds: senders.isEmpty ? null : senders,
                    );
              } else {
                AppLogger.instance.log('ACCOUNT', 'Updated account', details: {'id': existingAccount.id, 'name': name, 'type': selectedType});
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

/// Swiss-Editorial Accounts Screen with respected bank/card icons and add/remove support.
/// Manages bank accounts, wallets, credit/debit cards, and opening balances.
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

    int totalPaise = 0;
    for (final account in accountsState.accounts) {
      final balance = accountsState.balances[account.id] ?? 0;
      totalPaise += balance + account.openingBalance;
    }
    final totalBalance = totalPaise / 100.0;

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
                            label: Text('Add bank', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.accent)),
                          ),
                        ],
                      ),
                    ),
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
                            '${totalPaise >= 0 ? '' : '-'}₹${NumberFormat('#,##,##0.00', 'en_IN').format(totalBalance.abs())}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: totalPaise >= 0 ? p.textPrimary : p.expense,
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
                      SizedBox(
                        height: 152,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: accountsState.accounts.length + 1,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            if (index == accountsState.accounts.length) {
                              return _buildAddBankCard(p);
                            }
                            final account = accountsState.accounts[index];
                            final balancePaise = accountsState.balances[account.id] ?? 0;
                            final currentBalance = (balancePaise + account.openingBalance) / 100.0;
                            return _buildWalletCard(p, account, currentBalance, index);
                          },
                        ),
                      ),
                      const SizedBox(height: 28),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Banks, cards & SMS mapping',
                              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary),
                            ),
                            Text(
                              '${accountsState.accounts.length} linked',
                              style: GoogleFonts.inter(fontSize: 12, color: p.textMuted),
                            ),
                          ],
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
                                Divider(height: 1, indent: 64, endIndent: 16, color: p.border),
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

  Widget _buildAddBankCard(AppPalette p) {
    return InkWell(
      onTap: () => showAddAccountDialog(context, ref),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 148,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border, width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.add_rounded, color: p.accent, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              'Add bank\nor card',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
          ],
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
      onLongPress: () => _confirmDeleteAccount(p, account),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 214,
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
                BankAccountAvatar(
                  accountName: account.name,
                  iconType: account.icon,
                  size: 32,
                ),
                Text(
                  HisaabIconHelper.accountTypeLabel(account.icon).toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: muted,
                    letterSpacing: 0.6,
                  ),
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
                  '${balance >= 0 ? '' : '-'}₹${NumberFormat('#,##,##0.00', 'en_IN').format(balance.abs())}',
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          BankAccountAvatar(
            accountName: account.name,
            iconType: account.icon,
            size: 38,
          ),
          const SizedBox(width: 12),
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
                  '${HisaabIconHelper.accountTypeLabel(account.icon)} · Opening ₹${account.openingBalanceInRupees.toStringAsFixed(0)} · SMS: ${account.senderIds?.isNotEmpty == true ? account.senderIds : 'None'}',
                  style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.edit_outlined, size: 18, color: p.textSecondary),
            tooltip: 'Edit',
            onPressed: () => showAddAccountDialog(context, ref, account),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.expense),
            tooltip: 'Remove',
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
        title: Text('Remove ${account.name}?', style: GoogleFonts.plusJakartaSans(color: p.textPrimary, fontWeight: FontWeight.w700)),
        content: Text(
          'This removes the account from your list. Existing transactions will be kept.',
          style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.expense, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              AppLogger.instance.log('ACCOUNT', 'Removed account', details: {'id': account.id, 'name': account.name});
              ref.read(accountsControllerProvider.notifier).deleteAccount(account.id!);
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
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
              'Tap "Add bank" to add your banks, credit cards, debit cards, or wallets.',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
