import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/reporting/application/report_csv_exporter.dart';
import '../../../core/reporting/domain/report_models.dart';

/// Displays the ACTUAL generated PDF bytes with page navigation, zoom,
/// printing, PDF sharing, and CSV export.
class ReportPreviewPage extends StatelessWidget {
  const ReportPreviewPage({
    super.key,
    required this.dataset,
    required this.pdfBytes,
    required this.fileName,
    this.onRegenerate,
  });

  final ReportDataset dataset;
  final Uint8List pdfBytes;
  final String fileName;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final kb = (pdfBytes.length / 1024).toStringAsFixed(1);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: dataset.metadata.reportTitle,
          actions: [
            IconButton(
              tooltip: 'Export CSV',
              icon: const Icon(
                Icons.table_view_outlined,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () async {
                final csv = ReportCsvExporter.toCsv(dataset);
                await SharePlus.instance.share(
                  ShareParams(
                    text: csv,
                    subject:
                        'Smart Money — ${dataset.metadata.reportTitle} (CSV)',
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Share PDF',
              icon: const Icon(
                Icons.share_outlined,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () async {
                await SharePlus.instance.share(
                  ShareParams(
                    files: [
                      XFile.fromData(
                        pdfBytes,
                        mimeType: 'application/pdf',
                        name: fileName,
                      ),
                    ],
                    subject: 'Smart Money — ${dataset.metadata.reportTitle}',
                  ),
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              color: tokens.surfaceElevated,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${dataset.metadata.reportId} • ${dataset.metadata.reportingCurrency} • $kb KB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  if (onRegenerate != null)
                    TextButton.icon(
                      onPressed: onRegenerate,
                      icon: const Icon(Icons.tune_rounded, size: 15),
                      label: const Text('Configure'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PdfPreview(
                pdfFileName: fileName,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                build: (_) async => pdfBytes,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
