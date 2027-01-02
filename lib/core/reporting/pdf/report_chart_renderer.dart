import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../design/report_design_tokens.dart';
import '../domain/report_models.dart';

/// Reusable, validated vector chart renderer for all Smart Money PDF reports.
class ReportChartRenderer {
  ReportChartRenderer._();

  static pw.Widget render(ReportChartData chart, {double height = 118}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: ReportDesignTokens.white,
        border: pw.Border.all(color: ReportDesignTokens.divider, width: 0.7),
        borderRadius: pw.BorderRadius.circular(ReportDesignTokens.cardRadius),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  chart.title,
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: ReportDesignTokens.navy,
                  ),
                ),
              ),
              if (chart.unitLabel.isNotEmpty)
                pw.Text(
                  chart.unitLabel,
                  style: const pw.TextStyle(
                    fontSize: 6.8,
                    color: ReportDesignTokens.textMuted,
                  ),
                ),
            ],
          ),
          if (chart.subtitle != null && chart.subtitle!.isNotEmpty) ...[
            pw.SizedBox(height: 1.5),
            pw.Text(
              chart.subtitle!,
              style: const pw.TextStyle(
                fontSize: 6.8,
                color: ReportDesignTokens.textMuted,
              ),
            ),
          ],
          pw.SizedBox(height: 6),
          if (!chart.hasRenderableData)
            pw.Container(
              height: 40,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                color: ReportDesignTokens.surface,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                chart.emptyMessage,
                style: const pw.TextStyle(
                  fontSize: 7.2,
                  color: ReportDesignTokens.textMuted,
                ),
              ),
            )
          else
            switch (chart.kind) {
              ReportChartKind.donut => _buildDonut(chart, height),
              ReportChartKind.horizontalBar => _buildHorizontalBars(chart),
              ReportChartKind.verticalBar => _buildVerticalBars(chart, height),
              ReportChartKind.groupedBar => _buildGroupedBars(chart, height),
              ReportChartKind.lineTrend => _buildLineTrend(chart, height),
              ReportChartKind.progressList => _buildProgressList(chart),
            },
        ],
      ),
    );
  }

  static pw.Widget _buildDonut(ReportChartData chart, double height) {
    final valid = chart.points
        .where((p) => p.value > 0 && p.value.isFinite)
        .toList();
    final total = valid.fold<double>(0, (s, p) => s + p.value);
    if (total <= 0) {
      return pw.Text(
        chart.emptyMessage,
        style: const pw.TextStyle(
          fontSize: 7,
          color: ReportDesignTokens.textMuted,
        ),
      );
    }
    final size = math.min(height, 86.0);
    final shown = valid.take(7).toList();
    final otherSum = valid.skip(7).fold<double>(0, (s, p) => s + p.value);
    if (otherSum > 0) {
      shown.add(
        ReportChartPoint(label: 'Other', value: otherSum, colorHex: 0xFF94A3B8),
      );
    }

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.SizedBox(
          width: size,
          height: size,
          child: pw.CustomPaint(
            size: PdfPoint(size, size),
            painter: (canvas, box) {
              final cx = box.x / 2;
              final cy = box.y / 2;
              final outerR = math.min(cx, cy) - 2;
              final innerR = outerR * 0.56;
              var startAngle = math.pi / 2;
              for (var i = 0; i < shown.length; i++) {
                final sweep = (shown[i].value / total) * math.pi * 2;
                final color = ReportDesignTokens.chartColorAt(
                  i,
                  overrideHex: shown[i].colorHex,
                );
                canvas.setFillColor(color);
                final steps = math.max(8, (sweep / 0.12).ceil());
                canvas.moveTo(
                  cx + outerR * math.cos(startAngle),
                  cy + outerR * math.sin(startAngle),
                );
                for (var s = 1; s <= steps; s++) {
                  final a = startAngle - (sweep * s / steps);
                  canvas.lineTo(
                    cx + outerR * math.cos(a),
                    cy + outerR * math.sin(a),
                  );
                }
                for (var s = steps; s >= 0; s--) {
                  final a = startAngle - (sweep * s / steps);
                  canvas.lineTo(
                    cx + innerR * math.cos(a),
                    cy + innerR * math.sin(a),
                  );
                }
                canvas.closePath();
                canvas.fillPath();
                startAngle -= sweep;
              }
            },
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < shown.length; i++)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2.5),
                  child: pw.Row(
                    children: [
                      pw.Container(
                        width: 6.5,
                        height: 6.5,
                        decoration: pw.BoxDecoration(
                          color: ReportDesignTokens.chartColorAt(
                            i,
                            overrideHex: shown[i].colorHex,
                          ),
                          borderRadius: pw.BorderRadius.circular(1.5),
                        ),
                      ),
                      pw.SizedBox(width: 4),
                      pw.Expanded(
                        child: pw.Text(
                          _truncate(shown[i].label, 24),
                          style: const pw.TextStyle(
                            fontSize: 6.9,
                            color: ReportDesignTokens.textMain,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 4),
                      pw.Text(
                        '${((shown[i].value / total) * 100).toStringAsFixed(1)}%',
                        style: pw.TextStyle(
                          fontSize: 6.8,
                          fontWeight: pw.FontWeight.bold,
                          color: ReportDesignTokens.textSecondary,
                        ),
                      ),
                      if (shown[i].displayValue != null) ...[
                        pw.SizedBox(width: 4),
                        pw.Text(
                          shown[i].displayValue!,
                          style: const pw.TextStyle(
                            fontSize: 6.7,
                            color: ReportDesignTokens.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildHorizontalBars(ReportChartData chart) {
    final valid = chart.points.where((p) => p.value.isFinite).take(8).toList();
    final maxVal = valid.fold<double>(0, (m, p) => math.max(m, p.value.abs()));
    if (maxVal <= 0) return pw.SizedBox();
    final defaultColor = chart.primaryColorHex != null
        ? PdfColor.fromInt(chart.primaryColorHex!)
        : ReportDesignTokens.navy;

    return pw.Column(
      children: [
        for (var i = 0; i < valid.length; i++) ...[
          pw.Row(
            children: [
              pw.SizedBox(
                width: 96,
                child: pw.Text(
                  _truncate(valid[i].label, 22),
                  style: const pw.TextStyle(
                    fontSize: 6.9,
                    color: ReportDesignTokens.textMain,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Stack(
                  children: [
                    pw.Container(
                      height: 8.5,
                      decoration: pw.BoxDecoration(
                        color: ReportDesignTokens.navySoft,
                        borderRadius: pw.BorderRadius.circular(2.5),
                      ),
                    ),
                    pw.LayoutBuilder(
                      builder: (ctx, constraints) {
                        final ratio = (valid[i].value.abs() / maxVal).clamp(
                          0.02,
                          1.0,
                        );
                        return pw.Container(
                          width: (constraints?.maxWidth ?? 120) * ratio,
                          height: 8.5,
                          decoration: pw.BoxDecoration(
                            color: valid[i].colorHex != null
                                ? PdfColor.fromInt(valid[i].colorHex!)
                                : (chart.primaryColorHex != null
                                      ? defaultColor
                                      : ReportDesignTokens.chartColorAt(i)),
                            borderRadius: pw.BorderRadius.circular(2.5),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 6),
              pw.SizedBox(
                width: 58,
                child: pw.Text(
                  valid[i].displayValue ?? _compactNum(valid[i].value),
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    fontSize: 6.8,
                    fontWeight: pw.FontWeight.bold,
                    color: ReportDesignTokens.textMain,
                  ),
                ),
              ),
            ],
          ),
          if (i < valid.length - 1) pw.SizedBox(height: 3.5),
        ],
      ],
    );
  }

  static pw.Widget _buildVerticalBars(ReportChartData chart, double height) {
    final valid = chart.points.where((p) => p.value.isFinite).take(36).toList();
    final maxVal = valid.fold<double>(0, (m, p) => math.max(m, p.value.abs()));
    if (maxVal <= 0) return pw.SizedBox();
    final barColor = chart.primaryColorHex != null
        ? PdfColor.fromInt(chart.primaryColorHex!)
        : ReportDesignTokens.navy;
    final barArea = math.min(height, 74.0);
    final dense = valid.length > 12;
    final labelStep = math.max(1, ((valid.length - 1) / 7).ceil());
    bool showLabelAt(int idx) {
      if (!dense) return true;
      if (idx == 0 || idx == valid.length - 1) return true;
      if (idx % labelStep != 0) return false;
      return (valid.length - 1 - idx) >= (labelStep * 0.6).ceil();
    }

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
      children: [
        for (var i = 0; i < valid.length; i++)
          pw.Expanded(
            child: pw.Padding(
              padding: pw.EdgeInsets.symmetric(horizontal: dense ? 0.6 : 2),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  if (!dense)
                    pw.Text(
                      valid[i].displayValue ?? _compactNum(valid[i].value),
                      style: const pw.TextStyle(
                        fontSize: 5.5,
                        color: ReportDesignTokens.textSecondary,
                      ),
                    ),
                  if (!dense) pw.SizedBox(height: 2),
                  pw.Container(
                    height: valid[i].value.abs() <= 0
                        ? 0.8
                        : math.max(
                            2,
                            (valid[i].value.abs() / maxVal) * barArea,
                          ),
                    decoration: pw.BoxDecoration(
                      color: valid[i].value.abs() <= 0
                          ? ReportDesignTokens.divider
                          : (valid[i].colorHex != null
                                ? PdfColor.fromInt(valid[i].colorHex!)
                                : barColor),
                      borderRadius: const pw.BorderRadius.vertical(
                        top: pw.Radius.circular(1.5),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 2.5),
                  pw.SizedBox(
                    height: 8,
                    child: showLabelAt(i)
                        ? pw.Text(
                            _truncate(valid[i].label, dense ? 6 : 7),
                            textAlign: pw.TextAlign.center,
                            maxLines: 1,
                            style: const pw.TextStyle(
                              fontSize: 5.2,
                              color: ReportDesignTokens.textMuted,
                            ),
                          )
                        : pw.SizedBox(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static pw.Widget _buildGroupedBars(ReportChartData chart, double height) {
    final valid = chart.points.take(36).toList();
    final maxVal = valid.fold<double>(
      0,
      (m, p) =>
          math.max(m, math.max(p.value.abs(), (p.secondaryValue ?? 0).abs())),
    );
    if (maxVal <= 0) return pw.SizedBox();
    final c1 = chart.primaryColorHex != null
        ? PdfColor.fromInt(chart.primaryColorHex!)
        : ReportDesignTokens.income;
    final c2 = chart.secondaryColorHex != null
        ? PdfColor.fromInt(chart.secondaryColorHex!)
        : ReportDesignTokens.expense;
    final barArea = math.min(height, 70.0);
    final dense = valid.length > 10;
    final barW = valid.length > 24 ? 1.8 : (dense ? 3.0 : 8.0);
    final gapW = valid.length > 24 ? 0.6 : (dense ? 1.0 : 2.0);
    final labelStep = math.max(1, ((valid.length - 1) / 6).ceil());
    bool showLabelAt(int idx) {
      if (!dense) return true;
      if (idx == 0 || idx == valid.length - 1) return true;
      if (idx % labelStep != 0) return false;
      return (valid.length - 1 - idx) >= (labelStep * 0.6).ceil();
    }

    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            _legendDot(c1, chart.primarySeriesLabel),
            pw.SizedBox(width: 8),
            _legendDot(c2, chart.secondarySeriesLabel),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < valid.length; i++)
              pw.Expanded(
                child: pw.Padding(
                  padding: pw.EdgeInsets.symmetric(horizontal: dense ? 0.4 : 2),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Container(
                            width: barW,
                            height: valid[i].value.abs() <= 0
                                ? 0.8
                                : math.max(
                                    1.8,
                                    (valid[i].value.abs() / maxVal) * barArea,
                                  ),
                            decoration: pw.BoxDecoration(
                              color: valid[i].value.abs() <= 0
                                  ? ReportDesignTokens.divider
                                  : c1,
                              borderRadius: const pw.BorderRadius.vertical(
                                top: pw.Radius.circular(1),
                              ),
                            ),
                          ),
                          pw.SizedBox(width: gapW),
                          pw.Container(
                            width: barW,
                            height: (valid[i].secondaryValue ?? 0).abs() <= 0
                                ? 0.8
                                : math.max(
                                    1.8,
                                    ((valid[i].secondaryValue ?? 0).abs() /
                                            maxVal) *
                                        barArea,
                                  ),
                            decoration: pw.BoxDecoration(
                              color: (valid[i].secondaryValue ?? 0).abs() <= 0
                                  ? ReportDesignTokens.divider
                                  : c2,
                              borderRadius: const pw.BorderRadius.vertical(
                                top: pw.Radius.circular(1),
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 2.5),
                      pw.SizedBox(
                        height: 8,
                        child: showLabelAt(i)
                            ? pw.Text(
                                _truncate(valid[i].label, dense ? 6 : 8),
                                textAlign: pw.TextAlign.center,
                                maxLines: 1,
                                style: const pw.TextStyle(
                                  fontSize: 5.2,
                                  color: ReportDesignTokens.textMuted,
                                ),
                              )
                            : pw.SizedBox(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildLineTrend(ReportChartData chart, double height) {
    final pts = chart.points.where((p) => p.value.isFinite).toList();
    if (pts.isEmpty) return pw.SizedBox();
    final minV = pts.fold<double>(
      pts.first.value,
      (m, p) => math.min(m, p.value),
    );
    final maxV = pts.fold<double>(
      pts.first.value,
      (m, p) => math.max(m, p.value),
    );
    final span = (maxV - minV).abs() < 0.001
        ? math.max(1.0, maxV.abs())
        : (maxV - minV);
    final lineColor = chart.primaryColorHex != null
        ? PdfColor.fromInt(chart.primaryColorHex!)
        : ReportDesignTokens.navy;
    final chartH = math.min(height, 68.0);
    final dotR = pts.length > 18 ? 1.2 : 2.3;

    return pw.Column(
      children: [
        pw.SizedBox(
          height: chartH,
          width: double.infinity,
          child: pw.CustomPaint(
            size: PdfPoint(260, chartH),
            painter: (canvas, box) {
              // Subtle baseline grid
              canvas.setStrokeColor(ReportDesignTokens.divider);
              canvas.setLineWidth(0.5);
              for (var g = 0; g <= 2; g++) {
                final gy = 6 + ((box.y - 12) * g / 2);
                canvas.drawLine(0, gy, box.x, gy);
              }
              canvas.strokePath();

              final dx = pts.length == 1
                  ? 0.0
                  : (box.x - 16) / (pts.length - 1);
              canvas.setStrokeColor(lineColor);
              canvas.setLineWidth(pts.length > 20 ? 1.3 : 1.8);
              for (var i = 0; i < pts.length; i++) {
                final px = pts.length == 1 ? box.x / 2 : 8 + (i * dx);
                final py = 6 + (((pts[i].value - minV) / span) * (box.y - 14));
                if (i == 0) {
                  canvas.moveTo(px, py);
                } else {
                  canvas.lineTo(px, py);
                }
              }
              canvas.strokePath();

              canvas.setFillColor(lineColor);
              for (var i = 0; i < pts.length; i++) {
                final px = pts.length == 1 ? box.x / 2 : 8 + (i * dx);
                final py = 6 + (((pts[i].value - minV) / span) * (box.y - 14));
                canvas.drawEllipse(px, py, dotR, dotR);
              }
              canvas.fillPath();
            },
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              _truncate(pts.first.label, 12),
              style: const pw.TextStyle(
                fontSize: 5.8,
                color: ReportDesignTokens.textMuted,
              ),
            ),
            pw.Text(
              'Min ${_compactNum(minV)}  •  Max ${_compactNum(maxV)}',
              style: const pw.TextStyle(
                fontSize: 5.8,
                color: ReportDesignTokens.textSecondary,
              ),
            ),
            pw.Text(
              _truncate(pts.last.label, 12),
              style: const pw.TextStyle(
                fontSize: 5.8,
                color: ReportDesignTokens.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildProgressList(ReportChartData chart) {
    final defaultColor = chart.primaryColorHex != null
        ? PdfColor.fromInt(chart.primaryColorHex!)
        : ReportDesignTokens.investment;
    return pw.Column(
      children: [
        for (final p in chart.points.take(8)) ...[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  _truncate(p.label, 34),
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontWeight: pw.FontWeight.bold,
                    color: ReportDesignTokens.textMain,
                  ),
                ),
              ),
              pw.Text(
                p.displayValue ??
                    '${(p.value * 100).clamp(0, 999).toStringAsFixed(1)}%',
                style: const pw.TextStyle(
                  fontSize: 6.8,
                  color: ReportDesignTokens.textSecondary,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 2),
          pw.Stack(
            children: [
              pw.Container(
                height: 6,
                decoration: pw.BoxDecoration(
                  color: ReportDesignTokens.navySoft,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
              ),
              pw.LayoutBuilder(
                builder: (ctx, constraints) {
                  final frac = p.value.isFinite ? p.value.clamp(0.0, 1.0) : 0.0;
                  return pw.Container(
                    width: (constraints?.maxWidth ?? 160) * frac,
                    height: 6,
                    decoration: pw.BoxDecoration(
                      color: p.colorHex != null
                          ? PdfColor.fromInt(p.colorHex!)
                          : defaultColor,
                      borderRadius: pw.BorderRadius.circular(3),
                    ),
                  );
                },
              ),
            ],
          ),
          pw.SizedBox(height: 4),
        ],
      ],
    );
  }

  static pw.Widget _legendDot(PdfColor color, String label) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Container(
        width: 6,
        height: 6,
        decoration: pw.BoxDecoration(
          color: color,
          borderRadius: pw.BorderRadius.circular(1.5),
        ),
      ),
      pw.SizedBox(width: 3),
      pw.Text(
        label,
        style: const pw.TextStyle(
          fontSize: 6.5,
          color: ReportDesignTokens.textSecondary,
        ),
      ),
    ],
  );

  static String _truncate(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max - 1)}…';

  static String _compactNum(double v) {
    final abs = v.abs();
    if (abs >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toStringAsFixed(0);
  }
}
