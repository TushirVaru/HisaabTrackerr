import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import 'package:unified_app/features/split/domain/split_logic.dart';
import '../controllers/split_controller.dart';
import 'add_expense_screen.dart';
import 'settle_up_screen.dart';
import '../widgets/split_dialogs.dart';

class GroupDetailScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String groupName;

  const GroupDetailScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  ConsumerState<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends ConsumerState<GroupDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showInviteModal() {
    final groups = ref.read(splitGroupsProvider).value ?? [];
    final currentGroup = groups.firstWhere(
      (g) => g.id == widget.groupId,
      orElse: () => SplitGroup(
        id: widget.groupId,
        name: widget.groupName,
        createdAt: DateTime.now(),
      ),
    );
    showGroupInviteModal(context, ref, currentGroup);
  }

  void _showAddMemberModal() {
    final nameController = TextEditingController();
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Member or Invite'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: nameController,
              label: 'Name or Placeholder',
              hint: 'e.g. Alex',
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: emailController,
              label: 'Email (Optional)',
              hint: 'e.g. alex@example.com',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              final email = emailController.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              ref.read(splitControllerProvider.notifier).addMember(
                    groupId: widget.groupId,
                    placeholderName: name,
                    email: email.isNotEmpty ? email : null,
                  );
            },
            child: const Text('Add Member'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final expensesAsync = ref.watch(splitExpensesProvider(widget.groupId));
    final balancesAsync = ref.watch(splitGroupBalancesProvider(widget.groupId));
    final membersAsync = ref.watch(splitGroupMembersProvider(widget.groupId));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(widget.groupName),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Invite Link & Code',
            onPressed: _showInviteModal,
          ),
          IconButton(
            icon: const Icon(Icons.person_add_outlined),
            tooltip: 'Add Member',
            onPressed: _showAddMemberModal,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primaryLight,
          unselectedLabelColor: AppColors.textMuted,
          tabs: const [
            Tab(text: 'Expenses'),
            Tab(text: 'Balances'),
            Tab(text: 'Totals'),
            Tab(text: 'Members'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddExpenseScreen(groupId: widget.groupId)),
          );
        },
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. EXPENSES TAB
          expensesAsync.when(
            data: (expenses) => _buildExpensesTab(expenses),
            loading: () => const LoadingView(message: 'Loading expenses...'),
            error: (err, _) => ErrorView(message: err.toString()),
          ),

          // 2. BALANCES & SIMPLIFIED DEBTS TAB
          balancesAsync.when(
            data: (balances) => _buildBalancesTab(balances),
            loading: () => const LoadingView(message: 'Loading balances...'),
            error: (err, _) => ErrorView(message: err.toString()),
          ),

          // 3. TOTALS & REPORTS TAB
          expensesAsync.when(
            data: (expenses) => _buildTotalsTab(expenses, authState.userId),
            loading: () => const LoadingView(),
            error: (err, _) => ErrorView(message: err.toString()),
          ),

          // 4. MEMBERS TAB
          membersAsync.when(
            data: (members) => _buildMembersTab(members),
            loading: () => const LoadingView(),
            error: (err, _) => ErrorView(message: err.toString()),
          ),
        ],
      ),
    );
  }

  Widget _buildExpensesTab(List<SplitExpense> expenses) {
    if (expenses.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No expenses yet',
        message: 'Tap "Add Expense" below to add dinner, groceries, or travel tickets.',
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(splitExpensesProvider(widget.groupId)),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: expenses.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final exp = expenses[index];
          return _buildExpenseCard(exp);
        },
      ),
    );
  }

  Widget _buildExpenseCard(SplitExpense exp) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                exp.description,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.text),
              ),
              Text(
                Money.format(exp.total, currency: exp.currency),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Paid by ${exp.payers.map((p) => p.name).join(', ')} • Split ${exp.splitType}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              Text(
                DateFormat.MMMd().format(exp.expenseDate),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
              label: const Text('Delete', style: TextStyle(color: AppColors.error, fontSize: 12)),
              onPressed: () {
                ref.read(splitControllerProvider.notifier).toggleDeleteExpense(
                      groupId: widget.groupId,
                      expenseId: exp.id,
                    );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalancesTab(List<SplitGroupBalance> balances) {
    // Compute simplified debts (Part 7.4)
    final netMap = <String, int>{for (final b in balances) b.displayName: b.net};
    final simplified = SplitLogic.simplifyDebts(netMap);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Settle Up Header action
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('NET BALANCES', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
              icon: const Icon(Icons.payment, size: 16),
              label: const Text('Settle Up'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SettleUpScreen(groupId: widget.groupId)),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Per-member nets
        ...balances.map((b) {
          final isPositive = b.net > 0;
          final isZero = b.net == 0;
          final color = isPositive ? AppColors.splitYouAreOwed : (isZero ? AppColors.textMuted : AppColors.splitYouOwe);

          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(b.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.text)),
                Text(
                  isZero ? 'Settled up' : (isPositive ? 'gets back ${Money.format(b.net)}' : 'owes ${Money.format(b.net.abs())}'),
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: AppSpacing.lg),

        // Simplified Debts View (Part 7.4)
        const Text('SIMPLIFIED DEBT TRANSFERS (MINIMAL PAYMENTS)', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: AppSpacing.sm),

        if (simplified.isEmpty)
          const Text('All members are fully settled up! No transfers needed.', style: TextStyle(color: AppColors.textMuted, fontSize: 13))
        else
          ...simplified.map((t) {
            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${t.fromMember} pays ${t.toMember}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.text)),
                  Text(Money.format(t.amount), style: const TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 15)),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildTotalsTab(List<SplitExpense> expenses, String? myUserId) {
    final totalSpent = expenses.fold<int>(0, (sum, e) => sum + e.total);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TOTAL GROUP SPENDING', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpacing.xs),
              Text(Money.format(totalSpent), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.text)),
              const SizedBox(height: AppSpacing.xs),
              Text('${expenses.length} total expenses recorded', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMembersTab(List<SplitGroupMember> members) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: members.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final m = members[index];
        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primary.withOpacity(0.15),
                    child: Text(m.name[0].toUpperCase(), style: const TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.text, fontSize: 15)),
                      Text(
                        m.isPlaceholder
                            ? (m.invitedEmail != null ? 'Invited: ${m.invitedEmail}' : 'Placeholder Member')
                            : '@${m.username ?? 'user'}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              if (m.isPlaceholder)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.partySpecial.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    m.invitedEmail != null ? 'Invited' : 'Placeholder',
                    style: const TextStyle(color: AppColors.partySpecial, fontSize: 11),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
