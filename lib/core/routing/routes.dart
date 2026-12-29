/// Typed route paths for [go_router]. Single source of truth — no magic
/// strings in feature widgets.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String dashboard = '/dashboard';
  static const String transactions = '/transactions';
  static const String newTransaction = '/transactions/new';
  static const String budgets = '/budgets';
  static const String plan = '/plan';
  static const String settings = '/settings';
  static const String wallets = '/wallets';
  static const String newWallet = '/wallets/new';
  static const String editWallet = '/wallets/:id/edit';
  static const String analytics = '/analytics';

  static String editWalletPath(int id) => '/wallets/$id/edit';
}
