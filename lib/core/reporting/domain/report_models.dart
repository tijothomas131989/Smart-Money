import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Top-level grouping on the Smart Money Reports hub.
enum ReportCategory {
  overview('Financial Overview'),
  transactions('Transactions'),
  accountsPeople('Accounts & People'),
  sharedFinance('Shared Finance'),
  wealth('Wealth'),
  verification('Verification'),
  advanced('Advanced');

  const ReportCategory(this.label);
  final String label;
}

/// All 17 first-class Smart Money report types.
enum ReportType {
  completeStatement('complete_statement', 'Complete Financial Statement'),
  income('income', 'Income Report'),
  expense('expense', 'Expense Report'),
  transactionHistory('transaction_history', 'Transaction History'),
  account('account', 'Account Report'),
  sharedExpenses('shared_expenses', 'Shared Expenses Report'),
  settlements('settlements', 'Settlements Report'),
  investment('investment', 'Investment Report'),
  loan('loan', 'Loan & Liability Report'),
  productIntelligence('product_intelligence', 'Product Purchase Intelligence'),
  individualProfile('individual_profile', 'Individual Financial Profile'),
  household('household', 'Household Financial Report'),
  categoryAnalysis('category_analysis', 'Category Analysis Report'),
  financialAudit('financial_audit', 'Financial Audit Report'),
  currencyFx('currency_fx', 'Currency & Foreign Exchange'),
  savingsCashFlow('savings_cash_flow', 'Savings & Cash-Flow Report'),
  customStatement('custom_statement', 'Custom Financial Statement');

  const ReportType(this.id, this.title);
  final String id;
  final String title;

  static ReportType fromId(String? id) => ReportType.values.firstWhere(
    (e) => e.id == id,
    orElse: () => ReportType.completeStatement,
  );
}

enum ReportOrientation { portrait, landscape }

enum ReportDetailLevel { summary, standard, detailed }

enum ReportGenerationStatus { ready, empty, warning, invalid, failed }

enum ReportInsightKind { fact, suggestion, warning, unavailable }

enum ReportChartKind {
  donut,
  verticalBar,
  horizontalBar,
  groupedBar,
  lineTrend,
  progressList,
}

/// Static specification describing what a report requires and supports.
class ReportDefinition extends Equatable {
  const ReportDefinition({
    required this.type,
    required this.category,
    required this.subtitle,
    required this.defaultOrientation,
    required this.accentHex,
    this.supportsPeriod = true,
    this.supportsCurrency = true,
    this.supportsPerson = true,
    this.supportsHousehold = true,
    this.supportsAccount = false,
    this.supportsCategory = false,
    this.supportsProduct = false,
    this.supportsTransactionType = false,
    this.supportsCustomSections = false,
    this.requiresPerson = false,
    this.requiresHousehold = false,
    this.quotation = '',
  });

  final ReportType type;
  final ReportCategory category;
  final String subtitle;
  final ReportOrientation defaultOrientation;
  final int accentHex;
  final bool supportsPeriod;
  final bool supportsCurrency;
  final bool supportsPerson;
  final bool supportsHousehold;
  final bool supportsAccount;
  final bool supportsCategory;
  final bool supportsProduct;
  final bool supportsTransactionType;
  final bool supportsCustomSections;
  final bool requiresPerson;
  final bool requiresHousehold;
  final String quotation;

  @override
  List<Object?> get props => [type, category, accentHex];
}

/// Reporting period (inclusive local dates converted to UTC bounds at query time).
class ReportPeriod extends Equatable {
  const ReportPeriod({
    required this.start,
    required this.end,
    required this.label,
  });

  final DateTime start;
  final DateTime end;
  final String label;

  DateTime get startUtc => DateTime.utc(start.year, start.month, start.day);
  DateTime get endUtc =>
      DateTime.utc(end.year, end.month, end.day, 23, 59, 59, 999);

