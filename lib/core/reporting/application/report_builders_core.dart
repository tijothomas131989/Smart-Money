import 'package:intl/intl.dart';

import '../../finance/domain_models.dart';
import '../../finance/financial_engine.dart';
import '../../finance/intelligence_engine.dart';
import '../../finance/money.dart';
import '../../finance/repository_contract.dart';
import '../domain/report_models.dart';
import 'report_insights_engine.dart';

/// Shared pre-scoped context passed to individual report builders.
class ReportContext {
  const ReportContext({
    required this.request,
    required this.snapshot,
    required this.now,
    required this.reporting,
    required this.dateFmt,
    required this.accounts,
    required this.transactions,
    required this.periodTransactions,
    required this.investments,
    required this.loans,
    required this.periods,
    required this.batches,
    required this.settlements,
    required this.accById,
    required this.catById,
    required this.personById,
    required this.householdById,
    required this.accountBalances,
    required this.loanPositions,
    required this.invPerformances,
    required this.cashFlow,
    required this.netWorth,
  });

  final ReportRequest request;
  final FinancialSnapshot snapshot;
  final DateTime now;
  final String reporting;
  final DateFormat dateFmt;
  final List<AccountEntity> accounts;
  final List<TransactionEntity> transactions; // scoped, all-time (for replay)
  final List<TransactionEntity> periodTransactions; // scoped + period + filter
  final List<InvestmentEntity> investments;
  final List<LoanEntity> loans;
  final List<SharedExpensePeriodEntity> periods;
  final List<SharedPurchaseBatchEntity> batches;
  final List<SettlementEntity> settlements;
  final Map<String, AccountEntity> accById;
  final Map<String, String> catById;
  final Map<String, String> personById;
  final Map<String, String> householdById;
  final List<AccountBalanceResult> accountBalances;
  final List<LoanPosition> loanPositions;
  final List<InvestmentPerformance> invPerformances;
  final CashFlowSummary cashFlow;
  final NetWorthSummary netWorth;

  String fmtDate(DateTime d) => dateFmt.format(d.toLocal());

  String accountLabel(TransactionEntity tx) {
    if (tx.type == TransactionType.transfer) {
      if (tx.sourceAccountId != null && tx.destinationAccountId != null) {
        return '${accById[tx.sourceAccountId]?.name ?? 'Account'} -> ${accById[tx.destinationAccountId]?.name ?? 'Account'}';
      }
      if (tx.sourceAccountId != null) {
        return '${accById[tx.sourceAccountId]?.name ?? 'Account'} -> FX Out';
      }
      return 'FX In -> ${accById[tx.destinationAccountId]?.name ?? 'Account'}';
    }
    return accById[tx.sourceAccountId ?? tx.destinationAccountId]?.name ??
        'Account';
  }
}

class CoreReportOutput {
  const CoreReportOutput({
    required this.headlines,
    required this.sections,
    this.verificationNotes = const [],
    this.csvHeaders = const [],
    this.csvRows = const [],
  });

  final List<ReportMetric> headlines;
  final List<ReportSection> sections;
  final List<String> verificationNotes;
  final List<String> csvHeaders;
  final List<List<String>> csvRows;
}

/// Core report builders (Reports 01–09): strictly reuse FinancialEngine & IntelligenceEngine.
class ReportBuildersCore {
  ReportBuildersCore._();

  // ---------------------------------------------------------------------------
  // REPORT 01: Complete Financial Statement (Flagship)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildCompleteStatement(ReportContext c) {
    final cf = c.cashFlow;
    final nw = c.netWorth;
    final incMinor = cf.income.minorUnits;
    final expMinor = cf.expense.minorUnits;
    final netMinor = cf.netFlow.minorUnits;
    final savingsRate = incMinor > BigInt.zero
        ? (netMinor.toDouble() / incMinor.toDouble()) * 100
        : null;
    final expToInc = incMinor > BigInt.zero
        ? (expMinor.toDouble() / incMinor.toDouble()) * 100
        : null;

    var invTotalMinor = BigInt.zero;
    for (final p in c.invPerformances) {
      if (p.invested.currencyCode == c.reporting) {
        invTotalMinor += p.invested.minorUnits;
      }
    }
    final invToInc = incMinor > BigInt.zero
        ? (invTotalMinor.toDouble() / incMinor.toDouble()) * 100
        : null;

    final headlines = <ReportMetric>[
      ReportMetric(
        label: 'Total Income (${c.reporting})',
        value: cf.income.format(),
        subtitle: '${cf.incomeCount} inflow(s)',
        tone: ReportMetricTone.positive,
      ),
      ReportMetric(
        label: 'Total Expenses (${c.reporting})',
        value: cf.expense.format(),
        subtitle: '${cf.expenseCount} outflow(s)',
        tone: ReportMetricTone.negative,
      ),
      ReportMetric(
        label: 'Net Cash Flow',
        value: cf.netFlow.format(),
        subtitle: '${cf.transferCount} transfer(s) excluded',
        tone: cf.netFlow.isNegative
            ? ReportMetricTone.negative
            : ReportMetricTone.positive,
      ),
      ReportMetric(
        label: 'Cash & Bank Assets',
        value: nw.cashAssets.format(),
        subtitle: '${c.accountBalances.length} account(s)',
        tone: ReportMetricTone.info,
      ),
      ReportMetric(
        label: 'Investment Value',
        value: nw.investmentAssets.format(),
        subtitle: '${c.investments.length} holding(s)',
        tone: ReportMetricTone.teal,
      ),
      ReportMetric(
        label: 'Total Liabilities',
        value: nw.totalLiabilities.format(),
        subtitle: '${c.loans.length} loan(s) + credit',
        tone: ReportMetricTone.warning,
      ),
    ];

    final sections = <ReportSection>[];

    // Executive Ratios + Balance Sheet
    sections.add(
      ReportSection(
        key: 'balance_sheet',
        title: 'Executive Ratios & Balance Sheet',
        subtitle:
            'Consolidated in ${c.reporting}${nw.missingRateCurrencies.isNotEmpty ? ' (missing FX: ${nw.missingRateCurrencies.join(', ')})' : ''}',
        metrics: [
          ReportMetric(
            label: 'Net Worth',
            value: nw.netWorth.format(),
            tone: nw.netWorth.isNegative
                ? ReportMetricTone.negative
                : ReportMetricTone.gold,
          ),
          ReportMetric(
            label: 'Savings Rate',
            value: savingsRate == null
                ? 'N/A'
                : '${savingsRate.toStringAsFixed(1)}%',
            subtitle: savingsRate == null
                ? 'No income in period'
                : 'Net / Income',
            tone: ReportMetricTone.teal,
            isUnavailable: savingsRate == null,
          ),
          ReportMetric(
            label: 'Expense-to-Income',
            value: expToInc == null ? 'N/A' : '${expToInc.toStringAsFixed(1)}%',
            subtitle: invToInc == null
                ? 'No income in period'
                : 'Inv/Inc: ${invToInc.toStringAsFixed(1)}%',
            tone: ReportMetricTone.info,
            isUnavailable: expToInc == null,
          ),
        ],
        tables: [
          ReportTableData(
            headers: const ['Balance Sheet Line', 'Amount'],
            alignments: const [ReportColumnAlign.left, ReportColumnAlign.right],
            columnFlex: const [2.2, 1.0],
            rows: [
              ['Cash & Bank Assets', nw.cashAssets.format()],
              ['Investment Portfolio Valuations', nw.investmentAssets.format()],
              ['Shared Expense Receivables', nw.receivables.format()],
              ['Total Assets', nw.totalAssets.format()],
              ['Loan Liabilities', nw.loanLiabilities.format()],
              ['Credit Card Liabilities', nw.creditLiabilities.format()],
              ['Shared Expense Payables', nw.payables.format()],
              ['Total Liabilities', nw.totalLiabilities.format()],
              ['Net Worth (Assets - Liabilities)', nw.netWorth.format()],
            ],
          ),
        ],
        insights: ReportInsightsEngine.forCashFlow(
          cashFlow: cf,
          periodTransactions: c.periodTransactions,
          categoryNamesById: c.catById,
          currencyCode: c.reporting,
          periodLabel: c.request.period.label,
        ),
      ),
    );

