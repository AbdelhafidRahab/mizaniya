import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:mizaniya/core/global_fuctionality/data/models/app_preferences.dart';
import 'package:mizaniya/core/global_fuctionality/logic/app_preferences_cubit.dart';
import 'package:mizaniya/core/helpers/constants.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';
import 'package:mizaniya/core/money/currency_config.dart';
import 'package:mizaniya/core/theming/styles.dart';
import 'package:mizaniya/features/settings/data/backup_service.dart';

/// Preferences, offline CSV export, and atomic JSON backup/restore screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.backupService});

  final BackupService backupService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isBusy = false;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

  Future<void> _exportCsv() async {
    setState(() => _isBusy = true);
    try {
      final csv = await widget.backupService.exportTransactionsCsv();
      final fileName = 'mizaniya_transactions_${DateFormatters.todayIso()}.csv';
      await _saveOrShareTextFile(
        content: csv,
        suggestedName: fileName,
        mimeType: 'text/csv',
        typeLabel: 'CSV',
        extensions: const ['csv'],
      );
    } catch (e) {
      _showSnack('CSV export failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _isBusy = true);
    try {
      final json = await widget.backupService.exportBackupJson();
      final fileName = 'mizaniya_backup_${DateFormatters.todayIso()}.json';
      await _saveOrShareTextFile(
        content: json,
        suggestedName: fileName,
        mimeType: 'application/json',
        typeLabel: 'JSON',
        extensions: const ['json'],
      );
    } catch (e) {
      _showSnack('Backup export failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _saveOrShareTextFile({
    required String content,
    required String suggestedName,
    required String mimeType,
    required String typeLabel,
    required List<String> extensions,
  }) async {
    if (_isDesktop) {
      final location = await getSaveLocation(
        suggestedName: suggestedName,
        acceptedTypeGroups: [
          XTypeGroup(label: typeLabel, extensions: extensions),
        ],
      );
      if (location == null) return;
      final file = File(location.path);
      await file.writeAsString(content, encoding: utf8);
      _showSnack('Saved to ${location.path}');
      return;
    }

    final tmpDir = await getTemporaryDirectory();
    final file = File(p.join(tmpDir.path, suggestedName));
    await file.writeAsString(content, encoding: utf8);
    await Share.shareXFiles([XFile(file.path, mimeType: mimeType)]);
  }

  Future<void> _restoreBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore from Backup?'),
        content: const Text(
          'Restoring a JSON backup will replace all current local wallets, transactions, budgets, goals, and debts atomically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Choose File'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isBusy = true);
    try {
      final picked = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (picked == null) return;
      final raw = await picked.readAsString();
      await widget.backupService.importBackupJson(raw);
      _showSnack('Backup restored successfully.');
    } catch (e) {
      _showSnack('Restore failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocBuilder<AppPreferencesCubit, AppPreferences>(
        builder: (context, prefs) {
          final cubit = context.read<AppPreferencesCubit>();

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  const _SectionLabel(title: 'Appearance'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Theme Mode',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('System'),
                                icon: Icon(Icons.brightness_auto_rounded, size: 18),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light'),
                                icon: Icon(Icons.light_mode_rounded, size: 18),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                                icon: Icon(Icons.dark_mode_rounded, size: 18),
                              ),
                            ],
                            selected: {prefs.themeMode},
                            onSelectionChanged: (set) =>
                                cubit.setThemeMode(set.first),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionLabel(title: 'Finance Defaults'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.currency_exchange_rounded),
                          title: const Text('Default Currency'),
                          subtitle: Text(
                            '${prefs.currency.name} (${prefs.currency.symbol})',
                          ),
                          trailing: DropdownButton<CurrencyConfig>(
                            value: prefs.currency,
                            underline: const SizedBox.shrink(),
                            items: [
                              for (final c in CurrencyConfig.presets)
                                DropdownMenuItem(
                                  value: c,
                                  child: Text('${c.code} (${c.symbol})'),
                                ),
                            ],
                            onChanged: (c) {
                              if (c != null) cubit.setCurrency(c);
                            },
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.calendar_month_rounded),
                          title: const Text('Billing Cycle Start Day'),
                          subtitle: Text('Day ${prefs.firstDayOfMonth} of month'),
                          trailing: DropdownButton<int>(
                            value: prefs.firstDayOfMonth,
                            underline: const SizedBox.shrink(),
                            items: [
                              for (var d = 1; d <= 28; d++)
                                DropdownMenuItem(value: d, child: Text('$d')),
                            ],
                            onChanged: (d) {
                              if (d != null) cubit.setFirstDayOfMonth(d);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionLabel(title: 'Offline Data & Backup'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          enabled: !_isBusy,
                          leading: const Icon(Icons.table_view_rounded),
                          title: const Text('Export Transactions (CSV)'),
                          subtitle: const Text(
                            'Spreadsheet-ready ledger with exact decimal amounts.',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _exportCsv,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          enabled: !_isBusy,
                          leading: const Icon(Icons.download_rounded),
                          title: const Text('Export Full Backup (JSON)'),
                          subtitle: const Text(
                            'Complete offline snapshot of all wallets, cards, budgets, goals, and debts.',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _exportBackup,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          enabled: !_isBusy,
                          leading: const Icon(Icons.upload_file_rounded),
                          title: const Text('Restore from Backup (JSON)'),
                          subtitle: const Text(
                            'Atomically restore a previously exported Mizaniya backup.',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _restoreBackup,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionLabel(title: 'About'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.account_balance_wallet_rounded,
                            color: colorScheme.primary,
                          ),
                          title: const Text(AppConstants.appName),
                          subtitle: const Text(AppConstants.appTagline),
                          trailing: Text(
                            'v0.1.0',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: const Text('Open Source Licenses'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: AppConstants.appName,
                            applicationVersion: '0.1.0',
                            applicationLegalese: 'MIT License — 100% Free & Offline',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
