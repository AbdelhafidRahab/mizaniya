import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/data/repos/settings_repository.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/features/analytics/domain/analytics_calculator.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/goals/data/repos/goal_repository.dart';
import 'package:mizaniya/features/settings/data/backup_service.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/my_app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AnalyticsCalculator pure domain math', () {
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
        name: 'Rent',
        kind: 'expense',
        iconKey: 'home',
        colorHex: '#7C3AED',
        isSystem: true,
        isArchived: false,
        sortOrder: 20,
      ),
    };

    test('computes 6-month cashflow, savings rate, and category shares', () {
      final txs = [
        Transaction(
          id: 1,
          type: 'income',
          currencyCode: 'DZD',
          amountMinor: 10000000, // 100,000 DA
          walletId: 1,
          occurredOn: '2026-12-01',
          note: '',
          createdAt: now,
        ),
        Transaction(
          id: 2,
          type: 'expense',
          currencyCode: 'DZD',
          amountMinor: 3000000, // 30,000 DA (75% of Dec expenses)
          walletId: 1,
          categoryId: 2,
          occurredOn: '2026-12-05',
          note: '',
          createdAt: now,
        ),
        Transaction(
          id: 3,
          type: 'expense',
          currencyCode: 'DZD',
          amountMinor: 1000000, // 10,000 DA (25% of Dec expenses)
          walletId: 1,
          categoryId: 1,
          occurredOn: '2026-12-10',
          note: '',
          createdAt: now,
        ),
        // EUR transaction must stay isolated from DZD metrics.
        Transaction(
          id: 4,
          type: 'expense',
          currencyCode: 'EUR',
          amountMinor: 5000,
          walletId: 2,
          categoryId: 1,
          occurredOn: '2026-12-11',
          note: '',
          createdAt: now,
        ),
      ];

      final snapshot = AnalyticsCalculator.compute(
        allTransactions: txs,
        categoriesById: categories,
        focusYearMonth: '2026-12',
        fallbackCurrencyCode: 'DZD',
        requestedCurrencyCode: 'DZD',
      );

      expect(snapshot.availableCurrencies, ['DZD', 'EUR']);
      expect(snapshot.cashflow6Months.length, 6);
      expect(snapshot.monthIncome, const MoneyAmount(10000000));
      expect(snapshot.monthExpense, const MoneyAmount(4000000));
      expect(snapshot.monthNet, const MoneyAmount(6000000));
      expect(snapshot.savingsRatePct, 60);

      expect(snapshot.expenseBreakdown.length, 2);
      expect(snapshot.expenseBreakdown[0].categoryName, 'Rent');
      expect(snapshot.expenseBreakdown[0].sharePct, 75);
      expect(snapshot.expenseBreakdown[1].categoryName, 'Groceries');
      expect(snapshot.expenseBreakdown[1].sharePct, 25);
    });
  });

  group('BackupService CSV & atomic JSON round-trip', () {
    test(
      'exports and atomically restores linked cards, multi-currency wallets, '
      'transactions, budgets, goals, debts, and settings',
      () async {
        final srcDb = AppDatabase.forTesting(NativeDatabase.memory());
        final srcWallets = WalletRepository(srcDb);
        final srcCats = CategoryRepository(srcDb);
        final srcTxs = TransactionRepository(srcDb);
        final srcBudgets = BudgetRepository(srcDb);
        final srcGoals = GoalRepository(srcDb);
        final srcDebts = DebtRepository(srcDb);
        final srcSettings = SettingsRepository(srcDb);
        final srcBackup = BackupService(srcDb);

        final ccpId = await srcWallets.createWallet(
          name: 'CCP Account',
          type: WalletType.bank,
          defaultCurrencyCode: 'DZD',
          initialBalances: {'DZD': 5000000, 'EUR': 20000},
        );
        final edahabiaId = await srcWallets.createLinkedCard(
          name: 'Edahabia Card',
          parentWalletId: ccpId,
        );
        final groceries = (await srcCats.getCategories(
          kind: CategoryKind.expense,
        )).first;

        await srcTxs.recordIncomeOrExpense(
          type: TransactionType.expense,
          walletId: edahabiaId,
          currencyCode: 'DZD',
          amountMinor: 450050,
          occurredOn: '2026-12-22',
          categoryId: groceries.id,
          note: 'Market, "fresh" items',
        );
        await srcBudgets.upsertBudget(
          categoryId: groceries.id,
          currencyCode: 'DZD',
          yearMonth: '2026-12',
          limitMinor: 1000000,
        );
        await srcGoals.createGoal(
          name: 'Laptop',
          currencyCode: 'EUR',
          targetMinor: 120000,
          savedMinor: 30000,
        );
        final debtId = await srcDebts.createDebt(
          personName: 'Karim',
          direction: DebtDirection.lent,
          currencyCode: 'DZD',
          principalMinor: 500000,
        );
        await srcDebts.recordPayment(
          debtId: debtId,
          amountMinor: 200000,
          paidOn: '2026-12-22',
        );
        await srcSettings.setString(PreferenceKeys.defaultCurrency, 'EUR');

        // Verify CSV RFC 4180 escaping & exact decimals.
        final csv = await srcBackup.exportTransactionsCsv();
        expect(csv, contains('2026-12-22,expense,DZD,4500.50'));
        expect(csv, contains('CCP Account,Edahabia Card'));
        expect(csv, contains('"Market, ""fresh"" items"'));

        // Export JSON and restore into a brand new empty database.
        final backupJson = await srcBackup.exportBackupJson();
        final dstDb = AppDatabase.forTesting(NativeDatabase.memory());
        final dstBackup = BackupService(dstDb);
        await dstBackup.importBackupJson(backupJson);

        final dstWallets = WalletRepository(dstDb);
        final totals = await dstWallets.getTotalBalancesByCurrency();
        expect(totals['DZD'], const MoneyAmount(4549950));
        expect(totals['EUR'], const MoneyAmount(20000));

        final restoredGoals = await GoalRepository(
          dstDb,
        ).watchActiveGoals().first;
        expect(restoredGoals.single.name, 'Laptop');
        expect(restoredGoals.single.savedMinor, 30000);

        final restoredDebts = await DebtRepository(dstDb).watchDebts().first;
        expect(restoredDebts.single.paidMinor, 200000);

        final restoredCurrency = await SettingsRepository(
          dstDb,
        ).getString(PreferenceKeys.defaultCurrency);
        expect(restoredCurrency, 'EUR');

        // Reject invalid backup without touching restored data.
        await expectLater(
          dstBackup.importBackupJson('{"app": "other", "schemaVersion": 1}'),
          throwsFormatException,
        );
        final totalsAfterInvalid = await dstWallets.getTotalBalancesByCurrency();
        expect(totalsAfterInvalid['DZD'], const MoneyAmount(4549950));

        await srcDb.close();
        await dstDb.close();
      },
    );
  });

  testWidgets('SettingsScreen renders theme, currency, and offline backup options', (
    tester,
  ) async {
    await getIt.reset();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await setupDependencyInjection(
      database: db,
      initialLocation: AppRoutes.settings,
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Theme Mode'), findsOneWidget);
    expect(find.text('Default Currency'), findsOneWidget);
    expect(find.text('Export Transactions (CSV)'), findsOneWidget);
    expect(find.text('Export Full Backup (JSON)'), findsOneWidget);
    expect(find.text('Restore from Backup (JSON)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await getIt.reset();
  });

  testWidgets('AnalyticsScreen renders 6-month cashflow and expense breakdown', (
    tester,
  ) async {
    await getIt.reset();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await setupDependencyInjection(
      database: db,
      initialLocation: AppRoutes.analytics,
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Net Cashflow'), findsOneWidget);
    expect(find.text('Savings Rate'), findsOneWidget);
    expect(find.text('6-Month Cashflow (DZD)'), findsOneWidget);
    expect(find.text('Expense Breakdown (DZD)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await getIt.reset();
  });
}
