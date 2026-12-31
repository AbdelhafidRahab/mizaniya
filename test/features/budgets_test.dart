import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/budgets/domain/budget_evaluator.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/my_app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('BudgetEvaluator pure domain math', () {
    final now = DateTime(2026, 12, 22);
    final categories = {
      1: const Category(
        id: 1,
        name: 'Groceries',
        kind: 'expense',
        iconKey: 'shopping_cart',
        colorHex: '#059669',
        isSystem: true,
        isArchived: false,
        sortOrder: 10,
      ),
      2: const Category(
        id: 2,
        name: 'Dining',
        kind: 'expense',
        iconKey: 'restaurant',
        colorHex: '#EA580C',
        isSystem: true,
        isArchived: false,
        sortOrder: 20,
      ),
      3: const Category(
        id: 3,
        name: 'Transport',
        kind: 'expense',
        iconKey: 'directions_car',
        colorHex: '#2563EB',
        isSystem: true,
        isArchived: false,
        sortOrder: 30,
      ),
    };

    test(
      'classifies healthy (<80%), warning (>=80%), and exceeded (>=100%) '
      'and ignores income/transfers and other currencies',
      () {
        final budgets = [
          Budget(
            id: 1,
            categoryId: 1,
            currencyCode: 'DZD',
            yearMonth: '2026-12',
            limitMinor: 100000,
            alertThresholdPct: 80,
            createdAt: now,
          ),
          Budget(
            id: 2,
            categoryId: 2,
            currencyCode: 'DZD',
            yearMonth: '2026-12',
            limitMinor: 100000,
            alertThresholdPct: 80,
            createdAt: now,
          ),
          Budget(
            id: 3,
            categoryId: 3,
            currencyCode: 'DZD',
            yearMonth: '2026-12',
            limitMinor: 100000,
            alertThresholdPct: 80,
            createdAt: now,
          ),
        ];

        final txs = [
          // Groceries: 79,999 / 100,000 -> 79% (healthy)
          Transaction(
            id: 1,
            type: 'expense',
            currencyCode: 'DZD',
            amountMinor: 79999,
            walletId: 1,
            occurredOn: '2026-12-05',
            note: '',
            categoryId: 1,
            createdAt: now,
          ),
          // Same category in EUR must NOT affect DZD budget.
          Transaction(
            id: 2,
            type: 'expense',
            currencyCode: 'EUR',
            amountMinor: 50000,
            walletId: 1,
            occurredOn: '2026-12-06',
            note: '',
            categoryId: 1,
            createdAt: now,
          ),
          // Income must NOT count as spending.
          Transaction(
            id: 3,
            type: 'income',
            currencyCode: 'DZD',
            amountMinor: 50000,
            walletId: 1,
            occurredOn: '2026-12-07',
            note: '',
            categoryId: 1,
            createdAt: now,
          ),
          // Dining: 80,000 / 100,000 -> 80% (warning)
          Transaction(
            id: 4,
            type: 'expense',
            currencyCode: 'DZD',
            amountMinor: 80000,
            walletId: 1,
            occurredOn: '2026-12-08',
            note: '',
            categoryId: 2,
            createdAt: now,
          ),
          // Transport: 120,000 / 100,000 -> 120% (exceeded)
          Transaction(
            id: 5,
            type: 'expense',
            currencyCode: 'DZD',
            amountMinor: 120000,
            walletId: 1,
            occurredOn: '2026-12-09',
            note: '',
            categoryId: 3,
            createdAt: now,
          ),
        ];

        final evaluated = BudgetEvaluator.evaluate(
          budgets: budgets,
          monthTransactions: txs,
          categoriesById: categories,
        );

        // Sorted by severity: exceeded -> warning -> healthy.
        expect(evaluated[0].categoryName, 'Transport');
        expect(evaluated[0].health, BudgetHealth.exceeded);
        expect(evaluated[0].utilizationPct, 120);
        expect(evaluated[0].remaining.minorUnits, -20000);

        expect(evaluated[1].categoryName, 'Dining');
        expect(evaluated[1].health, BudgetHealth.warning);
        expect(evaluated[1].utilizationPct, 80);

        expect(evaluated[2].categoryName, 'Groceries');
        expect(evaluated[2].health, BudgetHealth.healthy);
        expect(evaluated[2].utilizationPct, 79);
      },
    );
  });

  test('BudgetRepository.copyBudgetsFromMonth copies without overwriting', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final catRepo = CategoryRepository(db);
    final budgetRepo = BudgetRepository(db);

    final expenses = await catRepo.getCategories(kind: CategoryKind.expense);
    await budgetRepo.upsertBudget(
      categoryId: expenses[0].id,
      currencyCode: 'DZD',
      yearMonth: '2026-11',
      limitMinor: 1500000,
    );
    await budgetRepo.upsertBudget(
      categoryId: expenses[1].id,
      currencyCode: 'DZD',
      yearMonth: '2026-11',
      limitMinor: 800000,
    );
    // Pre-existing budget in target month should not be overwritten.
    await budgetRepo.upsertBudget(
      categoryId: expenses[0].id,
      currencyCode: 'DZD',
      yearMonth: '2026-12',
      limitMinor: 2000000,
    );

    final copied = await budgetRepo.copyBudgetsFromMonth(
      fromYearMonth: '2026-11',
      toYearMonth: '2026-12',
    );
    expect(copied, 1);

    final decBudgets = await budgetRepo.watchBudgetsForMonth('2026-12').first;
    expect(decBudgets.length, 2);
    expect(
      decBudgets.firstWhere((b) => b.categoryId == expenses[0].id).limitMinor,
      2000000,
    );
    await db.close();
  });

  testWidgets(
    'BudgetsScreen and Dashboard show live alert badge when threshold crossed',
    (tester) async {
      await getIt.reset();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await setupDependencyInjection(
        database: db,
        initialLocation: AppRoutes.dashboard,
      );

      final walletRepo = getIt<WalletRepository>();
      final catRepo = getIt<CategoryRepository>();
      final txRepo = getIt<TransactionRepository>();
      final budgetRepo = getIt<BudgetRepository>();

      final walletId = await walletRepo.createWallet(
        name: 'CCP',
        type: WalletType.bank,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 5000000},
      );
      final groceries = (await catRepo.getCategories(
        kind: CategoryKind.expense,
      )).first;
      final ym = DateFormatters.currentYearMonth();

      await budgetRepo.upsertBudget(
        categoryId: groceries.id,
        currencyCode: 'DZD',
        yearMonth: ym,
        limitMinor: 1000000, // 10,000.00 DA
        alertThresholdPct: 80,
      );
      await txRepo.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: walletId,
        currencyCode: 'DZD',
        amountMinor: 850000, // 8,500.00 DA -> 85% warning
        occurredOn: DateFormatters.todayIso(),
        categoryId: groceries.id,
      );

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('1 Budget Alert'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 Budget Alert'), findsOneWidget);
      expect(find.textContaining('Groceries (85%)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await getIt.reset();
    },
  );
}