  int get dayCount {
    final diff = end.difference(DateTime(start.year, start.month, start.day));
    return diff.inDays < 0 ? 0 : diff.inDays + 1;
  }

  bool get isValid => !endUtc.isBefore(startUtc);

  bool contains(DateTime timestamp) {
    final utc = timestamp.toUtc();
    return !utc.isBefore(startUtc) && !utc.isAfter(endUtc);
  }

  @override
  List<Object?> get props => [startUtc, endUtc, label];
}

/// Optional filters applied uniformly across report builders.
class ReportFilter extends Equatable {
  const ReportFilter({
    this.personId,
    this.householdId,
    this.accountId,
    this.categoryId,
    this.productKeyword,
    this.transactionTypeFilter,
    this.includeReversed = false,
    this.enabledSections = const {},
    this.includeCharts = true,
    this.detailLevel = ReportDetailLevel.standard,
  });

  final String? personId;
  final String? householdId;
  final String? accountId;
  final String? categoryId;
  final String? productKeyword;
  final String? transactionTypeFilter; // 'income' | 'expense' | 'transfer'
  final bool includeReversed;
  final Set<String> enabledSections; // empty means all default sections
  final bool includeCharts;
  final ReportDetailLevel detailLevel;

  bool isSectionEnabled(String key) =>
      enabledSections.isEmpty || enabledSections.contains(key);

  Map<String, dynamic> toJson() => {
    'personId': personId,
    'householdId': householdId,
    'accountId': accountId,
    'categoryId': categoryId,
    'productKeyword': productKeyword,
    'transactionTypeFilter': transactionTypeFilter,
    'includeReversed': includeReversed,
    'enabledSections': enabledSections.toList()..sort(),
    'includeCharts': includeCharts,
    'detailLevel': detailLevel.name,
  };

  @override
  List<Object?> get props => [
    personId,
    householdId,
    accountId,
    categoryId,
    productKeyword,
    transactionTypeFilter,
    includeReversed,
    enabledSections,
    includeCharts,
    detailLevel,
  ];
}

/// Validated input request sent to the reporting application engine.
class ReportRequest extends Equatable {
  const ReportRequest({
    required this.type,
    required this.period,
    required this.reportingCurrency,
    this.countryName,
    this.dateFormatPattern = 'dd MMM yyyy',
    this.timezoneLabel = 'UTC',
    this.orientation,
    this.filter = const ReportFilter(),
  });

  final ReportType type;
  final ReportPeriod period;
  final String reportingCurrency;
  final String? countryName;
  final String dateFormatPattern;
  final String timezoneLabel;
  final ReportOrientation? orientation;
  final ReportFilter filter;

  @override
  List<Object?> get props => [
    type,
    period,
    reportingCurrency,
    countryName,
    orientation,
    filter,
  ];
}

/// Traceable metadata printed on every generated Smart Money report.
class ReportMetadata extends Equatable {
  const ReportMetadata({
    required this.reportId,
    required this.reportType,
    required this.reportTitle,
    required this.appVersion,
    required this.engineVersion,
    required this.generatedAt,
    required this.timezoneLabel,
    required this.periodLabel,
    required this.reportingCurrency,
    required this.dataAsOf,
    this.countryName,
    this.valuationTimestamp,
    this.exchangeRateTimestamp,
    this.scopeSummary = 'All Records',
    this.appliedFiltersSummary = 'None',
    this.quotation = '',
  });

  final String reportId;
  final ReportType reportType;
  final String reportTitle;
  final String appVersion;
  final String engineVersion;
  final DateTime generatedAt;
  final String timezoneLabel;
  final String periodLabel;
  final String reportingCurrency;
  final DateTime dataAsOf;
  final String? countryName;
  final DateTime? valuationTimestamp;
  final DateTime? exchangeRateTimestamp;
  final String scopeSummary;
  final String appliedFiltersSummary;
  final String quotation;

  @override
  List<Object?> get props => [reportId, reportType, generatedAt, periodLabel];
}

