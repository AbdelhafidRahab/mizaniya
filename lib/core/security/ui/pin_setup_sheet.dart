import 'package:flutter/material.dart';

import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Result returned when setting up or changing a PIN.
final class PinSetupResult {
  const PinSetupResult({required this.pin, required this.pinLength});

  final String pin;
  final int pinLength;
}

/// Modal bottom sheet for creating a new 4/6-digit PIN (enter + confirm) or
/// verifying an existing PIN before changing/disabling App Lock.
class PinSetupSheet extends StatefulWidget {
  const PinSetupSheet._({
    required this.title,
    required this.isVerifyOnly,
    required this.initialPinLength,
    this.verifyCallback,
  });

  /// Prompts the user to pick 4 or 6 digits, enter a PIN, and confirm it.
  factory PinSetupSheet.setup({
    String title = 'Set App Lock PIN',
    int initialPinLength = 4,
  }) {
    return PinSetupSheet._(
      title: title,
      isVerifyOnly: false,
      initialPinLength: initialPinLength,
    );
  }

  /// Prompts the user to enter their current PIN and validates it via
  /// [verifyCallback]. Pops with the verified PIN string on success.
  factory PinSetupSheet.verify({
    required String title,
    required int pinLength,
    required Future<bool> Function(String pin) verifyCallback,
  }) {
    return PinSetupSheet._(
      title: title,
      isVerifyOnly: true,
      initialPinLength: pinLength,
      verifyCallback: verifyCallback,
    );
  }

  final String title;
  final bool isVerifyOnly;
  final int initialPinLength;
  final Future<bool> Function(String pin)? verifyCallback;

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> {
  late int _pinLength;
  String? _firstPin;
  String _current = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _pinLength = widget.initialPinLength == 6 ? 6 : 4;
  }

  Future<void> _onDigit(String digit) async {
    if (_busy || _current.length >= _pinLength) return;
    setState(() {
      _current += digit;
      _error = null;
    });

    if (_current.length < _pinLength) return;

    if (widget.isVerifyOnly) {
      setState(() => _busy = true);
      final ok = await widget.verifyCallback!(_current);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(_current);
      } else {
        setState(() {
          _current = '';
          _error = 'Incorrect PIN. Try again.';
          _busy = false;
        });
      }
      return;
    }

    if (_firstPin == null) {
      setState(() {
        _firstPin = _current;
        _current = '';
      });
      return;
    }

    if (_current == _firstPin) {
      Navigator.of(
        context,
      ).pop(PinSetupResult(pin: _current, pinLength: _pinLength));
    } else {
      setState(() {
        _firstPin = null;
        _current = '';
        _error = 'PINs did not match. Please enter again.';
      });
    }
  }

  void _onBackspace() {
    if (_busy || _current.isEmpty) return;
    setState(() {
      _current = _current.substring(0, _current.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final subtitle = widget.isVerifyOnly
        ? 'Enter your current $_pinLength-digit PIN to continue'
        : (_firstPin == null
              ? 'Enter a new $_pinLength-digit PIN'
              : 'Re-enter your $_pinLength-digit PIN to confirm');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (!widget.isVerifyOnly && _firstPin == null) ...[
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 4, label: Text('4-Digit PIN')),
                  ButtonSegment(value: 6, label: Text('6-Digit PIN')),
                ],
                selected: {_pinLength},
                onSelectionChanged: (set) {
                  setState(() {
                    _pinLength = set.first;
                    _current = '';
                    _error = null;
                  });
                },
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pinLength; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _current.length
                          ? colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: _error != null
                            ? AppColors.error
                            : (i < _current.length
                                  ? colorScheme.primary
                                  : colorScheme.outline),
                        width: 2,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 20,
              child: _error != null
                  ? Text(
                      _error!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ]) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final d in row)
                    _SheetDigitKey(label: d, onTap: () => _onDigit(d)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                const SizedBox(width: 68, height: 52),
                _SheetDigitKey(label: '0', onTap: () => _onDigit('0')),
                SizedBox(
                  width: 68,
                  height: 52,
                  child: IconButton(
                    tooltip: 'Backspace',
                    onPressed: _onBackspace,
                    icon: const Icon(Icons.backspace_outlined),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetDigitKey extends StatelessWidget {
  const _SheetDigitKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 68,
      height: 52,
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.md),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: theme.textTheme.titleLarge?.copyWith(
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
