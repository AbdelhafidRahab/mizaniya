import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Result payload emitted when saving a new recurring rule.
final class RecurringFormResult {
  const RecurringFormResult({
    required this.title,
    required this.type,
    required this.currencyCode,
    required this.amountMinor,
    required this.walletId,
    this.toWalletId,
    this.categoryId,
    required this.cadence,
    required this.interval,
    required this.nextRunDate,
    required this.autoPost,
  });

  final String title;
  final TransactionType type;
  final String currencyCode;
  final int amountMinor;
  final int walletId;
  final int? toWalletId;
  final int? categoryId;
  final RecurringCadence cadence;
  final int interval;
  final String nextRunDate;
  final bool autoPost;
}

/// Modal bottom sheet for creating or editing a recurring income, expense, or
/// transfer rule.
class RecurringFormSheet extends StatefulWidget {
  const RecurringFormSheet({
    super.key,
    required this.wallets,
    required this.categories,
    this.existingRule,
  });

  final List<Wallet> wallets;
  final List<Category> categories;
  final RecurringRule? existingRule;

  @override
  State<RecurringFormSheet> createState() => _RecurringFormSheetState();
}

class _RecurringFormSheetState extends State<RecurringFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();

  TransactionType _type = TransactionType.expense;
  RecurringCadence _cadence = RecurringCadence.monthly;
  late int _walletId;
  int? _toWalletId;
  int? _categoryId;
  late CurrencyConfig _currency;
  DateTime _nextRunDate = DateTime.now();
  bool _autoPost = true;

  bool get _isEditing => widget.existingRule != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRule;
    if (existing != null) {
      _type = TransactionType.fromDb(existing.type);
      _cadence = RecurringCadence.fromDb(existing.cadence);
      _currency = CurrencyConfig.byCode(existing.currencyCode);
      _titleController.text = existing.title;
      _amountController.text = _plainDecimal(existing.amountMinor, _currency);
      _walletId = widget.wallets.any((w) => w.id == existing.walletId)
          ? existing.walletId
          : widget.wallets.first.id;
      if (existing.toWalletId != null &&
          widget.wallets.any((w) => w.id == existing.toWalletId)) {
        _toWalletId = existing.toWalletId;
      } else if (widget.wallets.length > 1) {
        _toWalletId = widget.wallets[1].id;
      }
      _categoryId = existing.categoryId;
      _nextRunDate =
          DateFormatters.tryParseIsoDate(existing.nextRunDate) ??
          DateTime.now();
      _autoPost = existing.autoPost;
    } else {
      _walletId = widget.wallets.first.id;
      _currency = CurrencyConfig.byCode(
        widget.wallets.first.defaultCurrencyCode,
      );
      if (widget.wallets.length > 1) {
        _toWalletId = widget.wallets[1].id;
      }
    }
    _syncCategory();
  }

  static String _plainDecimal(int minor, CurrencyConfig currency) {
    final factor = currency.minorUnitsPerMajor;
    if (currency.decimalDigits == 0) return minor.toString();
    final whole = minor ~/ factor;
    final frac = (minor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$whole.$frac';
  }

  void _syncCategory() {
    if (_type == TransactionType.transfer) {
      _categoryId = null;
      return;
    }
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final matching = widget.categories
        .where((c) => c.kind == kind.dbValue)
        .toList(growable: false);
    if (matching.isEmpty) {
      _categoryId = null;
      return;
    }
    if (!matching.any((c) => c.id == _categoryId)) {
      _categoryId = matching.first.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextRunDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _nextRunDate = picked);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final parsed = MoneyAmount.tryParse(
      _amountController.text.trim(),
      currency: _currency,
    );
    if (parsed == null || !parsed.isPositive) return;

    Navigator.of(context).pop(
      RecurringFormResult(
        title: _titleController.text.trim(),
        type: _type,
        currencyCode: _currency.code,
        amountMinor: parsed.minorUnits,
        walletId: _walletId,
        toWalletId: _type == TransactionType.transfer ? _toWalletId : null,
        categoryId: _type == TransactionType.transfer ? null : _categoryId,
        cadence: _cadence,
        interval: 1,
        nextRunDate: DateFormatters.toIsoDate(_nextRunDate),
        autoPost: _autoPost,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final matchingCats = widget.categories
        .where(
          (c) =>
              c.kind ==
              (_type == TransactionType.income
                  ? CategoryKind.income.dbValue
                  : CategoryKind.expense.dbValue),
        )
        .toList(growable: false);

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
                _isEditing ? 'Edit Recurring Rule' : 'New Recurring Rule',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Expense'),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Income'),
                  ),
                  ButtonSegment(
                    value: TransactionType.transfer,
                    label: Text('Transfer'),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (set) {
                  setState(() {
                    _type = set.first;
                    _syncCategory();
                  });
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Monthly Salary, Rent, Fiber Internet',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Title is required.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Amount',
                        suffixText: _currency.symbol,
                      ),
                      validator: (v) {
                        final parsed = MoneyAmount.tryParse(
                          (v ?? '').trim(),
                          currency: _currency,
                        );
                        if (parsed == null || !parsed.isPositive) {
                          return 'Enter a positive amount.';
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
              DropdownButtonFormField<int>(
                initialValue: _walletId,
                decoration: InputDecoration(
                  labelText: _type == TransactionType.transfer
                      ? 'From Wallet'
                      : 'Wallet / Card',
                ),
                items: [
                  for (final w in widget.wallets)
                    DropdownMenuItem(value: w.id, child: Text(w.name)),
                ],
                onChanged: (id) {
                  if (id == null) return;
                  final w = widget.wallets.firstWhere((e) => e.id == id);
                  setState(() {
                    _walletId = id;
                    _currency = CurrencyConfig.byCode(w.defaultCurrencyCode);
                  });
                },
              ),
              if (_type == TransactionType.transfer) ...[
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  initialValue: _toWalletId,
                  decoration: const InputDecoration(labelText: 'To Wallet'),
                  items: [
                    for (final w in widget.wallets)
                      DropdownMenuItem(value: w.id, child: Text(w.name)),
                  ],
                  onChanged: (id) => setState(() => _toWalletId = id),
                ),
              ] else if (matchingCats.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in matchingCats)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (id) => setState(() => _categoryId = id),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<RecurringCadence>(
                initialValue: _cadence,
                decoration: const InputDecoration(labelText: 'Repeat'),
                items: const [
                  DropdownMenuItem(
                    value: RecurringCadence.daily,
                    child: Text('Daily'),
                  ),
                  DropdownMenuItem(
                    value: RecurringCadence.weekly,
                    child: Text('Weekly'),
                  ),
                  DropdownMenuItem(
                    value: RecurringCadence.monthly,
                    child: Text('Monthly'),
                  ),
                  DropdownMenuItem(
                    value: RecurringCadence.yearly,
                    child: Text('Yearly'),
                  ),
                ],
                onChanged: (c) {
                  if (c != null) setState(() => _cadence = c);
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
                leading: const Icon(Icons.event_repeat_rounded, size: 20),
                title: const Text('Next Due Date'),
                trailing: Text(
                  DateFormatters.formatFriendlyDate(
                    DateFormatters.toIsoDate(_nextRunDate),
                  ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: _pickDate,
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoPost,
                onChanged: (v) => setState(() => _autoPost = v),
                title: const Text('Auto-post on due date'),
                subtitle: const Text(
                  'Turn off to confirm manually before posting.',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submit,
                child: Text(_isEditing ? 'Save Changes' : 'Save Recurring Rule'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
