import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../design/report_design_tokens.dart';
import '../design/report_fonts.dart';
import '../design/report_illustrations.dart';
import '../domain/report_models.dart';
import 'report_chart_renderer.dart';

/// Unified, paginated Smart Money PDF document engine.
/// Renders ANY [ReportDataset] with permanent brand identity, embedded Unicode
/// fonts (₹, €, $, £, ¥, Malayalam), unique report-specific SVG vector artwork,
/// keep-together small sections, and repeating-header multi-page long tables.
class ReportPdfEngine {
  ReportPdfEngine._();

  static Future<Uint8List> buildPdfBytes({
    required ReportDataset dataset,
    required ReportAssetsBundle assets,
  }) async {
    final doc = pw.Document(
      title:
          '${ReportDesignTokens.brandName} — ${dataset.metadata.reportTitle}',
      author: ReportDesignTokens.brandName,
      subject: dataset.metadata.periodLabel,
      creator:
          'Smart Money Reporting Engine v${ReportDesignTokens.engineVersion}',
      theme: pw.ThemeData.withFont(
        base: assets.regularFont,
        bold: assets.boldFont,
        italic: assets.regularFont,
        boldItalic: assets.boldFont,
      ),
    );

    final pageFormat = dataset.orientation == ReportOrientation.landscape
        ? PdfPageFormat.a4.landscape
        : PdfPageFormat.a4;

    final accentColor = PdfColor.fromInt(dataset.definition.accentHex);
    final accentHexStr =
        '#${(dataset.definition.accentHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final svgMarkup = ReportIllustrations.svgFor(
      dataset.definition.type,
      accentHex: accentHexStr,
    );
    final logoImage = assets.logoBytes != null
        ? pw.MemoryImage(assets.logoBytes!)
        : null;

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(
          ReportDesignTokens.pageMarginH,
          ReportDesignTokens.pageMarginTop,
          ReportDesignTokens.pageMarginH,
          ReportDesignTokens.pageMarginBottom,
        ),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : _buildContinuationHeader(dataset, accentColor),
        footer: (ctx) => _buildFooter(ctx, dataset, logoImage),
        build: (ctx) {
          final widgets = <pw.Widget>[];

          // 1. Flagship Page-1 Branded Header with unique SVG illustration
          widgets.add(
            _buildFirstPageHeader(dataset, accentColor, svgMarkup, logoImage),
          );
          widgets.add(pw.SizedBox(height: 6));

          // 2. Metadata & Traceability Ribbon (kept together)
          widgets.add(_buildMetadataRibbon(dataset.metadata, accentColor));
          widgets.add(pw.SizedBox(height: 6));

          // 3. Validation Warnings (if any)
          if (dataset.validation.warnings.isNotEmpty ||
              dataset.validation.errors.isNotEmpty) {
            widgets.add(_buildValidationBanner(dataset.validation));
            widgets.add(pw.SizedBox(height: 6));
          }

          // 4. Headline KPI Cards (kept together)
          if (dataset.headlineMetrics.isNotEmpty) {
            widgets.add(
              _buildMetricGrid(
                dataset.headlineMetrics,
                perRow: dataset.orientation == ReportOrientation.landscape
                    ? 5
                    : 3,
              ),
            );
            widgets.add(pw.SizedBox(height: ReportDesignTokens.sectionGap));
          }

          // 5. Report Sections — keep small sections intact; let long ledgers span cleanly!
          for (final section in dataset.sections) {
            if (section.allowSplit ||
                section.tables.any(
                  (t) => t.isLongLedger && t.rows.length > 14,
                )) {
              widgets.add(_buildSectionHeading(section, accentColor));
              widgets.add(pw.SizedBox(height: 4));
              if (section.metrics.isNotEmpty) {
                widgets.add(
                  _buildMetricGrid(
                    section.metrics,
                    perRow: section.metricsPerRow,
                  ),
                );
                widgets.add(pw.SizedBox(height: 5));
              }
              for (final c in section.charts) {
                widgets.add(ReportChartRenderer.render(c));
                widgets.add(pw.SizedBox(height: 5));
              }
              for (final table in section.tables) {
                if (table.title != null && table.title!.isNotEmpty) {
                  widgets.add(
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 3, top: 2),
                      child: pw.Text(
                        table.title!,
                        style: pw.TextStyle(
                          fontSize: 8.2,
                          fontWeight: pw.FontWeight.bold,
                          color: ReportDesignTokens.navyLight,
                        ),
                      ),
                    ),
                  );
                }
                // Spanning table with REPEATING header on every continuation page!
                widgets.add(_buildSpanningTable(table, accentColor));
                if (table.footerNote != null) {
                  widgets.add(
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 2.5),
                      child: pw.Text(
                        table.footerNote!,
                        style: const pw.TextStyle(
                          fontSize: 6.5,
                          color: ReportDesignTokens.textMuted,
                        ),
                      ),
                    ),
                  );
                }
                widgets.add(pw.SizedBox(height: 5));
              }
              if (section.insights.isNotEmpty) {
                widgets.add(_buildInsightsBlock(section.insights));
              }
              for (final n in section.notes) {
                widgets.add(_buildNoteText(n));
              }
              widgets.add(pw.SizedBox(height: ReportDesignTokens.sectionGap));
            } else {
              // Keep-together logical section: moves wholly to next page if insufficient room!
              widgets.add(
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    _buildSectionHeading(section, accentColor),
                    pw.SizedBox(height: 4),
                    if (section.metrics.isNotEmpty) ...[
                      _buildMetricGrid(
                        section.metrics,
                        perRow: section.metricsPerRow,
                      ),
                      pw.SizedBox(height: 5),
                    ],
                    if (section.charts.isNotEmpty) ...[
                      if (section.pairChartsInRow && section.charts.length == 2)
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Expanded(
                              child: ReportChartRenderer.render(
                                section.charts[0],
                              ),
                            ),
                            pw.SizedBox(width: 7),
                            pw.Expanded(
                              child: ReportChartRenderer.render(
                                section.charts[1],
                              ),
                            ),
                          ],
                        )
                      else
                        for (final c in section.charts) ...[
                          ReportChartRenderer.render(c),
                          pw.SizedBox(height: 5),
                        ],
                      if (section.pairChartsInRow && section.charts.length == 2)
                        pw.SizedBox(height: 5),
                    ],
                    for (final table in section.tables) ...[
                      if (table.title != null && table.title!.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 3, top: 2),
                          child: pw.Text(
                            table.title!,
                            style: pw.TextStyle(
                              fontSize: 8.2,
                              fontWeight: pw.FontWeight.bold,
                              color: ReportDesignTokens.navyLight,
                            ),
                          ),
                        ),
                      _buildSpanningTable(table, accentColor),
                      if (table.footerNote != null)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 2.5),
                          child: pw.Text(
                            table.footerNote!,
                            style: const pw.TextStyle(
                              fontSize: 6.5,
                              color: ReportDesignTokens.textMuted,
                            ),
                          ),
                        ),
                      pw.SizedBox(height: 5),
                    ],
                    if (section.insights.isNotEmpty) ...[
                      _buildInsightsBlock(section.insights),
                      pw.SizedBox(height: 4),
                    ],
                    for (final n in section.notes) _buildNoteText(n),
                    pw.SizedBox(height: ReportDesignTokens.sectionGap),
                  ],
                ),
              );
            }
          }

          // 6. Document Verification & Disclaimer Block (kept together)
          if (dataset.verificationNotes.isNotEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: ReportDesignTokens.surface,
                  border: pw.Border(
                    left: const pw.BorderSide(
                      color: ReportDesignTokens.gold,
                      width: 2.5,
                    ),
                    top: const pw.BorderSide(
                      color: ReportDesignTokens.divider,
                      width: 0.6,
                    ),
                    right: const pw.BorderSide(
                      color: ReportDesignTokens.divider,
                      width: 0.6,
                    ),
                    bottom: const pw.BorderSide(
                      color: ReportDesignTokens.divider,
                      width: 0.6,
                    ),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Data Integrity & Methodology Notes',
                      style: pw.TextStyle(
                        fontSize: 7.8,
                        fontWeight: pw.FontWeight.bold,
                        color: ReportDesignTokens.navy,
                      ),
                    ),
                    pw.SizedBox(height: 2.5),
                    for (final note in dataset.verificationNotes)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 1.5),
                        child: pw.Text(
                          '• $note',
                          style: const pw.TextStyle(
                            fontSize: 6.7,
                            color: ReportDesignTokens.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildFirstPageHeader(
    ReportDataset dataset,
    PdfColor accentColor,
    String svgMarkup,
    pw.MemoryImage? logoImage,
  ) {
    final m = dataset.metadata;
    final subMeta = <String>[
      if (m.countryName != null && m.countryName!.isNotEmpty) m.countryName!,
      'Currency: ${m.reportingCurrency}',
      m.periodLabel,
    ].join('  •  ');

    return pw.ClipRRect(
      horizontalRadius: 8,
      verticalRadius: 8,
      child: pw.Container(
        decoration: const pw.BoxDecoration(color: ReportDesignTokens.navy),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(14, 12, 12, 10),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            if (logoImage != null) ...[
                              pw.Image(logoImage, width: 26, height: 26),
                              pw.SizedBox(width: 7),
                            ],
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  ReportDesignTokens.brandName,
                                  style: pw.TextStyle(
                                    fontSize: 11,
                                    fontWeight: pw.FontWeight.bold,
                                    color: ReportDesignTokens.gold,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                pw.Text(
                                  ReportDesignTokens.brandDescription,
                                  style: const pw.TextStyle(
                                    fontSize: 5.8,
                                    color: PdfColor.fromInt(0xFFCBD5E1),
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 8),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: pw.BoxDecoration(
                            color: accentColor,
                            borderRadius: pw.BorderRadius.circular(3),
                          ),
                          child: pw.Text(
                            dataset.definition.category.label.toUpperCase(),
                            style: pw.TextStyle(
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                              color: ReportDesignTokens.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          m.reportTitle,
                          style: pw.TextStyle(
                            fontSize: 15.5,
                            fontWeight: pw.FontWeight.bold,
                            color: ReportDesignTokens.white,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          subMeta,
                          style: const pw.TextStyle(
                            fontSize: 7.4,
                            color: PdfColor.fromInt(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.SizedBox(
                    width: 112,
                    height: 78,
                    child: pw.SvgImage(svg: svgMarkup, fit: pw.BoxFit.contain),
                  ),
                ],
              ),
            ),
            pw.Container(height: 3, color: ReportDesignTokens.gold),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildContinuationHeader(
    ReportDataset dataset,
    PdfColor accentColor,
  ) {
    final m = dataset.metadata;
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: accentColor, width: 1.2),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              pw.Text(
                ReportDesignTokens.brandName,
                style: pw.TextStyle(
                  fontSize: 7.8,
                  fontWeight: pw.FontWeight.bold,
                  color: ReportDesignTokens.navy,
                  letterSpacing: 0.9,
                ),
              ),
              pw.Text(
                '  •  ${m.reportTitle}',
                style: const pw.TextStyle(
                  fontSize: 7.6,
                  color: ReportDesignTokens.textSecondary,
                ),
              ),
            ],
          ),
          pw.Text(
            '${m.periodLabel}  •  ${m.reportingCurrency}  •  ${m.reportId}',
            style: const pw.TextStyle(
              fontSize: 6.8,
              color: ReportDesignTokens.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(
    pw.Context ctx,
    ReportDataset dataset,
    pw.MemoryImage? logoImage,
  ) {
    final showQuote =
        ctx.pageNumber == ctx.pagesCount &&
        dataset.metadata.quotation.isNotEmpty;
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: ReportDesignTokens.divider, width: 0.7),
        ),
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (showQuote)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2.5),
              child: pw.Text(
                '"${dataset.metadata.quotation}"',
                style: const pw.TextStyle(
                  fontSize: 6.3,
                  color: ReportDesignTokens.textMuted,
                ),
              ),
            ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                children: [
                  if (logoImage != null) ...[
                    pw.Image(logoImage, width: 12, height: 12),
                    pw.SizedBox(width: 4),
                  ],
                  pw.Text(
                    'Smart Money  •  Premium Personal Wealth Management',
                    style: const pw.TextStyle(
                      fontSize: 6.4,
                      color: ReportDesignTokens.textMuted,
                    ),
                  ),
                ],
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: pw.TextStyle(
                  fontSize: 6.8,
                  fontWeight: pw.FontWeight.bold,
                  color: ReportDesignTokens.navy,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMetadataRibbon(
    ReportMetadata m,
    PdfColor accentColor,
  ) {
    final dtFmt = DateFormat('dd MMM yyyy, HH:mm');
    final dFmt = DateFormat('dd MMM yyyy');
    final pairs = <(String, String)>[
      ('Report ID', m.reportId),
      (
        'Generated',
        '${dtFmt.format(m.generatedAt.toLocal())} (${m.timezoneLabel})',
      ),
      ('Data As Of', dFmt.format(m.dataAsOf.toLocal())),
      ('Scope', m.scopeSummary),
      ('Filters', m.appliedFiltersSummary),
      ('Engine', 'App v${m.appVersion} • Engine v${m.engineVersion}'),
      if (m.exchangeRateTimestamp != null)
        ('FX Rates', dtFmt.format(m.exchangeRateTimestamp!.toLocal())),
      if (m.valuationTimestamp != null)
        ('Valuations', dFmt.format(m.valuationTimestamp!.toLocal())),
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: pw.BoxDecoration(
        color: ReportDesignTokens.surface,
        border: pw.Border.all(color: ReportDesignTokens.divider, width: 0.7),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Wrap(
        spacing: 12,
        runSpacing: 3,
        children: [
          for (final (k, v) in pairs)
            pw.RichText(
              text: pw.TextSpan(
                children: [
                  pw.TextSpan(
                    text: '$k: ',
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      fontWeight: pw.FontWeight.bold,
                      color: ReportDesignTokens.navy,
                    ),
                  ),
                  pw.TextSpan(
                    text: v,
                    style: const pw.TextStyle(
                      fontSize: 6.5,
                      color: ReportDesignTokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildValidationBanner(ReportValidationResult validation) {
    final isErr = validation.errors.isNotEmpty;
    final items = isErr ? validation.errors : validation.warnings;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: pw.BoxDecoration(
        color: isErr
            ? ReportDesignTokens.expenseSoft
            : ReportDesignTokens.warningSoft,
        border: pw.Border.all(
          color: isErr
              ? ReportDesignTokens.critical
              : ReportDesignTokens.warning,
          width: 0.7,
        ),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (final msg in items)
            pw.Text(
              '${isErr ? 'Validation Error' : 'Note'}: $msg',
              style: pw.TextStyle(
                fontSize: 6.8,
                fontWeight: pw.FontWeight.bold,
                color: isErr
                    ? ReportDesignTokens.critical
                    : ReportDesignTokens.warning,
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionHeading(
    ReportSection section,
    PdfColor accentColor,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: ReportDesignTokens.divider, width: 0.8),
        ),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 3,
            height: 11,
            decoration: pw.BoxDecoration(
              color: accentColor,
              borderRadius: pw.BorderRadius.circular(1.5),
            ),
          ),
          pw.SizedBox(width: 5),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  section.title.toUpperCase(),
                  style: pw.TextStyle(
                    fontSize: 8.6,
                    fontWeight: pw.FontWeight.bold,
                    color: ReportDesignTokens.navy,
                    letterSpacing: 0.4,
                  ),
                ),
                if (section.subtitle != null && section.subtitle!.isNotEmpty)
                  pw.Text(
                    section.subtitle!,
                    style: const pw.TextStyle(
                      fontSize: 6.5,
                      color: ReportDesignTokens.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMetricGrid(
    List<ReportMetric> metrics, {
    int perRow = 3,
  }) {
    final rows = <List<ReportMetric>>[];
    for (var i = 0; i < metrics.length; i += perRow) {
      final end = (i + perRow) > metrics.length ? metrics.length : i + perRow;
      rows.add(metrics.sublist(i, end));
    }

    return pw.Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < perRow; c++) ...[
                if (c < rows[r].length)
                  pw.Expanded(child: _buildMetricCard(rows[r][c]))
                else
                  pw.Expanded(child: pw.SizedBox()),
                if (c < perRow - 1) pw.SizedBox(width: 6),
              ],
            ],
          ),
          if (r < rows.length - 1) pw.SizedBox(height: 5),
        ],
      ],
    );
  }

  static pw.Widget _buildMetricCard(ReportMetric m) {
    final toneColor = ReportDesignTokens.toneColor(m.tone);
    final toneBg = ReportDesignTokens.toneBg(m.tone);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
      decoration: pw.BoxDecoration(
        color: toneBg,
        border: pw.Border(
          top: pw.BorderSide(color: toneColor, width: 1.8),
          left: const pw.BorderSide(
            color: ReportDesignTokens.divider,
            width: 0.6,
          ),
          right: const pw.BorderSide(
            color: ReportDesignTokens.divider,
            width: 0.6,
          ),
          bottom: const pw.BorderSide(
            color: ReportDesignTokens.divider,
            width: 0.6,
          ),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            m.label,
            style: const pw.TextStyle(
              fontSize: 6.5,
              color: ReportDesignTokens.textSecondary,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            m.isUnavailable ? 'N/A' : m.value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: m.isUnavailable ? ReportDesignTokens.textMuted : toneColor,
            ),
          ),
          if (m.subtitle != null && m.subtitle!.isNotEmpty) ...[
            pw.SizedBox(height: 1.5),
            pw.Text(
              m.subtitle!,
              style: const pw.TextStyle(
                fontSize: 5.9,
                color: ReportDesignTokens.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildSpanningTable(
    ReportTableData table,
    PdfColor accentColor,
  ) {
    if (table.rows.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(8),
        alignment: pw.Alignment.centerLeft,
        decoration: pw.BoxDecoration(
          color: ReportDesignTokens.surface,
          borderRadius: pw.BorderRadius.circular(4),
          border: pw.Border.all(color: ReportDesignTokens.divider, width: 0.6),
        ),
        child: pw.Text(
          table.emptyMessage,
          style: const pw.TextStyle(
            fontSize: 7.2,
            color: ReportDesignTokens.textMuted,
          ),
        ),
      );
    }

    final alignments = <int, pw.Alignment>{};
    final colWidths = <int, pw.TableColumnWidth>{};
    for (var i = 0; i < table.headers.length; i++) {
      final a = i < table.alignments.length
          ? table.alignments[i]
          : ReportColumnAlign.left;
      alignments[i] = switch (a) {
        ReportColumnAlign.left => pw.Alignment.centerLeft,
        ReportColumnAlign.center => pw.Alignment.center,
        ReportColumnAlign.right => pw.Alignment.centerRight,
      };
      if (i < table.columnFlex.length) {
        colWidths[i] = pw.FlexColumnWidth(table.columnFlex[i]);
      }
    }

    return pw.TableHelper.fromTextArray(
      headers: table.headers,
      data: table.rows,
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(
          color: ReportDesignTokens.divider,
          width: 0.5,
        ),
        bottom: pw.BorderSide(color: ReportDesignTokens.border, width: 0.7),
      ),
      columnWidths: colWidths.isNotEmpty ? colWidths : null,
      headerAlignment: pw.Alignment.centerLeft,
      headerAlignments: alignments,
      cellAlignments: alignments,
      headerCount: 1,
      headerStyle: pw.TextStyle(
        fontSize: 7.0,
        fontWeight: pw.FontWeight.bold,
        color: ReportDesignTokens.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: ReportDesignTokens.navy),
      oddRowDecoration: const pw.BoxDecoration(
        color: ReportDesignTokens.surface,
      ),
      cellStyle: const pw.TextStyle(
        fontSize: 6.7,
        color: ReportDesignTokens.textMain,
      ),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
      headerPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    );
  }

  static pw.Widget _buildInsightsBlock(List<ReportInsight> insights) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        for (final ins in insights) ...[
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 3),
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: switch (ins.kind) {
                ReportInsightKind.fact => ReportDesignTokens.infoSoft,
                ReportInsightKind.suggestion => ReportDesignTokens.goldSoft,
                ReportInsightKind.warning => ReportDesignTokens.warningSoft,
                ReportInsightKind.unavailable => ReportDesignTokens.surface,
              },
              border: pw.Border(
                left: pw.BorderSide(
                  color: switch (ins.kind) {
                    ReportInsightKind.fact => ReportDesignTokens.info,
                    ReportInsightKind.suggestion => ReportDesignTokens.gold,
                    ReportInsightKind.warning => ReportDesignTokens.warning,
                    ReportInsightKind.unavailable =>
                      ReportDesignTokens.textMuted,
                  },
                  width: 2.5,
                ),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      ins.title,
                      style: pw.TextStyle(
                        fontSize: 7.2,
                        fontWeight: pw.FontWeight.bold,
                        color: ReportDesignTokens.navy,
                      ),
                    ),
                    pw.Text(
                      '${ins.kind.name.toUpperCase()} • ${ins.source}',
                      style: const pw.TextStyle(
                        fontSize: 5.7,
                        color: ReportDesignTokens.textMuted,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 1.5),
                pw.Text(
                  ins.message,
                  style: const pw.TextStyle(
                    fontSize: 6.8,
                    color: ReportDesignTokens.textMain,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static pw.Widget _buildNoteText(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Text(
      '• $text',
      style: const pw.TextStyle(
        fontSize: 6.7,
        color: ReportDesignTokens.textSecondary,
      ),
    ),
  );
}
