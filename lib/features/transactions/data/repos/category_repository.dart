import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Manages built-in and custom income/expense categories.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  Stream<List<Category>> watchCategories({
    CategoryKind? kind,
    bool includeArchived = false,
  }) {
    final query = _db.select(_db.categories);
    if (kind != null) {
      query.where((c) => c.kind.equals(kind.dbValue));
    }
    if (!includeArchived) {
      query.where((c) => c.isArchived.equals(false));
    }
    query.orderBy([
      (c) => OrderingTerm.asc(c.sortOrder),
      (c) => OrderingTerm.asc(c.name),
    ]);
    return query.watch();
  }

  Future<List<Category>> getCategories({
    CategoryKind? kind,
    bool includeArchived = false,
  }) {
    final query = _db.select(_db.categories);
    if (kind != null) {
      query.where((c) => c.kind.equals(kind.dbValue));
    }
    if (!includeArchived) {
      query.where((c) => c.isArchived.equals(false));
    }
    query.orderBy([
      (c) => OrderingTerm.asc(c.sortOrder),
      (c) => OrderingTerm.asc(c.name),
    ]);
    return query.get();
  }

  Future<int> createCategory({
    required String name,
    required CategoryKind kind,
    String iconKey = 'category',
    String colorHex = '#059669',
    int sortOrder = 200,
  }) {
    return _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(
            name: name.trim(),
            kind: kind.dbValue,
            iconKey: Value(iconKey),
            colorHex: Value(colorHex),
            isSystem: const Value(false),
            sortOrder: Value(sortOrder),
          ),
        );
  }

  Future<void> archiveCategory(int id) async {
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      const CategoriesCompanion(isArchived: Value(true)),
    );
  }
}
