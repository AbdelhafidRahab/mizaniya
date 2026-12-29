import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Adaptive navigation shell: bottom [NavigationBar] on mobile viewports and
/// a side [NavigationRail] on desktop/tablet viewports, with desktop keyboard
/// shortcuts (`Ctrl/Cmd + 1..5`, `Ctrl/Cmd + N`).
class HomeShellScreen extends StatelessWidget {
  const HomeShellScreen({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  static const List<_NavDestination> _destinations = [
    _NavDestination(
      label: 'Overview',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard_rounded,
    ),
    _NavDestination(
      label: 'Ledger',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    _NavDestination(
      label: 'Wallets',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
    ),
    _NavDestination(
      label: 'Budgets',
      icon: Icons.pie_chart_outline_rounded,
      selectedIcon: Icons.pie_chart_rounded,
    ),
    _NavDestination(
      label: 'Plan',
      icon: Icons.savings_outlined,
      selectedIcon: Icons.savings_rounded,
    ),
  ];

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts(BuildContext context) {
    return {
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
          _onSelect(0),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
          _onSelect(1),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
          _onSelect(2),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
          _onSelect(3),
      const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
          _onSelect(4),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
          context.push(AppRoutes.newTransaction),
      const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () =>
          _onSelect(0),
      const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () =>
          _onSelect(1),
      const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () =>
          _onSelect(2),
      const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () =>
          _onSelect(3),
      const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () =>
          _onSelect(4),
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () =>
          context.push(AppRoutes.newTransaction),
    };
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppConstants.desktopBreakpoint;

    final Widget scaffold;
    if (!isWide) {
      scaffold = Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onSelect,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label,
              ),
          ],
        ),
      );
    } else {
      final theme = Theme.of(context);
      final colorScheme = theme.colorScheme;

      scaffold = Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              extended: width >= 1080,
              leading: Semantics(
                label: AppConstants.appName,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpacing.md,
                    horizontal: AppSpacing.sm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                      ),
                      if (width >= 1080) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          AppConstants.appName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return CallbackShortcuts(
      bindings: _shortcuts(context),
      child: Focus(autofocus: true, child: scaffold),
    );
  }
}

final class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
