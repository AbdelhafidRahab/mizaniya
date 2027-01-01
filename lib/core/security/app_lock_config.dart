/// Available auto-lock timeout options (in seconds) when the app moves to
/// the background.
abstract final class AppLockTimeouts {
  static const int immediate = 0;
  static const int oneMinute = 60;
  static const int fiveMinutes = 300;
  static const int fifteenMinutes = 900;

  static const List<int> all = [
    immediate,
    oneMinute,
    fiveMinutes,
    fifteenMinutes,
  ];

  static String label(int seconds) => switch (seconds) {
    immediate => 'Immediately',
    oneMinute => '1 minute',
    fiveMinutes => '5 minutes',
    fifteenMinutes => '15 minutes',
    _ => '$seconds seconds',
  };
}

/// Immutable configuration for Mizaniya's offline App Lock.
///
/// Persisted outside SQLite (never exported in JSON backups) and never holds
/// a plaintext PIN.
final class AppLockConfig {
  const AppLockConfig({
    this.enabled = false,
    this.pinLength = 4,
    this.biometricEnabled = false,
    this.timeoutSeconds = AppLockTimeouts.immediate,
  });

  final bool enabled;
  final int pinLength;
  final bool biometricEnabled;
  final int timeoutSeconds;

  AppLockConfig copyWith({
    bool? enabled,
    int? pinLength,
    bool? biometricEnabled,
    int? timeoutSeconds,
  }) {
    return AppLockConfig(
      enabled: enabled ?? this.enabled,
      pinLength: pinLength ?? this.pinLength,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
    );
  }
}
