/// App-wide constant keys and layout breakpoints.
abstract final class AppConstants {
  static const String appName = 'Mizaniya';
  static const String appTagline =
      'Master your money — completely offline, free, and open source.';

  /// Viewport width at or above which the shell switches from bottom
  /// [NavigationBar] to a side [NavigationRail].
  static const double desktopBreakpoint = 720;

  /// Max readable content width on wide desktop screens.
  static const double maxContentWidth = 1040;

  /// Splash display duration before routing to Dashboard.
  static const Duration splashDuration = Duration(milliseconds: 900);
}
