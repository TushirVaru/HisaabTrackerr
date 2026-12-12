import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/app_logger.dart';
import '../../domain/entities/account.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/sqlite_account_repository.dart';

/// Riverpod provider supplying the active [AccountRepository].
final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return SqliteAccountRepository();
});

/// State for accounts
class AccountsState {
  final List<Account> accounts;
  final Map<int, int> balances; // accountId -> balance in paise
  final bool isLoading;
  final String? error;

  const AccountsState({
    this.accounts = const [],
    this.balances = const {},
    this.isLoading = false,
    this.error,
  });

  AccountsState copyWith({
    List<Account>? accounts,
    Map<int, int>? balances,
    bool? isLoading,
    String? error,
  }) {
    return AccountsState(
      accounts: accounts ?? this.accounts,
      balances: balances ?? this.balances,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// Accounts controller using Riverpod
class AccountsController extends Notifier<AccountsState> {
  @override
  AccountsState build() {
    Future.microtask(() => loadAccounts());
    return const AccountsState(isLoading: true);
  }

  Future<void> loadAccounts() async {
    state = state.copyWith(isLoading: true);
    try {
      final repo = ref.read(accountRepositoryProvider);
      final accounts = await repo.getAccounts();
      final balances = await repo.getAccountBalances();
      state = state.copyWith(
        accounts: accounts,
        balances: balances,
        isLoading: false,
      );
    } catch (e) {
      AppLogger.instance.logError('AccountsController.loadAccounts', e);
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> addAccount(Account account) async {
    try {
      final repo = ref.read(accountRepositoryProvider);
      await repo.createAccount(account);
      await loadAccounts();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> createAccount({
    required String name,
    String? icon,
    int openingBalance = 0,
    String? senderIds,
  }) async {
    final account = Account(
      name: name,
      icon: icon,
      openingBalance: openingBalance,
      senderIds: senderIds,
    );
    await addAccount(account);
  }

  Future<void> updateAccount(Account account) async {
    try {
      final repo = ref.read(accountRepositoryProvider);
      await repo.updateAccount(account);
      await loadAccounts();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> deleteAccount(int accountId) async {
    try {
      final repo = ref.read(accountRepositoryProvider);
      await repo.deleteAccount(accountId);
      await loadAccounts();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

/// Provider for AccountsController
final accountsControllerProvider =
    NotifierProvider<AccountsController, AccountsState>(AccountsController.new);