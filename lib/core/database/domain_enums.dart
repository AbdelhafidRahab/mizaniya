/// Canonical string-backed enums persisted in SQLite.
///
/// Stored as stable lowercase strings (never ordinal integers) so schema
/// evolution and JSON backups remain human-readable and safe to reorder.
enum WalletType {
  cash('cash'),
  bank('bank'),
  card('card'),
  savings('savings');

  const WalletType(this.dbValue);
  final String dbValue;

  static WalletType fromDb(String value) => WalletType.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => WalletType.cash,
  );
}

enum CategoryKind {
  income('income'),
  expense('expense');

  const CategoryKind(this.dbValue);
  final String dbValue;

  static CategoryKind fromDb(String value) => CategoryKind.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => CategoryKind.expense,
  );
}

enum TransactionType {
  income('income'),
  expense('expense'),
  transfer('transfer');

  const TransactionType(this.dbValue);
  final String dbValue;

  static TransactionType fromDb(String value) =>
      TransactionType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => TransactionType.expense,
      );
}

enum RecurringCadence {
  daily('daily'),
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly');

  const RecurringCadence(this.dbValue);
  final String dbValue;

  static RecurringCadence fromDb(String value) =>
      RecurringCadence.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => RecurringCadence.monthly,
      );
}

enum DebtDirection {
  lent('lent'),
  borrowed('borrowed');

  const DebtDirection(this.dbValue);
  final String dbValue;

  static DebtDirection fromDb(String value) => DebtDirection.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => DebtDirection.lent,
  );
}