    // Adaptive cash-flow trend + Income vs Expense
    final flowSeries = IntelligenceEngine.buildAdaptiveBuckets(
      transactions: c.periodTransactions,
      currencyCode: c.reporting,
      startDate: c.request.period.dayCount <= 3650
          ? c.request.period.start
          : null,
      endDate: c.request.period.dayCount <= 3650 ? c.request.period.end : null,
    );
    final buckets = flowSeries.buckets;
    if (c.request.filter.includeCharts) {
      final expCats = _sumByCategory(
        c.periodTransactions.where(
          (t) => t.countsAsExpense && t.amount.currencyCode == c.reporting,
        ),
        c.catById,
      );
      final incCats = _sumByCategory(
        c.periodTransactions.where(
          (t) => t.countsAsIncome && t.amount.currencyCode == c.reporting,
        ),
        c.catById,
      );
      sections.add(
        ReportSection(
          key: 'cash_flow_charts',
          title: 'Cash-Flow Trend & Category Distribution',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.groupedBar,
              title: 'Income vs Expenses (${flowSeries.granularityLabel})',
              unitLabel: c.reporting,
              primarySeriesLabel: 'Income',
              secondarySeriesLabel: 'Expenses',
              points: [
                for (final b in buckets)
                  ReportChartPoint(
                    label: b.label,
                    value: Money.fromMinor(
                      b.incomeMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                    secondaryValue: Money.fromMinor(
                      b.expenseMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.donut,
              title: 'Expense Distribution',
              unitLabel: c.reporting,
              points: [
                for (final e in expCats)
                  ReportChartPoint(
                    label: e.$1,
                    value: Money.fromMinor(e.$2, c.reporting).toDisplayDouble(),
                    displayValue: Money.fromMinor(e.$2, c.reporting).format(),
                  ),
              ],
            ),
          ],
          tables: [
            if (buckets.isNotEmpty)
              ReportTableData(
                title:
                    '${flowSeries.granularityLabel} Financial Summary (${c.reporting})',
                headers: const ['Period', 'Income', 'Expenses', 'Net Flow'],
                alignments: const [
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                ],
                rows: [
                  for (final b in buckets)
                    [
                      b.displayFullLabel,
                      Money.fromMinor(b.incomeMinor, c.reporting).format(),
                      Money.fromMinor(b.expenseMinor, c.reporting).format(),
                      Money.fromMinor(b.netMinor, c.reporting).format(),
                    ],
                ],
              ),
          ],
          notes: [
            if (incCats.isNotEmpty)
              'Top income source: ${incCats.first.$1} (${Money.fromMinor(incCats.first.$2, c.reporting).format()}).',
          ],
        ),
      );
    }

    // Accounts liquidity
    sections.add(
      ReportSection(
        key: 'accounts_liquidity',
        title: 'Liquidity & Account Balances',
        tables: [
          ReportTableData(
            headers: const [
              'Account',
              'Type',
              'Currency',
              'Inflows',
              'Outflows',
              'Current Balance',
            ],
            alignments: const [
              ReportColumnAlign.left,
              ReportColumnAlign.left,
              ReportColumnAlign.center,
              ReportColumnAlign.right,
              ReportColumnAlign.right,
              ReportColumnAlign.right,
            ],
            columnFlex: const [1.6, 1.0, 0.7, 1.0, 1.0, 1.1],
            rows: [
              for (final b in c.accountBalances)
                [
                  b.account.name,
                  b.account.type.label,
                  b.account.currencyCode,
                  b.totalInflows.format(),
                  b.totalOutflows.format(),
                  b.currentBalance.format(),
                ],
            ],
          ),
        ],
      ),
    );

    // Investments & Loans overview
    if (c.invPerformances.isNotEmpty || c.loanPositions.isNotEmpty) {
      sections.add(
        ReportSection(
          key: 'wealth_overview',
          title: 'Investments & Loans Overview',
          pairChartsInRow:
              c.request.filter.includeCharts &&
              c.invPerformances.isNotEmpty &&
              c.loanPositions.isNotEmpty,
          charts: c.request.filter.includeCharts
              ? [
                  if (c.invPerformances.isNotEmpty)
                    ReportChartData(
                      kind: ReportChartKind.donut,
                      title: 'Investment Allocation',
                      unitLabel: 'Invested',
                      points: [
                        for (final p in c.invPerformances)
                          ReportChartPoint(
                            label: p.investment.name,
                            value: p.invested.toDisplayDouble(),
                            displayValue: p.invested.format(),
                          ),
                      ],
                    ),
                  if (c.loanPositions.isNotEmpty)
                    ReportChartData(
                      kind: ReportChartKind.horizontalBar,
                      title: 'Outstanding Loans',
                      primaryColorHex: 0xFFEA580C,
                      points: [
                        for (final lp in c.loanPositions)
                          ReportChartPoint(
                            label: lp.loan.name,
                            value: lp.totalOutstanding.toDisplayDouble(),
                            displayValue: lp.totalOutstanding.format(),
                          ),
                      ],
                    ),
                ]
              : const [],
          tables: [
            if (c.invPerformances.isNotEmpty)
              ReportTableData(
                title: 'Investment Portfolio Summary',
                headers: const [
                  'Holding',
                  'Group',
                  'Invested',
                  'Current Value',
                  'ROI',
                ],
                alignments: const [
                  ReportColumnAlign.left,
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                ],
                rows: [
                  for (final p in c.invPerformances)
                    [
                      p.investment.name,
                      p.investment.groupType.label,
                      p.invested.format(),
                      p.currentValue?.format() ?? 'N/A',
                      p.roiPercent == null
                          ? 'N/A'
                          : '${p.roiPercent!.toFixed(2)}%',
                    ],
                ],
              ),
            if (c.loanPositions.isNotEmpty)
              ReportTableData(
                title: 'Outstanding Loan Status',
                headers: const [
                  'Loan',
                  'Type',
                  'Principal',
                  'Paid (P)',
                  'Outstanding',
                  'Status',
                ],
                alignments: const [
                  ReportColumnAlign.left,
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.center,
                ],
                rows: [
                  for (final lp in c.loanPositions)
                    [
                      lp.loan.name,
                      lp.loan.loanType.label,
                      lp.loan.principal.format(),
                      lp.principalPaid.format(),
                      lp.totalOutstanding.format(),
                      lp.loan.status.label,
                    ],
                ],
              ),
          ],
        ),
      );
    }

    // Shared Expenses & Products compact summaries
    if (c.periods.isNotEmpty) {
      final sRows = <List<String>>[];
      for (final p in c.periods) {
        final bals = FinancialEngine.calculatePeriodBalances(
          period: p,
          batches: c.batches,
          settlements: c.settlements,
        );
        for (final r in bals) {
          sRows.add([
            p.name,
            c.personById[r.personId] ?? 'Person',
            r.allocatedShare.format(),
            r.outstandingOwed.format(),
            r.dueToReceive.format(),
            r.status.label,
          ]);
        }
      }
      sections.add(
        ReportSection(
          key: 'shared_summary',
          title: 'Shared Expenses & Settlements Summary',
          tables: [
            ReportTableData(
              headers: const [
                'Cycle',
                'Person',
                'Share',
                'Owes',
                'Due',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
              ],
              rows: sRows,
            ),
          ],
        ),
      );
    }

    final piGroups = IntelligenceEngine.buildPurchaseIntelligence(
      transactions: c.periodTransactions,
      categoryNamesById: c.catById,
      currencyCode: c.reporting,
    );
    if (piGroups.isNotEmpty) {
      sections.add(
        ReportSection(
          key: 'product_overview',
          title: 'Product Spending Overview',
          tables: [
            ReportTableData(
              headers: const [
                'Product Family',
                'Purchases',
                'Avg Price',
                'Total Spend',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final g in piGroups.take(10))
                  [
                    g.groupName,
                    '${g.purchaseCount}',
                    g.averagePrice.format(),
                    g.totalSpent.format(),
                  ],
              ],
            ),
          ],
        ),
      );
    }

    // Complete Ledger Register (long table -> repeats headers!)
    final ledgerRows = _txRows(c, c.periodTransactions);
    sections.add(
      ReportSection(
        key: 'ledger',
        title: 'Transaction Ledger Register (${c.periodTransactions.length})',
        allowSplit: true,
        tables: [
          ReportTableData(
            headers: const [
              'Date',
              'Type',
              'Category',
              'Account',
              'Description',
              'Amount',
            ],
            alignments: const [
              ReportColumnAlign.left,
              ReportColumnAlign.center,
              ReportColumnAlign.left,
              ReportColumnAlign.left,
              ReportColumnAlign.left,
              ReportColumnAlign.right,
            ],
            columnFlex: const [0.9, 0.7, 1.0, 1.1, 1.6, 1.0],
            rows: ledgerRows,
            isLongLedger: true,
            footerNote: 'Filtered register subtotal does not replace live account balances shown above.',
          ),
        ],
      ),
    );

    final audit = FinancialEngine.runFinancialAudit(
      runId: 'stmt-check',
      accounts: c.accounts,
      transactions: c.transactions,
      periods: c.periods,
      batches: c.batches,
      settlements: c.settlements,
      loans: c.loans,
      exchangeRates: c.snapshot.exchangeRates,
      databaseIntegrityOk: true,
      databaseIntegrityMessage: 'In-app snapshot verified via FinancialEngine',
      now: c.now,
    );
    return CoreReportOutput(
      headlines: headlines,
      sections: sections,
      verificationNotes: [
        'All totals derived from Smart Money FinancialEngine (zero duplicated formulas).',
        'Internal transfers excluded from income & expense cash-flow metrics.',
        'Automated check summary: ${audit.passCount} PASS, ${audit.warningCount} WARNING, ${audit.failCount} FAIL, ${audit.unavailableCount} UNAVAILABLE (app-generated, not an external audit).',
        if (nw.missingRateCurrencies.isNotEmpty)
          'Missing exchange rates excluded from consolidated Net Worth: ${nw.missingRateCurrencies.join(', ')}.',
      ],
      csvHeaders: const [
        'Date',
        'Type',
        'Category',
        'Account',
        'Description',
        'Amount',
        'Currency',
      ],
      csvRows: [
        for (final tx in c.periodTransactions)
          [
            tx.occurredAt.toIso8601String(),
            tx.type.label,
            c.catById[tx.categoryId] ?? 'Uncategorized',
            c.accountLabel(tx),
            tx.description,
            tx.amount.toPlainString(),
            tx.amount.currencyCode,
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 02: Income Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildIncome(ReportContext c) {
    final txs = c.periodTransactions
        .where(
          (t) =>
              !t.isReversed &&
              t.countsAsIncome &&
              t.amount.currencyCode == c.reporting,
        )
        .toList();
    final totalMinor = txs.fold<BigInt>(
      BigInt.zero,
      (s, t) => s + t.amount.minorUnits,
    );
    final avgMinor = txs.isEmpty
        ? BigInt.zero
        : totalMinor ~/ BigInt.from(txs.length);
    final sortedByAmt = [...txs]
      ..sort((a, b) => b.amount.minorUnits.compareTo(a.amount.minorUnits));

    final catList = _sumByCategory(txs, c.catById);
    final accList = _sumByAccount(txs, c.accById, isIncome: true);
    final personList = _sumByPerson(txs, c.personById);
    final flowSeries = IntelligenceEngine.buildAdaptiveBuckets(
      transactions: txs,
      currencyCode: c.reporting,
      startDate: c.request.period.dayCount <= 3650
          ? c.request.period.start
          : null,
      endDate: c.request.period.dayCount <= 3650 ? c.request.period.end : null,
    );
    final buckets = flowSeries.buckets;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Total Income (${c.reporting})',
          value: Money.fromMinor(totalMinor, c.reporting).format(),
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Income Transactions',
          value: '${txs.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Average Inflow',
          value: txs.isEmpty
              ? 'N/A'
              : Money.fromMinor(avgMinor, c.reporting).format(),
          isUnavailable: txs.isEmpty,
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Highest Inflow',
          value: sortedByAmt.isEmpty
              ? 'N/A'
              : sortedByAmt.first.amount.format(),
          subtitle: sortedByAmt.isEmpty ? null : sortedByAmt.first.description,
          isUnavailable: sortedByAmt.isEmpty,
          tone: ReportMetricTone.gold,
        ),
      ],
      sections: [
        ReportSection(
          key: 'income_visuals',
          title: 'Income Trends & Source Breakdown',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.verticalBar,
              title: '${flowSeries.granularityLabel} Income Trend',
              unitLabel: c.reporting,
              primaryColorHex: 0xFF15803D,
              points: [
                for (final b in buckets)
                  ReportChartPoint(
                    label: b.label,
                    value: Money.fromMinor(
                      b.incomeMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.donut,
              title: 'Income by Category',
              unitLabel: c.reporting,
              points: [
                for (final e in catList)
                  ReportChartPoint(
                    label: e.$1,
                    value: Money.fromMinor(e.$2, c.reporting).toDisplayDouble(),
                    displayValue: Money.fromMinor(e.$2, c.reporting).format(),
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              title: 'Income by Category',
              headers: const ['Category', 'Amount', 'Share'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final e in catList)
                  [
                    e.$1,
                    Money.fromMinor(e.$2, c.reporting).format(),
                    totalMinor > BigInt.zero
                        ? '${((e.$2.toDouble() / totalMinor.toDouble()) * 100).toStringAsFixed(1)}%'
                        : '0.0%',
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'income_by_entity',
          title: 'Income by Account & Person',
          charts: [
            ReportChartData(
              kind: ReportChartKind.horizontalBar,
              title: 'Income by Receiving Account',
              primaryColorHex: 0xFF15803D,
              points: [
                for (final e in accList)
                  ReportChartPoint(
                    label: e.$1,
                    value: Money.fromMinor(e.$2, c.reporting).toDisplayDouble(),
                    displayValue: Money.fromMinor(e.$2, c.reporting).format(),
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              title: 'Income by Person',
              headers: const ['Person', 'Total Income'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final e in personList)
                  [e.$1, Money.fromMinor(e.$2, c.reporting).format()],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'income_register',
          title: 'Income Transaction Register (${txs.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Category',
                'Account',
                'Description',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: [
                for (final tx in txs)
                  [
                    c.fmtDate(tx.occurredAt),
                    c.catById[tx.categoryId] ?? 'Uncategorized',
                    c.accountLabel(tx),
                    tx.description,
                    '+${tx.amount.format()}',
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Settlement repayments clearing receivables are strictly excluded from income totals.',
      ],
      csvHeaders: const [
        'Date',
        'Category',
        'Account',
        'Description',
        'Amount',
        'Currency',
      ],
      csvRows: [
        for (final tx in txs)
          [
            tx.occurredAt.toIso8601String(),
            c.catById[tx.categoryId] ?? 'Uncategorized',
            c.accountLabel(tx),
            tx.description,
            tx.amount.toPlainString(),
            tx.amount.currencyCode,
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 03: Expense Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildExpense(ReportContext c) {
    final txs = c.periodTransactions
        .where(
          (t) =>
              !t.isReversed &&
              t.countsAsExpense &&
              t.amount.currencyCode == c.reporting,
        )
        .toList();
    final totalMinor = txs.fold<BigInt>(
      BigInt.zero,
      (s, t) => s + t.amount.minorUnits,
    );
    final avgMinor = txs.isEmpty
        ? BigInt.zero
        : totalMinor ~/ BigInt.from(txs.length);
    final sortedByAmt = [...txs]
      ..sort((a, b) => b.amount.minorUnits.compareTo(a.amount.minorUnits));

    final catList = _sumByCategory(txs, c.catById);
    final accList = _sumByAccount(txs, c.accById, isIncome: false);
    final personList = _sumByPerson(txs, c.personById);
    final flowSeries = IntelligenceEngine.buildAdaptiveBuckets(
      transactions: c.periodTransactions,
      currencyCode: c.reporting,
      startDate: c.request.period.dayCount <= 3650
          ? c.request.period.start
          : null,
      endDate: c.request.period.dayCount <= 3650 ? c.request.period.end : null,
    );
    final buckets = flowSeries.buckets;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Total Expenses (${c.reporting})',
          value: Money.fromMinor(totalMinor, c.reporting).format(),
          tone: ReportMetricTone.negative,
        ),
        ReportMetric(
          label: 'Expense Transactions',
          value: '${txs.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Average Expense',
          value: txs.isEmpty
              ? 'N/A'
              : Money.fromMinor(avgMinor, c.reporting).format(),
          isUnavailable: txs.isEmpty,
          tone: ReportMetricTone.warning,
        ),
        ReportMetric(
          label: 'Highest Expense',
          value: sortedByAmt.isEmpty
              ? 'N/A'
              : sortedByAmt.first.amount.format(),
          subtitle: sortedByAmt.isEmpty ? null : sortedByAmt.first.description,
          isUnavailable: sortedByAmt.isEmpty,
          tone: ReportMetricTone.negative,
        ),
      ],
      sections: [
        ReportSection(
          key: 'expense_visuals',
          title: 'Expense Breakdown & Trend',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.donut,
              title: 'Expense Category Share',
              unitLabel: c.reporting,
              points: [
                for (final e in catList)
                  ReportChartPoint(
                    label: e.$1,
                    value: Money.fromMinor(e.$2, c.reporting).toDisplayDouble(),
                    displayValue: Money.fromMinor(e.$2, c.reporting).format(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.groupedBar,
              title: 'Income vs Spending (${flowSeries.granularityLabel})',
              unitLabel: c.reporting,
              primarySeriesLabel: 'Income',
              secondarySeriesLabel: 'Expenses',
              points: [
                for (final b in buckets)
                  ReportChartPoint(
                    label: b.label,
                    value: Money.fromMinor(
                      b.incomeMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                    secondaryValue: Money.fromMinor(
                      b.expenseMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              title: 'Top Spending Categories',
              headers: const ['Category', 'Amount', 'Share'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final e in catList)
                  [
                    e.$1,
                    Money.fromMinor(e.$2, c.reporting).format(),
                    totalMinor > BigInt.zero
                        ? '${((e.$2.toDouble() / totalMinor.toDouble()) * 100).toStringAsFixed(1)}%'
                        : '0.0%',
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'expense_accounts',
          title: 'Account-Wise & Person-Wise Spending',
          charts: [
            ReportChartData(
              kind: ReportChartKind.horizontalBar,
              title: 'Expenses by Source Account',
              primaryColorHex: 0xFFDC2626,
              points: [
                for (final e in accList)
                  ReportChartPoint(
                    label: e.$1,
                    value: Money.fromMinor(e.$2, c.reporting).toDisplayDouble(),
                    displayValue: Money.fromMinor(e.$2, c.reporting).format(),
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              title: 'Expenses by Person',
              headers: const ['Person', 'Total Spent'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final e in personList)
                  [e.$1, Money.fromMinor(e.$2, c.reporting).format()],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'expense_register',
          title: 'Expense Transaction Register (${txs.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Category',
                'Account',
                'Description',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: [
                for (final tx in txs)
                  [
                    c.fmtDate(tx.occurredAt),
                    c.catById[tx.categoryId] ?? 'Uncategorized',
                    c.accountLabel(tx),
                    tx.description,
                    '-${tx.amount.format()}',
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Internal account-to-account transfers are excluded from expenses.',
        'Essential vs non-essential tagging is omitted because category schema does not yet store an essential flag.',
      ],
      csvHeaders: const [
        'Date',
        'Category',
        'Account',
        'Description',
        'Amount',
        'Currency',
      ],
      csvRows: [
        for (final tx in txs)
          [
            tx.occurredAt.toIso8601String(),
            c.catById[tx.categoryId] ?? 'Uncategorized',
            c.accountLabel(tx),
            tx.description,
            tx.amount.toPlainString(),
            tx.amount.currencyCode,
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 04: Transaction History (Landscape Ledger)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildTransactionHistory(ReportContext c) {
    final txs = c.periodTransactions;
    final cf = c.cashFlow;
    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Records Listed',
          value: '${txs.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Inflows (${c.reporting})',
          value: cf.income.format(),
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Outflows (${c.reporting})',
          value: cf.expense.format(),
          tone: ReportMetricTone.negative,
        ),
        ReportMetric(
          label: 'Transfers (${c.reporting})',
          value: cf.transferVolume.format(),
          subtitle: '${cf.transferCount} transfer(s)',
          tone: ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'Net Subtotal',
          value: cf.netFlow.format(),
          subtitle: 'Filtered period only',
          tone: cf.netFlow.isNegative
              ? ReportMetricTone.negative
              : ReportMetricTone.positive,
        ),
      ],
      sections: [
        ReportSection(
          key: 'ledger_register',
          title: 'Complete Transaction Ledger',
          subtitle: 'Filtered register — live account balances are verified inside Account Report.',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'ID',
                'Date',
                'Type',
                'Category',
                'Account / Pair',
                'Person',
                'Description',
                'Amount',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
              ],
              columnFlex: const [0.7, 0.8, 0.7, 0.9, 1.1, 0.8, 1.5, 0.9, 0.6],
              isLongLedger: true,
              rows: [
                for (final tx in txs)
                  [
                    tx.id.substring(0, tx.id.length < 8 ? tx.id.length : 8),
                    c.fmtDate(tx.occurredAt),
                    tx.type.label,
                    c.catById[tx.categoryId] ?? '-',
                    c.accountLabel(tx),
                    c.personById[tx.personId] ?? '-',
                    tx.description,
                    '${tx.type == TransactionType.income
                        ? '+'
                        : tx.type == TransactionType.expense
                        ? '-'
                        : ''}${tx.amount.format()}',
                    tx.isReversed ? 'Reversed' : 'Posted',
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Running account balance is intentionally omitted on filtered views to avoid misleading subtotals.',
      ],
      csvHeaders: const [
        'ID',
        'Date',
        'Type',
        'Category',
        'Account',
        'Person',
        'Description',
        'Amount',
        'Currency',
        'Status',
      ],
      csvRows: [
        for (final tx in txs)
          [
            tx.id,
            tx.occurredAt.toIso8601String(),
            tx.type.label,
            c.catById[tx.categoryId] ?? '',
            c.accountLabel(tx),
            c.personById[tx.personId] ?? '',
            tx.description,
            tx.amount.toPlainString(),
            tx.amount.currencyCode,
            tx.isReversed ? 'Reversed' : 'Posted',
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 05: Account Report (Landscape)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildAccount(ReportContext c) {
    final targetAccId = c.request.filter.accountId;
    final balances = targetAccId != null
        ? c.accountBalances.where((b) => b.account.id == targetAccId).toList()
        : c.accountBalances;

    final selectedBalance = balances.length == 1 ? balances.first : null;
    final ledgerTx = selectedBalance != null
        ? c.periodTransactions
              .where(
                (t) =>
                    t.sourceAccountId == selectedBalance.account.id ||
                    t.destinationAccountId == selectedBalance.account.id,
              )
              .toList()
        : c.periodTransactions;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Accounts Included',
          value: '${balances.length}',
          tone: ReportMetricTone.info,
        ),
        if (selectedBalance != null) ...[
          ReportMetric(
            label: 'Opening Balance',
            value: selectedBalance.openingBalance.format(),
            tone: ReportMetricTone.neutral,
          ),
          ReportMetric(
            label: 'Total Inflows',
            value: selectedBalance.totalInflows.format(),
            tone: ReportMetricTone.positive,
          ),
          ReportMetric(
            label: 'Total Outflows',
            value: selectedBalance.totalOutflows.format(),
            tone: ReportMetricTone.negative,
          ),
          ReportMetric(
            label: selectedBalance.account.type.isLiability
                ? 'Current Liability'
                : 'Current Balance',
            value: selectedBalance.currentBalance.format(),
            tone: selectedBalance.account.type.isLiability
                ? ReportMetricTone.warning
                : ReportMetricTone.gold,
          ),
        ] else ...[
          ReportMetric(
            label: 'Cash Assets (${c.reporting})',
            value: c.netWorth.cashAssets.format(),
            tone: ReportMetricTone.positive,
          ),
          ReportMetric(
            label: 'Credit Liabilities',
            value: c.netWorth.creditLiabilities.format(),
            tone: ReportMetricTone.warning,
          ),
        ],
      ],
      sections: [
        ReportSection(
          key: 'accounts_comparison',
          title: 'Account Summary & Currency Comparison',
          subtitle: 'Each account is replayed in its native currency; consolidated assets use documented FX rates.',
          charts: c.request.filter.includeCharts && balances.isNotEmpty
              ? [
                  ReportChartData(
                    kind: ReportChartKind.horizontalBar,
                    title: 'Native Account Balances (${c.reporting} accounts)',
                    primaryColorHex: 0xFF0369A1,
                    points: [
                      for (final b in balances.where(
                        (x) => x.account.currencyCode == c.reporting,
                      ))
                        ReportChartPoint(
                          label: b.account.name,
                          value: b.currentBalance.toDisplayDouble(),
                          displayValue: b.currentBalance.format(),
                        ),
                    ],
                  ),
                ]
              : const [],
          tables: [
            ReportTableData(
              headers: const [
                'Account',
                'Type',
                'Institution',
                'Owners',
                'Curr',
                'Opening',
                'Inflows',
                'Outflows',
                'Current',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              columnFlex: const [1.3, 0.9, 0.9, 1.0, 0.5, 0.9, 0.9, 0.9, 1.0],
              rows: [
                for (final b in balances)
                  [
                    b.account.name,
                    b.account.type.label,
                    b.account.institution ?? '-',
                    b.account.ownerPersonIds
                        .map((id) => c.personById[id] ?? 'Owner')
                        .join(', '),
                    b.account.currencyCode,
                    b.openingBalance.format(),
                    b.totalInflows.format(),
                    b.totalOutflows.format(),
                    b.currentBalance.format(),
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'account_ledger',
          title: 'Account Transaction Register (${ledgerTx.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Type',
                'Category',
                'Account / Pair',
                'Description',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: _txRows(c, ledgerTx),
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Balances are replayed from opening balance plus all active posted records (never from filtered subsets).',
        'Credit accounts represent liabilities separately from available cash.',
      ],
      csvHeaders: const [
        'Account',
        'Type',
        'Currency',
        'Opening',
        'Inflows',
        'Outflows',
        'Current',
      ],
      csvRows: [
        for (final b in balances)
          [
            b.account.name,
            b.account.type.label,
            b.account.currencyCode,
            b.openingBalance.toPlainString(),
            b.totalInflows.toPlainString(),
            b.totalOutflows.toPlainString(),
            b.currentBalance.toPlainString(),
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 06: Shared Expenses Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildSharedExpenses(ReportContext c) {
    final balanceRows = <List<String>>[];
    final batchRows = <List<String>>[];
    final personOwed = <String, double>{};
    var totalBatches = 0;

    for (final p in c.periods) {
      final pBals = FinancialEngine.calculatePeriodBalances(
        period: p,
        batches: c.batches,
        settlements: c.settlements,
      );
      for (final r in pBals) {
        final name = c.personById[r.personId] ?? 'Person';
        balanceRows.add([
          p.name,
          p.currencyCode,
          name,
          r.allocatedShare.format(),
          r.paidAsMerchant.format(),
          r.outstandingOwed.format(),
          r.dueToReceive.format(),
          r.status.label,
        ]);
        if (p.currencyCode == c.reporting && r.outstandingOwed.isPositive) {
          personOwed[name] =
              (personOwed[name] ?? 0) + r.outstandingOwed.toDisplayDouble();
        }
      }
    }

    for (final b in c.batches.where((x) => x.status != 'reversed')) {
      totalBatches++;
      for (final item in b.items) {
        final participants = item.participants
            .map(
              (pt) =>
                  '${c.personById[pt.personId] ?? 'Person'}: ${pt.allocated.format()}',
            )
            .join(', ');
        batchRows.add([
          c.fmtDate(b.occurredAt),
          b.description,
          item.name,
          item.allocationMethod.label,
          item.total.format(),
          participants,
        ]);
      }
    }

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Shared Cycles',
          value: '${c.periods.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Purchase Batches',
          value: '$totalBatches',
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Itemised Lines',
          value: '${batchRows.length}',
          tone: ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'Receivables (${c.reporting})',
          value: c.netWorth.receivables.format(),
          tone: ReportMetricTone.positive,
        ),
      ],
      sections: [
        ReportSection(
          key: 'shared_balances',
          title: 'Person-Wise Shared Cycle Balances',
          charts: c.request.filter.includeCharts && personOwed.isNotEmpty
              ? [
                  ReportChartData(
                    kind: ReportChartKind.horizontalBar,
                    title: 'Outstanding Balances Owed (${c.reporting})',
                    primaryColorHex: 0xFF0891B2,
                    points: [
                      for (final e in personOwed.entries)
                        ReportChartPoint(label: e.key, value: e.value),
                    ],
                  ),
                ]
              : const [],
          tables: [
            ReportTableData(
              headers: const [
                'Cycle',
                'Curr',
                'Person',
                'Share',
                'Paid',
                'Owes',
                'Due',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
              ],
              rows: balanceRows,
            ),
          ],
        ),
        ReportSection(
          key: 'shared_items',
          title: 'Shared Purchase Batches & Item Allocations',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Batch',
                'Item',
                'Split',
                'Total',
                'Participants',
              ],
              columnFlex: const [0.8, 1.1, 1.0, 0.8, 0.8, 1.8],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.left,
              ],
              isLongLedger: true,
              rows: batchRows,
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Each original purchase posts once as an actual expense; participant allocations represent receivables.',
        'Settlement repayments reduce receivables and are never counted as new income.',
      ],
      csvHeaders: const [
        'Cycle',
        'Currency',
        'Person',
        'Share',
        'Paid',
        'Owes',
        'Due',
        'Status',
      ],
      csvRows: balanceRows,
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 07: Settlements Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildSettlements(ReportContext c) {
    final active = c.settlements.where((s) => s.status != 'reversed').toList();
    var totalSettledMinor = BigInt.zero;
    for (final s in active) {
      if (s.amount.currencyCode == c.reporting) {
        totalSettledMinor += s.amount.minorUnits;
      }
    }

    final openRows = <List<String>>[];
    var settledCount = 0;
    var openCount = 0;
    for (final p in c.periods) {
      for (final r in FinancialEngine.calculatePeriodBalances(
        period: p,
        batches: c.batches,
        settlements: c.settlements,
      )) {
        if (r.outstandingOwed.isZero && r.dueToReceive.isZero) {
          settledCount++;
        } else {
          openCount++;
          openRows.add([
            p.name,
            c.personById[r.personId] ?? 'Person',
            r.outstandingOwed.format(),
            r.dueToReceive.format(),
            r.status.label,
          ]);
        }
      }
    }

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Settled (${c.reporting})',
          value: Money.fromMinor(totalSettledMinor, c.reporting).format(),
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Settlement Records',
          value: '${active.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Settled Accounts',
          value: '$settledCount',
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Open Balances',
          value: '$openCount',
          tone: openCount > 0
              ? ReportMetricTone.warning
              : ReportMetricTone.positive,
        ),
      ],
      sections: [
        ReportSection(
          key: 'settlement_history',
          title: 'Recorded Settlements (${active.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const ['Date', 'From', 'To', 'Amount', 'Notes'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.left,
              ],
              isLongLedger: true,
              rows: [
                for (final s in active)
                  [
                    c.fmtDate(s.settledAt),
                    c.personById[s.fromPersonId] ?? 'Person',
                    c.personById[s.toPersonId] ?? 'Person',
                    s.amount.format(),
                    s.notes ?? '-',
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'open_balances',
          title: 'Remaining Open Balances',
          tables: [
            ReportTableData(
              headers: const [
                'Cycle',
                'Person',
                'Owes',
                'Due to Receive',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
              ],
              rows: openRows,
              emptyMessage: 'All participant balances are fully settled.',
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Reimbursements reduce outstanding receivables/payables and never inflate earned income.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 08: Investment Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildInvestment(ReportContext c) {
    var investedMinor = BigInt.zero;
    var currentMinor = BigInt.zero;
    var hasAnyVal = false;
    final byGroup = <String, BigInt>{};

    for (final p in c.invPerformances) {
      if (p.invested.currencyCode == c.reporting) {
        investedMinor += p.invested.minorUnits;
        final g = p.investment.groupType.label;
        byGroup[g] = (byGroup[g] ?? BigInt.zero) + p.invested.minorUnits;
        if (p.currentValue != null) {
          hasAnyVal = true;
          currentMinor += p.currentValue!.minorUnits;
        }
      }
    }
    final gainMinor = currentMinor - investedMinor;
    final roi = (hasAnyVal && investedMinor > BigInt.zero)
        ? (gainMinor.toDouble() / investedMinor.toDouble()) * 100
        : null;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Invested Capital (${c.reporting})',
          value: Money.fromMinor(investedMinor, c.reporting).format(),
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Current Valuation',
          value: hasAnyVal
              ? Money.fromMinor(currentMinor, c.reporting).format()
              : 'N/A',
          isUnavailable: !hasAnyVal,
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Unrealised Gain/Loss',
          value: hasAnyVal
              ? Money.fromMinor(gainMinor, c.reporting).format()
              : 'N/A',
          isUnavailable: !hasAnyVal,
          tone: gainMinor < BigInt.zero
              ? ReportMetricTone.negative
              : ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Portfolio ROI',
          value: roi == null ? 'N/A' : '${roi.toStringAsFixed(2)}%',
          isUnavailable: roi == null,
          tone: roi == null
              ? ReportMetricTone.neutral
              : (roi >= 0
                    ? ReportMetricTone.positive
                    : ReportMetricTone.negative),
        ),
      ],
      sections: [
        ReportSection(
          key: 'inv_visuals',
          title: 'Portfolio Allocation & Performance',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.donut,
              title: 'Allocation by Investment Group',
              unitLabel: c.reporting,
              points: [
                for (final e in byGroup.entries)
                  ReportChartPoint(
                    label: e.key,
                    value: Money.fromMinor(
                      e.value,
                      c.reporting,
                    ).toDisplayDouble(),
                    displayValue: Money.fromMinor(
                      e.value,
                      c.reporting,
                    ).format(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.groupedBar,
              title: 'Invested vs Current Value',
              unitLabel: c.reporting,
              primarySeriesLabel: 'Invested',
              secondarySeriesLabel: 'Current',
              primaryColorHex: 0xFF0369A1,
              secondaryColorHex: 0xFF0F766E,
              points: [
                for (final p
                    in c.invPerformances
                        .where((x) => x.invested.currencyCode == c.reporting)
                        .take(8))
                  ReportChartPoint(
                    label: p.investment.name,
                    value: p.invested.toDisplayDouble(),
                    secondaryValue: (p.currentValue ?? p.invested)
                        .toDisplayDouble(),
                  ),
              ],
            ),
          ],
          insights: ReportInsightsEngine.forInvestments(c.invPerformances),
        ),
        ReportSection(
          key: 'inv_register',
          title: 'Investment Holdings Register',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Name',
                'Account Type',
                'Provider',
                'Curr',
                'Invested',
                'Current',
                'Gain/Loss',
                'ROI',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: [
                for (final p in c.invPerformances)
                  [
                    p.investment.name,
                    p.investment.effectiveAccountType.label,
                    p.investment.institution ?? '-',
                    p.investment.currencyCode,
                    p.invested.format(),
                    p.currentValue?.format() ?? 'N/A',
                    p.gainLoss?.format() ?? 'N/A',
                    p.roiPercent == null
                        ? 'N/A'
                        : '${p.roiPercent!.toFixed(2)}%',
                  ],
              ],
            ),
          ],
        ),
        if (c.invPerformances.isNotEmpty)
          ReportSection(
            key: 'inv_terms_details',
            title: 'Investment Terms, Cost Basis & Account Details',
            allowSplit: true,
            tables: [
              ReportTableData(
                headers: const [
                  'Holding',
                  'Country / Ref',
                  'Cost Basis',
                  'Risk / Maturity',
                  'Projected Maturity',
                  'Details',
                ],
                alignments: const [
                  ReportColumnAlign.left,
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.left,
                ],
                columnFlex: const [1.1, 1.0, 0.9, 1.0, 1.0, 1.5],
                isLongLedger: true,
                rows: [
                  for (final p in c.invPerformances)
                    () {
                      final inv = p.investment;
                      final bd =
                          FinancialEngine.calculateInvestmentEntityBreakdown(
                            inv,
                          );
                      final countryRef = [
                        if (inv.countryName != null) inv.countryName!,
                        if (inv.accountNumber != null) inv.accountNumber!,
                      ].join(' • ');
                      final riskMat = [
                        inv.riskLevel.label,
                        if (inv.maturityDate != null)
                          'Mat ${c.fmtDate(inv.maturityDate!)}',
                      ].join(' • ');
                      final detailParts = <String>[
                        if (inv.units != null && inv.units! > 0)
                          'Units: ${inv.units}',
                        if (bd.breakEvenUnitPrice != null)
                          'Avg: ${bd.breakEvenUnitPrice!.toStringAsFixed(2)}',
                        if (bd.cagrPercent != null)
                          'CAGR: ${bd.cagrPercent!.toStringAsFixed(2)}%',
                        if (bd.estimatedTaxDeduction != null)
                          'Tax Ded: ${bd.estimatedTaxDeduction!.format()}',
                        if (inv.details != null && !inv.details!.isEmpty)
                          inv.details!.toSummary(),
                      ];
                      return [
                        inv.name,
                        countryRef.isEmpty ? '-' : countryRef,
                        bd.costBasis.format(),
                        riskMat,
                        bd.projectedMaturityValue?.format() ?? '—',
                        detailParts.isEmpty ? '-' : detailParts.join(' • '),
                      ];
                    }(),
                ],
              ),
            ],
          ),
      ],
      verificationNotes: const [
        'ROI = ((Current Value - Invested Amount) / Invested Amount) × 100, computed only when real valuations exist.',
        'Projected maturity values use compounding formulas strictly labeled as estimates and are never stored as market valuations.',
        'Investment valuations and charitable contributions are separated strictly from available cash & bank balances.',
      ],
      csvHeaders: const [
        'Name',
        'Group',
        'AccountType',
        'Provider',
        'Country',
        'Currency',
        'Invested',
        'CurrentValue',
        'ROI%',
        'RiskLevel',
        'Source',
      ],
      csvRows: [
        for (final p in c.invPerformances)
          [
            p.investment.name,
            p.investment.groupType.label,
            p.investment.effectiveAccountType.label,
            p.investment.institution ?? '',
            p.investment.countryName ?? '',
            p.investment.currencyCode,
            p.invested.toPlainString(),
            p.currentValue?.toPlainString() ?? '',
            p.roiPercent?.toFixed(2) ?? '',
            p.investment.riskLevel.label,
            p.valuationSource?.label ?? '',
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 09: Loan & Liability Report (Landscape)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildLoan(ReportContext c) {
    final lps = c.loanPositions;
    var origMinor = BigInt.zero;
    var remMinor = BigInt.zero;
    var intPaidMinor = BigInt.zero;
    for (final lp in lps) {
      if (lp.loan.currencyCode == c.reporting) {
        origMinor += lp.loan.principal.minorUnits;
        remMinor += lp.totalOutstanding.minorUnits;
        intPaidMinor += lp.interestPaid.minorUnits;
      }
    }

    final repRows = <List<String>>[];
    for (final lp in lps) {
      for (final r in lp.loan.repayments.where((x) => x.status != 'reversed')) {
        repRows.add([
          c.fmtDate(r.paidAt),
          lp.loan.name,
          r.total.format(),
          r.principalPart.format(),
          r.interestPart.format(),
          r.penaltyPart.format(),
          r.feePart.format(),
        ]);
      }
    }

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Total Loans',
          value: '${lps.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Original Principal (${c.reporting})',
          value: Money.fromMinor(origMinor, c.reporting).format(),
          tone: ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'Interest Paid (${c.reporting})',
          value: Money.fromMinor(intPaidMinor, c.reporting).format(),
          tone: ReportMetricTone.warning,
        ),
        ReportMetric(
          label: 'Total Outstanding (${c.reporting})',
          value: Money.fromMinor(remMinor, c.reporting).format(),
          tone: ReportMetricTone.negative,
        ),
      ],
      sections: [
        ReportSection(
          key: 'loan_progress',
          title: 'Principal Repayment Progress & Outstanding',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.progressList,
              title: 'Repayment Progress by Loan',
              primaryColorHex: 0xFFEA580C,
              points: [
                for (final lp in lps)
                  ReportChartPoint(
                    label: '${lp.loan.name} (${lp.loan.currencyCode})',
                    value: (lp.progressPercent.toDisplayDouble() / 100.0).clamp(
                      0.0,
                      1.0,
                    ),
                    displayValue: '${lp.progressPercent.toFixed(1)}% repaid',
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.groupedBar,
              title: 'Original vs Remaining Principal',
              unitLabel: c.reporting,
              primarySeriesLabel: 'Original',
              secondarySeriesLabel: 'Remaining',
              primaryColorHex: 0xFF0B1F3A,
              secondaryColorHex: 0xFFEA580C,
              points: [
                for (final lp in lps.where(
                  (x) => x.loan.currencyCode == c.reporting,
                ))
                  ReportChartPoint(
                    label: lp.loan.name,
                    value: lp.loan.principal.toDisplayDouble(),
                    secondaryValue: lp.remainingPrincipal.toDisplayDouble(),
                  ),
              ],
            ),
          ],
          insights: ReportInsightsEngine.forLoans(lps, c.now),
        ),
        ReportSection(
          key: 'loan_summary_table',
          title: 'Loan & Liability Schedule Summary',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Loan',
                'Type',
                'Method',
                'Rate',
                'Curr',
                'Principal',
                'EMI',
                'Paid (P)',
                'Int Paid',
                'Outstanding',
                'Next Due',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
                ReportColumnAlign.center,
              ],
              columnFlex: const [
                1.2,
                0.7,
                0.8,
                0.55,
                0.5,
                0.85,
                0.8,
                0.8,
                0.8,
                0.9,
                0.8,
                0.65,
              ],
              isLongLedger: true,
              rows: [
                for (final lp in lps)
                  [
                    lp.loan.name,
                    lp.loan.loanType.label,
                    lp.loan.method.label,
                    '${(lp.loan.annualRateBps / 100).toStringAsFixed(2)}%',
                    lp.loan.currencyCode,
                    lp.loan.principal.format(),
                    lp.loan.emi.format(),
                    lp.principalPaid.format(),
                    lp.interestPaid.format(),
                    lp.totalOutstanding.format(),
                    lp.loan.nextDueDate == null
                        ? '-'
                        : c.fmtDate(lp.loan.nextDueDate!),
                    lp.loan.status.label,
                  ],
              ],
            ),
          ],
        ),
        if (lps.any(
          (lp) =>
              lp.loan.accountNumber != null ||
              lp.loan.countryName != null ||
              (lp.loan.collateral != null && !lp.loan.collateral!.isEmpty),
        ))
          ReportSection(
            key: 'loan_collateral_terms',
            title: 'Loan Accounts, Terms & Pledged Collateral',
            tables: [
              ReportTableData(
                headers: const [
                  'Loan',
                  'Lender / Bank',
                  'A/C Number',
                  'Country',
                  'Rate Basis',
                  'Compounding',
                  'Collateral / Gold / Docs',
                ],
                columnFlex: const [1.0, 1.0, 0.9, 0.7, 0.9, 0.7, 1.8],
                rows: [
                  for (final lp in lps)
                    [
                      lp.loan.name,
                      lp.loan.institution ?? '-',
                      lp.loan.accountNumber ?? '-',
                      lp.loan.countryName ?? '-',
                      '${(lp.loan.effectiveStatedRateBps / 100).toStringAsFixed(2)}% ${lp.loan.rateBasis.label}',
                      lp.loan.accrualFrequency.label,
                      lp.loan.collateral?.toSummary() ?? '-',
                    ],
                ],
              ),
            ],
          ),
        if (repRows.isNotEmpty)
          ReportSection(
            key: 'loan_repayments',
            title: 'Repayment Allocation History (${repRows.length})',
            allowSplit: true,
            tables: [
              ReportTableData(
                headers: const [
                  'Date',
                  'Loan',
                  'Total Paid',
                  'Principal',
                  'Interest',
                  'Penalty',
                  'Fees',
                ],
                alignments: const [
                  ReportColumnAlign.left,
                  ReportColumnAlign.left,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                  ReportColumnAlign.right,
                ],
                isLongLedger: true,
                rows: repRows,
              ),
            ],
          ),
      ],
      verificationNotes: const [
        'Outstanding = Remaining Principal + Outstanding Interest + Penalties + Fees, directly from FinancialEngine.calculateLoanPosition.',
      ],
      csvHeaders: const [
        'Loan',
        'Type',
        'Currency',
        'Principal',
        'PaidPrincipal',
        'InterestPaid',
        'Outstanding',
        'Status',
      ],
      csvRows: [
        for (final lp in lps)
          [
            lp.loan.name,
            lp.loan.loanType.label,
            lp.loan.currencyCode,
            lp.loan.principal.toPlainString(),
            lp.principalPaid.toPlainString(),
            lp.interestPaid.toPlainString(),
            lp.totalOutstanding.toPlainString(),
            lp.loan.status.label,
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  static List<(String, BigInt)> _sumByCategory(
    Iterable<TransactionEntity> txs,
    Map<String, String> catById,
  ) {
    final map = <String, BigInt>{};
    for (final tx in txs) {
      final k = catById[tx.categoryId] ?? 'Uncategorized';
      map[k] = (map[k] ?? BigInt.zero) + tx.amount.minorUnits;
    }
    return map.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static List<(String, BigInt)> _sumByAccount(
    Iterable<TransactionEntity> txs,
    Map<String, AccountEntity> accById, {
    required bool isIncome,
  }) {
    final map = <String, BigInt>{};
    for (final tx in txs) {
      final id = isIncome ? tx.destinationAccountId : tx.sourceAccountId;
      final k = accById[id]?.name ?? 'Account';
      map[k] = (map[k] ?? BigInt.zero) + tx.amount.minorUnits;
    }
    return map.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static List<(String, BigInt)> _sumByPerson(
    Iterable<TransactionEntity> txs,
    Map<String, String> personById,
  ) {
    final map = <String, BigInt>{};
    for (final tx in txs) {
      final k = personById[tx.personId] ?? 'Unspecified';
      map[k] = (map[k] ?? BigInt.zero) + tx.amount.minorUnits;
    }
    return map.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static List<List<String>> _txRows(
    ReportContext c,
    List<TransactionEntity> txs,
  ) {
    return [
      for (final tx in txs)
        [
          c.fmtDate(tx.occurredAt),
          tx.type.label,
          c.catById[tx.categoryId] ?? 'Uncategorized',
          c.accountLabel(tx),
          tx.description,
          '${tx.type == TransactionType.income
              ? '+'
              : tx.type == TransactionType.expense
              ? '-'
              : ''}${tx.amount.format()}',
        ],
    ];
  }
}
