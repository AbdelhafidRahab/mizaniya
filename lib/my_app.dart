import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Root widget — connects global preferences, light/dark themes, and routing.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AppPreferencesCubit>(
      create: (_) => getIt<AppPreferencesCubit>()..watchPreferences(),
      child: BlocBuilder<AppPreferencesCubit, AppPreferences>(
        builder: (context, prefs) {
          return MaterialApp.router(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            themeMode: prefs.themeMode,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: appRouter,
          );
        },
      ),
    );
  }
}
