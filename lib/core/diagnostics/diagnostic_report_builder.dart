import '../finance/money.dart';
import '../logging/app_logger.dart';

/// Builds a strictly redacted, AI-ready Markdown diagnostic report
/// from real measured SQLite health, FX freshness, audit findings, and incidents.
class DiagnosticReportBuilder {
  DiagnosticReportBuilder._();

  static String buildRedactedMarkdown({
    required String appVersion,
    required bool integrityOk,
    required String integrityMessage,
    required Object? schemaVersion,
    required int? fileSizeBytes,
    required String encryptionModel,
    required bool lockEnabled,
    required bool bioAvailable,
    required String latestAuditStatus,
    required int auditPass,
    required int auditWarn,
    required int auditFail,
    required int auditUnavail,
    required String latestBackupStatus,
    required Map<String, int> tableCounts,
    required Map<String, int> fxFreshnessCounts,
    required List<dynamic> incidents,
    required String userRegion,
    required String userTimezone,
    required String reportingCurrency,
  }) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final totalRows = tableCounts.values.fold<int>(0, (s, v) => s + v);
    final sizeLabel = fileSizeBytes == null
        ? 'In-memory'
        : '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';

    final buf = StringBuffer()
      ..writeln('# Smart Money — AI Diagnostic Report (Redacted)')
      ..writeln()
      ..writeln('- **Generated (UTC):** $nowIso')
      ..writeln('- **App Version:** $appVersion')
      ..writeln(
        '- **SQLite Integrity:** ${integrityOk ? 'OK' : 'ISSUE'} ($integrityMessage)',
      )
      ..writeln('- **Schema Version:** v${schemaVersion ?? '?'}')
      ..writeln('- **Database Size:** $sizeLabel')
      ..writeln('- **Total Persisted Rows:** $totalRows')
      ..writeln('- **Storage Protection:** $encryptionModel')
      ..writeln('- **PIN App Lock:** ${lockEnabled ? 'Enabled' : 'Disabled'}')
      ..writeln(
        '- **Biometrics Hardware:** ${bioAvailable ? 'Available' : 'Unavailable'}',
      )
      ..writeln('- **Reporting Currency:** $reportingCurrency')
      ..writeln('- **Region / Timezone:** $userRegion / $userTimezone')
      ..writeln('- **Latest Backup:** $latestBackupStatus')
      ..writeln()
      ..writeln('## Table Record Counts')
      ..writeln('| Table | Rows |')
      ..writeln('|---|---|');
    for (final e in tableCounts.entries) {
      buf.writeln('| ${e.key} | ${e.value} |');
    }

    buf
      ..writeln()
      ..writeln('## Exchange Rate Cache Freshness')
      ..writeln('| Status | Pairs |')
      ..writeln('|---|---|');
    for (final e in fxFreshnessCounts.entries) {
      buf.writeln('| ${e.key} | ${e.value} |');
    }

    buf
      ..writeln()
      ..writeln('## Latest 12-Check Financial Audit')
      ..writeln('- **Overall Status:** $latestAuditStatus')
      ..writeln(
        '- **PASS:** $auditPass | **WARNING:** $auditWarn | **FAIL:** $auditFail | **UNAVAILABLE:** $auditUnavail',
      )
      ..writeln()
      ..writeln('## Recent Runtime Incidents (${incidents.length})');

    if (incidents.isEmpty) {
      buf.writeln('No recorded runtime incidents.');
    } else {
      for (final raw in incidents.take(25)) {
        if (raw is! Map) continue;
        final sev = raw['severity'] ?? 'INFO';
        final area = raw['area'] ?? 'app';
        final msg = raw['message'] ?? '';
        final at = raw['occurred_at'] ?? '';
        final hint = raw['resolution_hint'];
        buf.writeln(
          '- **[$sev]** `$area` ($at): $msg${hint != null ? ' — Hint: $hint' : ''}',
        );
      }
    }

    buf
      ..writeln()
      ..writeln('---')
      ..writeln(
        '_Instructions for AI Diagnosis: Analyze database integrity, FX freshness, audit findings, and runtime incidents above. All personal identifiers, PINs, tokens, and account numbers have been automatically redacted._',
      );

    return AppLogger.redact(buf.toString());
  }

  static Map<String, int> computeFxFreshness(List<ExchangeRateRecord> rates) {
    final now = DateTime.now().toUtc();
    var live = 0;
    var cached = 0;
    var stale = 0;
    for (final r in rates) {
      switch (r.freshnessAt(now)) {
        case RateFreshness.live:
          live++;
          break;
        case RateFreshness.cached:
          cached++;
          break;
        case RateFreshness.stale:
        case RateFreshness.unavailable:
          stale++;
          break;
      }
    }
    return {'LIVE': live, 'CACHED': cached, 'STALE': stale};
  }
}
