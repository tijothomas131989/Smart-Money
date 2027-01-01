import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/database/sqlite_smart_money_repository.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';

class DiagnosticsPage extends ConsumerStatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  ConsumerState<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends ConsumerState<DiagnosticsPage> {
  bool _loading = true;
  String _version = 'Checking...';
  Map<String, Object?> _health = const {};
  bool _bioAvailable = false;
  bool _lockEnabled = false;
  String? _latestAuditStatus;
  String? _latestBackupStatus;

  @override
  void initState() {
    super.initState();
    _runChecks();
  }

  Future<void> _runChecks() async {
    setState(() => _loading = true);
    String versionStr = '1.0.0+1';
    try {
      final info = await PackageInfo.fromPlatform();
      versionStr = '${info.version}+${info.buildNumber} (${info.packageName})';
    } catch (_) {}

    final repo = ref.read(smartMoneyRepositoryProvider);
    final sec = ref.read(securityServiceProvider);
    final dbRes = await repo.checkDatabaseHealth();
    final auditRes = await repo.getAuditHistory(limit: 1);
    final backupRes = await repo.getBackupHistory(limit: 1);
    final canBio = await sec.canUseBiometrics();
    final lockOn = await sec.isLockEnabled();

    if (!mounted) return;
    setState(() {
      _loading = false;
      _version = versionStr;
      _health =
          dbRes.valueOrNull ??
          {'integrityOk': false, 'integrityMessage': '${dbRes.failureOrNull}'};
      _bioAvailable = canBio;
      _lockEnabled = lockOn;
      _latestAuditStatus =
          auditRes.valueOrNull?.firstOrNull?.overallStatus.dbValue ??
          'Not run yet';
      _latestBackupStatus = backupRes.valueOrNull?.firstOrNull == null
          ? 'No backup yet'
          : '${backupRes.valueOrNull!.first.operation} (${backupRes.valueOrNull!.first.status})';
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final snap = ref.watch(financialSnapshotProvider).value;
    final incidents = (_health['incidents'] as List?) ?? const [];
    final counts = (_health['tableCounts'] as Map?) ?? const {};
    final dbOk = _health['integrityOk'] == true;
    final fxCount = snap?.exchangeRates.length ?? 0;

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Diagnostics & App Health',
          actions: [
            IconButton(
              tooltip: 'Re-run health checks',
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: _loading ? null : _runChecks,
            ),
            IconButton(
              tooltip: 'Share redacted diagnostics',
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              onPressed: () {
                final bundle =
                    SqliteSmartMoneyRepository.encodeRedactedDiagnostics({
                      'appVersion': _version,
                      'sqliteIntegrityOk': dbOk,
                      'schemaVersion': _health['schemaVersion'],
                      'encryptionModel': _health['encryptionModel'],
                      'tableCounts': counts,
                      'biometricsAvailable': _bioAvailable,
                      'appLockEnabled': _lockEnabled,
                      'fxRatesCached': fxCount,
                      'latestAudit': _latestAuditStatus,
                      'latestBackup': _latestBackupStatus,
                      'recentIncidents': incidents,
                    });
                SharePlus.instance.share(
                  ShareParams(
                    text: bundle,
                    subject: 'Smart Money Redacted Diagnostics',
                  ),
                );
              },
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  const CompactSectionHeader(
                    title: 'Current Health (Live Measured)',
                    subtitle: 'No fabricated scores — real SQLite & platform checks only',
                  ),
                  CompactPanel(
                    child: Column(
                      children: [
                        _HealthRow('App Version', _version, tokens.textPrimary),
                        _HealthRow(
                          'SQLite Integrity',
                          dbOk
                              ? 'OK (${_health['integrityMessage']})'
                              : 'Issue: ${_health['integrityMessage']}',
                          dbOk ? tokens.income : tokens.danger,
                        ),
                        _HealthRow(
                          'Schema Migration',
                          'Version ${_health['schemaVersion'] ?? '?'}',
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'Database Size',
                          _health['fileSizeBytes'] == null
                              ? 'In-memory'
                              : '${((_health['fileSizeBytes'] as int) / 1024).toStringAsFixed(1)} KB',
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'Storage Protection',
                          '${_health['encryptionModel'] ?? 'Unknown'}',
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'App Lock',
                          _lockEnabled ? 'Enabled' : 'Disabled',
                          _lockEnabled ? tokens.income : tokens.textSecondary,
                        ),
                        _HealthRow(
                          'Biometrics',
                          _bioAvailable ? 'Available' : 'Unavailable on device',
                          _bioAvailable ? tokens.income : tokens.textSecondary,
                        ),
                        _HealthRow(
                          'FX Rate Cache',
                          '$fxCount pair(s) stored',
                          fxCount > 0 ? tokens.income : tokens.warning,
                        ),
                        _HealthRow(
                          'Latest Audit',
                          _latestAuditStatus ?? 'Not run',
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'Latest Backup',
                          _latestBackupStatus ?? 'None',
                          tokens.textPrimary,
                        ),
                      ],
                    ),
                  ),
                  const CompactSectionHeader(title: 'Persisted Record Counts'),
                  CompactPanel(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final e in counts.entries)
                          Chip(
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            label: Text(
                              '${e.key}: ${e.value}',
                              style: const TextStyle(fontSize: 10.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                  CompactSectionHeader(
                    title: 'Incident History (${incidents.length})',
                    subtitle: 'Sensitive values automatically redacted before logging',
                  ),
                  if (incidents.isEmpty)
                    const CompactEmptyState(
                      icon: Icons.verified_outlined,
                      title: 'No recorded runtime incidents',
                      message: 'Warnings, network failures, and errors are logged here automatically with redacted details.',
                    )
                  else
                    CompactPanel(
                      padding: EdgeInsets.zero,
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: incidents.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (ctx, i) {
                          final inc = incidents[i] as Map;
                          final sev = inc['severity']?.toString() ?? 'ERROR';
                          return ListTile(
                            dense: true,
                            title: Text(
                              '[$sev] ${inc['area']} — ${inc['message']}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${inc['occurred_at'] != null ? DateFormat('dd MMM HH:mm').format(DateTime.parse(inc['occurred_at'] as String).toLocal()) : ''}'
                              '${inc['resolution_hint'] != null ? ' • ${inc['resolution_hint']}' : ''}',
                              style: const TextStyle(fontSize: 10),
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

class _HealthRow extends StatelessWidget {
  const _HealthRow(this.label, this.value, this.valueColor);
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
