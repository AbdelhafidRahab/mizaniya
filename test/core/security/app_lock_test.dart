import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/security/app_lock_config.dart';
import 'package:mizaniya/core/security/app_lock_cubit.dart';
import 'package:mizaniya/core/security/app_lock_service.dart';
import 'package:mizaniya/core/security/ui/lock_screen.dart';
import 'package:mizaniya/core/theming/styles.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppLockService & AppLockCubit', () {
    test('hashes PIN with salt (never plaintext), verifies, changes, and disables', () async {
      final store = MemoryAppLockStore();
      final service = AppLockService(
        store: store,
        enablePlatformChannels: false,
      );

      await service.enablePin(pin: '2580', pinLength: 4);

      final persistedRaw = await store.read();
      expect(persistedRaw, isNotNull);
      // Plaintext PIN must NEVER appear in persisted storage.
      expect(persistedRaw!.contains('2580'), isFalse);

      expect(await service.verifyPin('2580'), isTrue);
      expect(await service.verifyPin('0000'), isFalse);

      final cubit = AppLockCubit(service);
      await cubit.init();
      expect(cubit.state.config.enabled, isTrue);
      expect(cubit.state.isLocked, isTrue);

      // Unlock with wrong PIN fails; correct PIN unlocks.
      expect(await cubit.unlockWithPin('1111'), isFalse);
      expect(cubit.state.isLocked, isTrue);
      expect(await cubit.unlockWithPin('2580'), isTrue);
      expect(cubit.state.isLocked, isFalse);

      // Changing PIN requires verifying current PIN first.
      expect(
        await cubit.changePin(
          currentPin: '9999',
          newPin: '123456',
          newPinLength: 6,
        ),
        isFalse,
      );
      expect(
        await cubit.changePin(
          currentPin: '2580',
          newPin: '123456',
          newPinLength: 6,
        ),
        isTrue,
      );
      expect(cubit.state.config.pinLength, 6);
      expect(await cubit.verifyPin('123456'), isTrue);

      // Disabling requires verifying current PIN first.
      expect(await cubit.disableLock('2580'), isFalse);
      expect(await cubit.disableLock('123456'), isTrue);
      expect(cubit.state.config.enabled, isFalse);
      await cubit.close();
    });

    test('respects configurable auto-lock timeout and privacy shield', () async {
      final service = AppLockService(
        store: MemoryAppLockStore(),
        enablePlatformChannels: false,
      );
      await service.enablePin(
        pin: '1357',
        pinLength: 4,
        timeoutSeconds: AppLockTimeouts.oneMinute,
      );

      final cubit = AppLockCubit(service);
      await cubit.init();
      await cubit.unlockWithPin('1357');
      expect(cubit.state.isLocked, isFalse);

      final t0 = DateTime(2027, 1, 1, 12, 0, 0);
      cubit.onAppLifecycleChanged(AppLifecycleState.paused, now: t0);
      expect(cubit.state.isPrivacyShieldVisible, isTrue);

      // Resuming after 30s (< 60s timeout) keeps app unlocked.
      cubit.onAppLifecycleChanged(
        AppLifecycleState.resumed,
        now: t0.add(const Duration(seconds: 30)),
      );
      expect(cubit.state.isPrivacyShieldVisible, isFalse);
      expect(cubit.state.isLocked, isFalse);

      // Resuming after 65s (>= 60s timeout) locks app.
      cubit.onAppLifecycleChanged(AppLifecycleState.paused, now: t0);
      cubit.onAppLifecycleChanged(
        AppLifecycleState.resumed,
        now: t0.add(const Duration(seconds: 65)),
      );
      expect(cubit.state.isLocked, isTrue);
      await cubit.close();
    });
  });

  testWidgets('LockScreen rejects wrong PIN and unlocks on correct PIN', (
    tester,
  ) async {
    final service = AppLockService(
      store: MemoryAppLockStore(),
      enablePlatformChannels: false,
    );
    await service.enablePin(pin: '4321', pinLength: 4);
    final cubit = AppLockCubit(service);
    await cubit.init();

    await tester.pumpWidget(
      BlocProvider<AppLockCubit>.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enter your 4-digit PIN to unlock'), findsOneWidget);

    // Wrong PIN: 1111
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('1'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Incorrect PIN. Please try again.'), findsOneWidget);
    expect(cubit.state.isLocked, isTrue);

    // Correct PIN: 4321
    for (final digit in ['4', '3', '2', '1']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(cubit.state.isLocked, isFalse);

    await cubit.close();
  });
}
