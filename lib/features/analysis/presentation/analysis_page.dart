import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/intelligence_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';

enum _AnalysisPeriodMode { month, year, custom, all }

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key});

  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  _AnalysisPeriodMode _periodMode = _AnalysisPeriodMode.all;
  late int _selectedYear;
  late DateTime _selectedMonth;
  DateTimeRange? _dateRange;
  String _piSearch = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  void _shiftPeriod(int delta) {
    setState(() {
      if (_periodMode == _AnalysisPeriodMode.year) {
        _selectedYear += delta;
      } else {
        _periodMode = _AnalysisPeriodMode.month;
        _selectedMonth = DateTime(
          _selectedMonth.year,
          _selectedMonth.month + delta,
          1,
        );
        _selectedYear = _selectedMonth.year;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);
    final filterOpen = ref.watch(analysisFilterOpenProvider);
    final dateFmt = ref.watch(dateFormatProvider);

    return snapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: CompactErrorState(message: '$e')),
      data: (snap) {
        final allScopedTx = ref.watch(filteredTransactionsProvider);
        final catById = {for (final c in snap.categories) c.id: c.name};
        final accountBalances = ref.watch(accountBalancesProvider);
        final loanPositions = ref.watch(loanPositionsProvider);
        final invPerfs = ref.watch(investmentPerformancesProvider);
        final nw = ref.watch(netWorthSummaryProvider);

        // Apply selected Month / Year / Custom / All filter
        final periodTx = allScopedTx.where((t) {
          if (t.isReversed) return false;
          final dt = t.occurredAt.toLocal();
          switch (_periodMode) {
            case _AnalysisPeriodMode.month:
              return dt.year == _selectedMonth.year &&
                  dt.month == _selectedMonth.month;
            case _AnalysisPeriodMode.year:
              return dt.year == _selectedYear;
            case _AnalysisPeriodMode.custom:
              if (_dateRange == null) return true;
              final start = DateTime(
                _dateRange!.start.year,
                _dateRange!.start.month,
                _dateRange!.start.day,
              );
              final end = DateTime(
                _dateRange!.end.year,
                _dateRange!.end.month,
                _dateRange!.end.day,
                23,
                59,
                59,
              );
              return !dt.isBefore(start) && !dt.isAfter(end);
            case _AnalysisPeriodMode.all:
              return true;
          }
        }).toList();

        final periodLabel = switch (_periodMode) {
          _AnalysisPeriodMode.month => DateFormat(
            'MMMM yyyy',
          ).format(_selectedMonth),
          _AnalysisPeriodMode.year => 'Year $_selectedYear',
          _AnalysisPeriodMode.custom =>
            _dateRange != null
                ? '${DateFormat('dd MMM yy').format(_dateRange!.start)} – ${DateFormat('dd MMM yy').format(_dateRange!.end)}'
                : 'Custom Range',
          _AnalysisPeriodMode.all => 'All Time',
        };

        final cashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: periodTx,
        );
        final (
          DateTime? rangeStart,
          DateTime? rangeEnd,
        ) = switch (_periodMode) {
          _AnalysisPeriodMode.month => (
            DateTime(_selectedMonth.year, _selectedMonth.month, 1),
            DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0),
          ),
          _AnalysisPeriodMode.year => (
            DateTime(_selectedYear, 1, 1),
            DateTime(_selectedYear, 12, 31),
          ),
          _AnalysisPeriodMode.custom => (_dateRange?.start, _dateRange?.end),
          _AnalysisPeriodMode.all => (null, null),
        };
        final buckets = IntelligenceEngine.buildMonthlyBuckets(
          transactions: periodTx,
          currencyCode: reporting,
        );
        final flowSeries = IntelligenceEngine.buildAdaptiveBuckets(
          transactions: periodTx,
          currencyCode: reporting,
          startDate: rangeStart,
          endDate: rangeEnd,
        );

        // Live current cash & bank balance
        var curBalMinor = BigInt.zero;
        for (final ab in accountBalances) {
          if (ab.account.status != AccountStatus.active) continue;
          if (!ab.account.type.isCashEquivalent) continue;
          if (ab.currentBalance.currencyCode == reporting) {
            curBalMinor += ab.currentBalance.minorUnits;
          } else {
            final conv = FinancialEngine.tryConvert(
              amount: ab.currentBalance,
              targetCurrency: reporting,
              rates: snap.exchangeRates,
            );
            if (conv != null) curBalMinor += conv.converted.minorUnits;
          }
        }
        final currentBalance = Money.fromMinor(curBalMinor, reporting);

        // Category breakdown
        final catMap = <String, ({BigInt total, int count})>{};
        for (final tx in periodTx) {
          if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) {
            continue;
          }
          final key = tx.categoryId ?? '_uncat';
          final prev = catMap[key] ?? (total: BigInt.zero, count: 0);
          catMap[key] = (
            total: prev.total + tx.amount.minorUnits,
            count: prev.count + 1,
          );
        }
        final sortedCats = catMap.entries.toList()
          ..sort((a, b) => b.value.total.compareTo(a.value.total));
        final totalExpMinor = sortedCats.fold<BigInt>(
          BigInt.zero,
          (s, e) => s + e.value.total,
        );

        // Days span for Daily Avg Spend
        final daysSpan = switch (_periodMode) {
          _AnalysisPeriodMode.month => DateTime(
            _selectedMonth.year,
            _selectedMonth.month + 1,
            0,
          ).day,
          _AnalysisPeriodMode.year => 365,
          _AnalysisPeriodMode.custom =>
            _dateRange != null
                ? math.max(
                    1,
                    _dateRange!.end.difference(_dateRange!.start).inDays + 1,
                  )
                : 30,
          _AnalysisPeriodMode.all => () {
            if (periodTx.isEmpty) return 1;
            final dates = periodTx.map((t) => t.occurredAt).toList()..sort();
            return math.max(1, dates.last.difference(dates.first).inDays + 1);
          }(),
        };

        // Purchase Intelligence
        final piAll = IntelligenceEngine.buildPurchaseIntelligence(
          transactions: periodTx,
          categoryNamesById: catById,
          currencyCode: reporting,
        );
        final piFiltered = _piSearch.isEmpty
            ? piAll
            : piAll
                  .where(
                    (g) =>
                        g.groupName.toLowerCase().contains(
                          _piSearch.toLowerCase(),
                        ) ||
                        g.entries.any(
                          (e) => e.rawName.toLowerCase().contains(
                            _piSearch.toLowerCase(),
                          ),
                        ),
                  )
                  .toList();

        // Auto Budget
        final periodMonths = switch (_periodMode) {
          _AnalysisPeriodMode.month => 1,
          _AnalysisPeriodMode.year => 12,
          _AnalysisPeriodMode.custom => math.max(1, (daysSpan / 30).round()),
          _AnalysisPeriodMode.all => math.max(1, buckets.length),
        };
        final budgets = IntelligenceEngine.generateAutoBudgets(
          allTransactions: allScopedTx,
          periodTransactions: periodTx,
          categoryNamesById: catById,
          currencyCode: reporting,
          periodMonths: periodMonths,
        );

        // Saving Target Goals (persisted in app_preferences)
        final goals = SavingGoalItem.decodeList(
          snap.preferences['saving_goals_json'],
        );

        // Predictions
        final predictions = IntelligenceEngine.buildPredictions(
          allTransactions: allScopedTx,
          currentBalance: currentBalance,
          currencyCode: reporting,
        );

        // Human-language summary
        final humanSummary = IntelligenceEngine.buildHumanSummary(
          periodLabel: periodLabel,
          cashFlow: cashFlow,
          reportingCurrency: reporting,
          topCategoryName: sortedCats.isNotEmpty
              ? (catById[sortedCats.first.key] ?? 'Uncategorized')
              : null,
          topCategoryAmount: sortedCats.isNotEmpty
              ? Money.fromMinor(sortedCats.first.value.total, reporting)
              : null,
          topProduct: piAll.isNotEmpty ? piAll.first : null,
          activeLoanCount: loanPositions
              .where((l) => l.loan.status == LoanStatus.active)
              .length,
          currentBalance: currentBalance,
        );

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 26),
            children: [
              // Expandable Filter Panel from Universal App Bar
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: filterOpen
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: CompactPanel(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Filter Report (${scope.label} • $reporting)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  ChoiceChip(
                                    label: const Text(
                                      'Month',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        _periodMode ==
                                        _AnalysisPeriodMode.month,
                                    onSelected: (_) => setState(
                                      () => _periodMode =
                                          _AnalysisPeriodMode.month,
                                    ),
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'Year',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        _periodMode == _AnalysisPeriodMode.year,
                                    onSelected: (_) => setState(
                                      () => _periodMode =
                                          _AnalysisPeriodMode.year,
                                    ),
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'Custom',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        _periodMode ==
                                        _AnalysisPeriodMode.custom,
                                    onSelected: (_) async {
                                      final picked = await showDateRangePicker(
                                        context: context,
                                        firstDate: DateTime(2015),
                                        lastDate: DateTime(2035),
                                        initialDateRange: _dateRange,
                                      );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _dateRange = picked;
                                          _periodMode =
                                              _AnalysisPeriodMode.custom;
                                        });
                                      }
                                    },
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'All Time',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        _periodMode == _AnalysisPeriodMode.all,
                                    onSelected: (_) => setState(
                                      () =>
                                          _periodMode = _AnalysisPeriodMode.all,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  ChoiceChip(
                                    label: const Text(
                                      'All records',
                                      style: TextStyle(fontSize: 10.5),
                                    ),
                                    selected: scope.type == ScopeType.all,
                                    onSelected: (_) => ref
                                        .read(appScopeProvider.notifier)
                                        .setScope(AppScope.all),
                                  ),
                                  for (final p in snap.people)
                                    ChoiceChip(
                                      label: Text(
                                        p.name,
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                      selected:
                                          scope.type == ScopeType.person &&
                                          scope.id == p.id,
                                      onSelected: (_) => ref
                                          .read(appScopeProvider.notifier)
                                          .setScope(
                                            AppScope(
                                              type: ScopeType.person,
                                              id: p.id,
                                              label: p.name,
                                            ),
                                          ),
                                    ),
                                  for (final h in snap.households)
                                    ChoiceChip(
                                      label: Text(
                                        h.name,
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                      selected:
                                          scope.type == ScopeType.household &&
                                          scope.id == h.id,
                                      onSelected: (_) => ref
                                          .read(appScopeProvider.notifier)
                                          .setScope(
                                            AppScope(
                                              type: ScopeType.household,
                                              id: h.id,
                                              label: h.name,
                                            ),
                                          ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              // Compact Period Selector Bar
              CompactPanel(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous period',
                      visualDensity: VisualDensity.compact,
                      onPressed:
                          _periodMode == _AnalysisPeriodMode.all ||
                              _periodMode == _AnalysisPeriodMode.custom
                          ? null
                          : () => _shiftPeriod(-1),
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() {
                          _periodMode = _periodMode == _AnalysisPeriodMode.month
                              ? _AnalysisPeriodMode.year
                              : (_periodMode == _AnalysisPeriodMode.year
                                    ? _AnalysisPeriodMode.all
                                    : _AnalysisPeriodMode.month);
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            '$periodLabel • $reporting',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next period',
                      visualDensity: VisualDensity.compact,
                      onPressed:
                          _periodMode == _AnalysisPeriodMode.all ||
                              _periodMode == _AnalysisPeriodMode.custom
                          ? null
                          : () => _shiftPeriod(1),
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // 1. Compact KPI Cards with Mini Graphs (Cash Flow Overview)
              CompactSectionHeader(
                title: 'Cash Flow & KPI Snapshot',
                subtitle: flowSeries.buckets.isEmpty
                    ? 'Compact visual indicators for the selected period'
                    : '${flowSeries.granularityLabel} visual indicators (${flowSeries.buckets.length} points)',
              ),
              _buildKpiMiniChartGrid(
                tokens: tokens,
                cashFlow: cashFlow,
                buckets: flowSeries.buckets,
                nw: nw,
                currentBalance: currentBalance,
                daysSpan: daysSpan,
                reporting: reporting,
              ),

              // 2. Expenses Outflow Breakdown Graph
              CompactSectionHeader(
                title: 'Expenses Outflow Breakdown',
                subtitle:
                    '${flowSeries.granularityLabel} spending trend across selected period',
              ),
              _buildOutflowChart(tokens, flowSeries, reporting),

              // 3. Category-Wise Breakdown in Detail
              const CompactSectionHeader(
                title: 'Category-Wise Breakdown',
                subtitle: 'Exact amount, share & transaction count',
              ),
              _buildCategoryBreakdown(
                tokens,
                sortedCats,
                totalExpMinor,
                catById,
                reporting,
              ),

              // 4. Earning vs Spending Chart
              CompactSectionHeader(
                title: 'Earning vs Spending',
                subtitle:
                    '${flowSeries.granularityLabel} side-by-side comparison',
              ),
              _buildEarningVsSpendingChart(tokens, flowSeries, reporting),

              // 5. Financial Summary Report (Human Language)
              const CompactSectionHeader(
                title: 'Financial Summary Report',
                subtitle: 'Plain-language overview generated from your data',
              ),
              CompactPanel(
                useSelectedGradient: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.auto_stories_rounded,
                      size: 18,
                      color: tokens.primary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        humanSummary,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 6. Loans & Liability Chart & Detailed Summary
              const CompactSectionHeader(
                title: 'Loans & Liabilities',
                subtitle: 'Principal repaid vs remaining balance',
              ),
              _buildLoansSection(tokens, loanPositions, dateFmt),

              // 7. Portfolio & Account Type Distribution
              const CompactSectionHeader(
                title: 'Portfolio & Account Distribution',
                subtitle: 'Balances grouped by account type & investments',
              ),
              _buildPortfolioDistribution(
                tokens,
                accountBalances,
                invPerfs,
                snap.exchangeRates,
                reporting,
              ),

              // 8. Monthly Budget Tracker (Auto-Generated)
              const CompactSectionHeader(
                title: 'Monthly Budget Tracker',
                subtitle: 'Auto-generated from your real spending patterns',
              ),
              _buildAutoBudgetSection(tokens, budgets, periodLabel),

              // 9. Saving Target Goal (Persistent!)
              CompactSectionHeader(
                title: 'Saving Target Goals',
                subtitle: 'Track personal savings milestones',
                trailing: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      _openGoalSheet(context, snap, reporting, goals),
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('Add Goal', style: TextStyle(fontSize: 11)),
                ),
              ),
              _buildSavingGoalsSection(tokens, goals, snap, reporting, dateFmt),

              // 10. Purchase Intelligence (Flagship Cross-Category Grouper!)
              const CompactSectionHeader(
                title: 'Purchase Intelligence',
                subtitle:
                    'Smartly compiles similar items across all categories',
              ),
              _buildPurchaseIntelligenceSection(
                tokens,
                piFiltered,
                dateFmt,
                periodLabel,
              ),

              // 11. Future Predictions (Next Month & 1 Year)
              const CompactSectionHeader(
                title: 'Future Predictions',
                subtitle: 'Next month & 1-year outlook from trailing patterns',
              ),
              _buildPredictionsSection(tokens, predictions),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKpiMiniChartGrid({
    required SmartMoneyTokens tokens,
    required CashFlowSummary cashFlow,
    required List<MonthlyFlowBucket> buckets,
    required NetWorthSummary? nw,
    required Money currentBalance,
    required int daysSpan,
    required String reporting,
  }) {
    final incPts = buckets.isEmpty
        ? const [0.0, 0.0]
        : buckets.map((b) => b.incomeMinor.toDouble()).toList();
    final expPts = buckets.isEmpty
        ? const [0.0, 0.0]
        : buckets.map((b) => b.expenseMinor.toDouble()).toList();
    final netPts = buckets.isEmpty
        ? const [0.0, 0.0]
        : buckets.map((b) => b.netMinor.toDouble()).toList();

    final savingsRate = cashFlow.income.minorUnits > BigInt.zero
        ? ((cashFlow.netFlow.minorUnits.toDouble() /
                      cashFlow.income.minorUnits.toDouble()) *
                  100)
              .clamp(-999.0, 100.0)
        : 0.0;
    final avgDaily = Money.fromMinor(
      daysSpan > 0
          ? cashFlow.expense.minorUnits ~/ BigInt.from(daysSpan)
          : BigInt.zero,
      reporting,
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MiniGraphKpiCard(
                label: 'Income',
                value: cashFlow.income.format(),
                color: tokens.income,
                points: incPts,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MiniGraphKpiCard(
                label: 'Expense',
                value: cashFlow.expense.format(),
                color: tokens.expense,
                points: expPts,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _MiniGraphKpiCard(
                label: 'Net Cash Flow',
                value: cashFlow.netFlow.format(showSign: true),
                color: cashFlow.netFlow.isNegative
                    ? tokens.expense
                    : tokens.income,
                points: netPts,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MiniGaugeKpiCard(
                label: 'Savings Rate',
                value: '${savingsRate.toStringAsFixed(1)}%',
                ratio: (savingsRate / 100).clamp(0.0, 1.0),
                color: savingsRate >= 0 ? tokens.income : tokens.expense,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _MiniGaugeKpiCard(
                label: 'Current Balance',
                value: currentBalance.format(),
                ratio: currentBalance.isPositive ? 0.78 : 0.2,
                color: currentBalance.isNegative
                    ? tokens.expense
                    : tokens.primary,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MiniGaugeKpiCard(
                label: 'Daily Avg Spend',
                value: avgDaily.format(),
                ratio: cashFlow.income.minorUnits > BigInt.zero
                    ? (cashFlow.expense.minorUnits.toDouble() /
                              cashFlow.income.minorUnits.toDouble())
                          .clamp(0.0, 1.0)
                    : 0.0,
                color: tokens.secondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOutflowChart(
    SmartMoneyTokens tokens,
    AdaptiveFlowSeries series,
    String reporting,
  ) {
    final buckets = series.buckets;
    if (buckets.isEmpty) {
      return CompactPanel(
        child: Text(
          'No expenses recorded for this period yet.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    final maxY = buckets.map((b) => b.expenseMinor.toDouble()).reduce(math.max);
    if (maxY <= 0) {
      return CompactPanel(
        child: Text(
          'No expense outflows recorded in this ${series.totalDays == 1 ? 'day' : 'period'} (${series.granularityLabel}).',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    final safeMax = maxY * 1.18;
    final peak = buckets.reduce(
      (a, b) => a.expenseMinor >= b.expenseMinor ? a : b,
    );
    final totalExp = buckets.fold<BigInt>(
      BigInt.zero,
      (s, b) => s + b.expenseMinor,
    );
    final avgPerBucket = totalExp ~/ BigInt.from(buckets.length);
    final labelStep = math.max(1, ((buckets.length - 1) / 6).ceil());
    final dotRadius = buckets.length > 20 ? 1.8 : 3.0;

    return CompactPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Peak: ${peak.displayFullLabel} (${Money.fromMinor(peak.expenseMinor, reporting).format()})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Avg/${series.avgLabel}: ${Money.fromMinor(avgPerBucket, reporting).format()}',
                style: TextStyle(fontSize: 10, color: tokens.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: SizedBox(
              height: 165,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: safeMax,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: tokens.border.withValues(alpha: 0.4),
                      strokeWidth: 0.7,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => spots.map((s) {
                        final idx = s.x.toInt();
                        if (idx < 0 || idx >= buckets.length) return null;
                        final b = buckets[idx];
                        return LineTooltipItem(
                          '${b.displayFullLabel}\n${Money.fromMinor(b.expenseMinor, reporting).format()}',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        interval: 1,
                        getTitlesWidget: (val, meta) {
                          final idx = val.toInt();
                          if (val != idx.toDouble() ||
                              idx < 0 ||
                              idx >= buckets.length) {
                            return const SizedBox.shrink();
                          }
                          final isEdge = idx == 0 || idx == buckets.length - 1;
                          if (!isEdge && idx % labelStep != 0) {
                            return const SizedBox.shrink();
                          }
                          // Avoid crowding penultimate label right next to final edge
                          if (idx != buckets.length - 1 &&
                              (buckets.length - 1 - idx) <
                                  (labelStep * 0.6).ceil()) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 4,
                            child: Text(
                              buckets[idx].label,
                              style: TextStyle(
                                fontSize: 8.8,
                                color: tokens.textSecondary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: tokens.expense,
                      barWidth: buckets.length > 20 ? 2.0 : 2.6,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, _) {
                          if (buckets.length <= 16) return true;
                          return spot.y > 0;
                        },
                        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                          radius: dotRadius,
                          color: tokens.expense,
                          strokeWidth: 0,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: tokens.expense.withValues(alpha: 0.14),
                      ),
                      spots: [
                        for (var i = 0; i < buckets.length; i++)
                          FlSpot(
                            i.toDouble(),
                            buckets[i].expenseMinor.toDouble(),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown(
    SmartMoneyTokens tokens,
    List<MapEntry<String, ({BigInt total, int count})>> sortedCats,
    BigInt totalExpMinor,
    Map<String, String> catById,
    String reporting,
  ) {
    if (sortedCats.isEmpty || totalExpMinor <= BigInt.zero) {
      return CompactPanel(
        child: Text(
          'No category spending in this period.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }

    return CompactPanel(
      child: Column(
        children: [
          SizedBox(
            height: 150,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 36,
                sectionsSpace: 2,
                sections: [
                  for (var i = 0; i < math.min(sortedCats.length, 6); i++)
                    PieChartSectionData(
                      value: sortedCats[i].value.total.toDouble(),
                      radius: 28,
                      showTitle: false,
                      color:
                          tokens.chartPalette[i % tokens.chartPalette.length],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < sortedCats.length; i++) ...[
            Builder(
              builder: (_) {
                final e = sortedCats[i];
                final frac =
                    e.value.total.toDouble() / totalExpMinor.toDouble();
                final color =
                    tokens.chartPalette[i % tokens.chartPalette.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: color,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '${catById[e.key] ?? 'Uncategorized'} (${e.value.count})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            Money.fromMinor(e.value.total, reporting).format(),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '${(frac * 100).toStringAsFixed(0)}%',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 10,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: frac.clamp(0.0, 1.0),
                          minHeight: 4.5,
                          backgroundColor: color.withValues(alpha: 0.14),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEarningVsSpendingChart(
    SmartMoneyTokens tokens,
    AdaptiveFlowSeries series,
    String reporting,
  ) {
    final buckets = series.buckets;
    if (buckets.isEmpty) {
      return CompactPanel(
        child: Text(
          'Add income & expenses to compare earning vs spending.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    var maxY = 1.0;
    for (final b in buckets) {
      maxY = math.max(
        maxY,
        math.max(b.incomeMinor.toDouble(), b.expenseMinor.toDouble()),
      );
    }
    final barWidth = buckets.length > 24
        ? 2.8
        : (buckets.length > 14 ? 4.5 : (buckets.length > 8 ? 6.5 : 10.5));
    final barsSpace = buckets.length > 24 ? 1.0 : 2.5;
    final labelStep = math.max(1, ((buckets.length - 1) / 6).ceil());

    return CompactPanel(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: tokens.income, label: 'Income'),
              const SizedBox(width: 14),
              _LegendDot(color: tokens.expense, label: 'Expense'),
              const Spacer(),
              Text(
                series.granularityLabel,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SizedBox(
              height: 165,
              child: BarChart(
                BarChartData(
                  maxY: maxY * 1.18,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: tokens.border.withValues(alpha: 0.35),
                      strokeWidth: 0.7,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        if (groupIndex < 0 || groupIndex >= buckets.length) {
                          return null;
                        }
                        final b = buckets[groupIndex];
                        final kind = rodIndex == 0 ? 'Income' : 'Expense';
                        final amt = rodIndex == 0
                            ? b.incomeMinor
                            : b.expenseMinor;
                        return BarTooltipItem(
                          '${b.displayFullLabel}\n$kind: ${Money.fromMinor(amt, reporting).format()}',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (val, meta) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= buckets.length) {
                            return const SizedBox.shrink();
                          }
                          final isEdge = idx == 0 || idx == buckets.length - 1;
                          if (!isEdge && idx % labelStep != 0) {
                            return const SizedBox.shrink();
                          }
                          if (idx != buckets.length - 1 &&
                              (buckets.length - 1 - idx) <
                                  (labelStep * 0.6).ceil()) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 4,
                            child: Text(
                              buckets[idx].label,
                              style: TextStyle(
                                fontSize: 8.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < buckets.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: barsSpace,
                        barRods: [
                          BarChartRodData(
                            toY: buckets[i].incomeMinor.toDouble(),
                            width: barWidth,
                            color: tokens.income,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(2),
                            ),
                          ),
                          BarChartRodData(
                            toY: buckets[i].expenseMinor.toDouble(),
                            width: barWidth,
                            color: tokens.expense,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(2),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoansSection(
    SmartMoneyTokens tokens,
    List<LoanPosition> positions,
    String dateFmt,
  ) {
    if (positions.isEmpty) {
      return CompactPanel(
        child: Text(
          'No loans added. Add a loan from the + button to track liabilities.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    final active = positions
        .where((p) => p.loan.status == LoanStatus.active)
        .toList();
    final closed = positions.length - active.length;
    final totalPaid = positions.fold<double>(
      0,
      (s, p) => s + p.principalPaid.minorUnits.toDouble(),
    );
    final totalRem = positions.fold<double>(
      0,
      (s, p) => s + p.remainingPrincipal.minorUnits.toDouble(),
    );

    return CompactPanel(
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: PieChart(
                  PieChartData(
                    centerSpaceRadius: 20,
                    sectionsSpace: 2,
                    sections: [
                      if (totalPaid > 0)
                        PieChartSectionData(
                          value: totalPaid,
                          color: tokens.income,
                          radius: 17,
                          showTitle: false,
                        ),
                      if (totalRem > 0)
                        PieChartSectionData(
                          value: totalRem,
                          color: tokens.expense,
                          radius: 17,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${active.length} active • $closed closed',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _LegendDot(color: tokens.income, label: 'Principal repaid'),
                    const SizedBox(height: 2),
                    _LegendDot(
                      color: tokens.expense,
                      label: 'Remaining balance',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final lp in positions) ...[
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => context.push('/wealth/loans/${lp.loan.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lp.loan.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          lp.remainingPrincipal.format(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: lp.loan.status == LoanStatus.closed
                                ? tokens.income
                                : tokens.expense,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: lp.loan.principal.minorUnits > BigInt.zero
                            ? (lp.principalPaid.minorUnits.toDouble() /
                                      lp.loan.principal.minorUnits.toDouble())
                                  .clamp(0.0, 1.0)
                            : 0.0,
                        minHeight: 4.5,
                        backgroundColor: tokens.expense.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.income,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(lp.loan.annualRateBps / 100).toStringAsFixed(2)}% p.a. • ${lp.loan.status.label}'
                      '${lp.loan.nextDueDate != null ? ' • Due ${DateFormat(dateFmt).format(lp.loan.nextDueDate!.toLocal())}' : ''}',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Widget _buildPortfolioDistribution(
    SmartMoneyTokens tokens,
    List<AccountBalanceResult> balances,
    List<InvestmentPerformance> invPerfs,
    List<ExchangeRateRecord> rates,
    String reporting,
  ) {
    final typeTotals = <String, BigInt>{};
    for (final ab in balances.where(
      (b) => b.account.status == AccountStatus.active,
    )) {
      if (ab.currentBalance.isNegative) continue;
      BigInt amt = BigInt.zero;
      if (ab.currentBalance.currencyCode == reporting) {
        amt = ab.currentBalance.minorUnits;
      } else {
        final c = FinancialEngine.tryConvert(
          amount: ab.currentBalance,
          targetCurrency: reporting,
          rates: rates,
        );
        if (c != null) amt = c.converted.minorUnits;
      }
      if (amt > BigInt.zero) {
        typeTotals[ab.account.type.label] =
            (typeTotals[ab.account.type.label] ?? BigInt.zero) + amt;
      }
    }
    for (final ip in invPerfs) {
      final val = ip.currentValue ?? ip.investment.investedAmount;
      BigInt amt = BigInt.zero;
      if (val.currencyCode == reporting) {
        amt = val.minorUnits;
      } else {
        final c = FinancialEngine.tryConvert(
          amount: val,
          targetCurrency: reporting,
          rates: rates,
        );
        if (c != null) amt = c.converted.minorUnits;
      }
      if (amt > BigInt.zero) {
        typeTotals['Investments'] =
            (typeTotals['Investments'] ?? BigInt.zero) + amt;
      }
    }

    if (typeTotals.isEmpty) {
      return CompactPanel(
        child: Text(
          'No positive account or investment balances in $reporting yet.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }

    final entries = typeTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalMinor = entries.fold<BigInt>(BigInt.zero, (s, e) => s + e.value);

    return CompactPanel(
      child: Row(
        children: [
          SizedBox(
            width: 86,
            height: 86,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 21,
                sectionsSpace: 2,
                sections: [
                  for (var i = 0; i < entries.length; i++)
                    PieChartSectionData(
                      value: entries[i].value.toDouble(),
                      radius: 17,
                      showTitle: false,
                      color:
                          tokens.chartPalette[i % tokens.chartPalette.length],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens
                                .chartPalette[i % tokens.chartPalette.length],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            entries[i].key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          Money.fromMinor(entries[i].value, reporting).format(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${(entries[i].value.toDouble() / totalMinor.toDouble() * 100).round()}%',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoBudgetSection(
    SmartMoneyTokens tokens,
    List<AutoBudgetRow> budgets,
    String periodLabel,
  ) {
    if (budgets.isEmpty) {
      return CompactPanel(
        child: Text(
          'Add spending history to auto-generate smart category budgets.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    return CompactPanel(
      child: Column(
        children: [
          for (final b in budgets) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${b.actualSpent.format()} / ${b.suggestedMonthlyCap.format()}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: b.isOverBudget
                              ? tokens.expense
                              : tokens.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: b.utilization.clamp(0.0, 1.0),
                      minHeight: 5.5,
                      backgroundColor: tokens.border.withValues(alpha: 0.4),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        b.isOverBudget
                            ? tokens.expense
                            : (b.utilization > 0.8
                                  ? tokens.warning
                                  : tokens.income),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    b.isOverBudget
                        ? 'Over suggested budget for $periodLabel'
                        : '${(b.utilization * 100).round()}% used • Avg/mo ${b.historicalAvg.format()}',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: b.isOverBudget
                          ? tokens.expense
                          : tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSavingGoalsSection(
    SmartMoneyTokens tokens,
    List<SavingGoalItem> goals,
    FinancialSnapshot snap,
    String reporting,
    String dateFmt,
  ) {
    if (goals.isEmpty) {
      return CompactPanel(
        child: Text(
          'No saving target goals yet. Tap "Add Goal" above to set your first milestone.',
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
      );
    }
    return CompactPanel(
      child: Column(
        children: [
          for (final g in goals) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${(g.progress * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: tokens.income,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit goal',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        onPressed: () => _openGoalSheet(
                          context,
                          snap,
                          reporting,
                          goals,
                          existing: g,
                        ),
                      ),
                    ],
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: g.progress,
                      minHeight: 6,
                      backgroundColor: tokens.income.withValues(alpha: 0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.income),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${g.savedMoney.format()} saved of ${g.targetMoney.format()} • ${g.remainingMoney.format()} to go'
                    '${g.targetDate != null ? ' • Target ${DateFormat(dateFmt).format(g.targetDate!.toLocal())}' : ''}',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Widget _buildPurchaseIntelligenceSection(
    SmartMoneyTokens tokens,
    List<PurchaseIntelligenceGroup> groups,
    String dateFmt,
    String periodLabel,
  ) {
    return CompactPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search product group (e.g. juice, milk, grape)...',
              prefixIcon: Icon(Icons.search, size: 17),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _piSearch = v.trim()),
          ),
          const SizedBox(height: 8),
          if (groups.isEmpty)
            Text(
              'No expense items found in $periodLabel.',
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: math.min(groups.length, 15),
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final g = groups[i];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: tokens.primary.withValues(alpha: 0.14),
                    child: Text(
                      '${g.purchaseCount}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: tokens.primary,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.groupName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (g.categoriesSpanned.length > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.secondary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${g.categoriesSpanned.length} cats',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: tokens.secondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    '${g.totalQuantity.toStringAsFixed(g.totalQuantity % 1 == 0 ? 0 : 1)} items • Avg ${g.averagePrice.format()}',
                    style: TextStyle(fontSize: 10, color: tokens.textSecondary),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        g.totalSpent.format(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: tokens.expense,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 17),
                    ],
                  ),
                  onTap: () => _openPurchaseGroupDetail(context, g, dateFmt),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openPurchaseGroupDetail(
    BuildContext context,
    PurchaseIntelligenceGroup group,
    String dateFmt,
  ) async {
    final tokens = SmartMoneyTokens.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      group.groupName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Text(
                'Compiled across: ${group.categoriesSpanned.join(', ')}',
                style: TextStyle(fontSize: 11, color: tokens.textSecondary),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _DetailMiniBox(
                        'Total',
                        group.totalSpent.format(),
                        tokens.expense,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _DetailMiniBox(
                        'Purchases',
                        '${group.purchaseCount}',
                        tokens.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _DetailMiniBox(
                        'Average',
                        group.averagePrice.format(),
                        tokens.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Min: ${group.minPrice.format()} • Max: ${group.maxPrice.format()} • Total Qty: ${group.totalQuantity.toStringAsFixed(group.totalQuantity % 1 == 0 ? 0 : 1)}',
                style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  itemCount: group.entries.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final e = group.entries[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        e.rawName,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${e.categoryName} • ${DateFormat(dateFmt).format(e.occurredAt.toLocal())}'
                        '${e.quantity != 1.0 ? ' • Qty ${e.quantity.toStringAsFixed(e.quantity % 1 == 0 ? 0 : 1)}' : ''}',
                        style: TextStyle(
                          fontSize: 10,
                          color: tokens.textSecondary,
                        ),
                      ),
                      trailing: Text(
                        e.amount.format(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.expense,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        context.push('/transactions/${e.transactionId}');
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPredictionsSection(
    SmartMoneyTokens tokens,
    FinancialPredictionSummary p,
  ) {
    final pts = p.projectedBalances12m
        .map((m) => m.minorUnits.toDouble())
        .toList();
    final minY = pts.isEmpty ? 0.0 : pts.reduce(math.min);
    final maxY = pts.isEmpty ? 100.0 : pts.reduce(math.max);
    final pad = math.max(100.0, (maxY - minY) * 0.15);

    return CompactPanel(
      useSelectedGradient: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Projected Outlook',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${p.confidence} confidence (${p.monthsAnalyzed} mo)',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ForecastTile(
                    title: 'Next Month',
                    income: p.nextMonthIncome.format(),
                    expense: p.nextMonthExpense.format(),
                    savings: p.nextMonthSavings.format(showSign: true),
                    savingsColor: p.nextMonthSavings.isNegative
                        ? tokens.expense
                        : tokens.income,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ForecastTile(
                    title: '1 Year (12 mo)',
                    income: p.oneYearIncome.format(),
                    expense: p.oneYearExpense.format(),
                    savings: p.oneYearSavings.format(showSign: true),
                    savingsColor: p.oneYearSavings.isNegative
                        ? tokens.expense
                        : tokens.income,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 135,
            child: LineChart(
              LineChartData(
                minY: minY - pad,
                maxY: maxY + pad,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      interval: 3,
                      getTitlesWidget: (val, _) {
                        final m = val.toInt() + 1;
                        return Text(
                          'M$m',
                          style: TextStyle(
                            fontSize: 9,
                            color: tokens.textSecondary,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    color: p.avgMonthlySavings.isNegative
                        ? tokens.expense
                        : tokens.income,
                    barWidth: 2.5,
                    dashArray: const [6, 4],
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color:
                          (p.avgMonthlySavings.isNegative
                                  ? tokens.expense
                                  : tokens.income)
                              .withValues(alpha: 0.14),
                    ),
                    spots: [
                      for (var i = 0; i < pts.length; i++)
                        FlSpot(i.toDouble(), pts[i]),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Estimates based on your trailing ${p.monthsAnalyzed} month(s) of real recorded cash flow. Actual future results will vary.',
            style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _openGoalSheet(
    BuildContext context,
    FinancialSnapshot snap,
    String reporting,
    List<SavingGoalItem> existingList, {
    SavingGoalItem? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final targetCtrl = TextEditingController(
      text: existing?.targetMoney.toPlainString() ?? '',
    );
    final savedCtrl = TextEditingController(
      text: existing?.savedMoney.toPlainString() ?? '0',
    );
    DateTime? targetDate = existing?.targetDate;
    final cur = existing?.currencyCode ?? reporting;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            MediaQuery.viewInsetsOf(ctx).bottom + 14,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'New Saving Goal' : 'Edit Saving Goal',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Goal name (e.g. Emergency Fund) *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: targetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Target amount ($cur) *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: savedCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Already saved ($cur)',
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined, size: 18),
                  title: Text(
                    targetDate == null
                        ? 'Set target date (optional)'
                        : 'Target: ${DateFormat('dd MMM yyyy').format(targetDate!.toLocal())}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate:
                          targetDate ??
                          DateTime.now().add(const Duration(days: 180)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2040),
                    );
                    if (picked != null) {
                      setModalState(() => targetDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (existing != null)
                      TextButton(
                        onPressed: () async {
                          final next = existingList
                              .where((g) => g.id != existing.id)
                              .toList();
                          await ref
                              .read(smartMoneyRepositoryProvider)
                              .setPreference(
                                'saving_goals_json',
                                SavingGoalItem.encodeList(next),
                              );
                          await ref
                              .read(financialSnapshotProvider.notifier)
                              .refresh();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        final name = nameCtrl.text.trim();
                        final t = Money.tryParse(targetCtrl.text.trim(), cur);
                        final s =
                            Money.tryParse(
                              savedCtrl.text.trim().isEmpty
                                  ? '0'
                                  : savedCtrl.text.trim(),
                              cur,
                            ) ??
                            Money.zero(cur);
                        if (name.isEmpty ||
                            t == null ||
                            t.minorUnits <= BigInt.zero) {
                          return;
                        }
                        final item = SavingGoalItem(
                          id: existing?.id ?? const Uuid().v4(),
                          name: name,
                          currencyCode: cur,
                          targetMinor: t.minorUnits,
                          savedMinor: s.minorUnits,
                          targetDate: targetDate,
                        );
                        final next = existing == null
                            ? [...existingList, item]
                            : existingList
                                  .map((g) => g.id == existing.id ? item : g)
                                  .toList();
                        await ref
                            .read(smartMoneyRepositoryProvider)
                            .setPreference(
                              'saving_goals_json',
                              SavingGoalItem.encodeList(next),
                            );
                        await ref
                            .read(financialSnapshotProvider.notifier)
                            .refresh();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Save Goal'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    targetCtrl.dispose();
    savedCtrl.dispose();
  }
}

class _MiniGraphKpiCard extends StatelessWidget {
  const _MiniGraphKpiCard({
    required this.label,
    required this.value,
    required this.color,
    required this.points,
  });

  final String label;
  final String value;
  final Color color;
  final List<double> points;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final safePts = points.length >= 2
        ? points
        : [0.0, points.firstOrNull ?? 0.0];
    final minY = safePts.reduce(math.min);
    final maxY = safePts.reduce(math.max);
    final range = (maxY - minY).abs();

    return CompactPanel(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 28,
            child: LineChart(
              LineChartData(
                minY: minY - (range == 0 ? 1 : range * 0.1),
                maxY: maxY + (range == 0 ? 1 : range * 0.1),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    color: color,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withValues(alpha: 0.16),
                    ),
                    spots: [
                      for (var i = 0; i < safePts.length; i++)
                        FlSpot(i.toDouble(), safePts[i]),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniGaugeKpiCard extends StatelessWidget {
  const _MiniGaugeKpiCard({
    required this.label,
    required this.value,
    required this.ratio,
    required this.color,
  });

  final String label;
  final String value;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 34,
            height: 34,
            child: PieChart(
              PieChartData(
                startDegreeOffset: -90,
                centerSpaceRadius: 10,
                sectionsSpace: 0,
                sections: [
                  PieChartSectionData(
                    value: math.max(0.01, ratio),
                    color: color,
                    radius: 6,
                    showTitle: false,
                  ),
                  PieChartSectionData(
                    value: math.max(0.01, 1.0 - ratio),
                    color: color.withValues(alpha: 0.16),
                    radius: 6,
                    showTitle: false,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: tokens.textSecondary),
        ),
      ],
    );
  }
}

class _DetailMiniBox extends StatelessWidget {
  const _DetailMiniBox(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastTile extends StatelessWidget {
  const _ForecastTile({
    required this.title,
    required this.income,
    required this.expense,
    required this.savings,
    required this.savingsColor,
  });

  final String title;
  final String income;
  final String expense;
  final String savings;
  final Color savingsColor;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'In: $income',
            style: TextStyle(fontSize: 10, color: tokens.income),
          ),
          Text(
            'Out: $expense',
            style: TextStyle(fontSize: 10, color: tokens.expense),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Net: $savings',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: savingsColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
