import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/features/recurring/data/repos/recurring_repository.dart';
import 'package:mizaniya/features/recurring/data/services/recurring_engine.dart';
import 'package:mizaniya/features/recurring/domain/recurring_schedule.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/my_app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RecurringSchedule date math', () {
    test('clamps end-of-month and leap-year dates accurately', () {
      // Jan 31 -> Feb 28 (non-leap year 2026)
      expect(
        RecurringSchedule.nextOccurrence(
          '2026-01-31',
          RecurringCadence.monthly,
          1,
        ),
        '2026-02-28',
      );
      // Jan 31 -> Feb 29 (leap year 2024)
      expect(
        RecurringSchedule.nextOccurrence(
          '2024-01-31',
          RecurringCadence.monthly,
          1,
        ),
        '2024-02-29',
      );
      // Feb 29, 2024 + 1 year -> Feb 28, 2025
      expect(
        RecurringSchedule.nextOccurrence(
          '2024-02-29',
          RecurringCadence.yearly,
          1,
        ),
        '2025-02-28',
      );
    });

    test('computes missed occurrences and respects endDate cutoff', () {
      final result = RecurringSchedule.dueDatesUpTo(
        nextRunDate: '2026-10-01',
        cadence: RecurringCadence.monthly,
        interval: 1,
        asOfDate: '2026-12-22',
        endDate: '2026-11-15',
      );

      expect(result.dueDates, ['2026-10-01', '2026-11-01']);
      expect(result.nextRunDateAfter, '2026-12-01');
      expect(result.reachedEndDate, isTrue);
    });
  });

  group('RecurringEngine idempotent execution', () {
    late AppDatabase db;
    late WalletRepository walletRepo;
    late TransactionRepository txRepo;
    late RecurringRepository recurringRepo;
    late RecurringEngine engine;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      walletRepo = WalletRepository(db);
      txRepo = TransactionRepository(db);
      recurringRepo = RecurringRepository(db);
      engine = RecurringEngine(db, recurringRepo, txRepo);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'catches up missed auto-post rules idempotently with zero duplicates',
      () async {
        final ccpId = await walletRepo.createWallet(
          name: 'CCP',
          type: WalletType.bank,
          defaultCurrencyCode: 'DZD',
          initialBalances: {'DZD': 10000000}, // 100,000 DA
        );

        await recurringRepo.createRule(
          title: 'Rent',
          type: TransactionType.expense,
          currencyCode: 'DZD',
          amountMinor: 2500000, // 25,000 DA
          walletId: ccpId,
          cadence: RecurringCadence.monthly,
          nextRunDate: '2026-10-01',
          autoPost: true,
        );

        // First catch-up posts Oct 1, Nov 1, Dec 1 (3 occurrences).
        final postedFirst = await engine.processDueAutoPostRules(
          asOfDate: '2026-12-22',
        );
        expect(postedFirst, 3);

        // Running again must post 0 duplicates.
        final postedSecond = await engine.processDueAutoPostRules(
          asOfDate: '2026-12-22',
        );
        expect(postedSecond, 0);

        // Balance reflects exactly 3 * 25,000 = 75,000 DA deducted -> 25,000 DA left.
        final bal = await walletRepo.getWalletBalances(ccpId);
        expect(bal['DZD'], const MoneyAmount(2500000));

        final activeRules = await recurringRepo.getActiveRules();
        expect(activeRules.single.nextRunDate, '2027-01-01');
      },
    );

    test('manual postNextOccurrence and skipNextOccurrence advance cleanly', () async {
      final walletId = await walletRepo.createWallet(
        name: 'Cash',
        type: WalletType.cash,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 500000},
      );

      await recurringRepo.createRule(
        title: 'Fiber Internet',
        type: TransactionType.expense,
        currencyCode: 'DZD',
        amountMinor: 200000,
        walletId: walletId,
        cadence: RecurringCadence.monthly,
        nextRunDate: '2026-12-01',
        autoPost: false,
      );

      // Auto-post engine ignores manual rules.
      expect(
        await engine.processDueAutoPostRules(asOfDate: '2026-12-22'),
        0,
      );

      final rule1 = (await recurringRepo.getActiveRules()).single;
      expect(await engine.postNextOccurrence(rule1), isTrue);

      final rule2 = (await recurringRepo.getActiveRules()).single;
      expect(rule2.nextRunDate, '2027-01-01');

      await engine.skipNextOccurrence(rule2);
      final rule3 = (await recurringRepo.getActiveRules()).single;
      expect(rule3.nextRunDate, '2027-02-01');
    });
  });

  testWidgets('PlanScreen displays due manual recurring rule and posts on tap', (
    tester,
  ) async {
    await getIt.reset();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await setupDependencyInjection(
      database: db,
      initialLocation: AppRoutes.plan,
    );

    final walletRepo = getIt<WalletRepository>();
    final recurringRepo = getIt<RecurringRepository>();

    final walletId = await walletRepo.createWallet(
      name: 'CCP',
      type: WalletType.bank,
      defaultCurrencyCode: 'DZD',
      initialBalances: {'DZD': 5000000},
    );
    await recurringRepo.createRule(
      title: 'Electricity Bill',
      type: TransactionType.expense,
      currencyCode: 'DZD',
      amountMinor: 350000,
      walletId: walletId,
      cadence: RecurringCadence.monthly,
      nextRunDate: DateFormatters.todayIso(),
      autoPost: false,
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Due for Confirmation'), findsOneWidget);
    expect(find.text('Electricity Bill'), findsWidgets);

    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post Now'));
    await tester.pumpAndSettle();

    expect(find.text('Due for Confirmation'), findsNothing);
    final bal = await walletRepo.getWalletBalances(walletId);
    expect(bal['DZD'], const MoneyAmount(4650000));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await getIt.reset();
  });
}
