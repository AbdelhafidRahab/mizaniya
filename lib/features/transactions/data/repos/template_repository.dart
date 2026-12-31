import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Persists reusable quick transaction templates (with unit minor-unit amounts
/// for fast quantity-multiplied entry).
class TemplateRepository {
  TemplateRepository(this._db);

  final AppDatabase _db;

  Future<int> createTemplate({
    required String name,
    required TransactionType type,
    required String currencyCode,
    required int unitAmountMinor,
    int? walletId,
    int? categoryId,
  }) {
    return _db
        .into(_db.transactionTemplates)
        .insert(
          TransactionTemplatesCompanion.insert(
            name: name.trim(),
            type: type.dbValue,
            currencyCode: currencyCode.trim().toUpperCase(),
            unitAmountMinor: unitAmountMinor,
            walletId: Value(walletId),
            categoryId: Value(categoryId),
          ),
        );
  }

  Stream<List<TransactionTemplate>> watchTemplates() {
    return (_db.select(_db.transactionTemplates)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<List<TransactionTemplate>> getTemplates() {
    return (_db.select(_db.transactionTemplates)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Future<void> deleteTemplate(int id) async {
    await (_db.delete(
      _db.transactionTemplates,
    )..where((t) => t.id.equals(id))).go();
  }
}
