import '../../finance/domain_models.dart';
import '../../finance/financial_engine.dart';
import '../../finance/intelligence_engine.dart';
import '../../finance/money.dart';
import '../domain/report_models.dart';

/// Pure-Dart engine generating traceable factual insights and clearly tagged
/// suggestions derived strictly from real report datasets.
class ReportInsightsEngine {
  ReportInsightsEngine._();

  static List<ReportInsight> forCashFlow({
    required CashFlowSummary cashFlow,
    required List<TransactionEntity> periodTransactions,
    required Map<String, String> categoryNamesById,
    required String currencyCode,
    required String periodLabel,
  }) {
    final insights = <ReportInsight>[];
    if (cashFlow.income.isZero && cashFlow.expense.isZero) {
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.unavailable,
          title: 'Insufficient Activity',
          message:
              'No income or expense transactions in $currencyCode were recorded during $periodLabel.',
          source: 'transactions ($periodLabel)',
        ),
      );
      return insights;
    }

    final net = cashFlow.netFlow;
    if (net.isNegative) {
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.warning,
          title: 'Net Deficit Recorded',
          message:
              'Expenses (${cashFlow.expense.format()}) exceeded income (${cashFlow.income.format()}) by ${net.abs().format()}.',
          source: 'FinancialEngine.calculateCashFlow',
        ),
      );
      insights.add(
        const ReportInsight(
          kind: ReportInsightKind.suggestion,
          title: 'Review Top Discretionary Outflows',
          message: 'Suggestion: inspect the largest expense categories below and identify recurring items that can be trimmed next period.',
          source: 'Derived from deficit cash flow',
        ),
      );
    } else if (cashFlow.income.isPositive) {
      final rate =
          (net.minorUnits.toDouble() / cashFlow.income.minorUnits.toDouble()) *
          100;
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Positive Cash-Flow Surplus',
          message:
              'Net surplus of ${net.format()} achieved, representing a ${rate.toStringAsFixed(1)}% savings rate on ${cashFlow.income.format()} income.',
          source: 'FinancialEngine.calculateCashFlow',
        ),
      );
    }

    final activeInCurr = periodTransactions
        .where((t) => !t.isReversed && t.amount.currencyCode == currencyCode)
        .toList();

    final expenses = activeInCurr.where((t) => t.countsAsExpense).toList()
      ..sort((a, b) => b.amount.minorUnits.compareTo(a.amount.minorUnits));
    if (expenses.isNotEmpty) {
      final top = expenses.first;
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Largest Single Expense',
          message:
              '${top.description} (${top.amount.format()}) under ${categoryNamesById[top.categoryId] ?? 'Uncategorized'}.',
          source:
              'Transaction ${top.id.substring(0, top.id.length < 8 ? top.id.length : 8)}',
        ),
      );

      final catTotals = <String, BigInt>{};
      for (final tx in expenses) {
        final k = categoryNamesById[tx.categoryId] ?? 'Uncategorized';
        catTotals[k] = (catTotals[k] ?? BigInt.zero) + tx.amount.minorUnits;
      }
      final sortedCats = catTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topCat = sortedCats.first;
      final share = cashFlow.expense.isPositive
          ? (topCat.value.toDouble() / cashFlow.expense.minorUnits.toDouble()) *
                100
          : 0.0;
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Top Spending Category',
          message:
              '${topCat.key} accounted for ${Money.fromMinor(topCat.value, currencyCode).format()} (${share.toStringAsFixed(1)}% of total expenses).',
          source: 'Expense category aggregation',
        ),
      );
    }

    final incomes = activeInCurr.where((t) => t.countsAsIncome).toList()
      ..sort((a, b) => b.amount.minorUnits.compareTo(a.amount.minorUnits));
    if (incomes.isNotEmpty) {
      final topInc = incomes.first;
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Largest Single Inflow',
          message:
              '${topInc.description} (${topInc.amount.format()}) under ${categoryNamesById[topInc.categoryId] ?? 'Uncategorized'}.',
          source:
              'Transaction ${topInc.id.substring(0, topInc.id.length < 8 ? topInc.id.length : 8)}',
        ),
      );
    }

    final series = IntelligenceEngine.buildAdaptiveBuckets(
      transactions: activeInCurr,
      currencyCode: currencyCode,
    );
    final buckets = series.buckets;
    if (buckets.length >= 2) {
      final best = [...buckets]
        ..sort((a, b) => b.incomeMinor.compareTo(a.incomeMinor));
      if (best.first.incomeMinor > BigInt.zero) {
        insights.add(
          ReportInsight(
            kind: ReportInsightKind.fact,
            title: 'Strongest Income ${series.unitLabel}',
            message:
                '${best.first.displayFullLabel} recorded the highest income at ${Money.fromMinor(best.first.incomeMinor, currencyCode).format()}.',
            source: '${series.granularityLabel} cash-flow buckets',
          ),
        );
      }
      final prev = buckets[buckets.length - 2];
      final curr = buckets.last;
      if (prev.expenseMinor > BigInt.zero) {
        final deltaPct =
            ((curr.expenseMinor.toDouble() - prev.expenseMinor.toDouble()) /
                prev.expenseMinor.toDouble()) *
            100;
        final dir = deltaPct >= 0 ? 'increased' : 'decreased';
        insights.add(
          ReportInsight(
            kind: deltaPct > 15
                ? ReportInsightKind.warning
                : ReportInsightKind.fact,
            title: 'Recent Spending Change',
            message:
                'Expenses $dir ${deltaPct.abs().toStringAsFixed(1)}% from ${prev.displayFullLabel} to ${curr.displayFullLabel}.',
            source:
                'Period-over-period ${series.granularityLabel.toLowerCase()} buckets',
          ),
        );
      }
    }

    return insights;
  }

  static List<ReportInsight> forLoans(
    List<LoanPosition> loanPositions,
    DateTime now,
  ) {
    if (loanPositions.isEmpty) {
      return const [
        ReportInsight(
          kind: ReportInsightKind.unavailable,
          title: 'No Loans Recorded',
          message: 'No loan records exist in the selected scope.',
          source: 'loans table',
        ),
      ];
    }
    final insights = <ReportInsight>[];
    final active = loanPositions
        .where((p) => p.loan.status == LoanStatus.active)
        .toList();
    final overdue = active.where((p) {
      final d = p.loan.nextDueDate;
      return d != null && d.isBefore(now);
    }).toList();
    if (overdue.isNotEmpty) {
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.warning,
          title: 'Overdue Repayment(s)',
          message:
              '${overdue.length} active loan(s) have a past-due scheduled date: ${overdue.map((e) => e.loan.name).join(', ')}.',
          source: 'LoanEntity.nextDueDate',
        ),
      );
    } else if (active.isNotEmpty) {
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Active Loan Status',
          message:
              '${active.length} active loan(s) tracked with zero past-due scheduled dates as of this report.',
          source: 'FinancialEngine.calculateLoanPosition',
        ),
      );
    }
    return insights;
  }

  static List<ReportInsight> forInvestments(
    List<InvestmentPerformance> performances,
  ) {
    if (performances.isEmpty) {
      return const [
        ReportInsight(
          kind: ReportInsightKind.unavailable,
          title: 'No Investments Recorded',
          message: 'No investment holdings exist in the selected scope.',
          source: 'investments table',
        ),
      ];
    }
    final unvalued = performances.where((p) => p.currentValue == null).length;
    final insights = <ReportInsight>[];
    if (unvalued > 0) {
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.warning,
          title: 'Missing Market Valuation',
          message:
              '$unvalued holding(s) have no current valuation entered — ROI is reported as N/A rather than estimated.',
          source: 'investment_valuations table',
        ),
      );
    }
    final valued = performances.where((p) => p.roiPercent != null).toList();
    if (valued.isNotEmpty) {
      valued.sort((a, b) => b.roiPercent!.compareTo(a.roiPercent!));
      insights.add(
        ReportInsight(
          kind: ReportInsightKind.fact,
          title: 'Top Performing Holding (by ROI)',
          message:
              '${valued.first.investment.name} at ${valued.first.roiPercent!.toFixed(2)}% ROI (valuation source: ${valued.first.valuationSource?.label ?? 'Manual'}).',
          source: 'FinancialEngine.calculateInvestmentPerformance',
        ),
      );
    }
    return insights;
  }
}
