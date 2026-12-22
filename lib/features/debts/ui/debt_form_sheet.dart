import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Payload returned when saving a new debt or loan record.
final class DebtFormResult {
  const DebtFormResult({
    required this.personName,
    required this.direction,
    required this.currencyCode,
    required this.principalMinor,
    this.dueDate,
    required this.note,
  });

  final String personName;
  final DebtDirection direction;
  final String currencyCode;
  final int principalMinor;
  final String? dueDate;
  final String note;
}

/// Modal bottom sheet for adding a lent or borrowed debt entry.
class DebtFormSheet extends StatefulWidget {
  const DebtFormSheet({super.key, required this.defaultCurrency});

  final CurrencyConfig defaultCurrency;

  @override
  State<DebtFormSheet> createState() => _DebtFormSheetState();
}

class _DebtFormSheetState extends State<DebtFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _personController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  DebtDirection _direction = DebtDirection.lent;
  late CurrencyConfig _currency;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    _currency = widget.defaultCurrency;
  }

  @override
  void dispose() {
    _personController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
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
      DebtFormResult(
        personName: _personController.text.trim(),
        direction: _direction,
        currencyCode: _currency.code,
        principalMinor: parsed.minorUnits,
        dueDate: _dueDate != null ? DateFormatters.toIsoDate(_dueDate!) : null,
        note: _noteController.text.trim(),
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
                'New Debt / Loan',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<DebtDirection>(
                segments: const [
                  ButtonSegment(
                    value: DebtDirection.lent,
                    label: Text('Owed to me'),
                    icon: Icon(Icons.arrow_downward_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: DebtDirection.borrowed,
                    label: Text('I owe'),
                    icon: Icon(Icons.arrow_upward_rounded, size: 18),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: (set) =>
                    setState(() => _direction = set.first),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _personController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Person / Counterparty',
                  hintText: 'e.g. Karim, Family, Bank Loan',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Name is required.'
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
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                leading: const Icon(Icons.calendar_today_rounded, size: 20),
                title: const Text('Due Date (optional)'),
                trailing: Text(
                  _dueDate == null
                      ? 'None'
                      : DateFormatters.formatFriendlyDate(
                          DateFormatters.toIsoDate(_dueDate!),
                        ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: _pickDueDate,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Reason or agreement details',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submit,
                child: const Text('Save Record'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
