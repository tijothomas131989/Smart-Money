import 'package:pdf/pdf.dart';

import '../domain/report_models.dart';

/// Central brand identity & colour tokens for EVERY Smart Money PDF report.
class ReportDesignTokens {
  ReportDesignTokens._();

  // Brand identity
  static const String brandName = 'SMART MONEY';
  static const String brandDescription = 'PREMIUM PERSONAL WEALTH MANAGEMENT';
  static const String brandSlogan =
      'Take control of your money, secure your future.';
  static const String engineVersion = '2.0.0';

  // Core palette
  static const PdfColor navy = PdfColor.fromInt(0xFF0B1F3A);
  static const PdfColor navyLight = PdfColor.fromInt(0xFF16345C);
  static const PdfColor navySoft = PdfColor.fromInt(0xFFEEF3F9);
  static const PdfColor white = PdfColors.white;
  static const PdfColor surface = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor textMain = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor textSecondary = PdfColor.fromInt(0xFF475569);
  static const PdfColor textMuted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor gold = PdfColor.fromInt(0xFFC9A227);
  static const PdfColor goldSoft = PdfColor.fromInt(0xFFFBF6E6);
  static const PdfColor divider = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor border = PdfColor.fromInt(0xFFCBD5E1);

  // Semantic financial colors
  static const PdfColor income = PdfColor.fromInt(0xFF15803D);
  static const PdfColor incomeSoft = PdfColor.fromInt(0xFFECFDF3);
  static const PdfColor expense = PdfColor.fromInt(0xFFDC2626);
  static const PdfColor expenseSoft = PdfColor.fromInt(0xFFFEF2F2);
  static const PdfColor investment = PdfColor.fromInt(0xFF0F766E);
  static const PdfColor investmentSoft = PdfColor.fromInt(0xFFF0FDFA);
  static const PdfColor loan = PdfColor.fromInt(0xFFEA580C);
  static const PdfColor loanSoft = PdfColor.fromInt(0xFFFFF7ED);
  static const PdfColor info = PdfColor.fromInt(0xFF2563EB);
  static const PdfColor infoSoft = PdfColor.fromInt(0xFFEFF6FF);
  static const PdfColor warning = PdfColor.fromInt(0xFFD97706);
  static const PdfColor warningSoft = PdfColor.fromInt(0xFFFFFBEB);
  static const PdfColor critical = PdfColor.fromInt(0xFFB91C1C);

  // Chart palette (ordered, high contrast, colorblind-conscious)
  static const List<PdfColor> chartPalette = [
    PdfColor.fromInt(0xFF0B1F3A), // Navy
    PdfColor.fromInt(0xFF0F766E), // Teal
    PdfColor.fromInt(0xFFC9A227), // Gold
    PdfColor.fromInt(0xFF2563EB), // Blue
    PdfColor.fromInt(0xFFEA580C), // Deep Orange
    PdfColor.fromInt(0xFF15803D), // Emerald
    PdfColor.fromInt(0xFF7C3AED), // Indigo
    PdfColor.fromInt(0xFFDC2626), // Coral Red
    PdfColor.fromInt(0xFF0891B2), // Cyan
    PdfColor.fromInt(0xFF64748B), // Slate
  ];

  // Page dimensions & compact spacing
  static const double pageMarginH = 26;
  static const double pageMarginTop = 22;
  static const double pageMarginBottom = 34;
  static const double sectionGap = 9;
  static const double cardRadius = 6;

  static PdfColor toneColor(ReportMetricTone tone) => switch (tone) {
    ReportMetricTone.positive => income,
    ReportMetricTone.negative => expense,
    ReportMetricTone.info => info,
    ReportMetricTone.warning => loan,
    ReportMetricTone.gold => gold,
    ReportMetricTone.teal => investment,
    ReportMetricTone.neutral => textMain,
  };

  static PdfColor toneBg(ReportMetricTone tone) => switch (tone) {
    ReportMetricTone.positive => incomeSoft,
    ReportMetricTone.negative => expenseSoft,
    ReportMetricTone.info => infoSoft,
    ReportMetricTone.warning => loanSoft,
    ReportMetricTone.gold => goldSoft,
    ReportMetricTone.teal => investmentSoft,
    ReportMetricTone.neutral => surface,
  };

  static PdfColor chartColorAt(int index, {int? overrideHex}) {
    if (overrideHex != null) return PdfColor.fromInt(overrideHex);
    return chartPalette[index % chartPalette.length];
  }
}