/// A compact KPI metric card inside a report.
class ReportMetric extends Equatable {
  const ReportMetric({
    required this.label,
    required this.value,
    this.subtitle,
    this.tone = ReportMetricTone.neutral,
    this.isUnavailable = false,
  });

  final String label;
  final String value;
  final String? subtitle;
  final ReportMetricTone tone;
  final bool isUnavailable;

  @override
  List<Object?> get props => [label, value, subtitle, tone, isUnavailable];
}

enum ReportMetricTone { neutral, positive, negative, info, warning, gold, teal }

/// Single datum for charts.
class ReportChartPoint extends Equatable {
  const ReportChartPoint({
    required this.label,
    required this.value,
    this.secondaryValue,
    this.colorHex,
    this.displayValue,
  });

  final String label;
  final double value;
  final double? secondaryValue;
  final int? colorHex;
  final String? displayValue;

  @override
  List<Object?> get props => [label, value, secondaryValue, colorHex];
}

/// Validated chart specification rendered by the unified vector chart engine.
class ReportChartData extends Equatable {
  const ReportChartData({
    required this.kind,
    required this.title,
    this.subtitle,
    this.unitLabel = '',
    this.primarySeriesLabel = 'Primary',
    this.secondarySeriesLabel = 'Secondary',
    this.primaryColorHex,
    this.secondaryColorHex,
    required this.points,
    this.emptyMessage = 'No valid data available for this visualization.',
  });

  final ReportChartKind kind;
  final String title;
  final String? subtitle;
  final String unitLabel;
  final String primarySeriesLabel;
  final String secondarySeriesLabel;
  final int? primaryColorHex;
  final int? secondaryColorHex;
  final List<ReportChartPoint> points;
  final String emptyMessage;

  bool get hasRenderableData =>
      points.isNotEmpty &&
      points.any(
        (p) =>
            p.value.isFinite && p.value.abs() > 0.0001 ||
            (p.secondaryValue != null &&
                p.secondaryValue!.isFinite &&
                p.secondaryValue!.abs() > 0.0001),
      );

  @override
  List<Object?> get props => [kind, title, points];
}

enum ReportColumnAlign { left, center, right }

/// Structured table data supporting multi-page continuation with repeating headers.
class ReportTableData extends Equatable {
  const ReportTableData({
    this.title,
    required this.headers,
    required this.rows,
    this.alignments = const [],
    this.columnFlex = const [],
    this.cellTones = const {},
    this.isLongLedger = false,
    this.footerNote,
    this.emptyMessage = 'No matching records for this period.',
  });

  final String? title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<ReportColumnAlign> alignments;
  final List<double> columnFlex;

  /// Optional cell tone map keyed by `"rowIndex:colIndex"`.
  final Map<String, ReportMetricTone> cellTones;
  final bool isLongLedger;
  final String? footerNote;
  final String emptyMessage;

  @override
  List<Object?> get props => [title, headers, rows.length, isLongLedger];
}

/// Factual insight or clearly tagged suggestion derived from actual report data.
class ReportInsight extends Equatable {
  const ReportInsight({
    required this.kind,
    required this.title,
    required this.message,
    required this.source,
  });

  final ReportInsightKind kind;
  final String title;
  final String message;
  final String source;

  @override
  List<Object?> get props => [kind, title, message, source];
}

/// Logical report section kept together on one page unless [allowSplit] is true.
class ReportSection extends Equatable {
  const ReportSection({
    required this.key,
    required this.title,
    this.subtitle,
    this.metrics = const [],
    this.charts = const [],
    this.tables = const [],
    this.insights = const [],
    this.notes = const [],
    this.allowSplit = false,
    this.pairChartsInRow = false,
    this.metricsPerRow = 3,
  });

  final String key;
  final String title;
  final String? subtitle;
  final List<ReportMetric> metrics;
  final List<ReportChartData> charts;
  final List<ReportTableData> tables;
  final List<ReportInsight> insights;
  final List<String> notes;
  final bool allowSplit;
  final bool pairChartsInRow;
  final int metricsPerRow;

