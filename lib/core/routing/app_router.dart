import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/analytics/logic/cubit/analytics_cubit.dart';
import 'package:mizaniya/features/analytics/ui/analytics_screen.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_cubit.dart';
import 'package:mizaniya/features/budgets/ui/budgets_screen.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_cubit.dart';
import 'package:mizaniya/features/dashboard/ui/dashboard_screen.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_cubit.dart';
import 'package:mizaniya/features/home/ui/home_shell_screen.dart';
import 'package:mizaniya/features/plan/ui/plan_screen.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/settings/data/backup_service.dart';
import 'package:mizaniya/features/settings/ui/settings_screen.dart';
import 'package:mizaniya/features/splash/ui/splash_screen.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/template_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/transactions/logic/cubit/transactions_cubit.dart';
import 'package:mizaniya/features/transactions/ui/transaction_form_screen.dart';
import 'package:mizaniya/features/transactions/ui/transactions_screen.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';
import 'package:mizaniya/features/wallets/logic/cubit/wallets_cubit.dart';
import 'package:mizaniya/features/wallets/ui/wallet_form_screen.dart';
import 'package:mizaniya/features/wallets/ui/wallets_screen.dart';

/// Creates the application [GoRouter] with a branded splash route, an adaptive
/// 5-tab shell, and top-level modal/detail routes.
GoRouter createAppRouter({String initialLocation = AppRoutes.splash}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => SettingsScreen(
          backupService: getIt<BackupService>(),
        ),
      ),
      GoRoute(
        path: AppRoutes.newWallet,
        builder: (context, state) => WalletFormScreen(
          walletRepository: getIt<WalletRepository>(),
        ),
      ),
      GoRoute(
        path: AppRoutes.editWallet,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          return WalletFormScreen(
            walletRepository: getIt<WalletRepository>(),
            editWalletId: id,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.newTransaction,
        builder: (context, state) => TransactionFormScreen(
          walletRepository: getIt<WalletRepository>(),
          categoryRepository: getIt<CategoryRepository>(),
          transactionRepository: getIt<TransactionRepository>(),
          debtRepository: getIt<DebtRepository>(),
          templateRepository: getIt<TemplateRepository>(),
        ),
      ),
      GoRoute(
        path: AppRoutes.analytics,
        builder: (context, state) {
          final defaultCurrency = context
              .read<AppPreferencesCubit>()
              .state
              .currency
              .code;
          return BlocProvider<AnalyticsCubit>(
            create: (_) =>
                getIt<AnalyticsCubit>(param1: defaultCurrency)..watch(),
            child: const AnalyticsScreen(),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return HomeShellScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => BlocProvider<DashboardCubit>(
                  create: (_) => getIt<DashboardCubit>()..watch(),
                  child: const DashboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.transactions,
                builder: (context, state) => BlocProvider<TransactionsCubit>(
                  create: (_) => getIt<TransactionsCubit>()..watch(),
                  child: const TransactionsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.wallets,
                builder: (context, state) => BlocProvider<WalletsCubit>(
                  create: (_) => getIt<WalletsCubit>()..watch(),
                  child: const WalletsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.budgets,
                builder: (context, state) => BlocProvider<BudgetsCubit>(
                  create: (_) => getIt<BudgetsCubit>()..watch(),
                  child: const BudgetsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.plan,
                builder: (context, state) => MultiBlocProvider(
                  providers: [
                    BlocProvider<RecurringCubit>(
                      lazy: false,
                      create: (_) => getIt<RecurringCubit>()..watch(),
                    ),
                    BlocProvider<GoalsCubit>(
                      lazy: false,
                      create: (_) => getIt<GoalsCubit>()..watch(),
                    ),
                    BlocProvider<DebtsCubit>(
                      lazy: false,
                      create: (_) => getIt<DebtsCubit>()..watch(),
                    ),
                  ],
                  child: const PlanScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: EmptyState(
        icon: Icons.explore_off_rounded,
        title: 'Page not found',
        message: 'The requested route could not be opened.',
        action: FilledButton(
          onPressed: () => context.go(AppRoutes.dashboard),
          child: const Text('Back to Overview'),
        ),
      ),
    ),
  );
}
