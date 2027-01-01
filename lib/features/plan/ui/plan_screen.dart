import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/features/debts/ui/debts_tab.dart';
import 'package:mizaniya/features/goals/ui/goals_tab.dart';
import 'package:mizaniya/features/recurring/logic/cubit/recurring_cubit.dart';
import 'package:mizaniya/features/recurring/ui/recurring_tab.dart';

/// Unified Plan hub combining Recurring transactions, Savings Goals, and
/// Debts & Loans under a crisp 3-tab layout.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onFabPressed() {
    switch (_tabController.index) {
      case 0:
        final state = context.read<RecurringCubit>().state;
        RecurringTab.openRecurringForm(context, state);
      case 1:
        GoalsTab.openGoalForm(context);
      case 2:
        DebtsTab.openDebtForm(context);
    }
  }

  String get _fabLabel => switch (_tabController.index) {
    0 => 'Rule',
    1 => 'Goal',
    _ => 'Debt',
  };

  @override
  Widget build(BuildContext context) {
    final hideBalances = context.select(
      (AppPreferencesCubit c) => c.state.hideBalances,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan'),
        actions: [
          IconButton(
            tooltip: hideBalances ? 'Show amounts' : 'Hide amounts',
            onPressed: () =>
                context.read<AppPreferencesCubit>().toggleHideBalances(),
            icon: Icon(
              hideBalances
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Recurring'),
            Tab(text: 'Goals'),
            Tab(text: 'Debts'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onFabPressed,
        icon: const Icon(Icons.add_rounded),
        label: Text(_fabLabel),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          RecurringTab(),
          GoalsTab(),
          DebtsTab(),
        ],
      ),
    );
  }
}
