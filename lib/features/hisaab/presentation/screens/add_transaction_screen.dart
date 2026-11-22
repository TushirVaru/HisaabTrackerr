import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/record.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/account.dart';
import '../controllers/records_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/accounts_controller.dart';

/// Calculator-style Add Transaction Screen following MyMoney design
class AddTransactionScreen extends ConsumerStatefulWidget {
  final TransactionRecord? existingRecord;
  final String? initialType;

  const AddTransactionScreen({super.key, this.existingRecord, this.initialType});

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _transactionType = 'expense'; // expense, income, transfer
  int? _selectedCategoryId;
  int? _selectedAccountId;
  int? _transferToAccountId;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  String _displayAmount = '0';
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    int initialIndex = 0;
    if (widget.initialType != null) {
      if (widget.initialType == 'credit' || widget.initialType == 'income') {
        _transactionType = 'income';
        initialIndex = 1;
      } else if (widget.initialType == 'transfer') {
        _transactionType = 'transfer';
        initialIndex = 2;
      } else {
        _transactionType = 'expense';
        initialIndex = 0;
      }
    }
    _tabController = TabController(length: 3, vsync: this, initialIndex: initialIndex);
    _tabController.addListener(_onTabChanged);

    // Load categories and accounts
    Future.microtask(() {
      ref.read(categoriesControllerProvider.notifier).loadCategories();
      ref.read(accountsControllerProvider.notifier).loadAccounts();
    });

    // If editing existing record
    if (widget.existingRecord != null) {
      _displayAmount = widget.existingRecord!.amountInRupees.toStringAsFixed(2);
      _selectedCategoryId = widget.existingRecord!.categoryId;
      _selectedAccountId = widget.existingRecord!.accountId;
      _noteController.text = widget.existingRecord!.note ?? '';
      _transactionType = widget.existingRecord!.isDebit ? 'expense' : 'income';
      _selectedDate = widget.existingRecord!.date;
      _selectedTime = TimeOfDay.fromDateTime(widget.existingRecord!.date);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    setState(() {
      _transactionType = ['expense', 'income', 'transfer'][_tabController.index];
    });
  }

  void _onCalculatorPress(String value) {
    setState(() {
      if (value == 'C') {
        _displayAmount = '0';
        _isEditing = false;
      } else if (value == 'backspace') {
        if (_displayAmount.length > 1) {
          _displayAmount = _displayAmount.substring(0, _displayAmount.length - 1);
        } else {
          _displayAmount = '0';
          _isEditing = false;
        }
      } else if (value == '.') {
        if (!_displayAmount.contains('.')) {
          _displayAmount += '.';
          _isEditing = true;
        }
      } else if (value == 'check') {
        _saveTransaction();
      } else {
        // Number pressed
        if (!_isEditing || _displayAmount == '0') {
          _displayAmount = value;
          _isEditing = true;
        } else {
          // Limit decimal places to 2
          if (_displayAmount.contains('.')) {
            final parts = _displayAmount.split('.');
            if (parts.length == 2 && parts[1].length >= 2) return;
          }
          _displayAmount += value;
        }
      }
    });
  }

  void _saveTransaction() async {
    final amount = double.tryParse(_displayAmount);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    final accountsState = ref.read(accountsControllerProvider);
    final categoriesState = ref.read(categoriesControllerProvider);

    final effectiveAccountId = _selectedAccountId ?? (accountsState.accounts.isNotEmpty ? accountsState.accounts.first.id : null);
    if (effectiveAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account')),
      );
      return;
    }

    final categories = _transactionType == 'income'
        ? categoriesState.incomeCategories
        : categoriesState.expenseCategories;
    final effectiveCategoryId = _selectedCategoryId ?? (categories.isNotEmpty ? categories.first.id : null);

    if (_transactionType != 'transfer' && effectiveCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }

