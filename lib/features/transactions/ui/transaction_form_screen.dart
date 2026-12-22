import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Entry form for logging Income, Expense, or atomic Transfers (same-currency
/// or cross-currency) with linked-card awareness and inline category creation.
class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({
    super.key,
    required this.walletRepository,
    required this.categoryRepository,
    required this.transactionRepository,
  });

  final WalletRepository walletRepository;
  final CategoryRepository categoryRepository;
  final TransactionRepository transactionRepository;

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _convertedController = TextEditingController();
  final _noteController = TextEditingController();

  TransactionType _type = TransactionType.expense;
  List<Wallet> _wallets = const [];
  List<Category> _categories = const [];
  bool _isLoading = true;
  bool _isSaving = false;

  int? _walletId;
  int? _toWalletId;
  int? _categoryId;
  CurrencyConfig _currency = CurrencyConfig.defaultCurrency;
  CurrencyConfig _toCurrency = CurrencyConfig.defaultCurrency;
  bool _isCrossCurrency = false;
  DateTime _occurredDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final wallets = await widget.walletRepository.getActiveWallets();
    final categories = await widget.categoryRepository.getCategories();
    if (!mounted) return;

    setState(() {
      _wallets = wallets;
      _categories = categories;
      _isLoading = false;
      if (wallets.isNotEmpty) {
        _walletId ??= wallets.first.id;
        _currency = CurrencyConfig.byCode(wallets.first.defaultCurrencyCode);
        if (wallets.length > 1) {
          _toWalletId ??= wallets[1].id;
          _toCurrency = CurrencyConfig.byCode(wallets[1].defaultCurrencyCode);
        }
      }
      _syncDefaultCategory();
    });
  }

  void _syncDefaultCategory() {
    if (_type == TransactionType.transfer) {
      _categoryId = null;
      return;
    }
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final matching = _categories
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
    _amountController.dispose();
    _convertedController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _occurredDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _occurredDate = picked);
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final controller = TextEditingController();
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'New ${kind == CategoryKind.income ? 'Income' : 'Expense'} Category',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Category Name',
            hintText: 'e.g. Coffee, Internet, Consulting',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    final name = controller.text.trim();
    if (confirmed != true || name.isEmpty) return;

    final newId = await widget.categoryRepository.createCategory(
      name: name,
      kind: kind,
    );
    final refreshed = await widget.categoryRepository.getCategories();
    if (!mounted) return;
    setState(() {
      _categories = refreshed;
      _categoryId = newId;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final walletId = _walletId;
    if (walletId == null) return;

    final amount = MoneyAmount.tryParse(
      _amountController.text.trim(),
      currency: _currency,
    );
    if (amount == null || !amount.isPositive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a positive amount.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final dateIso = DateFormatters.toIsoDate(_occurredDate);
      if (_type == TransactionType.transfer) {
        final toId = _toWalletId;
        if (toId == null) {
          throw StateError('Select a destination wallet.');
        }
        int? convertedMinor;
        if (_isCrossCurrency && _toCurrency.code != _currency.code) {
          final converted = MoneyAmount.tryParse(
            _convertedController.text.trim(),
            currency: _toCurrency,
          );
          if (converted == null || !converted.isPositive) {
            throw StateError('Enter a valid received amount.');
          }
          convertedMinor = converted.minorUnits;
        }

        await widget.transactionRepository.recordTransfer(
          fromWalletId: walletId,
          toWalletId: toId,
          currencyCode: _currency.code,
          amountMinor: amount.minorUnits,
          toCurrencyCode: _isCrossCurrency ? _toCurrency.code : null,
          convertedAmountMinor: convertedMinor,
          occurredOn: dateIso,
          note: _noteController.text.trim(),
        );
      } else {
        await widget.transactionRepository.recordIncomeOrExpense(
          type: _type,
          walletId: walletId,
          currencyCode: _currency.code,
          amountMinor: amount.minorUnits,
          occurredOn: dateIso,
          categoryId: _categoryId,
          note: _noteController.text.trim(),
        );
      }

      if (mounted) context.pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('New Transaction')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_wallets.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New Transaction')),
        body: EmptyState(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Create a wallet first',
          message:
              'You need at least one wallet (Cash, Bank/CCP, Card, or Savings) before recording transactions.',
          action: FilledButton.icon(
            onPressed: () async {
              await context.push(AppRoutes.newWallet);
              await _loadData();
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create Wallet'),
          ),
        ),
      );
    }

    final filteredCategories = _categories
        .where(
          (c) =>
              c.kind ==
              (_type == TransactionType.income
                  ? CategoryKind.income.dbValue
                  : CategoryKind.expense.dbValue),
        )
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: const Text('New Transaction')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                SegmentedButton<TransactionType>(
                  segments: const [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text('Expense'),
                      icon: Icon(Icons.arrow_upward_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text('Income'),
                      icon: Icon(Icons.arrow_downward_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: TransactionType.transfer,
                      label: Text('Transfer'),
                      icon: Icon(Icons.swap_horiz_rounded, size: 18),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (set) {
                    setState(() {
                      _type = set.first;
                      _syncDefaultCategory();
                    });
                  },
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
                            return 'Enter a valid positive amount.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<CurrencyConfig>(
                        initialValue: _currency,
                        decoration: const InputDecoration(
                          labelText: 'Currency',
                        ),
                        items: [
                          for (final c in CurrencyConfig.presets)
                            DropdownMenuItem(value: c, child: Text(c.code)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _currency = v);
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
                    for (final w in _wallets)
                      DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          w.linkedWalletId != null
                              ? '${w.name} (Linked Card)'
                              : '${w.name} (${w.defaultCurrencyCode})',
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id == null) return;
                    final w = _wallets.firstWhere((e) => e.id == id);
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
                      for (final w in _wallets)
                        DropdownMenuItem(
                          value: w.id,
                          child: Text(
                            '${w.name} (${w.defaultCurrencyCode})',
                          ),
                        ),
                    ],
                    onChanged: (id) {
                      if (id == null) return;
                      final w = _wallets.firstWhere((e) => e.id == id);
                      setState(() {
                        _toWalletId = id;
                        _toCurrency = CurrencyConfig.byCode(
                          w.defaultCurrencyCode,
                        );
                        _isCrossCurrency = _toCurrency.code != _currency.code;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isCrossCurrency,
                    onChanged: (v) => setState(() => _isCrossCurrency = v),
                    title: const Text('Different receiving currency'),
                    subtitle: const Text(
                      'Specify the exact amount received in the destination currency.',
                    ),
                  ),
                  if (_isCrossCurrency) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _convertedController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Received Amount',
                              suffixText: _toCurrency.symbol,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: DropdownButtonFormField<CurrencyConfig>(
                            initialValue: _toCurrency,
                            decoration: const InputDecoration(
                              labelText: 'To Currency',
                            ),
                            items: [
                              for (final c in CurrencyConfig.presets)
                                DropdownMenuItem(value: c, child: Text(c.code)),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _toCurrency = v);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ] else ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Category',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showCreateCategoryDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final c in filteredCategories)
                        ChoiceChip(
                          avatar: Icon(
                            FinanceIcons.resolve(c.iconKey),
                            size: 16,
                            color: FinanceIcons.parseHexColor(c.colorHex),
                          ),
                          label: Text(c.name),
                          selected: _categoryId == c.id,
                          onSelected: (_) => setState(() => _categoryId = c.id),
                        ),
                    ],
                  ),
                ],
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
                  title: const Text('Date'),
                  trailing: Text(
                    DateFormatters.formatFriendlyDate(
                      DateFormatters.toIsoDate(_occurredDate),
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
                    hintText: 'Merchant, description, or reference',
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Transaction'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
