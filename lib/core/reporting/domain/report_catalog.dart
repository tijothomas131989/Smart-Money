import 'report_models.dart';

/// Central catalogue defining all 17 Smart Money reports.
class ReportCatalog {
  ReportCatalog._();

  static const List<ReportDefinition> all = [
    // Financial Overview
    ReportDefinition(
      type: ReportType.completeStatement,
      category: ReportCategory.overview,
      subtitle: 'Flagship balance sheet, cash flow, ratios, charts, investments, loans & ledger',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFFC9A227, // Metallic Gold
      supportsAccount: true,
      supportsCategory: true,
      quotation: 'Clarity over every unit of currency is the foundation of lasting wealth.',
    ),
    ReportDefinition(
      type: ReportType.savingsCashFlow,
      category: ReportCategory.overview,
      subtitle: 'Net savings, savings rate, expense-to-income ratios & cash-flow momentum',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0F766E, // Deep Teal
      quotation: 'Savings are not what remains after spending — they are progress measured in margin.',
    ),

    // Transactions
    ReportDefinition(
      type: ReportType.income,
      category: ReportCategory.transactions,
      subtitle: 'Money received by category, account, person, household & monthly trend',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF15803D, // Emerald Green
      supportsAccount: true,
      supportsCategory: true,
      quotation:
          'Diversified, tracked income gives every financial plan resilience.',
    ),
    ReportDefinition(
      type: ReportType.expense,
      category: ReportCategory.transactions,
      subtitle: 'Outgoing spending by category, account, person & household (transfers excluded)',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFFDC2626, // Controlled Coral/Red
      supportsAccount: true,
      supportsCategory: true,
      quotation: 'Small recurring expenses shape long-term outcomes more than occasional surprises.',
    ),
    ReportDefinition(
      type: ReportType.transactionHistory,
      category: ReportCategory.transactions,
      subtitle: 'Detailed multi-page ledger register with type, category, account & references',
      defaultOrientation: ReportOrientation.landscape,
      accentHex: 0xFF2563EB, // Information Blue
      supportsAccount: true,
      supportsCategory: true,
      supportsTransactionType: true,
      quotation: 'An accurate ledger turns memory into verifiable fact.',
    ),
    ReportDefinition(
      type: ReportType.categoryAnalysis,
      category: ReportCategory.transactions,
      subtitle: 'Deep breakdown of totals, averages, shares, highs/lows & trends per category',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF7C3AED, // Analytical Indigo/Violet
      supportsCategory: true,
      supportsTransactionType: true,
      quotation: 'Patterns become visible the moment transactions are grouped with intent.',
    ),

    // Accounts & People
    ReportDefinition(
      type: ReportType.account,
      category: ReportCategory.accountsPeople,
      subtitle: 'Account balances, opening replay, inflows, outflows, transfers & ledger',
      defaultOrientation: ReportOrientation.landscape,
      accentHex: 0xFF0369A1, // Steel Blue
      supportsAccount: true,
      quotation: 'Knowing where money sits is just as vital as knowing how much you hold.',
    ),
    ReportDefinition(
      type: ReportType.individualProfile,
      category: ReportCategory.accountsPeople,
      subtitle: 'Personal accounts, cash flow, shared shares, investments & liabilities',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF4F46E5, // Royal Indigo
      requiresPerson: true,
      supportsHousehold: false,
      quotation: 'Clear personal ownership prevents confusion inside shared financial lives.',
    ),
    ReportDefinition(
      type: ReportType.household,
      category: ReportCategory.accountsPeople,
      subtitle: 'Household accounts, members, shared cycles, cash flow, assets & liabilities',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0E7490, // Cyan Teal
      requiresHousehold: true,
      supportsPerson: false,
      quotation: 'Shared goals stay harmonious when household records stay transparent.',
    ),

    // Shared Finance
    ReportDefinition(
      type: ReportType.sharedExpenses,
      category: ReportCategory.sharedFinance,
      subtitle: 'Itemised shared purchase batches, split methods, participant shares & dues',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0891B2, // Balanced Cyan
      quotation: 'Fair allocation preserves trust across every shared bill and household cycle.',
    ),
    ReportDefinition(
      type: ReportType.settlements,
      category: ReportCategory.sharedFinance,
      subtitle: 'Recorded repayments, partial vs full settlements & remaining open balances',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0D9488, // Settlement Teal
      quotation: 'Settling clearly keeps receivables distinct from income and friendships effortless.',
    ),

    // Wealth
    ReportDefinition(
      type: ReportType.investment,
      category: ReportCategory.wealth,
      subtitle: 'Invested capital, market valuation, unrealised gain/loss, ROI & history',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0F766E, // Portfolio Teal
      quotation: 'Honest valuation separates capital invested from value realized over time.',
    ),
    ReportDefinition(
      type: ReportType.loan,
      category: ReportCategory.wealth,
      subtitle: 'Principal, interest, penalties, fees, EMI schedule & repayment allocation',
      defaultOrientation: ReportOrientation.landscape,
      accentHex: 0xFFEA580C, // Deep Orange
      quotation: 'Every scheduled repayment carries both the cost of borrowing and progress toward zero.',
    ),
    ReportDefinition(
      type: ReportType.productIntelligence,
      category: ReportCategory.wealth,
      subtitle: 'Itemised product totals, quantities, averages & cross-category spend groups',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF0284C7, // Analytical Sky
      supportsProduct: true,
      supportsCategory: true,
      quotation: 'Receipt-level awareness reveals quiet spending trends invisible in totals alone.',
    ),

    // Verification
    ReportDefinition(
      type: ReportType.financialAudit,
      category: ReportCategory.verification,
      subtitle: 'Read-only 12-check engine verification: PASS, WARNING, FAIL & UNAVAILABLE',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFFB45309, // Amber Gold
      supportsPeriod: false,
      supportsCurrency: false,
      supportsPerson: false,
      supportsHousehold: false,
      quotation: 'Verification is earned by reconciling source records, never assumed from presentation.',
    ),

    // Advanced
    ReportDefinition(
      type: ReportType.currencyFx,
      category: ReportCategory.advanced,
      subtitle: 'Cached/live/stale FX rates, currency-wise balances & documented conversions',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF1D4ED8, // Global Blue
      quotation: 'Multi-currency wealth stays truthful only when every rate and timestamp is declared.',
    ),
    ReportDefinition(
      type: ReportType.customStatement,
      category: ReportCategory.advanced,
      subtitle: 'Configurable builder: pick sections, charts, filters, currency & detail level',
      defaultOrientation: ReportOrientation.portrait,
      accentHex: 0xFF475569, // Executive Slate
      supportsAccount: true,
      supportsCategory: true,
      supportsProduct: true,
      supportsTransactionType: true,
      supportsCustomSections: true,
      quotation: 'Tailored reporting answers the exact financial question you need today.',
    ),
  ];

  static const List<(String key, String label)> customSectionOptions = [
    ('summary_kpis', 'Executive KPIs & Ratios'),
    ('cash_flow', 'Monthly Cash-Flow Trend'),
    ('categories', 'Category Breakdown'),
    ('accounts', 'Account Balances'),
    ('investments', 'Investment Portfolio'),
    ('loans', 'Loans & Liabilities'),
    ('shared', 'Shared Expenses & Settlements'),
    ('products', 'Product Intelligence'),
    ('ledger', 'Transaction Ledger'),
    ('audit', '12-Check Audit Verification'),
  ];

  static ReportDefinition byType(ReportType type) =>
      all.firstWhere((d) => d.type == type, orElse: () => all.first);

  static List<ReportDefinition> byCategory(ReportCategory category) =>
      all.where((d) => d.category == category).toList();
}
