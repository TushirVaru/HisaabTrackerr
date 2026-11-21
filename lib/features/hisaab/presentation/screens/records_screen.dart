import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/record.dart';
import '../controllers/records_controller.dart';

/// Main Records screen following MyMoney style
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  DateTime _selectedMonth = DateTime.now();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(recordsControllerProvider.notifier).loadRecords();
    });
  }

  @override
  Widget build(BuildContext context) {
    final recordsState = ref.watch(recordsControllerProvider);

    return Scaffold(
      appBar: _buildAppBar(),
      body: _buildBody(recordsState),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MyMoney',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Text(
            _formatMonthYear(_selectedMonth),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.calendar_today),
          onPressed: _showMonthPicker,
        ),
        IconButton(
          icon: const Icon(Icons.search),
          onPressed: () {},
        ),
      ],
    );
  }

  Widget _buildBody(RecordsState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.records.isEmpty) {
      return _buildEmptyState();
    }

    // Calculate monthly summary
    final monthlySummary = _calculateMonthlySummary(state.records);

    return Column(
      children: [
        // Monthly summary card
        _buildMonthlySummaryCard(monthlySummary),

        // Records list
        Expanded(
          child: _buildRecordsList(state.records),
        ),
      ],
    );
  }

  Widget _buildMonthlySummaryCard(Map<String, double> summary) {
    final income = summary['income'] ?? 0;
    final expense = summary['expense'] ?? 0;
    final balance = income - expense;

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Balance row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '₹${balance.abs().toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: balance >= 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              balance >= 0 ? 'Total Income' : 'Total Expense',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 16),

            // Income/Expense row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem('Income', income, Colors.green),
                _buildSummaryItem('Expense', expense, Colors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, double amount, Color color) {
    return Column(
      children: [
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildRecordsList(List<TransactionRecord> records) {
    // Group records by date
    final groupedRecords = <String, List<TransactionRecord>>{};
    for (final record in records) {
      final dateKey = DateFormat('yyyy-MM-dd').format(record.date);
      groupedRecords.putIfAbsent(dateKey, () => []).add(record);
    }

    return ListView.builder(
      itemCount: groupedRecords.length,
      itemBuilder: (context, index) {
        final dateKey = groupedRecords.keys.elementAt(index);
        final dayRecords = groupedRecords[dateKey]!;
        final date = DateTime.parse(dateKey);
        final dayTotal = _calculateDayTotal(dayRecords);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date header with total
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDateHeader(date),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '₹${dayTotal.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: dayTotal >= 0 ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Records for the day
            ...dayRecords.map((record) => _buildRecordCard(record)),
          ],
        );
      },
    );
  }

  Widget _buildRecordCard(TransactionRecord record) {
    final isDebit = record.isDebit;
    final amount = record.amountInRupees;
    final amountColor = isDebit ? Colors.red : Colors.green;
    final amountPrefix = isDebit ? '-' : '+';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: amountColor.withOpacity(0.1),
          child: Icon(
            isDebit ? Icons.arrow_upward : Icons.arrow_downward,
            color: amountColor,
          ),
        ),
        title: Text(
          record.merchant ?? 'Transaction',
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: record.note != null && record.note!.isNotEmpty
            ? Text(record.note!)
            : Text(DateFormat('hh:mm a').format(record.date)),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$amountPrefix₹${amount.toStringAsFixed(2)}',
              style: TextStyle(
                color: amountColor,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            if (record.categoryId != null)
              const Text(
                'Category',
                style: TextStyle(fontSize: 10, color: Colors.grey),
              ),
          ],
        ),
        onTap: () => _showRecordDetails(record),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          const Text(
            'No transactions yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _showAddTransactionSheet(BuildContext context) {
    // This will be replaced with the calculator-style dialog
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const AddTransactionSheet(),
    );
  }

  void _showMonthPicker() {
    showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDatePickerMode: DatePickerMode.year,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.blue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    ).then((pickedDate) {
      if (pickedDate != null) {
        setState(() {
          _selectedMonth = pickedDate;
        });
        // Reload records for selected month
        // TODO: Implement month filtering
      }
    });
  }

  void _showRecordDetails(TransactionRecord record) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(record.merchant ?? 'Transaction Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Amount', '₹${record.amountInRupees.toStringAsFixed(2)}'),
            _detailRow('Type', record.type.toUpperCase()),
            _detailRow('Date', DateFormat('dd MMM yyyy, hh:mm a').format(record.date)),
            if (record.note != null) _detailRow('Note', record.note!),
            if (record.accountId != null) _detailRow('Account', 'Account ID: ${record.accountId}'),
            if (record.categoryId != null) _detailRow('Category', 'Category ID: ${record.categoryId}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Edit'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Delete'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatMonthYear(DateTime date) {
    return DateFormat('MMMM yyyy').format(date);
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final recordDate = DateTime(date.year, date.month, date.day);

    if (recordDate == today) {
      return 'Today';
    } else if (recordDate == yesterday) {
      return 'Yesterday';
    } else {
      return DateFormat('EEEE, d MMM').format(date);
    }
  }

  Map<String, double> _calculateMonthlySummary(List<TransactionRecord> records) {
    double income = 0;
    double expense = 0;

    for (final record in records) {
      final amount = record.amountInRupees;
      if (record.isCredit) {
        income += amount;
      } else {
        expense += amount;
      }
    }

    return {
      'income': income,
      'expense': expense,
      'balance': income - expense,
    };
  }

  double _calculateDayTotal(List<TransactionRecord> records) {
    double total = 0;
    for (final record in records) {
      if (record.isCredit) {
        total += record.amountInRupees;
      } else {
        total -= record.amountInRupees;
      }
    }
    return total;
  }
}

/// Add Transaction Bottom Sheet
class AddTransactionSheet extends StatelessWidget {
  const AddTransactionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Add Transaction',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // TODO: Replace with calculator-style input
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // TODO: Show calculator-style dialog
            },
            child: const Text('Use Calculator Input'),
          ),
        ],
      ),
    );
  }
}