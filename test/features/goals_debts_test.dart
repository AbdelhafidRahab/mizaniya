import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/debts/ui/debts_tab.dart';
import 'package:mizaniya/features/goals/data/repos/goal_repository.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_cubit.dart';
import 'package:mizaniya/features/goals/ui/goals_tab.dart';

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

  testWidgets('GoalsTab displays goal progress and completes on contribute', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await setupDependencyInjection(database: db);

    final goalRepo = getIt<GoalRepository>();
    await goalRepo.createGoal(
      name: 'Emergency Fund',
      currencyCode: 'DZD',
      targetMinor: 1000000, // 10,000 DA
      savedMinor: 400000, // 4,000 DA
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AppPreferencesCubit>(
            create: (_) => getIt<AppPreferencesCubit>()..watchPreferences(),
          ),
          BlocProvider<GoalsCubit>(
            create: (_) => getIt<GoalsCubit>()..watch(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: GoalsTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Emergency Fund'), findsOneWidget);
    expect(find.textContaining('40% reached'), findsOneWidget);
    expect(find.text('Contribute'), findsOneWidget);

    await tester.tap(find.text('Contribute'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '6000');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Goal reached!'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets(
    'DebtsTab shows Owed to Me vs I Owe summaries and settles live on Pay',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await setupDependencyInjection(database: db);

      final debtRepo = getIt<DebtRepository>();
      await debtRepo.createDebt(
        personName: 'Karim',
        direction: DebtDirection.lent,
        currencyCode: 'DZD',
        principalMinor: 500000, // 5,000 DA
      );
      await debtRepo.createDebt(
        personName: 'Yasmine',
        direction: DebtDirection.borrowed,
        currencyCode: 'EUR',
        principalMinor: 10000, // 100.00 EUR
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AppPreferencesCubit>(
              create: (_) => getIt<AppPreferencesCubit>()..watchPreferences(),
            ),
            BlocProvider<DebtsCubit>(
              create: (_) => getIt<DebtsCubit>()..watch(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: DebtsTab()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Owed to Me'), findsOneWidget);
      expect(find.text('I Owe'), findsOneWidget);
      expect(find.text('Karim'), findsOneWidget);
      expect(find.text('Yasmine'), findsOneWidget);
      expect(find.text('5,000.00 DA'), findsOneWidget);
      expect(find.text('100.00 €'), findsOneWidget);

      // Tap Pay on first debt -> opens DebtPaymentSheet -> settle full.
      await tester.tap(find.text('Pay').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.textContaining('Settle Full'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Settled'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Settled'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
