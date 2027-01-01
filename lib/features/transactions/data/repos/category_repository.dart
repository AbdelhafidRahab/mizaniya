import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Manages built-in and custom income/expense categories.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  /// Ensures "Other Expense" and "Other Income" always appear at the end of
  /// category lists even after custom categories are added.
  static List<Category> _sortWithOtherLast(List<Category> items) {
    final sorted = List<Category>.of(items);
    sorted.sort((a, b) {
      final aOther = _isOtherCategory(a);
      final bOther = _isOtherCategory(b);
      if (aOther != bOther) return aOther ? 1 : -1;
      final orderCmp = a.sortOrder.compareTo(b.sortOrder);
      if (orderCmp != 0) return orderCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  static bool _isOtherCategory(Category c) {
    final lower = c.name.trim().toLowerCase();
    return lower == 'other expense' || lower == 'other income';
  }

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
    return query.watch().map(_sortWithOtherLast);
  }

  Future<List<Category>> getCategories({
    CategoryKind? kind,
    bool includeArchived = false,
  }) async {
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
    return _sortWithOtherLast(await query.get());
  }

  Future<int> createCategory({
    required String name,
    required CategoryKind kind,
    String iconKey = 'category',
    String colorHex = '#059669',
    int sortOrder = 150,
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

  Future<void> updateCategory({
    required int id,
    required String name,
    required String iconKey,
    required String colorHex,
  }) async {
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name.trim()),
        iconKey: Value(iconKey),
        colorHex: Value(colorHex),
      ),
    );
  }

  /// Counts how many transactions and budgets currently reference [id].
  Future<({int transactions, int budgets})> countCategoryUsage(int id) async {
    final txCount = await (_db.select(
      _db.transactions,
    )..where((t) => t.categoryId.equals(id))).get();
    final budgetCount = await (_db.select(
      _db.budgets,
    )..where((b) => b.categoryId.equals(id))).get();
    return (transactions: txCount.length, budgets: budgetCount.length);
  }

  /// Permanently deletes a category cleanly by unlinking historical
  /// transactions, recurring rules, debts, and templates, and removing
  /// category-scoped budgets first.
  Future<void> deleteCategory(int id) async {
    await _db.transaction(() async {
      await (_db.update(
        _db.transactions,
      )..where((t) => t.categoryId.equals(id))).write(
        const TransactionsCompanion(categoryId: Value(null)),
      );
      await (_db.update(
        _db.recurringRules,
      )..where((r) => r.categoryId.equals(id))).write(
        const RecurringRulesCompanion(categoryId: Value(null)),
      );
      await (_db.update(
        _db.debts,
      )..where((d) => d.categoryId.equals(id))).write(
        const DebtsCompanion(categoryId: Value(null)),
      );
      await (_db.update(
        _db.transactionTemplates,
      )..where((t) => t.categoryId.equals(id))).write(
        const TransactionTemplatesCompanion(categoryId: Value(null)),
      );
      await (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(id)))
          .go();
      await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
    });
  }

  Future<void> archiveCategory(int id) async {
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      const CategoriesCompanion(isArchived: Value(true)),
    );
  }
}
