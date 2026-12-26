import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/record.dart';
import '../controllers/records_controller.dart';
import '../controllers/categories_controller.dart';
import '../controllers/accounts_controller.dart';
import '../widgets/hisaab_icon_helper.dart';

/// Screen for creating or editing an expense, income, or transfer record.
/// Form screen for manually recording or editing a Hisaab transaction.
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
      }
    }
    _tabController = TabController(length: 3, vsync: this, initialIndex: initialIndex);
    _tabController.addListener(_onTabChanged);

    Future.microtask(() {
      ref.read(categoriesControllerProvider.notifier).loadCategories();
      ref.read(accountsControllerProvider.notifier).loadAccounts();
    });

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
    _noteController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    setState(() {
      _transactionType = ['expense', 'income', 'transfer'][_tabController.index];
      _selectedCategoryId = null;
    });
  }

  void _onKeyPress(String value) {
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
      } else {
        if (!_isEditing || _displayAmount == '0') {
          _displayAmount = value;
          _isEditing = true;
        } else {
          if (_displayAmount.contains('.')) {
            final parts = _displayAmount.split('.');
            if (parts.length == 2 && parts[1].length >= 2) return;
          }
          if (_displayAmount.length >= 10) return;
          _displayAmount += value;
        }
      }
    });
  }

  Future<void> _saveTransaction() async {
    final amount = double.tryParse(_displayAmount);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    final accountsState = ref.read(accountsControllerProvider);
    final categoriesState = ref.read(categoriesControllerProvider);

    final effectiveAccountId =
        _selectedAccountId ?? (accountsState.accounts.isNotEmpty ? accountsState.accounts.first.id : null);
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

    if (_transactionType == 'transfer') {
      if (_transferToAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a destination account')),
        );
        return;
      }
      if (_transferToAccountId == effectiveAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Source and destination accounts must differ')),
        );
        return;
      }
    }

    final datetime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final paise = (amount * 100).toInt();

    if (_transactionType == 'transfer') {
      final fromName = accountsState.accounts.firstWhere((a) => a.id == effectiveAccountId).name;
      final toName = accountsState.accounts.firstWhere((a) => a.id == _transferToAccountId).name;
      final noteText = _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null;

      await ref.read(recordsControllerProvider.notifier).addRecord(
            TransactionRecord(
              amount: paise,
              type: 'debit',
              accountId: effectiveAccountId,
              merchant: 'Transfer to $toName',
              note: noteText,
              datetime: datetime.millisecondsSinceEpoch,
              rawSms: 'Manual transfer',
              status: 'done',
            ),
          );
      await ref.read(recordsControllerProvider.notifier).addRecord(
            TransactionRecord(
              amount: paise,
              type: 'credit',
              accountId: _transferToAccountId,
              merchant: 'Transfer from $fromName',
              note: noteText,
              datetime: datetime.millisecondsSinceEpoch,
              rawSms: 'Manual transfer',
              status: 'done',
            ),
          );
    } else {
      final record = TransactionRecord(
        id: widget.existingRecord?.id,
        amount: paise,
        type: _transactionType == 'income' ? 'credit' : 'debit',
        categoryId: effectiveCategoryId,
        accountId: effectiveAccountId,
        merchant: _noteController.text.trim().isNotEmpty
            ? _noteController.text.trim()
            : (_transactionType == 'income' ? 'Income' : 'Expense'),
        note: _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
        datetime: datetime.millisecondsSinceEpoch,
        rawSms: 'Manual entry',
        status: 'done',
      );

      if (widget.existingRecord != null) {
        await ref.read(recordsControllerProvider.notifier).updateRecord(record);
      } else {
        await ref.read(recordsControllerProvider.notifier).addRecord(record);
      }
    }

    await ref.read(accountsControllerProvider.notifier).loadAccounts();

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final categoriesState = ref.watch(categoriesControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);

    final Color activeColor = _transactionType == 'income'
        ? p.income
        : _transactionType == 'transfer'
            ? p.accent
            : p.expense;

    final accounts = accountsState.accounts;
    final effectiveAccountId = _selectedAccountId ?? (accounts.isNotEmpty ? accounts.first.id : null);
    final categories = _transactionType == 'income'
        ? categoriesState.incomeCategories
        : categoriesState.expenseCategories;
    final effectiveCategoryId = _selectedCategoryId ?? (categories.isNotEmpty ? categories.first.id : null);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: p.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.existingRecord != null ? 'Edit transaction' : 'New transaction',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          if (widget.existingRecord != null)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: p.expense),
              onPressed: () {
                if (widget.existingRecord!.id != null) {
                  ref.read(recordsControllerProvider.notifier).deleteRecord(widget.existingRecord!.id!);
                  Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Minimal segmented switcher
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.border),
                  ),
                  labelColor: p.textPrimary,
                  unselectedLabelColor: p.textMuted,
                  labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                  tabs: const [
                    Tab(text: 'Expense', height: 34),
                    Tab(text: 'Income', height: 34),
                    Tab(text: 'Transfer', height: 34),
                  ],
                ),
              ),
            ),

            // Expressive open-canvas amount display
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    Text(
                      _transactionType == 'income'
                          ? 'Amount received'
                          : _transactionType == 'transfer'
                              ? 'Transfer amount'
                              : 'Amount spent',
                      style: GoogleFonts.inter(fontSize: 12, color: p.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '₹',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: activeColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _displayAmount,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 48,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                              letterSpacing: -1.5,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Grouped metadata sheet
                    Container(
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          // Account selector
                          _MetaRow(
                            icon: Icons.account_balance_outlined,
                            label: _transactionType == 'transfer' ? 'From account' : 'Account',
                            value: accounts.isEmpty
                                ? 'No accounts'
                                : accounts.firstWhere(
                                    (a) => a.id == effectiveAccountId,
                                    orElse: () => accounts.first,
                                  ).name,
                            onTap: () => _pickAccount(p, accounts, isDestination: false),
                          ),
                          Divider(height: 1, indent: 48, endIndent: 16, color: p.border),
                          if (_transactionType == 'transfer')
                            _MetaRow(
                              icon: Icons.swap_horiz_rounded,
                              label: 'To account',
                              value: _transferToAccountId == null
                                  ? 'Select destination'
                                  : accounts.firstWhere(
                                      (a) => a.id == _transferToAccountId,
                                      orElse: () => accounts.first,
                                    ).name,
                              onTap: () => _pickAccount(p, accounts, isDestination: true),
                            )
                          else
                            _MetaRow(
                              icon: Icons.category_outlined,
                              label: 'Category',
                              value: categories.isEmpty
                                  ? 'No categories'
                                  : categories.firstWhere(
                                      (c) => c.id == effectiveCategoryId,
                                      orElse: () => categories.first,
                                    ).name,
                              onTap: () => _pickCategory(p, categories),
                            ),
                          Divider(height: 1, indent: 48, endIndent: 16, color: p.border),
                          _MetaRow(
                            icon: Icons.calendar_today_outlined,
                            label: 'Date & time',
                            value: '${DateFormat('d MMM').format(_selectedDate)} · ${_selectedTime.format(context)}',
                            onTap: _pickDateTime,
                          ),
                          Divider(height: 1, indent: 48, endIndent: 16, color: p.border),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            child: Row(
                              children: [
                                Icon(Icons.notes_rounded, size: 18, color: p.textSecondary),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextField(
                                    controller: _noteController,
                                    style: GoogleFonts.inter(fontSize: 14, color: p.textPrimary),
                                    decoration: InputDecoration(
                                      hintText: 'Add a note or merchant...',
                                      hintStyle: GoogleFonts.inter(fontSize: 14, color: p.textMuted),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Minimalist keypad + primary Save button
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildKeypadRow(p, ['1', '2', '3']),
                  _buildKeypadRow(p, ['4', '5', '6']),
                  _buildKeypadRow(p, ['7', '8', '9']),
                  _buildKeypadRow(p, ['.', '0', 'backspace']),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _saveTransaction,
                      child: Text(
                        widget.existingRecord != null ? 'Update transaction' : 'Save ${_transactionType}',
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypadRow(AppPalette p, List<String> keys) {
    return Row(
      children: keys.map((k) {
        return Expanded(
          child: InkWell(
            onTap: () => _onKeyPress(k),
            onLongPress: k == 'backspace' ? () => _onKeyPress('C') : null,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 46,
              child: Center(
                child: k == 'backspace'
                    ? Icon(Icons.backspace_outlined, size: 20, color: p.textSecondary)
                    : Text(
                        k,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  void _pickAccount(AppPalette p, List accounts, {required bool isDestination}) {
    if (accounts.isEmpty) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              isDestination ? 'Select destination account' : 'Select account',
              style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
            ),
            const SizedBox(height: 10),
            for (final acc in accounts)
              ListTile(
                leading: BankAccountAvatar(
                  accountName: acc.name,
                  iconType: acc.icon,
                  size: 36,
                ),
                title: Text(acc.name, style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500)),
                subtitle: Text(
                  HisaabIconHelper.accountTypeLabel(acc.icon),
                  style: GoogleFonts.inter(color: p.textMuted, fontSize: 11),
                ),
                trailing: (isDestination ? _transferToAccountId : _selectedAccountId) == acc.id
                    ? Icon(Icons.check_rounded, color: p.accent)
                    : null,
                onTap: () {
                  setState(() {
                    if (isDestination) {
                      _transferToAccountId = acc.id;
                    } else {
                      _selectedAccountId = acc.id;
                    }
                  });
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickCategory(AppPalette p, List categories) {
    if (categories.isEmpty) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Select category',
              style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
            ),
            const SizedBox(height: 10),
            for (final cat in categories)
              Builder(builder: (context) {
                final catColor = HisaabIconHelper.parseColor(cat.color, p.accent);
                return ListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      HisaabIconHelper.categoryIcon(cat.icon, fallbackName: cat.name),
                      size: 18,
                      color: catColor,
                    ),
                  ),
                  title: Text(cat.name, style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w500)),
                  trailing: _selectedCategoryId == cat.id ? Icon(Icons.check_rounded, color: p.accent) : null,
                  onTap: () {
                    setState(() => _selectedCategoryId = cat.id);
                    Navigator.pop(ctx);
                  },
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: _selectedTime);
    setState(() {
      _selectedDate = date;
      if (time != null) _selectedTime = time;
    });
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 18, color: p.textSecondary),
            const SizedBox(width: 14),
            Text(label, style: GoogleFonts.inter(fontSize: 13, color: p.textSecondary)),
            const Spacer(),
            Text(
              value,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: p.textPrimary),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}
