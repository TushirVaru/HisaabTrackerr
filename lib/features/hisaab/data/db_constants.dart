/// SQLite schema table and column constants for the local Hisaab database.
class DbConstants {
  static const String databaseName = 'hisaab_tracker.db';
  static const int databaseVersion = 1;

  // Accounts
  static const String tableAccounts = 'accounts';
  static const String colAccountId = 'id';
  static const String colAccountName = 'name';
  static const String colAccountSenderIds = 'sender_ids';
  static const String colAccountIcon = 'icon';
  static const String colAccountOpeningBalance = 'opening_balance';

  // Categories
  static const String tableCategories = 'categories';
  static const String colCategoryId = 'id';
  static const String colCategoryName = 'name';
  static const String colCategoryIcon = 'icon';
  static const String colCategoryColor = 'color';
  static const String colCategoryType = 'type';
  static const String colCategorySortOrder = 'sort_order';
  static const String colCategoryIsHidden = 'is_hidden';

  // Records
  static const String tableRecords = 'records';
  static const String colRecordId = 'id';
  static const String colRecordAmount = 'amount';
  static const String colRecordType = 'type';
  static const String colRecordCategoryId = 'category_id';
  static const String colRecordAccountId = 'account_id';
  static const String colRecordMerchant = 'merchant';
  static const String colRecordNote = 'note';
  static const String colRecordDatetime = 'datetime';
  static const String colRecordRawSms = 'raw_sms';
  static const String colRecordStatus = 'status';
  static const String colRecordParseConfidence = 'parse_confidence';

  // Merchant Category Map
  static const String tableMerchantMap = 'merchant_category_map';
  static const String colMapMerchantKey = 'merchant_key';
  static const String colMapCategoryId = 'category_id';
  static const String colMapUseCount = 'use_count';

  // Budgets
  static const String tableBudgets = 'budgets';
  static const String colBudgetId = 'id';
  static const String colBudgetCategoryId = 'category_id';
  static const String colBudgetMonth = 'month';
  static const String colBudgetAmount = 'amount';
}