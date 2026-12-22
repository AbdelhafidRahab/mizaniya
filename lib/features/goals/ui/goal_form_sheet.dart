import 'package:flutter/material.dart';

import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Payload returned when saving a new savings goal.
final class GoalFormResult {
  const GoalFormResult({
    required this.name,
    required this.currencyCode,
    required this.targetMinor,
    required this.savedMinor,
    this.deadlineDate,
    required this.colorHex,
  });

  final String name;
  final String currencyCode;
  final int targetMinor;
  final int savedMinor;
  final String? deadlineDate;
  final String colorHex;
}

/// Modal bottom sheet for creating a savings goal.
class GoalFormSheet extends StatefulWidget {
  const GoalFormSheet({super.key, required this.defaultCurrency});

  final CurrencyConfig defaultCurrency;

  @override
  State<GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends State<GoalFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _targetController = TextEditingController();
  final _initialController = TextEditingController(text: '0');

  late CurrencyConfig _currency;
  DateTime? _deadline;
  String _colorHex = '#059669';

  static const List<String> _palette = [
    '#059669',
    '#2563EB',
    '#7C3AED',
    '#D97706',
    '#E11D48',
    '#0D9488',
  ];

  @override
  void initState() {
    super.initState();
    _currency = widget.defaultCurrency;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _initialController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _deadline = picked);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final target = MoneyAmount.tryParse(
      _targetController.text.trim(),
      currency: _currency,
    );
    final initial = MoneyAmount.tryParse(
      _initialController.text.trim().isEmpty
          ? '0'
          : _initialController.text.trim(),
      currency: _currency,
    );
    if (target == null || !target.isPositive || initial == null) return;

    Navigator.of(context).pop(
      GoalFormResult(
        name: _nameController.text.trim(),
        currencyCode: _currency.code,
        targetMinor: target.minorUnits,
        savedMinor: initial.minorUnits < 0 ? 0 : initial.minorUnits,
        deadlineDate: _deadline != null
            ? DateFormatters.toIsoDate(_deadline!)
            : null,
        colorHex: _colorHex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'New Savings Goal',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Goal Name',
                  hintText: 'e.g. Emergency Fund, New Laptop, Travel',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Goal name is required.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _targetController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Target Amount',
                        suffixText: _currency.symbol,
                      ),
                      validator: (v) {
                        final parsed = MoneyAmount.tryParse(
                          (v ?? '').trim(),
                          currency: _currency,
                        );
                        if (parsed == null || !parsed.isPositive) {
                          return 'Enter a positive target.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DropdownButtonFormField<CurrencyConfig>(
                      initialValue: _currency,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: [
                        for (final c in CurrencyConfig.presets)
                          DropdownMenuItem(value: c, child: Text(c.code)),
                      ],
                      onChanged: (c) {
                        if (c != null) setState(() => _currency = c);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _initialController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Already Saved (optional)',
                  suffixText: _currency.symbol,
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return null;
                  final parsed = MoneyAmount.tryParse(
                    text,
                    currency: _currency,
                  );
                  if (parsed == null || parsed.isNegative) {
                    return 'Enter 0 or a positive amount.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                leading: const Icon(Icons.flag_outlined, size: 20),
                title: const Text('Target Date (optional)'),
                trailing: Text(
                  _deadline == null
                      ? 'None'
                      : DateFormatters.formatFriendlyDate(
                          DateFormatters.toIsoDate(_deadline!),
                        ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: _pickDeadline,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final hex in _palette)
                    GestureDetector(
                      onTap: () => setState(() => _colorHex = hex),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: FinanceIcons.parseHexColor(hex),
                          shape: BoxShape.circle,
                          border: _colorHex == hex
                              ? Border.all(
                                  color: theme.colorScheme.onSurface,
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: _colorHex == hex
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submit,
                child: const Text('Create Goal'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
