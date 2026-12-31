import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/my_app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    await getIt.reset();
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets(
    'WalletsScreen shows linked card badge and zero double-counting',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await setupDependencyInjection(
        database: db,
        initialLocation: AppRoutes.wallets,
      );

      final walletRepo = getIt<WalletRepository>();
      final ccpId = await walletRepo.createWallet(
        name: 'CCP Account',
        type: WalletType.bank,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 5000000},
      );
      await walletRepo.createLinkedCard(
        name: 'Edahabia Card',
        parentWalletId: ccpId,
      );

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      expect(find.text('CCP Account'), findsOneWidget);
      expect(find.text('Edahabia Card'), findsOneWidget);
      expect(find.text('Linked to CCP Account'), findsOneWidget);
      // Net balance banner + CCP card + Edahabia mirrored card = 3 occurrences of 50,000.00 DA
      expect(find.text('50,000.00 DA'), findsNWidgets(3));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets(
    'Dashboard and Ledger reflect linked-card expense live',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await setupDependencyInjection(
        database: db,
        initialLocation: AppRoutes.dashboard,
      );

      final walletRepo = getIt<WalletRepository>();
      final txRepo = getIt<TransactionRepository>();
      final catRepo = getIt<CategoryRepository>();

      final ccpId = await walletRepo.createWallet(
        name: 'CCP Account',
        type: WalletType.bank,
        defaultCurrencyCode: 'DZD',
        initialBalances: {'DZD': 5000000},
      );
      final edahabiaId = await walletRepo.createLinkedCard(
        name: 'Edahabia Card',
        parentWalletId: ccpId,
      );
      final groceries = (await catRepo.getCategories(
        kind: CategoryKind.expense,
      )).first;

      await txRepo.recordIncomeOrExpense(
        type: TransactionType.expense,
        walletId: edahabiaId,
        currencyCode: 'DZD',
        amountMinor: 450000,
        occurredOn: DateFormatters.todayIso(),
        categoryId: groceries.id,
        note: 'Weekly market',
      );

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // Net balance dropped to 45,500.00 DA; today's expense is 4,500.00 DA.
      expect(find.text('45,500.00 DA'), findsWidgets);
      expect(find.text('4,500.00 DA'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Weekly market'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weekly market'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
