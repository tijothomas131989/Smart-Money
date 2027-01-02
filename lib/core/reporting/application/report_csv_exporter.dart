import '../domain/report_models.dart';

/// Pure-Dart RFC-4180 CSV serializer built from any [ReportDataset].
class ReportCsvExporter {
  ReportCsvExporter._();

  static String toCsv(ReportDataset dataset) {
    final buf = StringBuffer();
    String esc(String v) => '"${v.replaceAll('"', '""')}"';

    buf.writeln('# ${dataset.metadata.reportTitle}');
    buf.writeln('# Report ID: ${dataset.metadata.reportId}');
    buf.writeln('# Period: ${dataset.metadata.periodLabel}');
    buf.writeln('# Currency: ${dataset.metadata.reportingCurrency}');
    buf.writeln('# Scope: ${dataset.metadata.scopeSummary}');
    buf.writeln(
      '# Generated: ${dataset.metadata.generatedAt.toUtc().toIso8601String()}',
    );

    final headers = dataset.csvHeaders.isNotEmpty
        ? dataset.csvHeaders
        : (dataset.sections.expand((s) => s.tables).firstOrNull?.headers ??
              const <String>['Metric', 'Value']);
    final rows = dataset.csvRows.isNotEmpty
        ? dataset.csvRows
        : (dataset.sections.expand((s) => s.tables).firstOrNull?.rows ??
              dataset.headlineMetrics.map((m) => [m.label, m.value]).toList());

    buf.writeln(headers.map(esc).join(','));
    for (final row in rows) {
      buf.writeln(row.map(esc).join(','));
    }
    return buf.toString();
  }
}
