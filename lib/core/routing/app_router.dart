import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/budgets/logic/cubit/budgets_cubit.dart';
import 'package:mizaniya/features/budgets/ui/budgets_screen.dart';
import 'package:mizaniya/features/dashboard/logic/cubit/dashboard_cubit.dart';
import 'package:mizaniya/features/dashboard/ui/dashboard_screen.dart';
import 'package:mizaniya/features/debts/logic/cubit/debts_cubit.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_cubit.dart';
import 'package:mizaniya/features/home/ui/home_shell_screen.dart';
import 'package:mizaniya/features/plan/ui/plan_screen.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/splash/ui/splash_screen.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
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
        path: AppRoutes.wallets,
        builder: (context, state) => BlocProvider<WalletsCubit>(
          create: (_) => getIt<WalletsCubit>()..watch(),
          child: const WalletsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.newWallet,
        builder: (context, state) => WalletFormScreen(
          walletRepository: getIt<WalletRepository>(),
        ),
      ),
      GoRoute(
        path: AppRoutes.newTransaction,
        builder: (context, state) => TransactionFormScreen(
          walletRepository: getIt<WalletRepository>(),
          categoryRepository: getIt<CategoryRepository>(),
          transactionRepository: getIt<TransactionRepository>(),
        ),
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const _SectionScaffold(
                  title: 'Settings',
                  icon: Icons.tune_rounded,
                  emptyTitle: 'Preferences & Offline Backup',
                  emptyMessage:
                      'Configure default currency, theme mode, CSV exports, and local JSON backups.',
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

class _SectionScaffold extends StatelessWidget {
  const _SectionScaffold({
    required this.title,
    required this.icon,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final String title;
  final IconData icon;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(
        icon: icon,
        title: emptyTitle,
        message: emptyMessage,
      ),
    );
  }
}
