import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/supabase/supabase_client.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/utils/money.dart';
import 'package:unified_app/core/widgets/app_button.dart';
import 'package:unified_app/core/widgets/app_text_field.dart';
import 'package:unified_app/core/widgets/empty_state.dart';
import 'package:unified_app/core/widgets/error_view.dart';
import 'package:unified_app/core/widgets/loading_view.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/shell/presentation/module_tab_bar.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import 'package:unified_app/features/split/domain/split_logic.dart';
import '../controllers/split_controller.dart';
import 'add_expense_screen.dart';
import 'settle_up_screen.dart';
import '../widgets/group_chat_tab.dart';
import '../widgets/split_dialogs.dart';

/// Group detail workspace with Expenses, Balances, Totals, Members, and Chat tabs.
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
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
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
    final p = context.palette;
    final nameController = TextEditingController();
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: const Text('Invite Member by Email'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: nameController,
              label: 'Name (Optional)',
              hint: 'e.g. Alex',
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: emailController,
              label: 'Email Address',
              hint: 'e.g. alex@example.com',
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final email = emailController.text.trim();
              if (email.isEmpty || !email.contains('@')) return;
              Navigator.pop(ctx);

              final groups = ref.read(splitGroupsProvider).value ?? [];
              final currentGroup = groups.firstWhere(
                (g) => g.id == widget.groupId,
                orElse: () => SplitGroup(
                  id: widget.groupId,
                  name: widget.groupName,
                  inviteCode: widget.groupId.length >= 8
                      ? widget.groupId.substring(0, 8).toUpperCase()
                      : widget.groupId.toUpperCase(),
                  createdAt: DateTime.now(),
                ),
              );

              final ok = await ref.read(splitControllerProvider.notifier).sendGroupInviteEmail(
                    email: email,
                    groupId: currentGroup.id,
                    groupName: currentGroup.name,
                    inviteCode: currentGroup.inviteCode,
                    friendName: name.isNotEmpty ? name : null,
                  );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Invitation email sent to $email! They will be added once they accept.'
                        : (ref.read(splitControllerProvider).error ?? 'Could not send invite'),
                  ),
                ),
              );
            },
            child: const Text('Send Invite'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final authState = ref.watch(authControllerProvider);
    final expensesAsync = ref.watch(splitExpensesProvider(widget.groupId));
    final balancesAsync = ref.watch(splitGroupBalancesProvider(widget.groupId));
    final membersAsync = ref.watch(splitGroupMembersProvider(widget.groupId));

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.textPrimary,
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
      ),
      floatingActionButton: _tabController.index == 4
          ? null
          : FloatingActionButton.extended(
              backgroundColor: p.accent,
              foregroundColor: p.bg,
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AddExpenseScreen(groupId: widget.groupId)),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: ModuleTabBar(
          tabs: const [
            ModuleTabItem(icon: Icons.receipt_long_outlined, label: 'Expenses'),
            ModuleTabItem(icon: Icons.balance_outlined, label: 'Balances'),
            ModuleTabItem(icon: Icons.pie_chart_outline_rounded, label: 'Totals'),
            ModuleTabItem(icon: Icons.group_outlined, label: 'Members'),
            ModuleTabItem(icon: Icons.forum_outlined, label: 'Chat'),
          ],
          currentIndex: _tabController.index,
          onTabSelected: (index) => _tabController.animateTo(index),
          accentColor: p.accent,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. EXPENSES TAB
          expensesAsync.when(
            data: (expenses) => _buildExpensesTab(expenses, balancesAsync),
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

          // 5. CHAT ROOM TAB
          GroupChatTab(
            groupId: widget.groupId,
            members: membersAsync.value ?? const [],
          ),
        ],
      ),
    );
  }

  Widget _buildExpensesTab(
    List<SplitExpense> expenses,
    AsyncValue<List<SplitGroupBalance>> balancesAsync,
  ) {
    final p = context.palette;

    return Column(
      children: [
        // Upper Half: Who Owes Whom Dashboard (List Format)
        Expanded(
          flex: 1,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'WHO OWES WHOM',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(Icons.payments_outlined, size: 15, color: p.accent),
                          label: Text(
                            'Settle Up',
                            style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => SettleUpScreen(groupId: widget.groupId)),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  Expanded(
                    child: balancesAsync.when(
                      data: (balances) {
                        final netMap = <String, int>{
                          for (final b in balances) b.displayName: b.net,
                        };
                        final transfers = SplitLogic.simplifyDebts(netMap);
                        if (transfers.isEmpty) {
                          return Center(
                            child: Text(
                              'All settled up! No one owes anything.',
                              style: TextStyle(color: p.textMuted, fontSize: 13),
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          itemCount: transfers.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: p.border),
                          itemBuilder: (context, index) {
                            final t = transfers[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundColor: p.surfaceElevated,
                                    child: Text(
                                      t.fromMember.isNotEmpty ? t.fromMember[0].toUpperCase() : '?',
                                      style: TextStyle(
                                        color: p.expense,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: RichText(
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      text: TextSpan(
                                        style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                                        children: [
                                          TextSpan(
                                            text: t.fromMember,
                                            style: const TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                          TextSpan(
                                            text: ' owes ',
                                            style: TextStyle(color: p.textSecondary),
                                          ),
                                          TextSpan(
                                            text: t.toMember,
                                            style: const TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    Money.format(t.amount),
                                    style: TextStyle(
                                      color: p.accent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                      loading: () => Center(
                        child: CircularProgressIndicator(color: p.accent, strokeWidth: 2),
                      ),
                      error: (err, _) => Center(
                        child: Text(err.toString(), style: TextStyle(color: p.expense, fontSize: 12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Lower Half: Expenses List
        Expanded(
          flex: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  'EXPENSES (${expenses.length})',
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Expanded(
                child: expenses.isEmpty
                    ? const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No expenses yet',
                        message: 'Tap "Add Expense" below to add dinner, groceries, or travel tickets.',
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(splitExpensesProvider(widget.groupId));
                          ref.invalidate(splitGroupBalancesProvider(widget.groupId));
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: expenses.length,
                          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) => _buildExpenseCard(expenses[index]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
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

  Future<void> _confirmRemoveMember(SplitGroupMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Remove Member', style: TextStyle(color: AppColors.text)),
        content: Text(
          'Remove ${member.name} from "${widget.groupName}"?',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref.read(splitControllerProvider.notifier).removeGroupMember(
          groupId: widget.groupId,
          memberId: member.id,
          memberName: member.name,
        );
    if (!mounted) return;
    final actionState = ref.read(splitControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (actionState.successMessage ?? '${member.name} removed')
              : (actionState.error ?? 'Failed to remove member'),
        ),
      ),
    );
  }

  Widget _buildMembersTab(List<SplitGroupMember> members) {
    final groups = ref.watch(splitGroupsProvider).value ?? [];
    final currentGroup = groups.where((g) => g.id == widget.groupId).firstOrNull;
    final currentUserId = ref.watch(supabaseClientProvider)?.auth.currentUser?.id;
    final isCreator =
        currentGroup?.createdBy != null && currentGroup!.createdBy == currentUserId;

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: members.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final m = members[index];
        final canRemove = isCreator && m.userId != currentUserId;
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
              Expanded(
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primary.withOpacity(0.15),
                      child: Text(m.name[0].toUpperCase(), style: const TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.text, fontSize: 15), overflow: TextOverflow.ellipsis),
                          Text(
                            m.isPlaceholder
                                ? (m.invitedEmail != null ? 'Invited: ${m.invitedEmail}' : 'Placeholder Member')
                                : '@${m.username ?? 'user'}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                  if (canRemove)
                    IconButton(
                      tooltip: 'Remove member',
                      icon: const Icon(Icons.person_remove_outlined, size: 19, color: AppColors.error),
                      onPressed: () => _confirmRemoveMember(m),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
