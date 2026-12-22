import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/widgets/empty_state.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Recurring'),
            Tab(text: 'Goals'),
            Tab(text: 'Debts'),
          ],
        ),
      ),
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton.extended(
              onPressed: () {
                final state = context.read<RecurringCubit>().state;
                RecurringTab.openRecurringForm(context, state);
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Rule'),
            )
          : null,
      body: TabBarView(
        controller: _tabController,
        children: const [
          RecurringTab(),
          EmptyState(
            icon: Icons.savings_rounded,
            title: 'Savings Goals',
            message:
                'Track target savings goals, deadlines, and progress contributions locally.',
          ),
          EmptyState(
            icon: Icons.handshake_rounded,
            title: 'Debts & Loans',
            message:
                'Track money lent or borrowed with partial repayment history and settled status.',
          ),
        ],
      ),
    );
  }
}
