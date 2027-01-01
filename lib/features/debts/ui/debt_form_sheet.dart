import 'package:flutter/material.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';

/// Payload returned when saving a new or edited debt / loan record.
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

/// Modal bottom sheet for adding or editing a lent/borrowed debt entry.
/// When editing, displays an impact confirmation dialog before saving.
class DebtFormSheet extends StatefulWidget {
  const DebtFormSheet({
    super.key,
    required this.defaultCurrency,
    required this.wallets,
    this.existingDebt,
  });

  final CurrencyConfig defaultCurrency;
  final List<Wallet> wallets;
  final Debt? existingDebt;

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

  bool get _isEditing => widget.existingDebt != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingDebt;
    if (existing != null) {
      _direction = DebtDirection.fromDb(existing.direction);
      _currency = CurrencyConfig.byCode(existing.currencyCode);
      _personController.text = existing.personName;
      _amountController.text = _plainDecimal(existing.principalMinor, _currency);
      _noteController.text = existing.note;
      if (existing.dueDate != null) {
        _dueDate = DateFormatters.tryParseIsoDate(existing.dueDate!);
      }
      if (existing.repaymentWalletId != null &&
          widget.wallets.any((w) => w.id == existing.repaymentWalletId)) {
        _useRepaymentWallet = true;
        _repaymentWalletId = existing.repaymentWalletId;
        _autoPay = existing.autoPay;
      } else if (widget.wallets.isNotEmpty) {
        _repaymentWalletId = widget.wallets.first.id;
      }
    } else {
      _currency = widget.defaultCurrency;
      if (widget.wallets.isNotEmpty) {
        _initialWalletId = widget.wallets.first.id;
        _repaymentWalletId = widget.wallets.first.id;
      }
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

  String _walletName(int? id) {
    if (id == null) return 'None';
    for (final w in widget.wallets) {
      if (w.id == id) return w.name;
    }
    return 'Wallet';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final parsed = MoneyAmount.tryParse(
      _amountController.text.trim(),
      currency: _currency,
    );
    if (parsed == null || !parsed.isPositive) return;

    final hasWallets = widget.wallets.isNotEmpty;
    final nextRepaymentWalletId =
        hasWallets && _useRepaymentWallet ? _repaymentWalletId : null;
    final nextDueDate = _dueDate != null
        ? DateFormatters.toIsoDate(_dueDate!)
        : null;
    final nextAutoPay =
        nextRepaymentWalletId != null && nextDueDate != null && _autoPay;

    final result = DebtFormResult(
      personName: _personController.text.trim(),
      direction: _direction,
      currencyCode: _currency.code,
      principalMinor: parsed.minorUnits,
      initialWalletId: !_isEditing && hasWallets && _recordInitialWalletTx
          ? _initialWalletId
          : null,
      repaymentWalletId: nextRepaymentWalletId,
      autoPay: nextAutoPay,
      dueDate: nextDueDate,
      note: _noteController.text.trim(),
    );

    if (_isEditing) {
      final confirmed = await _confirmEditImpact(widget.existingDebt!, result);
      if (confirmed != true || !mounted) return;
    }

    if (mounted) Navigator.of(context).pop(result);
  }

  Future<bool?> _confirmEditImpact(Debt oldDebt, DebtFormResult next) {
    final oldCur = CurrencyConfig.byCode(oldDebt.currencyCode);
    final newCur = CurrencyConfig.byCode(next.currencyCode);
    final oldPrincipal = MoneyAmount(oldDebt.principalMinor);
    final newPrincipal = MoneyAmount(next.principalMinor);
    final paid = MoneyAmount(oldDebt.paidMinor);
    final newRemainingMinor = next.principalMinor - oldDebt.paidMinor;
    final newRemaining = MoneyAmount(
      newRemainingMinor > 0 ? newRemainingMinor : 0,
    );
    final willBeSettled = oldDebt.paidMinor >= next.principalMinor;

    final impacts = <String>[
      if (oldDebt.principalMinor != next.principalMinor ||
          oldDebt.currencyCode != next.currencyCode)
        '• Total amount: ${oldPrincipal.format(currency: oldCur)} → ${newPrincipal.format(currency: newCur)}',
      '• Already paid: ${paid.format(currency: newCur)}',
      '• New remaining balance: ${newRemaining.format(currency: newCur)}',
      if (!oldDebt.isSettled && willBeSettled)
        '• Status will change from Open → Settled (already paid covers the new amount).',
      if (oldDebt.isSettled && !willBeSettled)
        '• Status will reopen from Settled → Open.',
      if (oldDebt.direction != next.direction.dbValue)
        '• Direction changes to "${next.direction == DebtDirection.borrowed ? 'I owe' : 'Owed to me'}".',
      if (oldDebt.repaymentWalletId != next.repaymentWalletId)
        '• Linked wallet: ${_walletName(oldDebt.repaymentWalletId)} → ${_walletName(next.repaymentWalletId)}',
      if (oldDebt.autoPay != next.autoPay)
        '• Auto-settlement on due date: ${next.autoPay ? 'Enabled' : 'Disabled'}',
      '• Existing payment records and past wallet transactions will NOT be modified.',
    ];

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Debt Changes'),
        content: SingleChildScrollView(
          child: Text(
            'Here is what will happen after saving:\n\n${impacts.join('\n')}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm & Save'),
          ),
        ],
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
        0,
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
                _isEditing ? 'Edit Debt / Loan' : 'New Debt / Loan',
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
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _dueDate == null
                          ? 'None'
                          : DateFormatters.formatFriendlyDate(
                              DateFormatters.toIsoDate(_dueDate!),
                            ),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_dueDate != null)
                      IconButton(
                        tooltip: 'Clear due date',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _dueDate = null;
                          _autoPay = false;
                        }),
                        icon: const Icon(Icons.close_rounded, size: 16),
                      ),
                  ],
                ),
                onTap: _pickDueDate,
              ),
              if (hasWallets && !_isEditing) ...[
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
              ],
              if (hasWallets) ...[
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
                child: Text(
                  _isEditing ? 'Review & Save Changes' : 'Save Record',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
