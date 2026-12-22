import 'package:drift/drift.dart';

/// Target savings goals with progress tracking in minor units.
class SavingsGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get currencyCode => text().withLength(min: 3, max: 5)();
  IntColumn get targetMinor => integer()();
  IntColumn get savedMinor => integer().withDefault(const Constant(0))();
  TextColumn get deadlineDate => text().nullable()();
  TextColumn get iconKey => text().withDefault(const Constant('savings'))();
  TextColumn get colorHex => text().withDefault(const Constant('#059669'))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
    'CHECK (target_minor > 0)',
    'CHECK (saved_minor >= 0)',
  ];
}
