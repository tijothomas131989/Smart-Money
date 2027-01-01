import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/backup/auto_backup_service.dart';
import '../../../core/backup/legacy_backup_codec.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../settings/presentation/profile_and_backup_widgets.dart';

class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  final _passCtrl = TextEditingController();
  final _restoreJsonCtrl = TextEditingController();
  List<BackupRecordEntity> _history = const [];
  bool _autoEnabled = true;
  String? _lastAutoDate;
  String? _lastAutoPath;
  bool _busy = false;
  String? _statusMsg;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  @override
  void dispose() {
    _passCtrl.dispose();
    _restoreJsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadState() async {
    final repo = ref.read(smartMoneyRepositoryProvider);
    final histRes = await repo.getBackupHistory();
    final prefs = (await repo.getPreferences()).valueOrNull ?? const {};
    if (!mounted) return;
    setState(() {
      _history = histRes.valueOrNull ?? const [];
      _autoEnabled = prefs[AutoBackupService.prefAutoEnabled] != 'false';
      _lastAutoDate = prefs[AutoBackupService.prefLastDate];
      _lastAutoPath = prefs[AutoBackupService.prefLastPath];
    });
  }

  Future<void> _exportPortableJson() async {
    final snap = ref.read(financialSnapshotProvider).value;
    if (snap == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _statusMsg = null;
    });
    final jsonText = LegacyBackupCodec.exportSnapshotToJson(snap);
    final fileName = LegacyBackupCodec.buildBackupFileName(DateTime.now());
    await ref
        .read(smartMoneyRepositoryProvider)
        .recordBackupEvent(
          BackupRecordEntity(
            id: const Uuid().v4(),
            operation: 'backup',
            fileName: fileName,
            schemaVersion: 1,
            checksumSha256: 'json-portable',
            encrypted: false,
            status: 'success',
            createdAt: DateTime.now().toUtc(),
          ),
        );
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(jsonText)),
            mimeType: 'application/json',
            name: fileName,
          ),
        ],
        subject: 'Smart Money Backup ($fileName)',
      ),
    );
    await _loadState();
    if (mounted) {
      setState(() {
        _busy = false;
        _statusMsg = 'Portable JSON backup exported ($fileName).';
      });
    }
  }

  Future<void> _runAutoBackupNow() async {
    final snap = ref.read(financialSnapshotProvider).value;
    if (snap == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _statusMsg = null;
    });
    final saved = await ref
        .read(autoBackupServiceProvider)
        .runBackupNow(snap, recordAsDaily: true);
    await ref.read(financialSnapshotProvider.notifier).refresh();
    await _loadState();
    if (mounted) {
      setState(() {
        _busy = false;
        _statusMsg = saved != null
            ? 'Saved to $saved'
            : 'Could not write backup file.';
      });
    }
  }

  Future<void> _createEncryptedBackup() async {
    final pass = _passCtrl.text;
    if (pass.trim().length < 6) {
      setState(
        () => _error = 'Choose a backup passphrase of at least 6 characters.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _statusMsg = null;
    });

    final repo = ref.read(smartMoneyRepositoryProvider);
    final rawRes = await repo.exportRawDatabaseJson();
    if (rawRes.isFailure) {
      setState(() {
        _busy = false;
        _error = rawRes.failureOrNull!.message;
      });
      return;
    }

    final encRes = await ref
        .read(securityServiceProvider)
        .encryptBackup(payload: rawRes.valueOrNull!, passphrase: pass);
    if (encRes.isFailure) {
      setState(() {
        _busy = false;
        _error = encRes.failureOrNull!.message;
      });
      return;
    }

    final (envelope, checksum) = encRes.valueOrNull!;
    final fileName =
        'smart_money_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.smbak';
    await repo.recordBackupEvent(
      BackupRecordEntity(
        id: const Uuid().v4(),
        operation: 'backup',
        fileName: fileName,
        schemaVersion: 1,
        checksumSha256: checksum,
        encrypted: true,
        status: 'success',
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await _loadState();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(envelope)),
            mimeType: 'application/json',
            name: fileName,
          ),
        ],
        subject: 'Smart Money Encrypted Backup ($fileName)',
      ),
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _statusMsg =
            'AES-256-GCM encrypted backup created (${checksum.substring(0, 12)}...).';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);
    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Backup & Restore'),
        body: ListView(
          padding: const EdgeInsets.all(10),
          children: [
            // Automatic Daily Backup to Documents/Smart Money/Backup/
            CompactPanel(
              useSelectedGradient: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Automatic Daily Backup',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Saves daily JSON to Documents/Smart Money/Backup/',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    value: _autoEnabled,
                    onChanged: (v) async {
                      await ref.read(autoBackupServiceProvider).setEnabled(v);
                      setState(() => _autoEnabled = v);
                    },
                  ),
                  if (_lastAutoDate != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Last auto backup: $_lastAutoDate'
                        '${_lastAutoPath != null ? '\n$_lastAutoPath' : ''}',
                        style: TextStyle(
                          fontSize: 10,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _runAutoBackupNow,
                          icon: const Icon(Icons.save_alt_rounded, size: 16),
                          label: const Text(
                            'Save Backup Now',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _exportPortableJson,
                          icon: const Icon(Icons.share_outlined, size: 16),
                          label: const Text(
                            'Share JSON',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // One-tap File Picker Restore (.json & .smbak)
            CompactPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Restore From File (.json / .smbak)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Pick a Smart Money JSON backup or an encrypted .smbak file. Preview counts before replacing local data.',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() {
                                _busy = true;
                                _error = null;
                                _statusMsg = null;
                              });
                              final ok = await importBackupFromFilePicker(
                                context,
                                ref,
                              );
                              await _loadState();
                              if (mounted) {
                                setState(() {
                                  _busy = false;
                                  if (ok) {
                                    _statusMsg = 'Backup imported & all records updated.';
                                  }
                                });
                              }
                            },
                      icon: const Icon(Icons.folder_open_rounded, size: 17),
                      label: const Text('Choose Backup File'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _restoreJsonCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Or paste backup JSON / .smbak text',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final txt = _restoreJsonCtrl.text.trim();
                              if (txt.isEmpty) {
                                setState(
                                  () => _error = 'Paste backup content first.',
                                );
                                return;
                              }
                              setState(() {
                                _busy = true;
                                _error = null;
                                _statusMsg = null;
                              });
                              final ok = await restoreBackupFromRawText(
                                context,
                                ref,
                                rawText: txt,
                                fileName: 'pasted_backup.json',
                              );
                              await _loadState();
                              if (mounted) {
                                setState(() {
                                  _busy = false;
                                  if (ok) _statusMsg = 'Backup restored.';
                                });
                              }
                            },
                      icon: const Icon(Icons.restore, size: 16),
                      label: const Text('Restore Pasted Text'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Optional AES-256-GCM encrypted backup
            CompactPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Encrypted Export (.smbak)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'AES-256-GCM + PBKDF2-HMAC-SHA256 (100,000 rounds) + SHA-256 checksum.',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Backup passphrase (min 6 chars) *',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _createEncryptedBackup,
                      icon: const Icon(Icons.lock_outline, size: 16),
                      label: const Text('Export Encrypted .smbak'),
                    ),
                  ),
                ],
              ),
            ),
            if (_statusMsg != null) ...[
              const SizedBox(height: 8),
              CompactPanel(
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: tokens.income,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMsg!,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              CompactErrorState(message: _error!),
            ],
            CompactSectionHeader(
              title: 'Backup & Restore History (${_history.length})',
            ),
            if (_history.isEmpty)
              Text(
                'No backup or restore events yet.',
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              )
            else
              CompactPanel(
                padding: EdgeInsets.zero,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _history.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final r = _history[i];
                    return ListTile(
                      dense: true,
                      title: Text(
                        '${r.operation.toUpperCase()} • ${r.fileName}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${DateFormat('$dateFmt, HH:mm').format(r.createdAt.toLocal())}${r.errorMessage != null ? ' • ${r.errorMessage}' : ''}',
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: StatusBadge(
                        label: r.status.toUpperCase(),
                        color: r.status == 'success'
                            ? tokens.income
                            : tokens.danger,
                        icon: r.status == 'success'
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