    if (_transactionType == 'transfer' && _transferToAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select transfer destination')),
      );
      return;
    }

    final datetime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final record = TransactionRecord(
      id: widget.existingRecord?.id,
      amount: (amount * 100).toInt(), // Convert to paise
      type: _transactionType == 'income' ? 'credit' : 'debit',
      categoryId: effectiveCategoryId,
      accountId: effectiveAccountId,
      merchant: _transactionType == 'transfer' ? 'Transfer' : (_noteController.text.isNotEmpty ? _noteController.text : 'Manual Entry'),
      note: _noteController.text.isNotEmpty ? _noteController.text : null,
      datetime: datetime.millisecondsSinceEpoch,
      rawSms: 'Manual entry',
      status: 'done',
    );

    if (widget.existingRecord != null) {
      await ref.read(recordsControllerProvider.notifier).updateRecord(record);
    } else {
      await ref.read(recordsControllerProvider.notifier).addRecord(record);
    }
    await ref.read(accountsControllerProvider.notifier).loadAccounts();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_transactionType == 'income' ? 'Income added successfully!' : 'Expense added successfully!'),
          backgroundColor: _transactionType == 'income' ? Colors.green : Colors.red,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesState = ref.watch(categoriesControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingRecord != null ? 'Edit Transaction' : 'Add Transaction'),
        centerTitle: true,
        actions: [
          if (widget.existingRecord != null)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () {
                if (widget.existingRecord!.id != null) {
                  ref
                      .read(recordsControllerProvider.notifier)
                      .deleteRecord(widget.existingRecord!.id!);
                  Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Tab bar for transaction type
            _buildTabBar(),

            // Amount display
            _buildAmountDisplay(),

            // Calculator keypad
            _buildCalculatorKeypad(),

            // Account selector
            _buildAccountSelector(accountsState),

            // Category selector (not for transfers)
            if (_transactionType != 'transfer')
              _buildCategorySelector(categoriesState),

            // Transfer destination (only for transfers)
            if (_transactionType == 'transfer')
              _buildTransferDestination(accountsState),

            // Note input
            _buildNoteInput(),

            // Date/Time selector
            _buildDateTimeSelector(),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(25),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: _transactionType == 'expense'
              ? Colors.red
              : _transactionType == 'income'
                  ? Colors.green
                  : Colors.blue,
          borderRadius: BorderRadius.circular(25),
          boxShadow: _transactionType == 'expense'
              ? [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.5),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        labelColor: Colors.white,
        unselectedLabelColor: Colors.grey,
        tabs: const [
          Tab(text: 'Expense'),
          Tab(text: 'Income'),
          Tab(text: 'Transfer'),
        ],
      ),
    );
  }

  Widget _buildAmountDisplay() {
    final amountColor = _transactionType == 'expense'
        ? Colors.red
        : _transactionType == 'income'
            ? Colors.green
            : Colors.blue;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '₹',
            style: TextStyle(
              fontSize: 32,
              color: amountColor,
              fontWeight: FontWeight.w300,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _displayAmount,
            style: TextStyle(
              fontSize: 48,
              color: amountColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalculatorKeypad() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _buildKeypadRow(['7', '8', '9']),
          _buildKeypadRow(['4', '5', '6']),
          _buildKeypadRow(['1', '2', '3']),
          _buildKeypadRow(['.', '0', 'backspace']),
          _buildKeypadRow(['C', 'check']),
        ],
      ),
    );
  }

  Widget _buildKeypadRow(List<String> keys) {
    return Row(
      children: keys.map((key) => _buildKeypadButton(key)).toList(),
    );
  }

  Widget _buildKeypadButton(String key) {
    final isAction = key == 'C' || key == 'backspace' || key == 'check';
    final isCheck = key == 'check';

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: isCheck
              ? (_transactionType == 'expense'
                  ? Colors.red
                  : _transactionType == 'income'
                      ? Colors.green
                      : Colors.blue)
              : Colors.grey[800],
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => _onCalculatorPress(key),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 60,
              alignment: Alignment.center,
              child: key == 'backspace'
                  ? const Icon(Icons.backspace, color: Colors.white)
                  : key == 'check'
                      ? const Icon(Icons.check, color: Colors.white)
                      : Text(
                          key,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: isAction ? FontWeight.bold : FontWeight.normal,
                            color: Colors.white,
                          ),
                        ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountSelector(AccountsState accountsState) {
    if (accountsState.isLoading) {
      return const ListTile(
        title: Text('Account'),
        trailing: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final selectedAccount = accountsState.accounts.firstWhere(
      (acc) => acc.id == _selectedAccountId,
      orElse: () => accountsState.accounts.isNotEmpty
          ? accountsState.accounts.first
          : Account(name: 'No Account'),
    );

    return ListTile(
      leading: const Icon(Icons.account_balance_wallet),
      title: const Text('Account'),
      subtitle: Text(selectedAccount.name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showAccountPicker(accountsState.accounts, 'Select Account', (id) {
        setState(() => _selectedAccountId = id);
      }),
    );
  }

  Widget _buildCategorySelector(CategoriesState categoriesState) {
    if (categoriesState.isLoading) {
      return const ListTile(
        title: Text('Category'),
        trailing: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final categories = _transactionType == 'expense'
        ? categoriesState.expenseCategories
        : categoriesState.incomeCategories;

    final selectedCategory = categories.firstWhere(
      (cat) => cat.id == _selectedCategoryId,
      orElse: () => categories.isNotEmpty
          ? categories.first
          : Category(name: 'No Category', icon: 'category', color: '#808080', type: _transactionType, sortOrder: 0),
    );

    return ListTile(
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: _parseColor(selectedCategory.color),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          _getCategoryIcon(selectedCategory.icon),
          color: Colors.white,
          size: 20,
        ),
      ),
      title: const Text('Category'),
      subtitle: Text(selectedCategory.name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showCategoryPicker(categories),
    );
  }

  Widget _buildTransferDestination(AccountsState accountsState) {
    final availableAccounts = accountsState.accounts
        .where((acc) => acc.id != _selectedAccountId)
        .toList();

    final selectedAccount = availableAccounts.firstWhere(
      (acc) => acc.id == _transferToAccountId,
      orElse: () => availableAccounts.isNotEmpty
          ? availableAccounts.first
          : Account(name: 'Select Account'),
    );

    return ListTile(
      leading: const Icon(Icons.swap_horiz),
      title: const Text('To Account'),
      subtitle: Text(selectedAccount.name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showAccountPicker(availableAccounts, 'Select Destination', (id) {
        setState(() => _transferToAccountId = id);
      }),
    );
  }

  Widget _buildNoteInput() {
    return ListTile(
      leading: const Icon(Icons.notes),
      title: TextField(
        controller: _noteController,
        decoration: const InputDecoration(
          hintText: 'Note (optional)',
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildDateTimeSelector() {
    return Row(
      children: [
        Expanded(
          child: ListTile(
            leading: const Icon(Icons.calendar_today),
            title: Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
            onTap: _selectDate,
          ),
        ),
        Expanded(
          child: ListTile(
            leading: const Icon(Icons.access_time),
            title: Text(_selectedTime.format(context)),
            onTap: _selectTime,
          ),
        ),
      ],
    );
  }

  void _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  void _showAccountPicker(List<Account> accounts, String title, Function(int) onSelect) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              itemCount: accounts.length,
              itemBuilder: (context, index) {
                final account = accounts[index];
                final balance = ref.read(accountsControllerProvider).balances[account.id];

                return ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _getAccountIcon(account.icon),
                      color: Colors.blue,
                    ),
                  ),
                  title: Text(account.name),
                  subtitle: balance != null
                      ? Text('₹${(balance / 100.0).toStringAsFixed(2)}')
                      : null,
                  trailing: account.id == _selectedAccountId
                      ? const Icon(Icons.check, color: Colors.blue)
                      : null,
                  onTap: () {
                    onSelect(account.id!);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryPicker(List<Category> categories) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.3,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select ${_transactionType == 'expense' ? 'Expense' : 'Income'} Category',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: GridView.builder(
                  controller: scrollController,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 1,
                  ),
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    final isSelected = category.id == _selectedCategoryId;

                    return InkWell(
                      onTap: () {
                        setState(() => _selectedCategoryId = category.id);
                        Navigator.pop(context);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _parseColor(category.color),
                              borderRadius: BorderRadius.circular(12),
                              border: isSelected
                                  ? Border.all(color: Colors.white, width: 2)
                                  : null,
                            ),
                            child: Icon(
                              _getCategoryIcon(category.icon),
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            category.name,
                            style: const TextStyle(fontSize: 11),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _parseColor(String hexColor) {
    try {
      hexColor = hexColor.toUpperCase().replaceAll('#', '');
      if (hexColor.length == 6) {
        hexColor = 'FF$hexColor';
      }
      return Color(int.parse(hexColor, radix: 16));
    } catch (e) {
      return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String iconName) {
    final iconMap = {
      'food': Icons.restaurant,
      'transport': Icons.directions_car,
      'shopping': Icons.shopping_bag,
      'bills': Icons.receipt,
      'entertainment': Icons.movie,
      'health': Icons.local_hospital,
      'education': Icons.school,
      'salary': Icons.work,
      'investment': Icons.trending_up,
      'gift': Icons.card_giftcard,
      'other': Icons.more_horiz,
      'category': Icons.category,
    };
    return iconMap[iconName.toLowerCase()] ?? Icons.category;
  }

  IconData _getAccountIcon(String? iconName) {
    if (iconName == null) return Icons.account_balance_wallet;
    final iconMap = {
      'card': Icons.credit_card,
      'cash': Icons.money,
      'savings': Icons.savings,
      'bank': Icons.account_balance,
      'wallet': Icons.account_balance_wallet,
    };
    return iconMap[iconName.toLowerCase()] ?? Icons.account_balance_wallet;
  }
}
