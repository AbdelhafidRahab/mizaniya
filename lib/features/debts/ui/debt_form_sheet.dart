import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/app_database.dart';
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
    this.initialWalletId,
    this.repaymentWalletId,
    required this.autoPay,
    this.dueDate,
    required this.note,
  });

  final String personName;
  final DebtDirection direction;
  final String currencyCode;
  final int principalMinor;
  final int? initialWalletId;
  final int? repaymentWalletId;
  final bool autoPay;
  final String? dueDate;
  final String note;
}

/// Modal bottom sheet for adding a lent or borrowed debt entry with optional
/// initial wallet transaction, repayment wallet link, and auto-pay on due date.
class DebtFormSheet extends StatefulWidget {
  const DebtFormSheet({
    super.key,
    required this.defaultCurrency,
    required this.wallets,
  });

  final CurrencyConfig defaultCurrency;
  final List<Wallet> wallets;

  @override
  State<DebtFormSheet> createState() => _DebtFormSheetState();
}

class _DebtFormSheetState extends State<DebtFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _personController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  DebtDirection _direction = DebtDirection.borrowed;
  late CurrencyConfig _currency;
  DateTime? _dueDate;

  bool _recordInitialWalletTx = false;
  int? _initialWalletId;

  bool _useRepaymentWallet = false;
  int? _repaymentWalletId;
  bool _autoPay = false;

  @override
  void initState() {
    super.initState();
    _currency = widget.defaultCurrency;
    if (widget.wallets.isNotEmpty) {
      _initialWalletId = widget.wallets.first.id;
      _repaymentWalletId = widget.wallets.first.id;
    }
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

    final hasWallets = widget.wallets.isNotEmpty;
    Navigator.of(context).pop(
      DebtFormResult(
        personName: _personController.text.trim(),
        direction: _direction,
        currencyCode: _currency.code,
        principalMinor: parsed.minorUnits,
        initialWalletId:
            hasWallets && _recordInitialWalletTx ? _initialWalletId : null,
        repaymentWalletId:
            hasWallets && _useRepaymentWallet ? _repaymentWalletId : null,
        autoPay: hasWallets && _useRepaymentWallet && _dueDate != null && _autoPay,
        dueDate: _dueDate != null ? DateFormatters.toIsoDate(_dueDate!) : null,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isBorrowed = _direction == DebtDirection.borrowed;
    final hasWallets = widget.wallets.isNotEmpty;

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
                    value: DebtDirection.borrowed,
                    label: Text('I owe'),
                    icon: Icon(Icons.arrow_upward_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: DebtDirection.lent,
                    label: Text('Owed to me'),
                    icon: Icon(Icons.arrow_downward_rounded, size: 18),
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
                      isExpanded: true,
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
              if (hasWallets) ...[
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _recordInitialWalletTx,
                          onChanged: (v) =>
                              setState(() => _recordInitialWalletTx = v),
                          title: Text(
                            isBorrowed
                                ? 'Add borrowed money to a wallet now'
                                : 'Deduct lent money from a wallet now',
                          ),
                          subtitle: Text(
                            isBorrowed
                                ? 'Off = already spent (create debt only).'
                                : 'Off = already given (create debt only).',
                          ),
                        ),
                        if (_recordInitialWalletTx)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: _initialWalletId,
                              decoration: InputDecoration(
                                labelText: isBorrowed
                                    ? 'Receive into Wallet'
                                    : 'Deduct from Wallet',
                              ),
                              items: [
                                for (final w in widget.wallets)
                                  DropdownMenuItem(
                                    value: w.id,
                                    child: Text(
                                      '${w.name} (${w.defaultCurrencyCode})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (id) =>
                                  setState(() => _initialWalletId = id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _useRepaymentWallet,
                          onChanged: (v) => setState(() {
                            _useRepaymentWallet = v;
                            if (!v) _autoPay = false;
                          }),
                          title: Text(
                            isBorrowed
                                ? 'Pay this debt from a wallet'
                                : 'Receive repayment into a wallet',
                          ),
                          subtitle: Text(
                            isBorrowed
                                ? 'Payments deduct automatically from this wallet.'
                                : 'Repayments credit automatically to this wallet.',
                          ),
                        ),
                        if (_useRepaymentWallet) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: _repaymentWalletId,
                              decoration: InputDecoration(
                                labelText: isBorrowed
                                    ? 'Repayment Wallet'
                                    : 'Destination Wallet',
                              ),
                              items: [
                                for (final w in widget.wallets)
                                  DropdownMenuItem(
                                    value: w.id,
                                    child: Text(
                                      '${w.name} (${w.defaultCurrencyCode})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (id) =>
                                  setState(() => _repaymentWalletId = id),
                            ),
                          ),
                          if (_dueDate != null)
                            SwitchListTile(
                              value: _autoPay,
                              onChanged: (v) => setState(() => _autoPay = v),
                              title: Text(
                                isBorrowed
                                    ? 'Auto-pay on due date'
                                    : 'Auto-receive on due date',
                              ),
                              subtitle: const Text(
                                'Settles remaining amount automatically when due.',
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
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
