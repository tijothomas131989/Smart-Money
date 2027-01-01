import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/scaled_decimal.dart';

enum _AnalysisSection {
  overview('Overview'),
  cashFlow('Cash Flow'),
  spending('Spending'),
  accounts('Accounts'),
  products('Products'),
  shared('Shared'),
  investments('Investments'),
  loans('Loans'),
  people('People'),
  currency('Currency');

  const _AnalysisSection(this.label);
  final String label;
}

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key});

  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  _AnalysisSection _section = _AnalysisSection.overview;
  int _daysBack = 90;

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);
    final filterOpen = ref.watch(analysisFilterOpenProvider);

    return snapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: CompactErrorState(message: '$e')),
      data: (snap) {
        final now = DateTime.now().toUtc();
        final start = _daysBack == 0
            ? null
            : now.subtract(Duration(days: _daysBack));
        final prevStart = _daysBack == 0
            ? null
            : now.subtract(Duration(days: _daysBack * 2));
        final allScopedTx = ref.watch(filteredTransactionsProvider);
        final scopedTx = allScopedTx
            .where((t) => start == null || !t.occurredAt.isBefore(start))
            .toList();
        final priorPeriodTx = (start == null || prevStart == null)
            ? const <TransactionEntity>[]
            : allScopedTx
                  .where(
                    (t) =>
                        !t.occurredAt.isBefore(prevStart) &&
                        t.occurredAt.isBefore(start),
                  )
                  .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
          children: [
            // Smoothly expandable Filter panel triggered from universal app bar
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
                              'Period & Scope (${scope.label} • $reporting)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final p in const [
                                  (30, 'Last 30d'),
                                  (90, 'Last 90d'),
                                  (365, 'Last 1y'),
                                  (0, 'All time'),
                                ])
                                  ChoiceChip(
                                    label: Text(
                                      p.$2,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    selected: _daysBack == p.$1,
                                    onSelected: (_) =>
                                        setState(() => _daysBack = p.$1),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: const Text(
                                    'All records',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  selected: scope.type == ScopeType.all,
                                  onSelected: (_) => ref
                                      .read(appScopeProvider.notifier)
                                      .setScope(AppScope.all),
                                ),
                                for (final person in snap.people)
                                  ChoiceChip(
                                    label: Text(
                                      person.name,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        scope.type == ScopeType.person &&
                                        scope.id == person.id,
                                    onSelected: (_) => ref
                                        .read(appScopeProvider.notifier)
                                        .setScope(
                                          AppScope(
                                            type: ScopeType.person,
                                            id: person.id,
                                            label: person.name,
                                          ),
                                        ),
                                  ),
                                for (final house in snap.households)
                                  ChoiceChip(
                                    label: Text(
                                      house.name,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    selected:
                                        scope.type == ScopeType.household &&
                                        scope.id == house.id,
                                    onSelected: (_) => ref
                                        .read(appScopeProvider.notifier)
                                        .setScope(
                                          AppScope(
                                            type: ScopeType.household,
                                            id: house.id,
                                            label: house.name,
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
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in _AnalysisSection.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: ChoiceChip(
                        label: Text(s.label),
                        selected: _section == s,
                        onSelected: (_) => setState(() => _section = s),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            switch (_section) {
              _AnalysisSection.overview => _buildOverview(
                scopedTx,
                priorPeriodTx,
                reporting,
                tokens,
              ),
              _AnalysisSection.cashFlow => _buildCashFlow(
                scopedTx,
                reporting,
                tokens,
              ),
              _AnalysisSection.spending => _buildSpending(
                snap.categories,
                scopedTx,
                priorPeriodTx,
                reporting,
                tokens,
              ),
              _AnalysisSection.accounts => _buildAccounts(tokens),
              _AnalysisSection.products => _buildProducts(
                scopedTx,
                reporting,
                tokens,
              ),
              _AnalysisSection.shared => _buildShared(
                snap.periods,
                snap.people,
                tokens,
              ),
              _AnalysisSection.investments => _buildInvestments(tokens),
              _AnalysisSection.loans => _buildLoans(tokens),
              _AnalysisSection.people => _buildPeople(
                snap.people,
                snap.transactions,
                reporting,
                tokens,
              ),
              _AnalysisSection.currency => _buildCurrencyExposure(
                snap.exchangeRates,
                reporting,
                tokens,
              ),
            },
          ],
        );
      },
    );
  }

  Widget _buildOverview(
    List<TransactionEntity> txs,
    List<TransactionEntity> priorTx,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    final cf = FinancialEngine.calculateCashFlow(
      currencyCode: reporting,
      transactions: txs,
    );
    final priorCf = _daysBack == 0
        ? null
        : FinancialEngine.calculateCashFlow(
            currencyCode: reporting,
            transactions: priorTx,
          );
    final nw = ref.watch(netWorthSummaryProvider);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SummaryMetricTile(
                label: 'Income',
                value: cf.income.format(),
                subValue: priorCf != null
                    ? 'Prior: ${priorCf.income.format()}'
                    : null,
                valueColor: tokens.income,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SummaryMetricTile(
                label: 'Expense',
                value: cf.expense.format(),
                subValue: priorCf != null
                    ? 'Prior: ${priorCf.expense.format()}'
                    : null,
                valueColor: tokens.expense,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SummaryMetricTile(
                label: 'Net Flow',
                value: cf.netFlow.format(showSign: true),
                valueColor: cf.netFlow.isNegative
                    ? tokens.expense
                    : tokens.income,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (nw != null)
          CompactPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Net Worth Breakdown ($reporting)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                _KeyVal(
                  'Cash & Bank Assets',
                  nw.cashAssets.format(),
                  tokens.income,
                ),
                _KeyVal(
                  'Investment Valuations',
                  nw.investmentAssets.format(),
                  tokens.income,
                ),
                _KeyVal(
                  'Shared Receivables',
                  nw.receivables.format(),
                  tokens.transfer,
                ),
                const Divider(height: 10),
                _KeyVal(
                  'Credit Card Liabilities',
                  nw.creditLiabilities.format(),
                  tokens.expense,
                ),
                _KeyVal(
                  'Loan Liabilities',
                  nw.loanLiabilities.format(),
                  tokens.expense,
                ),
                _KeyVal(
                  'Shared Payables',
                  nw.payables.format(),
                  tokens.expense,
                ),
                const Divider(height: 10),
                _KeyVal(
                  'Total Net Worth',
                  nw.netWorth.format(),
                  tokens.primary,
                  bold: true,
                ),
                if (nw.missingRateCurrencies.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Note: Currencies without FX rates excluded: ${nw.missingRateCurrencies.join(', ')}',
                      style: TextStyle(fontSize: 10, color: tokens.warning),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCashFlow(
    List<TransactionEntity> txs,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    final byMonth = <String, (BigInt inc, BigInt exp)>{};
    for (final tx in txs) {
      if (tx.isReversed || tx.amount.currencyCode != reporting) continue;
      final key = DateFormat('yyyy-MM').format(tx.occurredAt.toLocal());
      final prev = byMonth[key] ?? (BigInt.zero, BigInt.zero);
      if (tx.countsAsIncome) {
        byMonth[key] = (prev.$1 + tx.amount.minorUnits, prev.$2);
      } else if (tx.countsAsExpense) {
        byMonth[key] = (prev.$1, prev.$2 + tx.amount.minorUnits);
      }
    }
    if (byMonth.isEmpty) {
      return CompactEmptyState(
        icon: Icons.bar_chart_outlined,
        title: 'No cash flow data in $reporting',
        message:
            'Record income or expenses in $reporting to view inflow/outflow trends.',
      );
    }
    final keys = byMonth.keys.toList()..sort();
    final groups = <BarChartGroupData>[];
    for (var i = 0; i < keys.length; i++) {
      final (inc, exp) = byMonth[keys[i]]!;
      groups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: Money.fromMinor(inc, reporting).toDisplayDouble(),
              color: tokens.income,
              width: 10,
              borderRadius: BorderRadius.circular(3),
            ),
            BarChartRodData(
              toY: Money.fromMinor(exp, reporting).toDisplayDouble(),
              color: tokens.expense,
              width: 10,
              borderRadius: BorderRadius.circular(3),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        CompactPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Monthly Inflow vs Outflow ($reporting)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    barGroups: groups,
                    gridData: const FlGridData(show: true),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, _) {
                            final idx = val.toInt();
                            if (idx < 0 || idx >= keys.length) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              keys[idx].substring(5),
                              style: const TextStyle(fontSize: 9.5),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final k in keys.reversed)
                ListTile(
                  dense: true,
                  title: Text(
                    k,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'In: ${Money.fromMinor(byMonth[k]!.$1, reporting).format()} • Out: ${Money.fromMinor(byMonth[k]!.$2, reporting).format()}',
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  trailing: Text(
                    Money.fromMinor(
                      byMonth[k]!.$1 - byMonth[k]!.$2,
                      reporting,
                    ).format(showSign: true),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: byMonth[k]!.$1 >= byMonth[k]!.$2
                          ? tokens.income
                          : tokens.expense,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpending(
    List<CategoryEntity> categories,
    List<TransactionEntity> txs,
    List<TransactionEntity> priorTx,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    final catById = {for (final c in categories) c.id: c.name};
    final totals = <String, BigInt>{};
    final priorTotals = <String, BigInt>{};
    var grandTotal = BigInt.zero;
    for (final tx in txs) {
      if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) continue;
      final k = tx.categoryId ?? '_uncat';
      totals[k] = (totals[k] ?? BigInt.zero) + tx.amount.minorUnits;
      grandTotal += tx.amount.minorUnits;
    }
    for (final tx in priorTx) {
      if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) continue;
      final k = tx.categoryId ?? '_uncat';
      priorTotals[k] = (priorTotals[k] ?? BigInt.zero) + tx.amount.minorUnits;
    }
    if (totals.isEmpty) {
      return CompactEmptyState(
        icon: Icons.pie_chart_outline,
        title: 'No expenses in $reporting',
        message: 'Add expenses in $reporting to inspect category distribution.',
      );
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      children: [
        CompactPanel(
          child: SizedBox(
            height: 170,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 34,
                sectionsSpace: 2,
                sections: [
                  for (var i = 0; i < sorted.length && i < 8; i++)
                    PieChartSectionData(
                      value: sorted[i].value.toDouble(),
                      color:
                          tokens.chartPalette[i % tokens.chartPalette.length],
                      title: grandTotal == BigInt.zero
                          ? ''
                          : '${((sorted[i].value * BigInt.from(100)) ~/ grandTotal)}%',
                      radius: 42,
                      titleStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < sorted.length; i++)
                () {
                  final e = sorted[i];
                  final prev = priorTotals[e.key] ?? BigInt.zero;
                  final delta = e.value - prev;
                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color:
                            tokens.chartPalette[i % tokens.chartPalette.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(
                      catById[e.key] ?? 'Uncategorized',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: _daysBack == 0
                        ? null
                        : Text(
                            'Prior: ${Money.fromMinor(prev, reporting).format()} • Δ ${Money.fromMinor(delta, reporting).format(showSign: true)}',
                            style: TextStyle(
                              fontSize: 10,
                              color: delta > BigInt.zero
                                  ? tokens.expense
                                  : tokens.income,
                            ),
                          ),
                    trailing: Text(
                      Money.fromMinor(e.value, reporting).format(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccounts(SmartMoneyTokens tokens) {
    final balances = ref.watch(accountBalancesProvider);
    if (balances.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'No accounts to compare',
        message: 'Add accounts to inspect balances, inflows and outflows.',
      );
    }
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: balances.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (ctx, i) {
          final b = balances[i];
          return ListTile(
            dense: true,
            title: Text(
              '${b.account.name} (${b.account.currencyCode})',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'In: ${b.totalInflows.format()} • Out: ${b.totalOutflows.format()} • ${b.transactionCount} txn(s)',
              style: const TextStyle(fontSize: 10.5),
            ),
            trailing: Text(
              b.currentBalance.format(),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: b.account.type.isLiability
                    ? tokens.expense
                    : tokens.textPrimary,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProducts(
    List<TransactionEntity> txs,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    final stats = <String, ({int count, ScaledDecimal qty, BigInt total})>{};
    for (final tx in txs) {
      if (tx.isReversed || tx.amount.currencyCode != reporting) continue;
      for (final it in tx.items) {
        final key = it.name.trim();
        final prev =
            stats[key] ??
            (count: 0, qty: ScaledDecimal.zero, total: BigInt.zero);
        stats[key] = (
          count: prev.count + 1,
          qty: prev.qty + it.quantity,
          total: prev.total + it.total.minorUnits,
        );
      }
    }
    if (stats.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.shopping_cart_outlined,
        title: 'No itemised purchases yet',
        message: 'Use "Add Purchase / Items" from the central + button to unlock Product Purchase Intelligence.',
      );
    }
    final list = stats.entries.toList()
      ..sort((a, b) => b.value.total.compareTo(a.value.total));
    final prec = CurrencyCatalog.precisionOf(reporting);
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final e in list)
            () {
              final avgUnit = e.value.qty.isZero
                  ? null
                  : Money.fromMinor(
                      (Money.fromMinor(
                                e.value.total,
                                reporting,
                              ).toScaledDecimal() /
                              e.value.qty)
                          .toMinorUnits(prec),
                      reporting,
                    );
              return ListTile(
                dense: true,
                title: Text(
                  e.key,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${e.value.count} purchase(s) • Qty ${e.value.qty.toCompactString()}${avgUnit != null ? ' • Avg ${avgUnit.format()}/unit' : ''}',
                  style: const TextStyle(fontSize: 10.5),
                ),
                trailing: Text(
                  Money.fromMinor(e.value.total, reporting).format(),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.expense,
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }

  Widget _buildShared(
    List<SharedExpensePeriodEntity> periods,
    List<PersonEntity> people,
    SmartMoneyTokens tokens,
  ) {
    if (periods.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.diversity_3_outlined,
        title: 'No shared periods yet',
        message: 'Create a shared cycle in Accounts to analyse participant shares and settlements.',
      );
    }
    final personById = {for (final p in people) p.id: p.name};
    final map = ref.watch(sharedBalancesByPeriodProvider);
    return Column(
      children: [
        for (final p in periods)
          CompactPanel(
            margin: const EdgeInsets.only(bottom: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    CurrencyBadge(code: p.currencyCode),
                  ],
                ),
                const Divider(height: 10),
                for (final row
                    in map[p.id] ?? const <ParticipantPeriodBalance>[])
                  _KeyVal(
                    personById[row.personId] ?? 'Person',
                    row.outstandingOwed.isPositive
                        ? 'Owes ${row.outstandingOwed.format()}'
                        : (row.dueToReceive.isPositive
                              ? 'Due ${row.dueToReceive.format()}'
                              : 'Settled'),
                    row.outstandingOwed.isPositive
                        ? tokens.expense
                        : (row.dueToReceive.isPositive
                              ? tokens.income
                              : tokens.textSecondary),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInvestments(SmartMoneyTokens tokens) {
    final perfs = ref.watch(investmentPerformancesProvider);
    if (perfs.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.show_chart,
        title: 'No investments yet',
        message: 'Add holdings in Wealth to view allocation and ROI.',
      );
    }
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: perfs.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (ctx, i) {
          final p = perfs[i];
          return ListTile(
            dense: true,
            title: Text(
              p.investment.name,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${p.investment.groupType.label} • Invested ${p.invested.format()}',
              style: const TextStyle(fontSize: 10.5),
            ),
            trailing: Text(
              p.roiPercent == null
                  ? 'No valuation'
                  : '${p.roiPercent!.isNegative ? '' : '+'}${p.roiPercent!.toFixed(2)}% ROI',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.roiPercent == null
                    ? tokens.textSecondary
                    : (p.roiPercent!.isNegative
                          ? tokens.expense
                          : tokens.income),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoans(SmartMoneyTokens tokens) {
    final loans = ref.watch(loanPositionsProvider);
    if (loans.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.account_balance_outlined,
        title: 'No loans yet',
        message: 'Add loans in Wealth to analyse repayment progress.',
      );
    }
    return Column(
      children: [
        for (final lp in loans)
          CompactPanel(
            margin: const EdgeInsets.only(bottom: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lp.loan.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${lp.progressPercent.toFixed(1)}% paid',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.income,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: (lp.progressPercent.toDisplayDouble() / 100).clamp(
                    0.0,
                    1.0,
                  ),
                  minHeight: 5,
                ),
                const SizedBox(height: 5),
                _KeyVal(
                  'Remaining Principal',
                  lp.remainingPrincipal.format(),
                  tokens.expense,
                ),
                _KeyVal(
                  'Interest Paid',
                  lp.interestPaid.format(),
                  tokens.textSecondary,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPeople(
    List<PersonEntity> people,
    List<TransactionEntity> allTx,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    if (people.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.people_outline,
        title: 'No people saved',
        message: 'Save people to compare individual cash flow.',
      );
    }
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final p in people)
            Builder(
              builder: (ctx) {
                final cf = FinancialEngine.calculateCashFlow(
                  currencyCode: reporting,
                  transactions: allTx.where((t) => t.personId == p.id).toList(),
                );
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 13,
                    child: Text(
                      p.initials,
                      style: const TextStyle(fontSize: 9.5),
                    ),
                  ),
                  title: Text(
                    p.name,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'In: ${cf.income.format()} • Out: ${cf.expense.format()}',
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  trailing: Text(
                    cf.netFlow.format(showSign: true),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cf.netFlow.isNegative
                          ? tokens.expense
                          : tokens.income,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCurrencyExposure(
    List<ExchangeRateRecord> rates,
    String reporting,
    SmartMoneyTokens tokens,
  ) {
    final balances = ref.watch(accountBalancesProvider);
    final byCurr = <String, BigInt>{};
    for (final b in balances.where(
      (x) =>
          !x.account.type.isLiability &&
          x.account.status == AccountStatus.active,
    )) {
      byCurr[b.account.currencyCode] =
          (byCurr[b.account.currencyCode] ?? BigInt.zero) +
          b.currentBalance.minorUnits;
    }
    if (byCurr.isEmpty) {
      return const CompactEmptyState(
        icon: Icons.currency_exchange,
        title: 'No currency exposure yet',
        message:
            'Add active asset accounts to inspect multi-currency exposure.',
      );
    }
    final now = DateTime.now().toUtc();
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final e in byCurr.entries)
            () {
              final native = Money.fromMinor(e.value, e.key);
              final conv = FinancialEngine.tryConvert(
                amount: native,
                targetCurrency: reporting,
                rates: rates,
              );
              final freshness = conv == null
                  ? RateFreshness.unavailable
                  : (e.key == reporting
                        ? RateFreshness.live
                        : conv.rate.freshnessAt(now));
              return ListTile(
                dense: true,
                leading: CurrencyBadge(code: e.key),
                title: Text(
                  CurrencyCatalog.lookup(e.key).name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  conv == null
                      ? 'No FX rate to convert to $reporting'
                      : (e.key == reporting
                            ? 'Base reporting currency'
                            : '≈ ${conv.converted.format()} (${conv.rate.provider})'),
                  style: TextStyle(fontSize: 10, color: tokens.textSecondary),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      native.format(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    StatusBadge.fromFreshness(context, freshness),
                  ],
                ),
              );
            }(),
        ],
      ),
    );
  }
}

class _KeyVal extends StatelessWidget {
  const _KeyVal(this.label, this.value, this.color, {this.bold = false});
  final String label;
  final String value;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 12.5 : 11.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? tokens.textPrimary : tokens.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 13 : 12,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
