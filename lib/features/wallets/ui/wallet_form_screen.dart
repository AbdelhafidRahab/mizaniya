import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/wallets/data/models/wallet_balance_summary.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Form for creating a standalone multi-currency wallet or a bank-linked card
class WalletFormScreen extends StatefulWidget {
  const WalletFormScreen({super.key, required this.walletRepository});

  final WalletRepository walletRepository;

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
  bool _isSaving = false;
  List<WalletWithBalances> _rootWallets = const [];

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

  @override
  void initState() {
    super.initState();
    _currency = context.read<AppPreferencesCubit>().state.currency;
    _loadParentCandidates();
  }

  Future<void> _loadParentCandidates() async {
    final all = await widget.walletRepository.getActiveWalletsWithBalances();
    if (!mounted) return;
    final roots = all.where((w) => !w.isLinkedCard).toList(growable: false);
    setState(() {
      _rootWallets = roots;
      if (roots.isNotEmpty) {
        _parentWalletId = roots.first.wallet.id;
      }
    });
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
      if (_type == WalletType.card && _linkToParent) {
        final parentId = _parentWalletId;
        if (parentId == null) {
          throw StateError('Select a bank account to link this card to.');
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
    final canLinkCard = _type == WalletType.card && _rootWallets.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('New Wallet')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Wallet / Account Name',
                    hintText: 'e.g. CCP Account, Edahabia Card, Cash',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Name is required.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Account Type',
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
                if (canLinkCard) ...[
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: SwitchListTile(
                      value: _linkToParent,
                      onChanged: (v) => setState(() => _linkToParent = v),
                      title: const Text('Link directly to bank account'),
                      subtitle: const Text(
                        'Card shares the bank balance automatically (e.g. Edahabia → CCP) with zero double-counting.',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (_type == WalletType.card && _linkToParent) ...[
                  DropdownButtonFormField<int>(
                    initialValue: _parentWalletId,
                    decoration: const InputDecoration(
                      labelText: 'Parent Bank Account',
                    ),
                    items: [
                      for (final root in _rootWallets)
                        DropdownMenuItem(
                          value: root.wallet.id,
                          child: Text(
                            '${root.wallet.name} (${root.wallet.defaultCurrencyCode})',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _parentWalletId = v),
                  ),
                ] else ...[
                  DropdownButtonFormField<CurrencyConfig>(
                    initialValue: _currency,
                    decoration: const InputDecoration(
                      labelText: 'Default Currency',
                    ),
                    items: [
                      for (final c in CurrencyConfig.presets)
                        DropdownMenuItem(
                          value: c,
                          child: Text('${c.code} (${c.symbol}) — ${c.name}'),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _currency = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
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
                      if (MoneyAmount.tryParse(text, currency: _currency) ==
                          null) {
                        return 'Enter a valid amount (${_currency.decimalDigits} decimals max).';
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
                          _type == WalletType.card && _linkToParent
                              ? 'Create Linked Card'
                              : 'Create Wallet',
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
