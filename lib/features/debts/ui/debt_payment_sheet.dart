import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Result emitted when confirming a full or partial debt repayment.
final class DebtPaymentResult {
  const DebtPaymentResult({
    required this.amountMinor,
    required this.paidOn,
    this.walletId,
    required this.note,
  });

  final int amountMinor;
  final String paidOn;
  final int? walletId;
  final String note;
}

enum _PaymentMode { full, partial }

/// Sleek modal sheet for recording a full or partial repayment (with 25/50/75%
/// quick-pick chips, wallet link toggle, date picker, and note).
class DebtPaymentSheet extends StatefulWidget {
  const DebtPaymentSheet({
    super.key,
    required this.debt,
    required this.wallets,
  });

  final Debt debt;
  final List<Wallet> wallets;

  @override
  State<DebtPaymentSheet> createState() => _DebtPaymentSheetState();
}

class _DebtPaymentSheetState extends State<DebtPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late final CurrencyConfig _currency;
  late final int _remainingMinor;
  _PaymentMode _mode = _PaymentMode.full;
  DateTime _paidDate = DateTime.now();

  late bool _linkWallet;
  int? _walletId;

  @override
  void initState() {
    super.initState();
    _currency = CurrencyConfig.byCode(widget.debt.currencyCode);
    final rem = widget.debt.principalMinor - widget.debt.paidMinor;
    _remainingMinor = rem > 0 ? rem : widget.debt.principalMinor;
    _amountController.text = _plainDecimal(_remainingMinor, _currency);

    final prelinked = widget.debt.repaymentWalletId;
    if (prelinked != null && widget.wallets.any((w) => w.id == prelinked)) {
      _linkWallet = true;
      _walletId = prelinked;
    } else if (widget.wallets.isNotEmpty) {
      _linkWallet = false;
      _walletId = widget.wallets.first.id;
    } else {
      _linkWallet = false;
      _walletId = null;
    }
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

  void _applyPct(int pct) {
    final minor = (_remainingMinor * pct) ~/ 100;
    if (minor <= 0) return;
    setState(() {
      _mode = _PaymentMode.partial;
      _amountController.text = _plainDecimal(minor, _currency);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _paidDate = picked);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_mode == _PaymentMode.partial && !_formKey.currentState!.validate()) {
      return;
    }
    final amountMinor = _mode == _PaymentMode.full
        ? _remainingMinor
        : MoneyAmount.tryParse(
            _amountController.text.trim(),
            currency: _currency,
          )?.minorUnits;
    if (amountMinor == null || amountMinor <= 0) return;

    Navigator.of(context).pop(
      DebtPaymentResult(
        amountMinor: amountMinor,
        paidOn: DateFormatters.toIsoDate(_paidDate),
        walletId: _linkWallet && widget.wallets.isNotEmpty ? _walletId : null,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isBorrowed =
        DebtDirection.fromDb(widget.debt.direction) == DebtDirection.borrowed;
    final remainingFormatted = MoneyAmount(
      _remainingMinor,
    ).format(currency: _currency);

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
                isBorrowed
                    ? 'Pay ${widget.debt.personName}'
                    : 'Receive from ${widget.debt.personName}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Remaining: $remainingFormatted',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<_PaymentMode>(
                segments: const [
                  ButtonSegment(
                    value: _PaymentMode.full,
                    label: Text('Full Payment'),
                    icon: Icon(Icons.check_circle_outline_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: _PaymentMode.partial,
                    label: Text('Partial'),
                    icon: Icon(Icons.pie_chart_outline_rounded, size: 18),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (set) {
                  setState(() {
                    _mode = set.first;
                    if (_mode == _PaymentMode.full) {
                      _amountController.text = _plainDecimal(
                        _remainingMinor,
                        _currency,
                      );
                    }
                  });
                },
              ),
              if (_mode == _PaymentMode.partial) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    ActionChip(
                      label: const Text('25%'),
                      onPressed: () => _applyPct(25),
                    ),
                    ActionChip(
                      label: const Text('50%'),
                      onPressed: () => _applyPct(50),
                    ),
                    ActionChip(
                      label: const Text('75%'),
                      onPressed: () => _applyPct(75),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Partial Amount',
                    suffixText: _currency.symbol,
                  ),
                  validator: (v) {
                    final parsed = MoneyAmount.tryParse(
                      (v ?? '').trim(),
                      currency: _currency,
                    );
                    if (parsed == null || !parsed.isPositive) {
                      return 'Enter a positive payment amount.';
                    }
                    return null;
                  },
                ),
              ],
              if (widget.wallets.isNotEmpty) ...[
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
                          value: _linkWallet,
                          onChanged: (v) => setState(() => _linkWallet = v),
                          title: Text(
                            isBorrowed
                                ? 'Deduct from a wallet'
                                : 'Add to a wallet',
                          ),
                          subtitle: const Text(
                            'Records a matching transaction in Ledger.',
                          ),
                        ),
                        if (_linkWallet)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: _walletId,
                              decoration: const InputDecoration(
                                labelText: 'Wallet',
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
                              onChanged: (id) => setState(() => _walletId = id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                leading: const Icon(Icons.calendar_today_rounded, size: 20),
                title: const Text('Payment Date'),
                trailing: Text(
                  DateFormatters.formatFriendlyDate(
                    DateFormatters.toIsoDate(_paidDate),
                  ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: _pickDate,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'e.g. First installment, Bank transfer',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submit,
                child: Text(
                  _mode == _PaymentMode.full
                      ? 'Settle Full ($remainingFormatted)'
                      : 'Record Partial Payment',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
