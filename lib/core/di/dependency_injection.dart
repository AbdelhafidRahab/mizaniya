import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/global_fuctionality/data/repos/settings_repository.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/routing/app_router.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/security/app_lock_cubit.dart';
import 'package:mizaniya/core/security/app_lock_service.dart';
import 'package:mizaniya/features/analytics/logic/cubit/analytics_cubit.dart';
import 'package:mizaniya/features/budgets/data/repos/budget_repository.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_cubit.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_cubit.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/goals/data/repos/goal_repository.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_cubit.dart';
import 'package:mizaniya/features/recurring/data/repos/recurring_repository.dart';
import 'package:mizaniya/features/recurring/data/services/recurring_engine.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/settings/data/backup_service.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/template_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_cubit.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_cubit.dart';

/// Service locator — registers shared dependencies once at startup.
final GetIt getIt = GetIt.instance;

late GoRouter appRouter;

/// Registers the local Drift database, repositories, cubits, and router.
///
/// Tests may pass an in-memory [database] and a custom [initialLocation].
Future<void> setupDependencyInjection({
  AppDatabase? database,
  String initialLocation = AppRoutes.splash,
}) async {
  // ── Database ────────────────────────────────────────────────────────
  getIt.registerLazySingleton<AppDatabase>(
    () => database ?? AppDatabase(),
    dispose: (db) => db.close(),
  );

  // ── Repositories ────────────────────────────────────────────────────
  getIt.registerLazySingleton<SettingsRepository>(
    () => SettingsRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<WalletRepository>(
    () => WalletRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<CategoryRepository>(
    () => CategoryRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<TransactionRepository>(
    () => TransactionRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<TemplateRepository>(
    () => TemplateRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<BudgetRepository>(
    () => BudgetRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<RecurringRepository>(
    () => RecurringRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<GoalRepository>(
    () => GoalRepository(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<DebtRepository>(
    () => DebtRepository(
      getIt<AppDatabase>(),
      getIt<TransactionRepository>(),
    ),
  );
  getIt.registerLazySingleton<RecurringEngine>(
    () => RecurringEngine(
      getIt<AppDatabase>(),
      getIt<RecurringRepository>(),
      getIt<TransactionRepository>(),
    ),
  );
  getIt.registerLazySingleton<BackupService>(
    () => BackupService(getIt<AppDatabase>()),
  );
  getIt.registerLazySingleton<AppLockService>(
    () => database != null
        ? AppLockService(
            store: MemoryAppLockStore(),
            enablePlatformChannels: false,
          )
        : AppLockService(),
  );

  // ── Cubits ──────────────────────────────────────────────────────────
  getIt.registerFactory<AppPreferencesCubit>(
    () => AppPreferencesCubit(getIt<SettingsRepository>()),
  );
  getIt.registerFactory<AppLockCubit>(
    () => AppLockCubit(getIt<AppLockService>()),
  );
  getIt.registerFactory<DashboardCubit>(
    () => DashboardCubit(
      getIt<WalletRepository>(),
      getIt<TransactionRepository>(),
      getIt<CategoryRepository>(),
      getIt<BudgetRepository>(),
      getIt<DebtRepository>(),
      getIt<SettingsRepository>(),
    ),
  );
  getIt.registerFactory<BudgetsCubit>(
    () => BudgetsCubit(
      getIt<BudgetRepository>(),
      getIt<TransactionRepository>(),
      getIt<CategoryRepository>(),
    ),
  );
  getIt.registerFactory<WalletsCubit>(
    () => WalletsCubit(getIt<WalletRepository>()),
  );
  getIt.registerFactory<TransactionsCubit>(
    () => TransactionsCubit(
      getIt<TransactionRepository>(),
      getIt<WalletRepository>(),
      getIt<CategoryRepository>(),
    ),
  );
  getIt.registerFactory<RecurringCubit>(
    () => RecurringCubit(
      getIt<RecurringRepository>(),
      getIt<RecurringEngine>(),
      getIt<WalletRepository>(),
      getIt<CategoryRepository>(),
    ),
  );
  getIt.registerFactory<GoalsCubit>(
    () => GoalsCubit(getIt<GoalRepository>()),
  );
  getIt.registerFactory<DebtsCubit>(
    () => DebtsCubit(
      getIt<DebtRepository>(),
      getIt<CategoryRepository>(),
      getIt<WalletRepository>(),
    ),
  );
  getIt.registerFactoryParam<AnalyticsCubit, String, void>(
    (defaultCurrencyCode, _) => AnalyticsCubit(
      getIt<TransactionRepository>(),
      getIt<CategoryRepository>(),
      defaultCurrencyCode: defaultCurrencyCode,
    ),
  );

  // ── Routing ─────────────────────────────────────────────────────────
  appRouter = createAppRouter(initialLocation: initialLocation);
}

/// Processes any due auto-post recurring rules in the background on app launch
/// without blocking cold start.
Future<void> processRecurringOnStartup() async {
  try {
    await getIt<RecurringEngine>().processDueAutoPostRules();
    await getIt<DebtRepository>().processDueAutoPayDebts();
  } catch (_) {
    // Never disrupt startup if recurring or debt auto-pay catch-up fails.
  }
}
