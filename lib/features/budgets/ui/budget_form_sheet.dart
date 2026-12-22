import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Result returned when the user saves a budget in [BudgetFormSheet].
final class BudgetFormResult {
  const BudgetFormResult({
    required this.categoryId,
    required this.currencyCode,
    required this.limitMinor,
    required this.alertThresholdPct,
  });

  final int categoryId;
  final String currencyCode;
  final int limitMinor;
  final int alertThresholdPct;
}

/// Modal sheet for creating or editing a monthly category budget.
class BudgetFormSheet extends StatefulWidget {
  const BudgetFormSheet({
    super.key,
    required this.categories,
    required this.defaultCurrency,
    this.existing,
  });

  final List<Category> categories;
  final CurrencyConfig defaultCurrency;
  final Budget? existing;

  @override
  State<BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends State<BudgetFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;

  late int _categoryId;
  late CurrencyConfig _currency;
  late int _thresholdPct;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _categoryId = existing?.categoryId ?? widget.categories.first.id;
    _currency = existing != null
        ? CurrencyConfig.byCode(existing.currencyCode)
        : widget.defaultCurrency;
    _thresholdPct = existing?.alertThresholdPct ?? 80;

    final initialText = existing != null
        ? _formatPlainDecimal(existing.limitMinor, _currency)
        : '';
    _limitController = TextEditingController(text: initialText);
  }

  static String _formatPlainDecimal(int minor, CurrencyConfig currency) {
    final factor = currency.minorUnitsPerMajor;
    if (currency.decimalDigits == 0) return minor.toString();
    final whole = minor ~/ factor;
    final frac = (minor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$whole.$frac';
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final parsed = MoneyAmount.tryParse(
      _limitController.text.trim(),
      currency: _currency,
    );
    if (parsed == null || !parsed.isPositive) return;

    Navigator.of(context).pop(
      BudgetFormResult(
        categoryId: _categoryId,
        currencyCode: _currency.code,
        limitMinor: parsed.minorUnits,
        alertThresholdPct: _thresholdPct,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existing != null;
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
                isEditing ? 'Edit Monthly Budget' : 'New Monthly Budget',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                initialValue: _categoryId,
                decoration: const InputDecoration(
                  labelText: 'Expense Category',
                ),
                items: [
                  for (final c in widget.categories)
                    DropdownMenuItem(
                      value: c.id,
                      child: Row(
                        children: [
                          Icon(
                            FinanceIcons.resolve(c.iconKey),
                            size: 18,
                            color: FinanceIcons.parseHexColor(c.colorHex),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(c.name),
                        ],
                      ),
                    ),
                ],
                onChanged: isEditing
                    ? null
                    : (id) {
                        if (id != null) setState(() => _categoryId = id);
                      },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _limitController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Monthly Limit',
                        suffixText: _currency.symbol,
                      ),
                      validator: (v) {
                        final parsed = MoneyAmount.tryParse(
                          (v ?? '').trim(),
                          currency: _currency,
                        );
                        if (parsed == null || !parsed.isPositive) {
                          return 'Enter a positive limit.';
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
                      onChanged: isEditing
                          ? null
                          : (c) {
                              if (c != null) setState(() => _currency = c);
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Alert Threshold',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$_thresholdPct%',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _thresholdPct.toDouble(),
                min: 50,
                max: 100,
                divisions: 10,
                label: '$_thresholdPct%',
                onChanged: (v) => setState(() => _thresholdPct = v.round()),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submit,
                child: Text(isEditing ? 'Update Budget' : 'Save Budget'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
