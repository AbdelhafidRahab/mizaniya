import 'package:drift/drift.dart';

/// Key-value local preferences store (theme mode, default currency, billing
/// cycle start day, alert flags).
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
