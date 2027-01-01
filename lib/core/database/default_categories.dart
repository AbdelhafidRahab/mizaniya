import 'package:drift/drift.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';

/// Built-in categories seeded once when a fresh Mizaniya database is created.
abstract final class DefaultCategories {
  static List<CategoriesCompanion> initialSeeds() => [
    // Expense categories
    _seed('Groceries', CategoryKind.expense, 'shopping_cart', '#059669', 10),
    _seed('Food & Dining', CategoryKind.expense, 'restaurant', '#EA580C', 20),
    _seed('Transport', CategoryKind.expense, 'directions_car', '#2563EB', 30),
    _seed('Housing & Rent', CategoryKind.expense, 'home', '#7C3AED', 40),
    _seed('Utilities & Bills', CategoryKind.expense, 'bolt', '#D97706', 50),
    _seed('Health', CategoryKind.expense, 'medical_services', '#E11D48', 60),
    _seed('Shopping', CategoryKind.expense, 'shopping_bag', '#DB2777', 70),
    _seed('Education', CategoryKind.expense, 'school', '#0891B2', 80),
    _seed('Entertainment', CategoryKind.expense, 'movie', '#6366F1', 90),
    _seed('Other Expense', CategoryKind.expense, 'more_horiz', '#64748B', 9999),
    // Income categories
    _seed('Salary', CategoryKind.income, 'payments', '#059669', 10),
    _seed('Freelance', CategoryKind.income, 'work', '#0D9488', 20),
    _seed('Business', CategoryKind.income, 'storefront', '#2563EB', 30),
    _seed('Gift', CategoryKind.income, 'card_giftcard', '#D97706', 40),
    _seed('Other Income', CategoryKind.income, 'add_circle', '#64748B', 9999),
  ];

  static CategoriesCompanion _seed(
    String name,
    CategoryKind kind,
    String iconKey,
    String colorHex,
    int sortOrder,
  ) {
    return CategoriesCompanion.insert(
      name: name,
      kind: kind.dbValue,
      iconKey: Value(iconKey),
      colorHex: Value(colorHex),
      isSystem: const Value(true),
      sortOrder: Value(sortOrder),
    );
  }
}