  @override
  List<Object?> get props => [key, title, metrics.length, tables.length];
}

class ReportValidationResult extends Equatable {
  const ReportValidationResult({
    this.errors = const [],
    this.warnings = const [],
  });

  final List<String> errors;
  final List<String> warnings;

  bool get isValid => errors.isEmpty;

  @override
  List<Object?> get props => [errors, warnings];
}

/// Complete, format-agnostic report output ready for PDF rendering, CSV export, or preview.
class ReportDataset extends Equatable {
  const ReportDataset({
    required this.definition,
    required this.metadata,
    required this.orientation,
    required this.status,
    required this.validation,
    required this.headlineMetrics,
    required this.sections,
    this.verificationNotes = const [],
    this.csvTitle = '',
    this.csvHeaders = const [],
    this.csvRows = const [],
  });

  final ReportDefinition definition;
  final ReportMetadata metadata;
  final ReportOrientation orientation;
  final ReportGenerationStatus status;
  final ReportValidationResult validation;
  final List<ReportMetric> headlineMetrics;
  final List<ReportSection> sections;
  final List<String> verificationNotes;
  final String csvTitle;
  final List<String> csvHeaders;
  final List<List<String>> csvRows;

  @override
  List<Object?> get props => [metadata, status, sections.length];
}

/// Persisted report generation history record stored in `app_preferences`.
class ReportHistoryRecord extends Equatable {
  const ReportHistoryRecord({
    required this.reportId,
    required this.reportType,
    required this.title,
    required this.generatedAt,
    required this.periodLabel,
    required this.reportingCurrency,
    required this.scopeSummary,
    required this.status,
    required this.fileName,
    this.pageCount = 0,
    this.byteSize = 0,
    this.filePath,
  });

  final String reportId;
  final ReportType reportType;
  final String title;
  final DateTime generatedAt;
  final String periodLabel;
  final String reportingCurrency;
  final String scopeSummary;
  final String status;
  final String fileName;
  final int pageCount;
  final int byteSize;
  final String? filePath;

  Map<String, dynamic> toJson() => {
    'reportId': reportId,
    'reportType': reportType.id,
    'title': title,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'periodLabel': periodLabel,
    'reportingCurrency': reportingCurrency,
    'scopeSummary': scopeSummary,
    'status': status,
    'fileName': fileName,
    'pageCount': pageCount,
    'byteSize': byteSize,
    'filePath': filePath,
  };

  factory ReportHistoryRecord.fromJson(Map<String, dynamic> m) =>
      ReportHistoryRecord(
        reportId: (m['reportId'] as String?) ?? '',
        reportType: ReportType.fromId(m['reportType'] as String?),
        title: (m['title'] as String?) ?? 'Report',
        generatedAt:
            DateTime.tryParse('${m['generatedAt'] ?? ''}')?.toUtc() ??
            DateTime.now().toUtc(),
        periodLabel: (m['periodLabel'] as String?) ?? '',
        reportingCurrency: (m['reportingCurrency'] as String?) ?? 'EUR',
        scopeSummary: (m['scopeSummary'] as String?) ?? 'All Records',
        status: (m['status'] as String?) ?? 'ready',
        fileName: (m['fileName'] as String?) ?? '',
        pageCount: (m['pageCount'] as num?)?.toInt() ?? 0,
        byteSize: (m['byteSize'] as num?)?.toInt() ?? 0,
        filePath: m['filePath'] as String?,
      );

  static List<ReportHistoryRecord> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (m) => ReportHistoryRecord.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .where((r) => r.reportId.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static String encodeList(List<ReportHistoryRecord> list) =>
      jsonEncode(list.take(50).map((r) => r.toJson()).toList());

  @override
  List<Object?> get props => [reportId, reportType, generatedAt, fileName];
}
