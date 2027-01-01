import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/security/app_lock_config.dart';
import 'package:mizaniya/core/security/app_lock_service.dart';

/// Immutable state for [AppLockCubit].
final class AppLockState {
  const AppLockState({
    this.config = const AppLockConfig(),
    this.isLoaded = false,
    this.isLocked = false,
    this.isPrivacyShieldVisible = false,
    this.biometricsAvailable = false,
  });

  final AppLockConfig config;
  final bool isLoaded;
  final bool isLocked;
  final bool isPrivacyShieldVisible;
  final bool biometricsAvailable;

  AppLockState copyWith({
    AppLockConfig? config,
    bool? isLoaded,
    bool? isLocked,
    bool? isPrivacyShieldVisible,
    bool? biometricsAvailable,
  }) {
    return AppLockState(
      config: config ?? this.config,
      isLoaded: isLoaded ?? this.isLoaded,
      isLocked: isLocked ?? this.isLocked,
      isPrivacyShieldVisible:
          isPrivacyShieldVisible ?? this.isPrivacyShieldVisible,
      biometricsAvailable: biometricsAvailable ?? this.biometricsAvailable,
    );
  }
}

/// Manages App Lock lifecycle, PIN verification, biometric unlock, privacy
/// shield overlay, and configurable auto-lock timeout.
class AppLockCubit extends Cubit<AppLockState> {
  AppLockCubit(this._service) : super(const AppLockState());

  final AppLockService _service;
  DateTime? _backgroundedAt;

  Future<void> init() async {
    final config = await _service.loadConfig();
    final biometricsAvailable = await _service.canUseBiometrics();
    emit(
      state.copyWith(
        config: config,
        isLoaded: true,
        isLocked: config.enabled,
        biometricsAvailable: biometricsAvailable,
      ),
    );
  }

  Future<void> enableLock({required String pin, required int pinLength}) async {
    final config = await _service.enablePin(
      pin: pin,
      pinLength: pinLength,
      biometricEnabled: state.config.biometricEnabled,
      timeoutSeconds: state.config.timeoutSeconds,
    );
    emit(state.copyWith(config: config, isLocked: false));
  }

  Future<bool> verifyPin(String pin) => _service.verifyPin(pin);

  Future<bool> changePin({
    required String currentPin,
    required String newPin,
    required int newPinLength,
  }) async {
    final valid = await _service.verifyPin(currentPin);
    if (!valid) return false;
    final config = await _service.enablePin(
      pin: newPin,
      pinLength: newPinLength,
      biometricEnabled: state.config.biometricEnabled,
      timeoutSeconds: state.config.timeoutSeconds,
    );
    emit(state.copyWith(config: config));
    return true;
  }

  Future<bool> disableLock(String currentPin) async {
    final valid = await _service.verifyPin(currentPin);
    if (!valid) return false;
    await _service.disableLock();
    _backgroundedAt = null;
    emit(
      state.copyWith(
        config: const AppLockConfig(),
        isLocked: false,
        isPrivacyShieldVisible: false,
      ),
    );
    return true;
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final config = await _service.updateOptions(biometricEnabled: enabled);
    emit(state.copyWith(config: config));
  }

  Future<void> setTimeoutSeconds(int seconds) async {
    final config = await _service.updateOptions(timeoutSeconds: seconds);
    emit(state.copyWith(config: config));
  }

  Future<bool> unlockWithPin(String pin) async {
    final valid = await _service.verifyPin(pin);
    if (valid) {
      _backgroundedAt = null;
      emit(state.copyWith(isLocked: false, isPrivacyShieldVisible: false));
    }
    return valid;
  }

  Future<bool> unlockWithBiometrics() async {
    if (!state.config.enabled || !state.config.biometricEnabled) return false;
    final ok = await _service.authenticateWithBiometrics();
    if (ok) {
      _backgroundedAt = null;
      emit(state.copyWith(isLocked: false, isPrivacyShieldVisible: false));
    }
    return ok;
  }

  void lockNow() {
    if (!state.config.enabled) return;
    emit(state.copyWith(isLocked: true, isPrivacyShieldVisible: false));
  }

  void onAppLifecycleChanged(AppLifecycleState lifecycle, {DateTime? now}) {
    if (!state.config.enabled) return;
    final clock = now ?? DateTime.now();

    switch (lifecycle) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= clock;
        if (!state.isPrivacyShieldVisible) {
          emit(state.copyWith(isPrivacyShieldVisible: true));
        }
      case AppLifecycleState.resumed:
        final bg = _backgroundedAt;
        _backgroundedAt = null;
        final shouldLock =
            bg != null &&
            clock.difference(bg).inSeconds >= state.config.timeoutSeconds;
        emit(
          state.copyWith(
            isPrivacyShieldVisible: false,
            isLocked: state.isLocked || shouldLock,
          ),
        );
      case AppLifecycleState.detached:
        break;
    }
  }
}
