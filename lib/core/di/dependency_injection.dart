import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/routing/app_router.dart';
import 'package:mizaniya/core/routing/routes.dart';

/// Service locator — registers shared dependencies once at startup.
final GetIt getIt = GetIt.instance;

late GoRouter appRouter;

/// Registers core services, repositories, and cubits at startup.
///
/// Tests may pass a custom [initialLocation] to launch directly into a target
/// route without waiting for the splash transition.
Future<void> setupDependencyInjection({
  String initialLocation = AppRoutes.splash,
}) async {
  if (!getIt.isRegistered<AppPreferencesCubit>()) {
    getIt.registerLazySingleton<AppPreferencesCubit>(
      AppPreferencesCubit.new,
      dispose: (cubit) => cubit.close(),
    );
  }

  appRouter = createAppRouter(initialLocation: initialLocation);
}
