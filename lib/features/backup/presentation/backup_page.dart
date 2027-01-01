import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  final _passCtrl = TextEditingController();
  final _restoreJsonCtrl = TextEditingController();
  final _restorePassCtrl = TextEditingController();
  List<BackupRecordEntity> _history = const [];
  bool _busy = false;
  String? _statusMsg;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _passCtrl.dispose();
    _restoreJsonCtrl.dispose();
    _restorePassCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final res = await ref.read(smartMoneyRepositoryProvider).getBackupHistory();
    if (!mounted) return;
    res.fold(
      onSuccess: (list) => setState(() => _history = list),
      onFailure: (_) {},
    );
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
    await _loadHistory();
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
            'AES-256-GCM encrypted backup created & checksum verified (${checksum.substring(0, 12)}...).';
      });
    }
  }

  Future<void> _restoreBackup() async {
    final jsonText = _restoreJsonCtrl.text.trim();
    final pass = _restorePassCtrl.text;
    if (jsonText.isEmpty || pass.isEmpty) {
      setState(
        () => _error =
            'Paste the encrypted backup content and enter its passphrase.',
      );
      return;
    }
    final confirm = await showConfirmDialog(
      context,
      title: 'Restore Encrypted Backup?',
      message: 'This verifies the backup integrity first, then replaces your current local database atomically if valid.',
      confirmLabel: 'Verify & Restore',
      isDestructive: true,
    );
    if (!confirm) return;

    setState(() {
      _busy = true;
      _error = null;
      _statusMsg = null;
    });

    final repo = ref.read(smartMoneyRepositoryProvider);
    final decRes = await ref
        .read(securityServiceProvider)
        .decryptBackup(envelopeJson: jsonText, passphrase: pass);
    if (decRes.isFailure) {
      await repo.recordBackupEvent(
        BackupRecordEntity(
          id: const Uuid().v4(),
          operation: 'restore',
          fileName: 'pasted_backup.smbak',
          schemaVersion: 0,
          checksumSha256: '',
          encrypted: true,
          status: 'failed',
          errorMessage: decRes.failureOrNull!.message,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      await _loadHistory();
      if (mounted) {
        setState(() {
          _busy = false;
          _error = decRes.failureOrNull!.message;
        });
      }
      return;
    }

    final (payload, checksum) = decRes.valueOrNull!;
    final restoreRes = await repo.restoreFromRawDatabaseJson(payload);
    if (restoreRes.isFailure) {
      setState(() {
        _busy = false;
        _error = restoreRes.failureOrNull!.message;
      });
      return;
    }

    await repo.recordBackupEvent(
      BackupRecordEntity(
        id: const Uuid().v4(),
        operation: 'restore',
        fileName: 'restored_backup.smbak',
        schemaVersion: (payload['schemaVersion'] as int?) ?? 1,
        checksumSha256: checksum,
        encrypted: true,
        status: 'success',
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await ref.read(financialSnapshotProvider.notifier).refresh();
    await _loadHistory();
    if (mounted) {
      setState(() {
        _busy = false;
        _statusMsg = 'Backup verified and restored cleanly.';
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
            CompactPanel(
              useSelectedGradient: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create Encrypted Backup',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Protected with AES-256-GCM + PBKDF2-HMAC-SHA256 (100,000 rounds) and SHA-256 integrity checksum.',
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
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _createEncryptedBackup,
                      icon: const Icon(Icons.lock_outline, size: 17),
                      label: Text(
                        _busy ? 'Working...' : 'Export Encrypted Backup',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            CompactPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Restore From Encrypted Backup',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _restoreJsonCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Paste .smbak backup file contents',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _restorePassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Backup passphrase *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _restoreBackup,
                      icon: const Icon(Icons.restore, size: 17),
                      label: const Text('Verify Integrity & Restore'),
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
                          fontSize: 12,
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
