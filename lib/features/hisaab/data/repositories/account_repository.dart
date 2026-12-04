import '../../domain/entities/account.dart';

/// Abstract repository contract for Hisaab account CRUD and balance queries.
abstract class AccountRepository {
  Future<List<Account>> getAccounts();
  Future<Account> createAccount(Account account);
  Future<Account> updateAccount(Account account);
  Future<void> deleteAccount(int accountId);
  Future<Map<int, int>> getAccountBalances(); // accountId -> balance in paise
}