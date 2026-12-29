import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Form for creating or editing a wallet, including predefined bank quick-picks
/// and linking a Card wallet directly to a parent Bank wallet.
class WalletFormScreen extends StatefulWidget {
  const WalletFormScreen({
    super.key,
    required this.walletRepository,
    this.editWalletId,
  });

  final WalletRepository walletRepository;
  final int? editWalletId;

  @override
  State<WalletFormScreen> createState() => _WalletFormScreenState();
}

class _WalletFormScreenState extends State<WalletFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController(text: '0');

  WalletType _type = WalletType.bank;
  late CurrencyConfig _currency;
  bool _linkToParent = false;
  int? _parentWalletId;
  String _colorHex = '#059669';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasTransactions = false;
  Wallet? _editingWallet;
  List<WalletWithBalances> _bankWallets = const [];

  static const List<String> _palette = [
    '#059669',
    '#2563EB',
    '#4F46E5',
    '#7C3AED',
    '#D97706',
    '#E11D48',
    '#0D9488',
    '#475569',
  ];

  bool get _isEditing => widget.editWalletId != null;

  @override
  void initState() {
    super.initState();
    _currency = context.read<AppPreferencesCubit>().state.currency;
    _initData();
  }

  Future<void> _initData() async {
    final all = await widget.walletRepository.getActiveWalletsWithBalances();
    // Only root Bank wallets are valid parents for a bank-linked Card.
    final banks = all
        .where(
          (w) => !w.isLinkedCard && w.wallet.type == WalletType.bank.dbValue,
        )
        .toList(growable: false);

    Wallet? editing;
    var hasTxs = false;
    var initialBalanceText = '0';

    if (widget.editWalletId != null) {
      editing = await widget.walletRepository.getById(widget.editWalletId!);
      if (editing != null) {
        hasTxs = await widget.walletRepository.hasTransactions(editing.id);
        final balances = await widget.walletRepository.getWalletBalances(
          editing.id,
        );
        final currency = CurrencyConfig.byCode(editing.defaultCurrencyCode);
        final currentMinor =
            balances[editing.defaultCurrencyCode]?.minorUnits ?? 0;
        initialBalanceText = _plainDecimal(currentMinor, currency);
      }
    }

    if (!mounted) return;
    setState(() {
      _bankWallets = banks;
      if (banks.isNotEmpty) {
        _parentWalletId = banks.first.wallet.id;
      }
      if (editing != null) {
        _editingWallet = editing;
        _hasTransactions = hasTxs;
        _nameController.text = editing.name;
        _type = WalletType.fromDb(editing.type);
        _currency = CurrencyConfig.byCode(editing.defaultCurrencyCode);
        _colorHex = editing.colorHex;
        _linkToParent = editing.linkedWalletId != null;
        _parentWalletId = editing.linkedWalletId;
        _balanceController.text = initialBalanceText;
      }
      _isLoading = false;
    });
  }

  static String _plainDecimal(int minor, CurrencyConfig currency) {
    final negative = minor < 0;
    final absMinor = minor.abs();
    final factor = currency.minorUnitsPerMajor;
    final sign = negative ? '-' : '';
    if (currency.decimalDigits == 0) return '$sign$absMinor';
    final whole = absMinor ~/ factor;
    final frac = (absMinor % factor).toString().padLeft(
      currency.decimalDigits,
      '0',
    );
    return '$sign$whole.$frac';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      if (_isEditing && _editingWallet != null) {
        int? updatedOpeningMinor;
        if (!_hasTransactions && _editingWallet!.linkedWalletId == null) {
          final parsed = MoneyAmount.tryParse(
            _balanceController.text.trim().isEmpty
                ? '0'
                : _balanceController.text.trim(),
            currency: _currency,
          );
          if (parsed == null) {
            throw StateError('Enter a valid balance.');
          }
          updatedOpeningMinor = parsed.minorUnits;
        }
        await widget.walletRepository.updateWallet(
          id: _editingWallet!.id,
          name: _nameController.text.trim(),
          colorHex: _colorHex,
          openingBalanceMinor: updatedOpeningMinor,
        );
      } else if (_type == WalletType.card && _linkToParent) {
        final parentId = _parentWalletId;
        if (parentId == null) {
          throw StateError('Select a bank wallet to link this card to.');
        }
        await widget.walletRepository.createLinkedCard(
          name: _nameController.text.trim(),
          parentWalletId: parentId,
          colorHex: _colorHex,
        );
      } else {
        final parsed = MoneyAmount.tryParse(
          _balanceController.text.trim().isEmpty
              ? '0'
              : _balanceController.text.trim(),
          currency: _currency,
        );
        if (parsed == null) {
          throw StateError('Enter a valid opening balance.');
        }
        await widget.walletRepository.createWallet(
          name: _nameController.text.trim(),
          type: _type,
          defaultCurrencyCode: _currency.code,
          initialBalances: {_currency.code: parsed.minorUnits},
          iconKey: FinanceIcons.iconKeyForWalletType(_type),
          colorHex: _colorHex,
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
    final canLinkCard =
        !_isEditing && _type == WalletType.card && _bankWallets.isNotEmpty;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Edit Wallet' : 'New Wallet')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Wallet' : 'New Wallet')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (!_isEditing) ...[
                  Text(
                    'Wallet Type',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final t in WalletType.values)
                        ChoiceChip(
                          avatar: Icon(FinanceIcons.forWalletType(t), size: 18),
                          label: Text(FinanceIcons.labelForWalletType(t)),
                          selected: _type == t,
                          onSelected: (_) {
                            setState(() {
                              _type = t;
                              if (t != WalletType.card) _linkToParent = false;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Wallet Name',
                    hintText: _type == WalletType.bank
                        ? 'Select a bank below or type a custom name'
                        : 'e.g. Cash, Edahabia Card, Emergency Savings',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Wallet name is required.';
                    }
                    return null;
                  },
                ),
                if (_type == WalletType.bank) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final bank in FinanceIcons.predefinedBanks)
                        ActionChip(
                          label: Text(bank),
                          onPressed: () {
                            setState(() => _nameController.text = bank);
                          },
                        ),
                    ],
                  ),
                ],
                if (canLinkCard) ...[
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: SwitchListTile(
                      value: _linkToParent,
                      onChanged: (v) => setState(() => _linkToParent = v),
                      title: const Text('Link directly to bank'),
                      subtitle: const Text(
                        'Card shares the bank balance automatically (e.g. Edahabia → CCP) with zero double-counting.',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (!_isEditing && _type == WalletType.card && _linkToParent) ...[
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _parentWalletId,
                    decoration: const InputDecoration(
                      labelText: 'Parent Bank',
                    ),
                    items: [
                      for (final bank in _bankWallets)
                        DropdownMenuItem(
                          value: bank.wallet.id,
                          child: Text(
                            '${bank.wallet.name} (${bank.wallet.defaultCurrencyCode})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _parentWalletId = v),
                  ),
                ] else if (!_linkToParent) ...[
                  if (!_isEditing) ...[
                    DropdownButtonFormField<CurrencyConfig>(
                      isExpanded: true,
                      initialValue: _currency,
                      decoration: const InputDecoration(
                        labelText: 'Default Currency',
                      ),
                      items: [
                        for (final c in CurrencyConfig.presets)
                          DropdownMenuItem(
                            value: c,
                            child: Text(
                              '${c.code} (${c.symbol}) — ${c.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _currency = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_isEditing && _hasTransactions)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.lock_outline_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        title: const Text('Balance locked'),
                        subtitle: const Text(
                          'Opening balance cannot be edited once transactions exist on this wallet.',
                        ),
                      ),
                    )
                  else
                    TextFormField(
                      controller: _balanceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Opening Balance',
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
                          return 'Enter 0 or a positive amount (${_currency.decimalDigits} decimals max).';
                        }
                        return null;
                      },
                    ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Accent Color',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final hex in _palette)
                      GestureDetector(
                        onTap: () => setState(() => _colorHex = hex),
                        child: Container(
                          width: 36,
                          height: 36,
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
                                  size: 18,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                  ],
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
                      : Text(
                          _isEditing
                              ? 'Save Changes'
                              : (_type == WalletType.card && _linkToParent
                                    ? 'Create Linked Card'
                                    : 'Create Wallet'),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
