import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/diagnostics/diagnostic_report_builder.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/finance/scaled_decimal.dart';

void main() {
  test('DiagnosticReportBuilder computes FX freshness and redacts secrets', () {
    final now = DateTime.now().toUtc();
    final rates = [
      ExchangeRateRecord(
        baseCurrency: 'EUR',
        quoteCurrency: 'INR',
        rate: ScaledDecimal.parse('90.5'),
        provider: 'test',
        fetchedAt: now.subtract(const Duration(minutes: 10)),
        sourceType: 'remote',
      ),
      ExchangeRateRecord(
        baseCurrency: 'EUR',
        quoteCurrency: 'USD',
        rate: ScaledDecimal.parse('1.08'),
        provider: 'test',
        fetchedAt: now.subtract(const Duration(days: 2)),
        sourceType: 'remote',
      ),
      ExchangeRateRecord(
        baseCurrency: 'EUR',
        quoteCurrency: 'GBP',
        rate: ScaledDecimal.parse('0.85'),
        provider: 'test',
        fetchedAt: now.subtract(const Duration(days: 10)),
        sourceType: 'remote',
      ),
    ];

    final fx = DiagnosticReportBuilder.computeFxFreshness(rates);
    expect(fx['LIVE'], 1);
    expect(fx['CACHED'], 1);
    expect(fx['STALE'], 1);

    final report = DiagnosticReportBuilder.buildRedactedMarkdown(
      appVersion: '1.0.0+1',
      integrityOk: true,
      integrityMessage: 'ok',
      schemaVersion: 1,
      fileSizeBytes: 102400,
      encryptionModel: 'sandboxed SQLite',
      lockEnabled: true,
      bioAvailable: true,
      latestAuditStatus: 'PASS',
      auditPass: 12,
      auditWarn: 0,
      auditFail: 0,
      auditUnavail: 0,
      latestBackupStatus: 'auto_backup (success)',
      tableCounts: {'transactions': 145, 'loans': 4},
      fxFreshnessCounts: fx,
      incidents: [
        {
          'severity': 'ERROR',
          'area': 'auth',
          'message': 'pin=123456 token=secretABC',
          'occurred_at': now.toIso8601String(),
        },
      ],
      userRegion: 'Montenegro',
      userTimezone: 'Europe/Podgorica (UTC+01:00)',
      reportingCurrency: 'EUR',
    );

    expect(report.contains('AI Diagnostic Report'), isTrue);
    expect(report.contains('transactions | 145'), isTrue);
    expect(report.contains('123456'), isFalse);
    expect(report.contains('secretABC'), isFalse);
  });
}
