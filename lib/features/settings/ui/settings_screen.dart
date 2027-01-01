import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  static const MethodChannel _fileSaverChannel = MethodChannel(
    'com.mizaniya.mizaniya/file_saver',
  );

  bool _isBusy = false;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Future<_ExportAction?> _chooseExportAction({
    required String title,
    required String formatLabel,
  }) {
    return showModalBottomSheet<_ExportAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Choose whether to save the $formatLabel file directly on this device or share it with another app.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    Icons.save_alt_rounded,
                    color: colorScheme.primary,
                  ),
                  title: const Text('Save to device'),
                  subtitle: Text(
                    'Pick a folder and save the $formatLabel file locally.',
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_ExportAction.save),
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    Icons.share_rounded,
                    color: colorScheme.primary,
                  ),
                  title: const Text('Share file'),
                  subtitle: Text(
                    'Send the $formatLabel file via messaging, email, or cloud apps.',
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_ExportAction.share),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportCsv() async {
    if (_isBusy) return;
    final action = await _chooseExportAction(
      title: 'Export Transactions (CSV)',
      formatLabel: 'CSV',
    );
    if (action == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final csv = await widget.backupService.exportTransactionsCsv();
      final fileName = 'mizaniya_transactions_${DateFormatters.todayIso()}.csv';
      await _saveOrShareTextFile(
        action: action,
        content: csv,
        suggestedName: fileName,
        mimeType: 'text/csv',
        typeLabel: 'CSV',
        extensions: const ['csv'],
      );
    } on MissingPluginException {
      _showSnack('Please rebuild the app to enable saving directly to device.');
    } catch (e) {
      _showSnack('CSV export failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportBackup() async {
    if (_isBusy) return;
    final action = await _chooseExportAction(
      title: 'Export Full Backup (JSON)',
      formatLabel: 'JSON',
    );
    if (action == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final json = await widget.backupService.exportBackupJson();
      final fileName = 'mizaniya_backup_${DateFormatters.todayIso()}.json';
      await _saveOrShareTextFile(
        action: action,
        content: json,
        suggestedName: fileName,
        mimeType: 'application/json',
        typeLabel: 'JSON',
        extensions: const ['json'],
      );
    } on MissingPluginException {
      _showSnack('Please rebuild the app to enable saving directly to device.');
    } catch (e) {
      _showSnack('Backup export failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _saveOrShareTextFile({
    required _ExportAction action,
    required String content,
    required String suggestedName,
    required String mimeType,
    required String typeLabel,
    required List<String> extensions,
  }) async {
    if (action == _ExportAction.save) {
      if (_isAndroid) {
        final saved = await _fileSaverChannel.invokeMethod<bool>('saveFile', {
          'fileName': suggestedName,
          'mimeType': mimeType,
          'content': content,
        });
        if (saved == true) _showSnack('$typeLabel saved to device.');
        return;
      }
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
                            'v0.3.0',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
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

enum _ExportAction { save, share }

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
