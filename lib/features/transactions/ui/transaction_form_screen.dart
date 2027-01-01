import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/helpers/finance_icons.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/money/insufficient_funds_exception.dart';
import 'package:mizaniya/core/money/money_amount.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/core/theming/colors.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/core/widgets/empty_state.dart';
import 'package:mizaniya/features/debts/data/repos/debt_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/category_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/template_repository.dart';
import 'package:mizaniya/features/transactions/data/repos/transaction_repository.dart';
import 'package:mizaniya/features/wallets/data/repos/wallet_repository.dart';

/// Entry form for logging Income, Expense, or atomic Transfers (same-currency
/// or cross-currency) with Quick Templates dropdown, always-available quantity
/// multiplier, and full category management.
class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({
    super.key,
    required this.walletRepository,
    required this.categoryRepository,
    required this.transactionRepository,
    required this.debtRepository,
    required this.templateRepository,
  });

  final WalletRepository walletRepository;
  final CategoryRepository categoryRepository;
  final TransactionRepository transactionRepository;
  final DebtRepository debtRepository;
  final TemplateRepository templateRepository;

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
  List<TransactionTemplate> _templates = const [];
  TransactionTemplate? _selectedTemplate;
  int _quantity = 1;
  bool _saveAsTemplate = false;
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
    _amountController.addListener(_onAmountChanged);
    _loadData();
  }

  void _onAmountChanged() {
    if (mounted && _quantity > 1) {
      setState(() {});
    }
  }

  Future<void> _loadData() async {
    final wallets = await widget.walletRepository.getActiveWallets();
    final categories = await widget.categoryRepository.getCategories();
    final templates = await widget.templateRepository.getTemplates();
    if (!mounted) return;

    setState(() {
      _wallets = wallets;
      _categories = categories;
      _templates = templates;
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

  void _selectTemplateById(int? templateId) {
    if (templateId == null) {
      setState(() {
        _selectedTemplate = null;
        _quantity = 1;
      });
      return;
    }
    final template = _templates.firstWhere((t) => t.id == templateId);
    final currency = CurrencyConfig.byCode(template.currencyCode);
    setState(() {
      _selectedTemplate = template;
      _quantity = 1;
      _saveAsTemplate = false;
      _type = TransactionType.fromDb(template.type);
      _currency = currency;
      if (template.walletId != null &&
          _wallets.any((w) => w.id == template.walletId)) {
        _walletId = template.walletId;
      }
      if (template.categoryId != null &&
          _categories.any((c) => c.id == template.categoryId)) {
        _categoryId = template.categoryId;
      } else {
        _syncDefaultCategory();
      }
      _amountController.text = _plainDecimal(
        template.unitAmountMinor,
        currency,
      );
      _noteController.text = template.name;
    });
  }

  void _updateQuantity(int nextQty) {
    if (nextQty < 1 || nextQty > 999) return;
    setState(() => _quantity = nextQty);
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

  Future<void> _deleteTemplate(TransactionTemplate template) async {
    await widget.templateRepository.deleteTemplate(template.id);
    final refreshed = await widget.templateRepository.getTemplates();
    if (!mounted) return;
    setState(() {
      _templates = refreshed;
      if (_selectedTemplate?.id == template.id) {
        _selectedTemplate = null;
      }
    });
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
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

  Future<void> _showCategoryEditorSheet({Category? existing}) async {
    final isEdit = existing != null;
    final kind = existing != null
        ? CategoryKind.fromDb(existing.kind)
        : (_type == TransactionType.income
              ? CategoryKind.income
              : CategoryKind.expense);
    final nameController = TextEditingController(text: existing?.name ?? '');
    final searchController = TextEditingController();
    var selectedIconKey =
        existing?.iconKey ??
        (kind == CategoryKind.income ? 'payments' : 'shopping_cart');
    var selectedColorHex =
        existing?.colorHex ?? FinanceIcons.categoryColors.first;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final theme = Theme.of(context);
            final icons = FinanceIcons.searchCategoryIcons(
              searchController.text,
            );
            final accent = FinanceIcons.parseHexColor(selectedColorHex);
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg + bottomInset,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Icon(
                            FinanceIcons.resolve(selectedIconKey),
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            isEdit
                                ? 'Edit Category'
                                : 'New ${kind == CategoryKind.income ? 'Income' : 'Expense'} Category',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: nameController,
                      autofocus: !isEdit,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Category Name',
                        hintText: 'e.g. Coffee, Internet, Consulting',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Color',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final hex in FinanceIcons.categoryColors)
                          GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedColorHex = hex),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: FinanceIcons.parseHexColor(hex),
                                shape: BoxShape.circle,
                                border: selectedColorHex == hex
                                    ? Border.all(
                                        color: theme.colorScheme.onSurface,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: selectedColorHex == hex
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
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: searchController,
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        hintText:
                            'Search ${FinanceIcons.catalogCount}+ icons (e.g. coffee, car, book)...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 200,
                      child: icons.isEmpty
                          ? Center(
                              child: Text(
                                'No icons match "${searchController.text}".',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            )
                          : GridView.builder(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 6,
                                    mainAxisSpacing: AppSpacing.xs,
                                    crossAxisSpacing: AppSpacing.xs,
                                  ),
                              itemCount: icons.length > 180
                                  ? 180
                                  : icons.length,
                              itemBuilder: (context, index) {
                                final key = icons[index];
                                final isSelected = key == selectedIconKey;
                                return Tooltip(
                                  message: key.replaceAll('_', ' '),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.md,
                                    ),
                                    onTap: () => setModalState(
                                      () => selectedIconKey = key,
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? accent.withValues(alpha: 0.18)
                                            : theme.colorScheme.surface,
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.md,
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? accent
                                              : theme.colorScheme.outline,
                                          width: isSelected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Icon(
                                        FinanceIcons.resolve(key),
                                        size: 22,
                                        color: isSelected
                                            ? accent
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      child: Text(isEdit ? 'Save Changes' : 'Create Category'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    final name = nameController.text.trim();
    if (confirmed != true || name.isEmpty) return;

    if (isEdit) {
      await widget.categoryRepository.updateCategory(
        id: existing.id,
        name: name,
        iconKey: selectedIconKey,
        colorHex: selectedColorHex,
      );
      final refreshed = await widget.categoryRepository.getCategories();
      if (!mounted) return;
      setState(() => _categories = refreshed);
    } else {
      final newId = await widget.categoryRepository.createCategory(
        name: name,
        kind: kind,
        iconKey: selectedIconKey,
        colorHex: selectedColorHex,
      );
      final refreshed = await widget.categoryRepository.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = refreshed;
        _categoryId = newId;
      });
    }
  }

  Future<void> _showManageCategoriesSheet() async {
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final cats = _categories
                .where((c) => c.kind == kind.dbValue)
                .toList(growable: false);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Manage ${kind == CategoryKind.income ? 'Income' : 'Expense'} Categories',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            Navigator.of(sheetContext).pop();
                            await _showCategoryEditorSheet();
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('New'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 380),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: cats.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final cat = cats[index];
                          final accent = FinanceIcons.parseHexColor(
                            cat.colorHex,
                          );
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                              ),
                              child: Icon(
                                FinanceIcons.resolve(cat.iconKey),
                                size: 18,
                                color: accent,
                              ),
                            ),
                            title: Text(
                              cat.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) async {
                                if (action == 'edit') {
                                  Navigator.of(sheetContext).pop();
                                  await _showCategoryEditorSheet(existing: cat);
                                } else if (action == 'delete') {
                                  final deleted = await _confirmDeleteCategory(
                                    cat,
                                  );
                                  if (deleted && sheetContext.mounted) {
                                    setSheetState(() {});
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit category'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    'Delete category',
                                    style: TextStyle(color: AppColors.error),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<bool> _confirmDeleteCategory(Category cat) async {
    final usage = await widget.categoryRepository.countCategoryUsage(cat.id);
    if (!mounted) return false;

    final impactLines = <String>[
      if (usage.transactions > 0)
        '• ${usage.transactions} past transaction${usage.transactions == 1 ? '' : 's'} will remain in your Ledger without a category.',
      if (usage.budgets > 0)
        '• ${usage.budgets} monthly budget${usage.budgets == 1 ? '' : 's'} for this category will be removed.',
      if (usage.transactions == 0 && usage.budgets == 0)
        '• No transactions or budgets currently use this category.',
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${cat.name}"?'),
        content: Text(
          'What will happen:\n${impactLines.join('\n')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;

    await widget.categoryRepository.deleteCategory(cat.id);
    final refreshed = await widget.categoryRepository.getCategories();
    if (!mounted) return false;
    setState(() {
      _categories = refreshed;
      _syncDefaultCategory();
    });
    return true;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final walletId = _walletId;
    if (walletId == null) return;

    final unitAmount = MoneyAmount.tryParse(
      _amountController.text.trim(),
      currency: _currency,
    );
    if (unitAmount == null || !unitAmount.isPositive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a positive amount.')),
      );
      return;
    }

    final effectiveQty = _type == TransactionType.transfer ? 1 : _quantity;
    final totalAmount = MoneyAmount(unitAmount.minorUnits * effectiveQty);
    final rawName = _noteController.text.trim();
    final savedNote = effectiveQty > 1
        ? '$rawName ($effectiveQty× ${unitAmount.format(currency: _currency)})'
        : rawName;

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
          amountMinor: unitAmount.minorUnits,
          toCurrencyCode: _isCrossCurrency ? _toCurrency.code : null,
          convertedAmountMinor: convertedMinor,
          occurredOn: dateIso,
          note: rawName,
        );
      } else {
        await widget.transactionRepository.recordIncomeOrExpense(
          type: _type,
          walletId: walletId,
          currencyCode: _currency.code,
          amountMinor: totalAmount.minorUnits,
          occurredOn: dateIso,
          categoryId: _categoryId,
          note: savedNote,
        );
        if (_saveAsTemplate) {
          // Always save template with unit price & base name so future
          // multiplications stay exact.
          await widget.templateRepository.createTemplate(
            name: rawName,
            type: _type,
            currencyCode: _currency.code,
            unitAmountMinor: unitAmount.minorUnits,
            walletId: walletId,
            categoryId: _categoryId,
          );
        }
      }

      if (mounted) context.pop(true);
    } on InsufficientFundsException catch (e) {
      if (!mounted) return;
      await _handleInsufficientFunds(e, totalAmount, savedNote);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleInsufficientFunds(
    InsufficientFundsException error,
    MoneyAmount amount,
    String savedNote,
  ) async {
    final isExpense = _type == TransactionType.expense;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Insufficient Balance'),
        content: Text(
          '${error.walletName} only has ${error.formattedAvailable} available, '
          'which is not enough for ${error.formattedRequested}.\n\n'
          'Wallet balances cannot go negative. You can save this expense directly '
          'as a debt (with its category), or go to Plan → Debts to record a loan first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop('go_debts'),
            child: const Text('Go to Debts'),
          ),
          if (isExpense)
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('save_debt'),
              child: const Text('Save as Debt'),
            ),
        ],
      ),
    );

    if (!mounted) return;
    if (action == 'go_debts') {
      context.pop();
      context.go(AppRoutes.plan);
      return;
    }

    if (action == 'save_debt') {
      final personController = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Save Expense as Debt'),
          content: TextField(
            controller: personController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Owed to (Person / Store)',
              hintText: 'e.g. Grocery Store, Karim',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save Debt'),
            ),
          ],
        ),
      );
      final person = personController.text.trim();
      if (confirmed != true || person.isEmpty || !mounted) return;

      await widget.debtRepository.createDebt(
        personName: person,
        direction: DebtDirection.borrowed,
        currencyCode: _currency.code,
        principalMinor: amount.minorUnits,
        categoryId: _categoryId,
        note: savedNote,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saved as debt with category under Plan → Debts.'),
        ),
      );
      context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
              'You need at least one wallet (Cash, Bank, Card, or Savings) before recording transactions.',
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

    final parsedUnit = MoneyAmount.tryParse(
      _amountController.text.trim(),
      currency: _currency,
    );
    final computedTotal = parsedUnit != null && parsedUnit.isPositive
        ? MoneyAmount(parsedUnit.minorUnits * _quantity)
        : null;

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
                if (_templates.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          isExpanded: true,
                          initialValue: _selectedTemplate?.id,
                          decoration: const InputDecoration(
                            labelText: 'Quick Template (optional)',
                            prefixIcon: Icon(Icons.bolt_rounded, size: 20),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('None (custom entry)'),
                            ),
                            for (final tpl in _templates)
                              DropdownMenuItem<int?>(
                                value: tpl.id,
                                child: Text(
                                  '${tpl.name} • ${MoneyAmount(tpl.unitAmountMinor).format(currency: CurrencyConfig.byCode(tpl.currencyCode))}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _selectTemplateById,
                        ),
                      ),
                      if (_selectedTemplate != null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: 'Delete selected template',
                          onPressed: () => _deleteTemplate(_selectedTemplate!),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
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
                      if (_type == TransactionType.transfer) {
                        _quantity = 1;
                      }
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
                          labelText:
                              _type != TransactionType.transfer && _quantity > 1
                              ? 'Unit Price'
                              : 'Amount',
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
                        isExpanded: true,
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
                if (_type != TransactionType.transfer) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Quantity Multiplier',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Decrease quantity',
                                onPressed: _quantity > 1
                                    ? () => _updateQuantity(_quantity - 1)
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text(
                                '${_quantity}x',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Increase quantity',
                                onPressed: () => _updateQuantity(_quantity + 1),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                          if (_quantity > 1 && computedTotal != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '$_quantity × ${parsedUnit!.format(currency: _currency)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                  Text(
                                    'Total: ${computedTotal.format(currency: _currency)}',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  isExpanded: true,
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
                          overflow: TextOverflow.ellipsis,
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
                    isExpanded: true,
                    initialValue: _toWalletId,
                    decoration: const InputDecoration(labelText: 'To Wallet'),
                    items: [
                      for (final w in _wallets)
                        DropdownMenuItem(
                          value: w.id,
                          child: Text(
                            '${w.name} (${w.defaultCurrencyCode})',
                            overflow: TextOverflow.ellipsis,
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
                            isExpanded: true,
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
                    children: [
                      Expanded(
                        child: Text(
                          'Category',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showManageCategoriesSheet,
                        icon: const Icon(Icons.more_vert_rounded, size: 18),
                        label: const Text('Manage'),
                      ),
                      TextButton.icon(
                        onPressed: () => _showCategoryEditorSheet(),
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
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'e.g. Yogurt, Supermarket, Monthly Salary',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Transaction name is required.';
                    }
                    return null;
                  },
                ),
                if (_type != TransactionType.transfer) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _saveAsTemplate,
                    onChanged: (v) => setState(() => _saveAsTemplate = v),
                    title: const Text('Save as Quick Template'),
                    subtitle: Text(
                      _quantity > 1 && parsedUnit != null
                          ? 'Saves unit price (${parsedUnit.format(currency: _currency)}) for quick reuse.'
                          : 'Reuse this item with a quantity multiplier next time.',
                    ),
                  ),
                ],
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
                          _type != TransactionType.transfer &&
                                  _quantity > 1 &&
                                  computedTotal != null
                              ? 'Save (${computedTotal.format(currency: _currency)})'
                              : 'Save Transaction',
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
