import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/security/app_lock_cubit.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Full-screen PIN & biometric unlock overlay matching Mizaniya's Emerald Vault
/// & Obsidian Light/Dark themes.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _entered = '';
  String? _errorText;
  bool _isChecking = false;
  bool _biometricPrompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppLockCubit>().state;
      if (!_biometricPrompted &&
          state.config.biometricEnabled &&
          state.biometricsAvailable) {
        _biometricPrompted = true;
        _triggerBiometrics();
      }
    });
  }

  Future<void> _triggerBiometrics() async {
    await context.read<AppLockCubit>().unlockWithBiometrics();
  }

  Future<void> _onDigit(String digit, int targetLength) async {
    if (_isChecking || _entered.length >= targetLength) return;
    setState(() {
      _entered += digit;
      _errorText = null;
    });

    if (_entered.length == targetLength) {
      setState(() => _isChecking = true);
      final ok = await context.read<AppLockCubit>().unlockWithPin(_entered);
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _entered = '';
          _errorText = 'Incorrect PIN. Please try again.';
          _isChecking = false;
        });
      }
    }
  }

  void _onBackspace() {
    if (_isChecking || _entered.isEmpty) return;
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _errorText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = context.watch<AppLockCubit>().state;
    final pinLength = state.config.pinLength;
    final showBiometric =
        state.config.biometricEnabled && state.biometricsAvailable;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                      child: Icon(
                        Icons.lock_rounded,
                        size: 32,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      AppConstants.appName,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Enter your $pinLength-digit PIN to unlock',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < pinLength; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < _entered.length
                                  ? (_errorText != null
                                        ? AppColors.error
                                        : colorScheme.primary)
                                  : Colors.transparent,
                              border: Border.all(
                                color: _errorText != null
                                    ? AppColors.error
                                    : (i < _entered.length
                                          ? colorScheme.primary
                                          : colorScheme.outline),
                                width: 2,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 22,
                      child: _errorText != null
                          ? Text(
                              _errorText!,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _PinKeypad(
                      showBiometric: showBiometric,
                      onDigit: (d) => _onDigit(d, pinLength),
                      onBackspace: _onBackspace,
                      onBiometric: _triggerBiometrics,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.showBiometric,
    required this.onDigit,
    required this.onBackspace,
    required this.onBiometric,
  });

  final bool showBiometric;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final digit in row)
                _KeypadButton(
                  label: digit,
                  onTap: () => onDigit(digit),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (showBiometric)
              _KeypadActionButton(
                tooltip: 'Unlock with biometrics',
                icon: Icons.fingerprint_rounded,
                onTap: onBiometric,
              )
            else
              const SizedBox(width: 72, height: 64),
            _KeypadButton(label: '0', onTap: () => onDigit('0')),
            _KeypadActionButton(
              tooltip: 'Backspace',
              icon: Icons.backspace_outlined,
              onTap: onBackspace,
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 72,
      height: 64,
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeypadActionButton extends StatelessWidget {
  const _KeypadActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 64,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 26),
      ),
    );
  }
}
