import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/features/goals/data/repos/goal_repository.dart';
import 'package:mizaniya/features/goals/logic/cubit/goals_state.dart';

/// Reactive cubit managing savings goals and atomic contributions.
class GoalsCubit extends Cubit<GoalsState> {
  GoalsCubit(this._goalRepo) : super(const GoalsState());

  final GoalRepository _goalRepo;
  StreamSubscription<List<SavingsGoal>>? _sub;

  void watch() {
    unawaited(_sub?.cancel());
    _sub = _goalRepo.watchActiveGoals().listen(
      (list) => emit(
        state.copyWith(isLoading: false, goals: list, clearError: true),
      ),
      onError: (Object e) => emit(
        state.copyWith(isLoading: false, errorMessage: e.toString()),
      ),
    );
  }

  Future<void> createGoal({
    required String name,
    required String currencyCode,
    required int targetMinor,
    int savedMinor = 0,
    String? deadlineDate,
    String colorHex = '#059669',
  }) async {
    await _goalRepo.createGoal(
      name: name,
      currencyCode: currencyCode,
      targetMinor: targetMinor,
      savedMinor: savedMinor,
      deadlineDate: deadlineDate,
      colorHex: colorHex,
    );
  }

  Future<void> contribute({
    required int goalId,
    required int amountMinor,
  }) async {
    await _goalRepo.contribute(goalId: goalId, amountMinor: amountMinor);
  }

  Future<void> archiveGoal(int id) async {
    await _goalRepo.archiveGoal(id);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
