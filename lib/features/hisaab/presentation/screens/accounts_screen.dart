import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/account.dart';
import '../controllers/accounts_controller.dart';

void showAddAccountDialog(BuildContext context, WidgetRef ref, [Account? existingAccount]) {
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
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.dialog)),
        title: Text(
          existingAccount == null ? 'Add Account' : 'Edit Account',
          style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Account Name',
                hint: 'e.g. HDFC Salary, Cash, Paytm',
                prefixIcon: Icons.account_balance,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: balanceController,
                label: 'Opening Balance (₹)',
                hint: '0',
                keyboardType: TextInputType.number,
                prefixIcon: Icons.currency_rupee,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: sendersController,
                label: 'SMS Senders / Keywords',
                hint: 'e.g. HDFCBK, Paytm, SBIINB',
                prefixIcon: Icons.sms,
              ),
              const SizedBox(height: 14),
              const Text('Account Type', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in ['bank', 'wallet', 'cash', 'card'])
                    ChoiceChip(
                      label: Text(t.toUpperCase()),
                      selected: selectedType == t,
                      selectedColor: AppColors.primary,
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
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.black),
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
            child: Text(existingAccount == null ? 'Add' : 'Save', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
}

/// Accounts screen matching Screenshot 2 in Futuristic UI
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
    final accountsState = ref.watch(accountsControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bar,
        elevation: 0,
        title: Text(
          'Accounts',
          style: GoogleFonts.orbitron(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            tooltip: 'Refresh',
            onPressed: () => ref.read(accountsControllerProvider.notifier).loadAccounts(),
          ),
        ],
      ),
      body: accountsState.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
          : RefreshIndicator(
              onRefresh: () async => ref.read(accountsControllerProvider.notifier).loadAccounts(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Total Net Balance Card (Screenshot 2)
                    _buildTotalNetBalanceCard(accountsState),

                    // "Your Accounts (3)" Section Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 16, AppSpacing.md, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your Accounts (${accountsState.accounts.length})',
                            style: GoogleFonts.orbitron(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                          InkWell(
                            onTap: () => showAddAccountDialog(context, ref),
                            borderRadius: BorderRadius.circular(4),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.add, size: 16, color: AppColors.accent),
                                  SizedBox(width: 4),
                                  Text(
                                    'Add Account',
                                    style: TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (accountsState.accounts.isEmpty)
                      _buildEmptyState()
                    else
                      ...accountsState.accounts.map((account) {
                        final balancePaise = accountsState.balances[account.id] ?? 0;
                        final currentBalance = (balancePaise / 100.0) + account.openingBalanceInRupees;
                        return _buildAccountCard(account, currentBalance);
                      }),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTotalNetBalanceCard(AccountsState state) {
    double totalBalance = 0;
    for (final account in state.accounts) {
      final balance = state.balances[account.id] ?? 0;
      totalBalance += (balance / 100.0) + account.openingBalanceInRupees;
    }

    final isPositive = totalBalance >= 0;

    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Net Balance',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accentFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accentLine),
                ),
                child: Text(
                  '${state.accounts.length} Accounts',
                  style: const TextStyle(fontSize: 11, color: AppColors.accent, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${isPositive ? '' : '-'}₹${totalBalance.abs().toStringAsFixed(2)}',
            style: GoogleFonts.orbitron(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: isPositive ? AppColors.income : AppColors.expense,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Calculated dynamically from opening balances + SMS transactions',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(Account account, double currentBalance) {
    final isPositive = currentBalance >= 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bank/Account Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.accentFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accentLine),
                ),
                child: Icon(
                  _getAccountIcon(account.icon),
                  color: AppColors.accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              // Account Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Opening: ₹${account.openingBalanceInRupees.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              // Current Balance
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isPositive ? '' : '-'}₹${currentBalance.abs().toStringAsFixed(2)}',
                    style: GoogleFonts.orbitron(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isPositive ? AppColors.income : AppColors.expense,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Current Balance',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 8),
          // SMS Senders + Action Buttons matching Screenshot 2
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'SMS Senders: ${account.senderIds != null && account.senderIds!.isNotEmpty ? account.senderIds : 'None'}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.accent),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    onPressed: () => showAddAccountDialog(context, ref, account),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.expense),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    onPressed: () => _confirmDeleteAccount(account),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(Account account) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Account', style: TextStyle(color: AppColors.text)),
        content: Text('Are you sure you want to delete ${account.name}?', style: const TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.expense),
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
        return Icons.money_rounded;
      case 'card':
        return Icons.credit_card_rounded;
      case 'bank':
      default:
        return Icons.account_balance_outlined;
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(Icons.account_balance_wallet_outlined, size: 64, color: AppColors.iconIdle),
            const SizedBox(height: 16),
            Text(
              'No accounts yet',
              style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add your bank accounts, wallets, or cash to start tracking balances.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
