import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/data/repos/settings_repository.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/goals/data/repos/goal_repository.dart';
import 'package:mizaniya/features/recurring/data/repos/recurring_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/template_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

void main() {
  late AppDatabase db;
  late WalletRepository wallets;
  late CategoryRepository categories;
  late TransactionRepository transactions;
  late BudgetRepository budgets;
  late RecurringRepository recurring;
  late GoalRepository goals;
  late DebtRepository debts;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    wallets = WalletRepository(db);
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
    recurring = RecurringRepository(db);
    goals = GoalRepository(db);
    debts = DebtRepository(db, transactions);
    settings = SettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds built-in income and expense categories on fresh install', () async {
    final all = await categories.getCategories();
    final expenses = await categories.getCategories(kind: CategoryKind.expense);
    final incomes = await categories.getCategories(kind: CategoryKind.income);

    expect(all.length, 15);
    expect(expenses.length, 10);
    expect(incomes.length, 5);
    expect(all.every((c) => c.isSystem), isTrue);
  });

  test(
    'bank-linked card (CCP + Edahabia) shares balance and never double-counts',
    () async {
      final ccpId = await wallets.createWallet(
        name: 'CCP Account',
        type: WalletType.bank,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 5000000}, // 50,000.00 DZD
      );

      final edahabiaId = await wallets.createLinkedCard(
        name: 'Edahabia Card',
        parentWalletId: ccpId,
      );

      // Card mirrors parent bank balance immediately.
      final initialCardBal = await wallets.getWalletBalances(edahabiaId);
      expect(initialCardBal['DZD'], const MoneyAmount(5000000));

      // Spending via the Edahabia card debits the parent CCP account.
      final groceries = (await categories.getCategories(
        kind: CategoryKind.expense,
      )).first;

      await transactions.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: edahabiaId,
        currencyCode: 'DZD',
        amountMinor: 450000, // 4,500.00 DZD
        occurredOn: '2026-12-20',
        categoryId: groceries.id,
        note: 'Supermarket',
      );

      final ccpBal = await wallets.getWalletBalances(ccpId);
      final cardBal = await wallets.getWalletBalances(edahabiaId);
      expect(ccpBal['DZD'], const MoneyAmount(4550000));
      expect(cardBal['DZD'], const MoneyAmount(4550000));

      // Net total sums only root wallets -> zero double-counting.
      final totals = await wallets.getTotalBalancesByCurrency();
      expect(totals['DZD'], const MoneyAmount(4550000));

      // Ledger entry links to CCP as walletId and preserves Edahabia as cardWalletId.
      final txList = await transactions.getTransactionsForMonth('2026-12');
      expect(txList.single.walletId, ccpId);
      expect(txList.single.cardWalletId, edahabiaId);

      // Linking a card to another linked card is rejected.
      expect(
        () => wallets.createLinkedCard(
          name: 'Nested Card',
          parentWalletId: edahabiaId,
        ),
        throwsArgumentError,
      );

      // Transferring between a linked card and its own parent bank is rejected.
      expect(
        () => transactions.recordTransfer(
          fromWalletId: edahabiaId,
          toWalletId: ccpId,
          currencyCode: 'DZD',
          amountMinor: 10000,
          occurredOn: '2026-12-20',
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'supports multi-currency bank accounts and cross-currency transfers',
    () async {
      final foreignBankId = await wallets.createWallet(
        name: 'Foreign Bank',
        type: WalletType.bank,
        defaultCurrencyCode: 'EUR',
        initialBalances: {
          'EUR': 50000, // 500.00 EUR
          'USD': 20000, // 200.00 USD
        },
      );
      final cashId = await wallets.createWallet(
        name: 'Cash',
        type: WalletType.cash,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 1000000}, // 10,000.00 DZD
      );

      // Cross-currency transfer: 100.00 EUR -> 24,500.00 DZD cash.
      await transactions.recordTransfer(
        fromWalletId: foreignBankId,
        toWalletId: cashId,
        currencyCode: 'EUR',
        amountMinor: 10000,
        toCurrencyCode: 'DZD',
        convertedAmountMinor: 2450000,
        occurredOn: '2026-12-20',
      );

      final bankBal = await wallets.getWalletBalances(foreignBankId);
      final cashBal = await wallets.getWalletBalances(cashId);

      expect(bankBal['EUR'], const MoneyAmount(40000));
      expect(bankBal['USD'], const MoneyAmount(20000));
      expect(cashBal['DZD'], const MoneyAmount(3450000));

      final totals = await wallets.getTotalBalancesByCurrency();
      expect(totals['EUR'], const MoneyAmount(40000));
      expect(totals['USD'], const MoneyAmount(20000));
      expect(totals['DZD'], const MoneyAmount(3450000));
    },
  );

  test('enforces recurring idempotency via partial unique index', () async {
    final walletId = await wallets.createWallet(
      name: 'CCP',
      type: WalletType.bank,
      defaultCurrencyCode: 'DZD',
      initialBalances: {'DZD': 10000000},
    );
    final ruleId = await recurring.createRule(
      title: 'Monthly Rent',
      type: TransactionType.expense,
      currencyCode: 'DZD',
      amountMinor: 3000000,
      walletId: walletId,
      cadence: RecurringCadence.monthly,
      nextRunDate: '2026-12-01',
    );

    await transactions.recordIncomeOrExpense(
      type: TransactionType.expense,
      walletId: walletId,
      currencyCode: 'DZD',
      amountMinor: 3000000,
      occurredOn: '2026-12-01',
      recurringRuleId: ruleId,
    );

    // Duplicate posting for the exact same rule + date must fail in SQLite.
    await expectLater(
      transactions.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: walletId,
        currencyCode: 'DZD',
        amountMinor: 3000000,
        occurredOn: '2026-12-01',
        recurringRuleId: ruleId,
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('persists budgets, savings goals, debts, and settings atomically', () async {
    final groceries = (await categories.getCategories(
      kind: CategoryKind.expense,
    )).first;

    // Budget upsert
    final b1 = await budgets.upsertBudget(
      categoryId: groceries.id,
      currencyCode: 'DZD',
      yearMonth: '2026-12',
      limitMinor: 2000000,
    );
    final b2 = await budgets.upsertBudget(
      categoryId: groceries.id,
      currencyCode: 'DZD',
      yearMonth: '2026-12',
      limitMinor: 2500000,
    );
    expect(b2, b1);

    // Savings goal contribution + auto-completion
    final goalId = await goals.createGoal(
      name: 'Emergency Fund',
      currencyCode: 'DZD',
      targetMinor: 1000000,
      savedMinor: 400000,
    );
    await goals.contribute(goalId: goalId, amountMinor: 600000);
    final activeGoals = await goals.watchActiveGoals().first;
    expect(activeGoals.single.savedMinor, 1000000);
    expect(activeGoals.single.isCompleted, isTrue);

    // Debt partial & settling repayments
    final debtId = await debts.createDebt(
      personName: 'Karim',
      direction: DebtDirection.lent,
      currencyCode: 'DZD',
      principalMinor: 500000,
    );
    await debts.recordPayment(
      debtId: debtId,
      amountMinor: 200000,
      paidOn: '2026-12-10',
    );
    var openDebts = await debts.watchDebts(isSettled: false).first;
    expect(openDebts.single.paidMinor, 200000);

    await debts.recordPayment(
      debtId: debtId,
      amountMinor: 300000,
      paidOn: '2026-12-20',
    );
    openDebts = await debts.watchDebts(isSettled: false).first;
    final settledDebts = await debts.watchDebts(isSettled: true).first;
    expect(openDebts, isEmpty);
    expect(settledDebts.single.isSettled, isTrue);

    // Settings persistence
    await settings.setString(PreferenceKeys.defaultCurrency, 'EUR');
    await settings.setString(PreferenceKeys.themeMode, 'dark');
    final prefs = AppPreferences.fromMap(await settings.getAll());
    expect(prefs.currency.code, 'EUR');
  });

  test('edits wallet balance only without transactions and cascade deletes', () async {
    final ccpId = await wallets.createWallet(
      name: 'CCP',
      type: WalletType.bank,
      defaultCurrencyCode: 'DZD',
      initialBalances: {'DZD': 1000000},
    );
    final cardId = await wallets.createLinkedCard(
      name: 'Edahabia',
      parentWalletId: ccpId,
    );

    // No transactions yet -> opening balance can be edited.
    await wallets.updateWallet(
      id: ccpId,
      name: 'CCP Main',
      colorHex: '#2563EB',
      openingBalanceMinor: 2000000,
    );
    expect((await wallets.getWalletBalances(ccpId))['DZD'], const MoneyAmount(2000000));

    // Add a transaction -> balance becomes locked against opening balance edits.
    await transactions.recordIncomeOrExpense(
      type: TransactionType.expense,
      walletId: cardId,
      currencyCode: 'DZD',
      amountMinor: 500000,
      occurredOn: '2026-12-29',
      note: 'Groceries',
    );
    await wallets.updateWallet(
      id: ccpId,
      name: 'CCP Renamed',
      colorHex: '#059669',
      openingBalanceMinor: 9999999, // ignored because transactions exist
    );
    expect((await wallets.getById(ccpId))!.name, 'CCP Renamed');
    expect((await wallets.getWalletBalances(ccpId))['DZD'], const MoneyAmount(1500000));

    // Cascade delete removes parent bank, linked card, and all transactions.
    await wallets.deleteWalletCascade(ccpId);
    expect(await wallets.getById(ccpId), isNull);
    expect(await wallets.getById(cardId), isNull);
    expect(await transactions.getTransactionsForMonth('2026-12'), isEmpty);
  });

  test('prevents negative wallet balance and saves debt with category', () async {
    final cashId = await wallets.createWallet(
      name: 'Cash',
      type: WalletType.cash,
      defaultCurrencyCode: 'DZD',
      initialBalances: {'DZD': 100000}, // 1,000.00 DA
    );
    final groceries = (await categories.getCategories(
      kind: CategoryKind.expense,
    )).first;

    await expectLater(
      transactions.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: cashId,
        currencyCode: 'DZD',
        amountMinor: 250000, // 2,500.00 DA > 1,000.00 DA available
        occurredOn: '2026-12-29',
        categoryId: groceries.id,
        note: 'Big market run',
      ),
      throwsA(isA<InsufficientFundsException>()),
    );

    // Balance remains untouched and non-negative.
    expect(
      (await wallets.getWalletBalances(cashId))['DZD'],
      const MoneyAmount(100000),
    );

    // Saving the expense as a debt preserves categoryId.
    await debts.createDebt(
      personName: 'Supermarket',
      direction: DebtDirection.borrowed,
      currencyCode: 'DZD',
      principalMinor: 250000,
      categoryId: groceries.id,
      note: 'Big market run',
    );
    final savedDebt = (await debts.watchDebts().first).single;
    expect(savedDebt.categoryId, groceries.id);
    expect(savedDebt.note, 'Big market run');
  });

  test('persists quick transaction templates and default wallet preference', () async {
    final templates = TemplateRepository(db);
    final walletId = await wallets.createWallet(
      name: 'CCP',
      type: WalletType.bank,
      defaultCurrencyCode: 'DZD',
      initialBalances: {'DZD': 1000000},
    );
    final tplId = await templates.createTemplate(
      name: 'Espresso',
      type: TransactionType.expense,
      currencyCode: 'DZD',
      unitAmountMinor: 10000, // 100.00 DA
      walletId: walletId,
    );

    final list = await templates.getTemplates();
    expect(list.single.id, tplId);
    expect(list.single.unitAmountMinor * 3, 30000);

    await settings.setString(PreferenceKeys.defaultWalletId, '$walletId');
    final prefs = AppPreferences.fromMap(await settings.getAll());
    expect(prefs.defaultWalletId, walletId);

    await templates.deleteTemplate(tplId);
    expect(await templates.getTemplates(), isEmpty);
  });

  test(
    'wallet-linked debts post transactions atomically and support auto-pay',
    () async {
      final ccpId = await wallets.createWallet(
        name: 'CCP',
        type: WalletType.bank,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 500000}, // 5,000.00 DA
      );

      // Borrow 3,000 DA and add it to CCP right now -> CCP becomes 8,000 DA.
      final borrowedId = await debts.createDebt(
        personName: 'Ahmed',
        direction: DebtDirection.borrowed,
        currencyCode: 'DZD',
        principalMinor: 300000,
        initialWalletId: ccpId,
        repaymentWalletId: ccpId,
        createdOn: '2026-12-20',
      );
      expect(
        (await wallets.getWalletBalances(ccpId))['DZD'],
        const MoneyAmount(800000),
      );

      // Partial repayment of 1,000 DA from CCP -> CCP becomes 7,000 DA.
      await debts.recordPayment(
        debtId: borrowedId,
        amountMinor: 100000,
        paidOn: '2026-12-22',
        walletId: ccpId,
      );
      expect(
        (await wallets.getWalletBalances(ccpId))['DZD'],
        const MoneyAmount(700000),
      );

      // Lending more than CCP balance throws InsufficientFundsException.
      await expectLater(
        debts.createDebt(
          personName: 'Samir',
          direction: DebtDirection.lent,
          currencyCode: 'DZD',
          principalMinor: 900000,
          initialWalletId: ccpId,
          createdOn: '2026-12-23',
        ),
        throwsA(isA<InsufficientFundsException>()),
      );

      // Lent 2,000 DA from CCP with auto-receive on due date -> CCP becomes 5,000 DA.
      await debts.createDebt(
        personName: 'Nadia',
        direction: DebtDirection.lent,
        currencyCode: 'DZD',
        principalMinor: 200000,
        dueDate: '2026-12-25',
        initialWalletId: ccpId,
        repaymentWalletId: ccpId,
        autoPay: true,
        createdOn: '2026-12-23',
      );
      expect(
        (await wallets.getWalletBalances(ccpId))['DZD'],
        const MoneyAmount(500000),
      );

      // Running auto-pay on 2026-12-25 settles Nadia's debt & credits CCP back to 7,000 DA.
      final settledCount = await debts.processDueAutoPayDebts(
        asOfDate: '2026-12-25',
      );
      expect(settledCount, 1);
      expect(
        (await wallets.getWalletBalances(ccpId))['DZD'],
        const MoneyAmount(700000),
      );
    },
  );

  test(
    'keeps Other Expense last, edits/deletes categories safely, and updates debt status',
    () async {
      // Adding a new custom expense category still keeps "Other Expense" last.
      final customCatId = await categories.createCategory(
        name: 'Coffee',
        kind: CategoryKind.expense,
        iconKey: 'local_cafe',
        colorHex: '#D97706',
      );
      final expenseCats = await categories.getCategories(
        kind: CategoryKind.expense,
      );
      expect(expenseCats.last.name, 'Other Expense');

      // Update category name & icon.
      await categories.updateCategory(
        id: customCatId,
        name: 'Specialty Coffee',
        iconKey: 'coffee',
        colorHex: '#059669',
      );
      final updatedCat = (await categories.getCategories(
        kind: CategoryKind.expense,
      )).firstWhere((c) => c.id == customCatId);
      expect(updatedCat.name, 'Specialty Coffee');

      // Deleting a category referenced by a transaction unlinks cleanly.
      final walletId = await wallets.createWallet(
        name: 'Cash',
        type: WalletType.cash,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 500000},
      );
      await transactions.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: walletId,
        currencyCode: 'DZD',
        amountMinor: 10000,
        occurredOn: '2026-12-20',
        categoryId: customCatId,
        note: 'Espresso',
      );
      await categories.deleteCategory(customCatId);
      final txList = await transactions.getTransactionsForMonth('2026-12');
      expect(txList.single.categoryId, isNull);

      // Editing debt principal <= paidMinor auto-settles; increasing reopens.
      final debtId = await debts.createDebt(
        personName: 'Bilal',
        direction: DebtDirection.borrowed,
        currencyCode: 'DZD',
        principalMinor: 500000,
      );
      await debts.recordPayment(
        debtId: debtId,
        amountMinor: 300000,
        paidOn: '2026-12-21',
      );
      await debts.updateDebt(
        id: debtId,
        personName: 'Bilal',
        direction: DebtDirection.borrowed,
        currencyCode: 'DZD',
        principalMinor: 300000,
      );
      expect((await debts.watchDebts(isSettled: true).first).length, 1);

      await debts.updateDebt(
        id: debtId,
        personName: 'Bilal',
        direction: DebtDirection.borrowed,
        currencyCode: 'DZD',
        principalMinor: 400000,
      );
      expect((await debts.watchDebts(isSettled: false).first).length, 1);

      // Privacy toggle preference persists.
      await settings.setString(PreferenceKeys.hideBalances, 'true');
      final prefs = AppPreferences.fromMap(await settings.getAll());
      expect(prefs.hideBalances, isTrue);
    },
  );
}
