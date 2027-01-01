import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);

    return snapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: CompactErrorState(
            message: '$e',
            onRetry: () =>
                ref.read(financialSnapshotProvider.notifier).refresh(),
          ),
        ),
      ),
      data: (snap) {
        final nw = ref.watch(netWorthSummaryProvider);
        final scopedTx = ref.watch(filteredTransactionsProvider);
        final accountBalances = ref.watch(accountBalancesProvider);
        final invPerfs = ref.watch(investmentPerformancesProvider);
        final loanPositions = ref.watch(loanPositionsProvider);
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

        final now = DateTime.now();
        final monthStart = DateTime.utc(now.year, now.month, 1);
        final cashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: scopedTx,
          start: monthStart,
        );

        // Top spending category this month (same currency only)
        final catTotals = <String, BigInt>{};
        for (final tx in scopedTx) {
          if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) {
            continue;
          }
          if (tx.occurredAt.isBefore(monthStart)) continue;
          final key = tx.categoryId ?? '_uncat';
          catTotals[key] =
              (catTotals[key] ?? BigInt.zero) + tx.amount.minorUnits;
        }
        final topCats = catTotals.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        // Real data-based insights (never fabricated!)
        final insights = <String>[];
        if (nw != null && nw.missingRateCurrencies.isNotEmpty) {
          insights.add(
            'Amounts in ${nw.missingRateCurrencies.join(', ')} are excluded from $reporting net worth until rates are refreshed.',
          );
        }
        if (cashFlow.expense.isPositive && cashFlow.income.isPositive) {
          final netStr = cashFlow.netFlow.isNegative ? 'overspent' : 'saved';
          insights.add(
            'This month you $netStr ${cashFlow.netFlow.abs().format()} in $reporting (transfers excluded).',
          );
        }
        if (topCats.isNotEmpty) {
          final topName = catById[topCats.first.key] ?? 'Uncategorized';
          insights.add(
            'Largest spending category this month: $topName (${Money.fromMinor(topCats.first.value, reporting).format()}).',
          );
        }
        final overdueLoans = loanPositions.where(
          (lp) =>
              lp.loan.status == LoanStatus.active &&
              lp.loan.nextDueDate != null &&
              lp.loan.nextDueDate!.isBefore(now.toUtc()),
        );
        if (overdueLoans.isNotEmpty) {
          insights.add(
            '${overdueLoans.length} loan installment(s) are past their due date.',
          );
        }

        final recentTx = scopedTx.take(5).toList();
        final activeAccounts = accountBalances
            .where((b) => b.account.status == AccountStatus.active)
            .toList();

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
            children: [
              // Compact scope + reporting currency header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${scope.label} • ${DateFormat('MMMM yyyy').format(now)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () =>
                        _pickReportingCurrency(context, ref, snap.currencies),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CurrencyBadge(code: reporting),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.arrow_drop_down,
                          size: 16,
                          color: tokens.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Net Worth Summary
              if (nw != null)
                CompactPanel(
                  useSelectedGradient: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Net Worth ($reporting)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          nw.netWorth.format(),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: nw.netWorth.isNegative
                                ? tokens.expense
                                : tokens.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _InlineStat(
                              'Assets',
                              nw.totalAssets.format(),
                              tokens.income,
                            ),
                          ),
                          Expanded(
                            child: _InlineStat(
                              'Liabilities',
                              nw.totalLiabilities.format(),
                              tokens.expense,
                            ),
                          ),
                          Expanded(
                            child: _InlineStat(
                              'Receivable',
                              nw.receivables.format(),
                              tokens.transfer,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 7),

              // Cash flow strip (current month)
              Row(
                children: [
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Received',
                      value: cashFlow.income.format(),
                      valueColor: tokens.income,
                      icon: Icons.arrow_downward_rounded,
                      onTap: () => context.go('/transactions'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Spent',
                      value: cashFlow.expense.format(),
                      valueColor: tokens.expense,
                      icon: Icons.arrow_upward_rounded,
                      onTap: () => context.go('/transactions'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Net Flow',
                      value: cashFlow.netFlow.format(showSign: true),
                      valueColor: cashFlow.netFlow.isNegative
                          ? tokens.expense
                          : tokens.income,
                      onTap: () => context.go('/analysis'),
                    ),
                  ),
                ],
              ),

              // Current-value Currency Converter (Constitution mandatory on Home!)
              CompactSectionHeader(
                title: 'Currency Converter',
                subtitle: 'Informational only — never modifies stored records',
                trailing: TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => context.push('/converter'),
                  child: const Text(
                    'All Rates',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ),
              _HomeCurrencyConverterCard(
                currencies: snap.currencies,
                rates: snap.exchangeRates,
                defaultFrom: reporting,
              ),

              // Accounts, Investments & Loans Snapshots
              if (activeAccounts.isEmpty &&
                  invPerfs.isEmpty &&
                  loanPositions.isEmpty) ...[
                const SizedBox(height: 10),
                CompactEmptyState(
                  icon: Icons.rocket_launch_outlined,
                  title: 'Welcome to Smart Money',
                  message: 'Start clean with zero fake data. Add your first person profile and account to begin tracking real balances.',
                  actionLabel: 'Set Up Accounts',
                  onAction: () => context.go('/accounts'),
                ),
              ] else ...[
                if (activeAccounts.isNotEmpty) ...[
                  CompactSectionHeader(
                    title: 'Account Snapshot (${activeAccounts.length})',
                    trailing: TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => context.go('/accounts'),
                      child: const Text(
                        'View all',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (
                          var i = 0;
                          i <
                              (activeAccounts.length > 4
                                  ? 4
                                  : activeAccounts.length);
                          i++
                        ) ...[
                          if (i > 0) const Divider(),
                          ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text(
                              activeAccounts[i].account.name,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              activeAccounts[i].account.type.label,
                              style: TextStyle(
                                fontSize: 10,
                                color: tokens.textSecondary,
                              ),
                            ),
                            trailing: Text(
                              activeAccounts[i].currentBalance.format(),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    activeAccounts[i].account.type.isLiability
                                    ? tokens.expense
                                    : tokens.textPrimary,
                              ),
                            ),
                            onTap: () => context.push(
                              '/accounts/${activeAccounts[i].account.id}',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (invPerfs.isNotEmpty || loanPositions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryMetricTile(
                          label: 'Investments',
                          value: '${invPerfs.length} holding(s)',
                          subValue: nw?.investmentAssets.format(),
                          valueColor: tokens.income,
                          onTap: () => context.go('/wealth'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SummaryMetricTile(
                          label: 'Loans',
                          value:
                              '${loanPositions.where((l) => l.loan.status == LoanStatus.active).length} active',
                          subValue: nw?.loanLiabilities.format(),
                          valueColor: tokens.expense,
                          onTap: () => context.go('/wealth'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],

              // Recent Transactions
              if (recentTx.isNotEmpty) ...[
                CompactSectionHeader(
                  title: 'Recent Transactions',
                  trailing: TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => context.go('/transactions'),
                    child: const Text(
                      'See all',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: recentTx.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final tx = recentTx[i];
                      return TransactionListRow(
                        tx: tx,
                        accountLabel:
                            accById[tx.sourceAccountId ??
                                tx.destinationAccountId],
                        categoryLabel: catById[tx.categoryId],
                        onTap: () => context.push('/transactions/${tx.id}'),
                      );
                    },
                  ),
                ),
              ],

              // Top Spending Snapshot
              if (topCats.isNotEmpty) ...[
                CompactSectionHeader(
                  title: 'Top Spending ($reporting)',
                  trailing: TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => context.go('/analysis'),
                    child: const Text(
                      'Analysis',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                CompactPanel(
                  child: Column(
                    children: [
                      for (final entry in topCats.take(3))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  catById[entry.key] ?? 'Uncategorized',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                Money.fromMinor(
                                  entry.value,
                                  reporting,
                                ).format(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.expense,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // Verified Data Insights
              if (insights.isNotEmpty) ...[
                const CompactSectionHeader(
                  title: 'Observations (Verified Data)',
                ),
                CompactPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final msg in insights)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.lightbulb_outline,
                                size: 14,
                                color: tokens.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  msg,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // Quick utility links to Secondary features
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                    label: const Text('Reports'),
                    onPressed: () => context.push('/reports'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.verified_outlined, size: 15),
                    label: const Text('Audit'),
                    onPressed: () => context.push('/audit'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.people_outline, size: 15),
                    label: const Text('People'),
                    onPressed: () => context.push('/people'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.home_work_outlined, size: 15),
                    label: const Text('Households'),
                    onPressed: () => context.push('/households'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickReportingCurrency(
    BuildContext context,
    WidgetRef ref,
    List<CurrencySpec> currencies,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            const Text(
              'Reporting Currency',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final c in currencies)
              ListTile(
                dense: true,
                leading: CurrencyBadge(code: c.code),
                title: Text('${c.name} (${c.symbol.trim()})'),
                onTap: () async {
                  await ref
                      .read(reportingCurrencyProvider.notifier)
                      .setCurrency(c.code);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10, color: tokens.textSecondary),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeCurrencyConverterCard extends ConsumerStatefulWidget {
  const _HomeCurrencyConverterCard({
    required this.currencies,
    required this.rates,
    required this.defaultFrom,
  });

  final List<CurrencySpec> currencies;
  final List<ExchangeRateRecord> rates;
  final String defaultFrom;

  @override
  ConsumerState<_HomeCurrencyConverterCard> createState() =>
      _HomeCurrencyConverterCardState();
}

class _HomeCurrencyConverterCardState
    extends ConsumerState<_HomeCurrencyConverterCard> {
  late String _from;
  late String _to;
  final _amountCtrl = TextEditingController(text: '100');
  bool _refreshing = false;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    _from = widget.defaultFrom;
    _to = _from == 'USD' ? 'INR' : 'USD';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshLiveRates() async {
    setState(() {
      _refreshing = true;
      _statusError = null;
    });
    final res = await ref.read(exchangeRateServiceProvider).refreshRates(_from);
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) setState(() => _refreshing = false);
      },
      onFailure: (f) => setState(() {
        _refreshing = false;
        _statusError = f.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final amt = Money.tryParse(_amountCtrl.text, _from);
    final conv = (amt != null && !amt.isNegative)
        ? FinancialEngine.tryConvert(
            amount: amt,
            targetCurrency: _to,
            rates: widget.rates,
          )
        : null;
    final freshness = conv == null
        ? RateFreshness.unavailable
        : conv.rate.freshnessAt(DateTime.now().toUtc());

    return CompactPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (ctx, constraints) {
              final amountField = TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount'),
                onChanged: (_) => setState(() {}),
              );
              final fromField = DropdownButtonFormField<String>(
                initialValue: _from,
                isDense: true,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'From'),
                items: widget.currencies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.code,
                        child: Text(
                          c.code,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _from = v ?? _from),
              );
              final swapBtn = IconButton(
                tooltip: 'Swap currencies',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  final tmp = _from;
                  _from = _to;
                  _to = tmp;
                }),
                icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              );
              final toField = DropdownButtonFormField<String>(
                initialValue: _to,
                isDense: true,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'To'),
                items: widget.currencies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.code,
                        child: Text(
                          c.code,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _to = v ?? _to),
              );
              if (constraints.maxWidth < 380) {
                return Column(
                  children: [
                    amountField,
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: fromField),
                        swapBtn,
                        Expanded(child: toField),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 3, child: amountField),
                  const SizedBox(width: 6),
                  Expanded(flex: 2, child: fromField),
                  swapBtn,
                  Expanded(flex: 2, child: toField),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: conv != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conv.converted.format(),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: tokens.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            '1 $_from = ${conv.rate.rate.toFixed(4)} $_to • ${conv.rate.provider} • ${DateFormat('dd MMM HH:mm').format(conv.rate.fetchedAt.toLocal())}',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        _statusError ?? 'Rate unavailable offline. Tap refresh to fetch real live rates.',
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.textSecondary,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge.fromFreshness(context, freshness),
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: _refreshing ? null : _refreshLiveRates,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _refreshing
                                ? Icons.hourglass_top
                                : Icons.refresh_rounded,
                            size: 13,
                            color: tokens.primary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _refreshing ? 'Fetching...' : 'Refresh',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
