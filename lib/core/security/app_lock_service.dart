import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:mizaniya/core/security/app_lock_config.dart';

/// Abstraction for persisting the lock payload outside SQLite so PIN hashes
/// are never stored in the app database or exported in JSON backups.
abstract interface class AppLockStore {
  Future<String?> read();
  Future<void> write(String content);
  Future<void> delete();
}

/// App-private file store inside `getApplicationSupportDirectory()`.
class FileAppLockStore implements AppLockStore {
  static const String _fileName = 'mizaniya_lock.json';

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  @override
  Future<String?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String content) async {
    final file = await _file();
    await file.writeAsString(content, flush: true);
  }

  @override
  Future<void> delete() async {
    final file = await _file();
    if (await file.exists()) {
      await file.delete();
    }
  }
}

/// In-memory lock store used in unit and widget tests.
class MemoryAppLockStore implements AppLockStore {
  String? _data;

  @override
  Future<String?> read() async => _data;

  @override
  Future<void> write(String content) async => _data = content;

  @override
  Future<void> delete() async => _data = null;
}

/// Handles salted iterated SHA-256 PIN hashing, device biometric prompts, and
/// Android `FLAG_SECURE` screen-privacy protection.
class AppLockService {
  AppLockService({
    AppLockStore? store,
    LocalAuthentication? localAuth,
    this.enablePlatformChannels = true,
  }) : _store = store ?? FileAppLockStore(),
       _localAuth = localAuth ?? LocalAuthentication();

  static const MethodChannel _securityChannel = MethodChannel(
    'com.mizaniya.mizaniya/security',
  );
  static const int _hashRounds = 10000;

  final AppLockStore _store;
  final LocalAuthentication _localAuth;
  final bool enablePlatformChannels;

  Future<AppLockConfig> loadConfig() async {
    final raw = await _readMap();
    if (raw == null) return const AppLockConfig();

    final enabled = raw['enabled'] == true && raw['pinHash'] is String;
    final pinLength = raw['pinLength'] == 6 ? 6 : 4;
    final biometricEnabled = raw['biometricEnabled'] == true;
    final timeoutSeconds = raw['timeoutSeconds'] is int
        ? raw['timeoutSeconds'] as int
        : AppLockTimeouts.immediate;

    final config = AppLockConfig(
      enabled: enabled,
      pinLength: pinLength,
      biometricEnabled: biometricEnabled,
      timeoutSeconds: timeoutSeconds,
    );
    await setSecureFlag(enabled);
    return config;
  }

  Future<AppLockConfig> enablePin({
    required String pin,
    required int pinLength,
    bool biometricEnabled = false,
    int timeoutSeconds = AppLockTimeouts.immediate,
  }) async {
    final salt = _generateSalt();
    final hash = _hashPin(pin, salt);
    final payload = <String, dynamic>{
      'v': 1,
      'enabled': true,
      'pinLength': pinLength == 6 ? 6 : 4,
      'salt': salt,
      'pinHash': hash,
      'biometricEnabled': biometricEnabled,
      'timeoutSeconds': timeoutSeconds,
    };
    await _store.write(jsonEncode(payload));
    await setSecureFlag(true);
    return AppLockConfig(
      enabled: true,
      pinLength: pinLength == 6 ? 6 : 4,
      biometricEnabled: biometricEnabled,
      timeoutSeconds: timeoutSeconds,
    );
  }

  Future<bool> verifyPin(String pin) async {
    final raw = await _readMap();
    if (raw == null) return false;
    final salt = raw['salt'];
    final expectedHash = raw['pinHash'];
    if (salt is! String || expectedHash is! String) return false;

    final actualHash = _hashPin(pin, salt);
    return _constantTimeEquals(actualHash, expectedHash);
  }

  Future<AppLockConfig> updateOptions({
    bool? biometricEnabled,
    int? timeoutSeconds,
  }) async {
    final raw = await _readMap();
    if (raw == null) return const AppLockConfig();
    if (biometricEnabled != null) raw['biometricEnabled'] = biometricEnabled;
    if (timeoutSeconds != null) raw['timeoutSeconds'] = timeoutSeconds;
    await _store.write(jsonEncode(raw));
    return loadConfig();
  }

  Future<void> disableLock() async {
    await _store.delete();
    await setSecureFlag(false);
  }

  Future<bool> canUseBiometrics() async {
    if (!enablePlatformChannels) return false;
    if (kIsWeb ||
        (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS)) {
      return false;
    }
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported || !canCheck) return false;
      final available = await _localAuth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    if (!enablePlatformChannels) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock Mizaniya',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> setSecureFlag(bool enabled) async {
    if (!enablePlatformChannels || kIsWeb || !Platform.isAndroid) return;
    try {
      await _securityChannel.invokeMethod<bool>('setSecureFlag', {
        'enabled': enabled,
      });
    } catch (_) {
      // Ignore safely on unsupported runtimes or tests.
    }
  }

  Future<Map<String, dynamic>?> _readMap() async {
    final text = await _store.read();
    if (text == null || text.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String _hashPin(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < _hashRounds; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64UrlEncode(bytes);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
