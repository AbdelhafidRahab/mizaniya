import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/security/app_lock_cubit.dart';
import 'package:mizaniya/core/security/ui/app_lock_gate.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Root widget — connects global preferences, App Lock gate, light/dark
/// themes, and routing.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AppPreferencesCubit>(
          create: (_) => getIt<AppPreferencesCubit>()..watchPreferences(),
        ),
        BlocProvider<AppLockCubit>(
          create: (_) => getIt<AppLockCubit>()..init(),
        ),
      ],
      child: BlocBuilder<AppPreferencesCubit, AppPreferences>(
        builder: (context, prefs) {
          return MaterialApp.router(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            themeMode: prefs.themeMode,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: appRouter,
            builder: (context, child) => AppLockGate(
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
      ),
    );
  }
}
