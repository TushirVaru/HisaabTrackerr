import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/account.dart';
import '../controllers/accounts_controller.dart';

/// Accounts screen following MyMoney style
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
      appBar: AppBar(
        title: const Text('Accounts'),
      ),
      body: accountsState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(accountsState),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddAccountDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Account'),
      ),
    );
  }

  Widget _buildBody(AccountsState state) {
    if (state.accounts.isEmpty) {
      return _buildEmptyState();
    }

    // Calculate total balance
    double totalBalance = 0;
    for (final account in state.accounts) {
      final balance = state.balances[account.id] ?? 0;
      totalBalance += (balance / 100.0) + account.openingBalanceInRupees;
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Total balance card
          _buildTotalBalanceCard(totalBalance),

          // Accounts list
          _buildAccountsList(state),

          const SizedBox(height: 80), // Space for FAB
        ],
      ),
    );
  }

  Widget _buildTotalBalanceCard(double totalBalance) {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        width: double.infinity,
        child: Column(
          children: [
            const Text(
              'Total Balance',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              '₹${totalBalance.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountsList(AccountsState state) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: state.accounts.length,
      itemBuilder: (context, index) {
        final account = state.accounts[index];
        final balance = state.balances[account.id] ?? 0;
        final totalBalance = (balance / 100.0) + account.openingBalanceInRupees;

        return _buildAccountCard(account, totalBalance);
      },
    );
  }

  Widget _buildAccountCard(Account account, double balance) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _getAccountColor(account.icon).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getAccountIcon(account.icon),
            color: _getAccountColor(account.icon),
          ),
        ),
        title: Text(
          account.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          _getAccountTypeLabel(account.icon),
          style: const TextStyle(color: Colors.grey),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '₹${balance.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const Text(
              'Balance',
              style: TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
        onTap: () => _showAccountDetails(account, balance),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.account_balance_wallet,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          const Text(
            'No accounts yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add your first account to start tracking',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  void _showAddAccountDialog() {
    String selectedType = 'cash';
    final nameController = TextEditingController();
    final balanceController = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Account type selector
                const Text(
                  'Account Type',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildTypeChip('cash', 'Cash', Icons.money, selectedType, (type) {
                      setDialogState(() => selectedType = type);
                    }),
                    _buildTypeChip('card', 'Card', Icons.credit_card, selectedType, (type) {
                      setDialogState(() => selectedType = type);
                    }),
                    _buildTypeChip('savings', 'Savings', Icons.savings, selectedType, (type) {
                      setDialogState(() => selectedType = type);
                    }),
                    _buildTypeChip('bank', 'Bank', Icons.account_balance, selectedType, (type) {
                      setDialogState(() => selectedType = type);
                    }),
                  ],
                ),
                const SizedBox(height: 16),
                // Account name
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Account Name',
                    hintText: 'e.g., My Wallet',
                  ),
                ),
                const SizedBox(height: 12),
                // Opening balance
                TextField(
                  controller: balanceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Opening Balance (₹)',
                    prefixText: '₹ ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  final balance = double.tryParse(balanceController.text) ?? 0;
                  final account = Account(
                    name: nameController.text,
                    icon: selectedType,
                    openingBalance: (balance * 100).toInt(),
                  );
                  ref.read(accountsControllerProvider.notifier).addAccount(account);
                  Navigator.pop(context);
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeChip(
    String type,
    String label,
    IconData icon,
    String selected,
    Function(String) onSelect,
  ) {
    final isSelected = selected == type;
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 4),
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => onSelect(type),
    );
  }

  void _showAccountDetails(Account account, double balance) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Account header
          Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _getAccountColor(account.icon).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    _getAccountIcon(account.icon),
                    color: _getAccountColor(account.icon),
                    size: 32,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  account.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _getAccountTypeLabel(account.icon),
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Text(
                  '₹${balance.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          // Actions
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Edit Account'),
            onTap: () {
              Navigator.pop(context);
              _showEditAccountDialog(account);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete, color: Colors.red),
            title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.pop(context);
              _showDeleteConfirmation(account);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _showEditAccountDialog(Account account) {
    final nameController = TextEditingController(text: account.name);
    final balanceController = TextEditingController(
      text: account.openingBalanceInRupees.toStringAsFixed(2),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Account Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: balanceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Opening Balance (₹)',
                prefixText: '₹ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.isNotEmpty) {
                final balance = double.tryParse(balanceController.text) ?? 0;
                final updated = account.copyWith(
                  name: nameController.text,
                  openingBalance: (balance * 100).toInt(),
                );
                ref.read(accountsControllerProvider.notifier).updateAccount(updated);
                Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(Account account) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: Text(
          'Are you sure you want to delete "${account.name}"? All transactions in this account will also be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              if (account.id != null) {
                ref.read(accountsControllerProvider.notifier).deleteAccount(account.id!);
              }
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  IconData _getAccountIcon(String? iconName) {
    final iconMap = {
      'card': Icons.credit_card,
      'cash': Icons.money,
      'savings': Icons.savings,
      'bank': Icons.account_balance,
      'wallet': Icons.account_balance_wallet,
    };
    return iconMap[iconName?.toLowerCase()] ?? Icons.account_balance_wallet;
  }

  Color _getAccountColor(String? iconName) {
    final colorMap = {
      'card': Colors.purple,
      'cash': Colors.green,
      'savings': Colors.blue,
      'bank': Colors.orange,
      'wallet': Colors.teal,
    };
    return colorMap[iconName?.toLowerCase()] ?? Colors.blue;
  }

  String _getAccountTypeLabel(String? iconName) {
    final labelMap = {
      'card': 'Credit/Debit Card',
      'cash': 'Cash',
      'savings': 'Savings Account',
      'bank': 'Bank Account',
      'wallet': 'Digital Wallet',
    };
    return labelMap[iconName?.toLowerCase()] ?? 'Account';
  }
}