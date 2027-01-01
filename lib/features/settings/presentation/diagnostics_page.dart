import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/diagnostics/diagnostic_report_builder.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class DiagnosticsPage extends ConsumerStatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  ConsumerState<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends ConsumerState<DiagnosticsPage> {
  bool _loading = true;
  bool _showPreview = false;
  String _version = 'Checking...';
  Map<String, Object?> _health = const {};
  bool _bioAvailable = false;
  bool _lockEnabled = false;
  AuditRunEntity? _latestAudit;
  String _latestBackupStatus = 'No backup yet';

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
      _latestAudit = auditRes.valueOrNull?.firstOrNull;
      final latestBackup = backupRes.valueOrNull?.firstOrNull;
      _latestBackupStatus = latestBackup == null
          ? 'No backup yet'
          : '${latestBackup.operation} (${latestBackup.status})';
    });
  }

  String _buildAiReport(
    Map<String, int> tableCounts,
    Map<String, int> fxFreshness,
    List<dynamic> incidents,
  ) {
    final snap = ref.read(financialSnapshotProvider).value;
    final prefs = snap?.preferences ?? const {};
    final reporting = ref.read(reportingCurrencyProvider);
    return DiagnosticReportBuilder.buildRedactedMarkdown(
      appVersion: _version,
      integrityOk: _health['integrityOk'] == true,
      integrityMessage: '${_health['integrityMessage'] ?? 'unknown'}',
      schemaVersion: _health['schemaVersion'],
      fileSizeBytes: _health['fileSizeBytes'] as int?,
      encryptionModel: '${_health['encryptionModel'] ?? 'Unknown'}',
      lockEnabled: _lockEnabled,
      bioAvailable: _bioAvailable,
      latestAuditStatus: _latestAudit?.overallStatus.dbValue ?? 'Not run yet',
      auditPass: _latestAudit?.passCount ?? 0,
      auditWarn: _latestAudit?.warningCount ?? 0,
      auditFail: _latestAudit?.failCount ?? 0,
      auditUnavail: _latestAudit?.unavailableCount ?? 0,
      latestBackupStatus: _latestBackupStatus,
      tableCounts: tableCounts,
      fxFreshnessCounts: fxFreshness,
      incidents: incidents,
      userRegion: prefs['user_region'] ?? 'Auto (Device)',
      userTimezone: prefs['user_timezone'] ?? DateTime.now().timeZoneName,
      reportingCurrency: reporting,
    );
  }

  Future<void> _copyReport(String md) async {
    await Clipboard.setData(ClipboardData(text: md));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Redacted AI diagnostic report copied to clipboard!'),
        ),
      );
    }
  }

  Future<void> _exportReport(String md) async {
    final name =
        'smart_money_diagnostics_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.md';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(md)),
            mimeType: 'text/markdown',
            name: name,
          ),
        ],
        subject: 'Smart Money AI Diagnostic Report ($name)',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final snap = ref.watch(financialSnapshotProvider).value;
    final incidents = (_health['incidents'] as List?) ?? const [];
    final rawCounts = (_health['tableCounts'] as Map?) ?? const {};
    final counts = <String, int>{
      for (final e in rawCounts.entries)
        e.key.toString(): (e.value is int) ? e.value as int : 0,
    };
    final totalRows = counts.values.fold<int>(0, (s, v) => s + v);
    final dbOk = _health['integrityOk'] == true;
    final dbBytes = _health['fileSizeBytes'] as int?;
    final fxFreshness = DiagnosticReportBuilder.computeFxFreshness(
      snap?.exchangeRates ?? const [],
    );
    final aiReport = _loading
        ? ''
        : _buildAiReport(counts, fxFreshness, incidents);

    // Prepare bar chart data for largest tables
    final sortedTables = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final chartTables = sortedTables.take(6).toList();
    final maxTableCount = chartTables.isEmpty
        ? 1.0
        : (chartTables.first.value > 0
              ? chartTables.first.value.toDouble()
              : 1.0);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Diagnostics & App Health',
          actions: [
            IconButton(
              tooltip: 'Re-run checks',
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: _loading ? null : _runChecks,
            ),
            IconButton(
              tooltip: 'Copy AI Report',
              icon: const Icon(Icons.copy_rounded, color: Colors.white),
              onPressed: _loading ? null : () => _copyReport(aiReport),
            ),
            IconButton(
              tooltip: 'Export AI Report (.md)',
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              onPressed: _loading ? null : () => _exportReport(aiReport),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 22),
                children: [
                  // 1. Hero KPI Cards (2x2 Grid)
                  Row(
                    children: [
                      Expanded(
                        child: _DiagKpiCard(
                          icon: dbOk
                              ? Icons.verified_user_rounded
                              : Icons.error_outline_rounded,
                          label: 'DB Integrity',
                          value: dbOk ? 'HEALTHY' : 'ISSUE',
                          subValue:
                              'Schema v${_health['schemaVersion'] ?? '?'}',
                          color: dbOk ? tokens.income : tokens.danger,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _DiagKpiCard(
                          icon: Icons.storage_rounded,
                          label: 'Database Size',
                          value: dbBytes == null
                              ? 'Memory'
                              : '${(dbBytes / 1024).toStringAsFixed(1)} KB',
                          subValue: '$totalRows persisted rows',
                          color: tokens.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _DiagKpiCard(
                          icon: Icons.security_rounded,
                          label: 'Security',
                          value: _lockEnabled ? 'LOCKED' : 'OPEN',
                          subValue: _bioAvailable
                              ? 'Biometrics ready'
                              : 'PIN only',
                          color: _lockEnabled ? tokens.income : tokens.warning,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _DiagKpiCard(
                          icon: Icons.bug_report_outlined,
                          label: 'Incidents',
                          value: '${incidents.length}',
                          subValue: incidents.isEmpty
                              ? 'All clear'
                              : 'Redacted log',
                          color: incidents.isEmpty
                              ? tokens.income
                              : tokens.warning,
                        ),
                      ),
                    ],
                  ),

                  // 2. AI Diagnostic Export Card
                  const SizedBox(height: 8),
                  CompactPanel(
                    useSelectedGradient: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                              color: tokens.primary,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'AI-Ready Diagnostic Report',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () =>
                                  setState(() => _showPreview = !_showPreview),
                              child: Text(
                                _showPreview ? 'Hide' : 'Preview',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Share redacted health, audit, FX freshness & logs directly with any AI assistant for instant diagnosis. Zero PINs, emails, or account numbers included.',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => _copyReport(aiReport),
                                icon: const Icon(Icons.copy_rounded, size: 15),
                                label: const Text(
                                  'Copy for AI',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _exportReport(aiReport),
                                icon: const Icon(
                                  Icons.file_upload_outlined,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Export .md',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_showPreview) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: tokens.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: tokens.border),
                            ),
                            child: SelectableText(
                              aiReport,
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 3. Visual Chart 1: Table Record Distribution Bar Chart
                  const CompactSectionHeader(
                    title: 'Database Table Distribution',
                    subtitle: 'Exact live row counts inside local SQLite',
                  ),
                  CompactPanel(
                    child: SizedBox(
                      height: 155,
                      child: BarChart(
                        BarChartData(
                          maxY: maxTableCount * 1.18,
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                getTitlesWidget: (val, _) {
                                  final idx = val.toInt();
                                  if (idx < 0 || idx >= chartTables.length) {
                                    return const SizedBox.shrink();
                                  }
                                  final k = chartTables[idx].key;
                                  final short = k.length > 6
                                      ? k.substring(0, 6)
                                      : k;
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      short,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: tokens.textSecondary,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < chartTables.length; i++)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: chartTables[i].value.toDouble(),
                                    width: 18,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(5),
                                    ),
                                    color:
                                        tokens.chartPalette[i %
                                            tokens.chartPalette.length],
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 4. Visual Charts 2 & 3: FX Freshness + 12-Check Audit Donuts
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _DonutCard(
                          title: 'FX Cache Freshness',
                          slices: [
                            ('LIVE', fxFreshness['LIVE'] ?? 0, tokens.income),
                            (
                              'CACHED',
                              fxFreshness['CACHED'] ?? 0,
                              tokens.transfer,
                            ),
                            (
                              'STALE',
                              fxFreshness['STALE'] ?? 0,
                              tokens.warning,
                            ),
                          ],
                          emptyLabel: 'No cached FX yet',
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _DonutCard(
                          title: 'Latest Audit',
                          slices: _latestAudit == null
                              ? const []
                              : [
                                  (
                                    'PASS',
                                    _latestAudit!.passCount,
                                    tokens.income,
                                  ),
                                  (
                                    'WARN',
                                    _latestAudit!.warningCount,
                                    tokens.warning,
                                  ),
                                  (
                                    'FAIL',
                                    _latestAudit!.failCount,
                                    tokens.danger,
                                  ),
                                  (
                                    'N/A',
                                    _latestAudit!.unavailableCount,
                                    tokens.textSecondary,
                                  ),
                                ],
                          emptyLabel: 'Audit not run yet',
                          onEmptyTap: () => context.push('/audit'),
                        ),
                      ),
                    ],
                  ),

                  // 5. System Details Card
                  const CompactSectionHeader(
                    title: 'Environment & Storage Details',
                  ),
                  CompactPanel(
                    child: Column(
                      children: [
                        _HealthRow('App Version', _version, tokens.textPrimary),
                        _HealthRow(
                          'Storage Model',
                          '${_health['encryptionModel'] ?? 'Unknown'}',
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'Latest Backup',
                          _latestBackupStatus,
                          tokens.textPrimary,
                        ),
                        _HealthRow(
                          'Region / TZ',
                          '${snap?.preferences['user_region'] ?? 'Auto'} • ${snap?.preferences['user_timezone'] ?? DateTime.now().timeZoneName}',
                          tokens.textPrimary,
                        ),
                      ],
                    ),
                  ),

                  // 6. Redacted Incident History
                  CompactSectionHeader(
                    title: 'Incident History (${incidents.length})',
                    subtitle: 'Sensitive values redacted automatically',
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
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final inc = incidents[i] as Map;
                          final sev = inc['severity']?.toString() ?? 'ERROR';
                          final sevColor = sev == 'CRITICAL' || sev == 'ERROR'
                              ? tokens.danger
                              : tokens.warning;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.circle,
                              size: 10,
                              color: sevColor,
                            ),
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

class _DiagKpiCard extends StatelessWidget {
  const _DiagKpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subValue,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
                Text(
                  subValue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutCard extends StatelessWidget {
  const _DonutCard({
    required this.title,
    required this.slices,
    required this.emptyLabel,
    this.onEmptyTap,
  });

  final String title;
  final List<(String, int, Color)> slices;
  final String emptyLabel;
  final VoidCallback? onEmptyTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final nonZero = slices.where((s) => s.$2 > 0).toList();
    return CompactPanel(
      onTap: nonZero.isEmpty ? onEmptyTap : null,
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (nonZero.isEmpty)
            SizedBox(
              height: 82,
              child: Center(
                child: Text(
                  emptyLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 76,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 19,
                  sectionsSpace: 2,
                  sections: [
                    for (final s in nonZero)
                      PieChartSectionData(
                        value: s.$2.toDouble(),
                        radius: 15,
                        showTitle: false,
                        color: s.$3,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              alignment: WrapAlignment.center,
              children: [
                for (final s in nonZero)
                  Text(
                    '${s.$1}: ${s.$2}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: s.$3,
                    ),
                  ),
              ],
            ),
          ],
        ],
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
            width: 96,
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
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
