import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/country_catalog.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/finance/welcome_messages.dart';
import '../../settings/presentation/profile_and_backup_widgets.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _scrollController = ScrollController();
  bool _onboardingChecked = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!mounted) return;
    final offset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    // Smooth collapse over first 68 px of scroll.
    ref.read(homeScrollProgressProvider.notifier).setProgress(offset / 68.0);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeShowOnboarding(FinancialSnapshot snap) {
    if (_onboardingChecked) return;
    _onboardingChecked = true;
    final promptEnabled = ref.read(onboardingPromptEnabledProvider);
    final profile = ref.read(userProfileProvider);
    if (!promptEnabled || profile.isOnboarded) return;
    if (snap.accounts.isNotEmpty || snap.transactions.isNotEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        showInitialOnboardingDialog(context, ref);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final profile = ref.watch(userProfileProvider);
    final welcomeIdx = ref.watch(homeWelcomeIndexProvider);
    final scrollProgress = ref.watch(homeScrollProgressProvider);
    final welcomeMessage = WelcomeMessages.formatAt(
      welcomeIdx,
      profile.fullName,
    );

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
        _maybeShowOnboarding(snap);

        final nw = ref.watch(netWorthSummaryProvider);
        final scopedTx = ref.watch(filteredTransactionsProvider);
        final invPerfs = ref.watch(investmentPerformancesProvider);
        final loanPositions = ref.watch(loanPositionsProvider);
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

        final now = DateTime.now();
        final todayFormatted = DateFormat('EEEE, dd-MM-yyyy').format(now);
        final monthStart = DateTime.utc(now.year, now.month, 1);
        final cashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: scopedTx,
          start: monthStart,
        );

        // Category breakdown for current month (or all time if month is empty)
        final catTotals = <String, BigInt>{};
        var usedAllTime = false;
        for (final tx in scopedTx) {
          if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) {
            continue;
          }
          if (tx.occurredAt.isBefore(monthStart)) continue;
          final key = tx.categoryId ?? '_uncat';
          catTotals[key] =
              (catTotals[key] ?? BigInt.zero) + tx.amount.minorUnits;
        }
        if (catTotals.isEmpty) {
          usedAllTime = true;
          for (final tx in scopedTx) {
            if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) {
              continue;
            }
            final key = tx.categoryId ?? '_uncat';
            catTotals[key] =
                (catTotals[key] ?? BigInt.zero) + tx.amount.minorUnits;
          }
        }
        final topCats = catTotals.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final analysisFlow = usedAllTime
            ? FinancialEngine.calculateCashFlow(
                currencyCode: reporting,
                transactions: scopedTx,
              )
            : cashFlow;

        final recentTx = scopedTx.take(5).toList();
        final hasWealth = invPerfs.isNotEmpty || loanPositions.isNotEmpty;

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 22),
            children: [
              // 1. First Card: Welcome Message + Today's Date ("dddd, dd-MM-yyyy")
              // Smoothly fades as message moves into pinned gradient app bar on scroll.
              Opacity(
                opacity: (1.0 - (scrollProgress * 1.15)).clamp(0.0, 1.0),
                child: CompactPanel(
                  useSelectedGradient: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              welcomeMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              todayFormatted,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (nw != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Net Worth',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.textSecondary,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                nw.netWorth.format(),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: nw.netWorth.isNegative
                                      ? tokens.expense
                                      : tokens.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // 2. Compact Horizontal Currency Converter Card
              _HomeCurrencyConverterCard(
                currencies: snap.currencies,
                rates: snap.exchangeRates,
                defaultFrom: reporting,
                defaultFromCountry: profile.currentResidenceCountry,
              ),
              const SizedBox(height: 8),

              // 3. Comprehensive Money Analysis Card (real fl_chart visual!)
              _HomeMoneyAnalysisCard(
                reporting: reporting,
                cashFlow: analysisFlow,
                topCats: topCats,
                catById: catById,
                periodLabel: usedAllTime
                    ? 'All Time'
                    : DateFormat('MMMM yyyy').format(now),
                onOpenAnalysis: () => context.go('/analysis'),
              ),

              // 4. Intelligent Wealth Snapshot — COMPLETELY HIDDEN when empty!
              if (hasWealth) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (invPerfs.isNotEmpty)
                      Expanded(
                        child: SummaryMetricTile(
                          label: 'Investments',
                          value: '${invPerfs.length} holding(s)',
                          subValue: nw?.investmentAssets.format(),
                          valueColor: tokens.income,
                          icon: Icons.show_chart_rounded,
                          onTap: () => context.go('/wealth'),
                        ),
                      ),
                    if (invPerfs.isNotEmpty && loanPositions.isNotEmpty)
                      const SizedBox(width: 6),
                    if (loanPositions.isNotEmpty)
                      Expanded(
                        child: SummaryMetricTile(
                          label: 'Loans',
                          value:
                              '${loanPositions.where((l) => l.loan.status == LoanStatus.active).length} active',
                          subValue: nw?.loanLiabilities.format(),
                          valueColor: tokens.expense,
                          icon: Icons.account_balance_rounded,
                          onTap: () => context.go('/wealth'),
                        ),
                      ),
                  ],
                ),
              ],

              // 5. Recent Few Transactions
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
              ] else ...[
                const SizedBox(height: 8),
                CompactEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No transactions yet',
                  message: 'Tap the + button below to record your first income or expense, or restore a backup in Settings.',
                  actionLabel: 'Open Settings',
                  onAction: () => context.go('/settings'),
                ),
              ],

              // Quick utility links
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
}

/// Single horizontal Currency Converter card:
/// - Center heading + right-corner refresh icon
/// - Two horizontally stretched compact amount cards with Flag + Country above
///   and dropdown arrow on the right
/// - Small last-updated timestamp underneath
class _HomeCurrencyConverterCard extends ConsumerStatefulWidget {
  const _HomeCurrencyConverterCard({
    required this.currencies,
    required this.rates,
    required this.defaultFrom,
    required this.defaultFromCountry,
  });

  final List<CurrencySpec> currencies;
  final List<ExchangeRateRecord> rates;
  final String defaultFrom;
  final String defaultFromCountry;

  @override
  ConsumerState<_HomeCurrencyConverterCard> createState() =>
      _HomeCurrencyConverterCardState();
}

class _HomeCurrencyConverterCardState
    extends ConsumerState<_HomeCurrencyConverterCard> {
  late CountryInfo _fromCountry;
  late CountryInfo _toCountry;
  final _fromCtrl = TextEditingController(text: '100');
  final _toCtrl = TextEditingController();
  bool _editingTo = false;
  bool _refreshing = false;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    final matchedFrom = CountryCatalog.tryByName(widget.defaultFromCountry);
    _fromCountry =
        (matchedFrom != null &&
            matchedFrom.currencyCode == widget.defaultFrom.toUpperCase())
        ? matchedFrom
        : CountryCatalog.primaryForCurrency(widget.defaultFrom);
    _toCountry = _fromCountry.currencyCode == 'INR'
        ? CountryCatalog.byName('United States')
        : CountryCatalog.byName('India');
    _syncConvertedFields();
  }

  @override
  void didUpdateWidget(covariant _HomeCurrencyConverterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rates != widget.rates) {
      _syncConvertedFields();
    }
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  void _syncConvertedFields() {
    if (_editingTo) {
      final amt = Money.tryParse(_toCtrl.text, _toCountry.currencyCode);
      if (amt == null || amt.isNegative) {
        _fromCtrl.text = '';
        return;
      }
      final conv = FinancialEngine.tryConvert(
        amount: amt,
        targetCurrency: _fromCountry.currencyCode,
        rates: widget.rates,
      );
      _fromCtrl.text = conv != null ? conv.converted.toPlainString() : '';
    } else {
      final amt = Money.tryParse(_fromCtrl.text, _fromCountry.currencyCode);
      if (amt == null || amt.isNegative) {
        _toCtrl.text = '';
        return;
      }
      final conv = FinancialEngine.tryConvert(
        amount: amt,
        targetCurrency: _toCountry.currencyCode,
        rates: widget.rates,
      );
      _toCtrl.text = conv != null ? conv.converted.toPlainString() : '';
    }
  }

  Future<void> _refreshLiveRates() async {
    setState(() {
      _refreshing = true;
      _statusError = null;
    });
    final res = await ref
        .read(exchangeRateServiceProvider)
        .refreshRates(_fromCountry.currencyCode);
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) {
          setState(() {
            _refreshing = false;
            _syncConvertedFields();
          });
        }
      },
      onFailure: (f) => setState(() {
        _refreshing = false;
        _statusError = f.message;
      }),
    );
  }

  Future<void> _pickCountry({required bool isFrom}) async {
    final picked = await showCountryCurrencyPicker(
      context,
      title: isFrom ? 'From Country / Currency' : 'To Country / Currency',
      selectedCountryName: isFrom ? _fromCountry.name : _toCountry.name,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromCountry = picked;
      } else {
        _toCountry = picked;
      }
      _syncConvertedFields();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final amt = Money.tryParse('1', _fromCountry.currencyCode);
    final unitConv = amt != null
        ? FinancialEngine.tryConvert(
            amount: amt,
            targetCurrency: _toCountry.currencyCode,
            rates: widget.rates,
          )
        : null;
    final freshness = unitConv == null
        ? RateFreshness.unavailable
        : unitConv.rate.freshnessAt(DateTime.now().toUtc());

    return CompactPanel(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: Column(
        children: [
          // Center heading + right-corner refresh icon
          SizedBox(
            height: 28,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  'Currency Converter',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                Positioned(
                  right: 0,
                  child: IconButton(
                    tooltip: 'Refresh rates',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: _refreshing ? null : _refreshLiveRates,
                    icon: _refreshing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: tokens.primary,
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Two horizontally stretched compact amount cards with country flag above
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _CompactCurrencyBox(
                  country: _fromCountry,
                  controller: _fromCtrl,
                  onChanged: (_) {
                    _editingTo = false;
                    setState(_syncConvertedFields);
                  },
                  onPickCountry: () => _pickCountry(isFrom: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 4, right: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() {
                    final tmp = _fromCountry;
                    _fromCountry = _toCountry;
                    _toCountry = tmp;
                    _editingTo = false;
                    _syncConvertedFields();
                  }),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: _CompactCurrencyBox(
                  country: _toCountry,
                  controller: _toCtrl,
                  onChanged: (_) {
                    _editingTo = true;
                    setState(_syncConvertedFields);
                  },
                  onPickCountry: () => _pickCountry(isFrom: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Small last-updated rate timestamp line
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  unitConv != null
                      ? '1 ${_fromCountry.currencyCode} = ${unitConv.rate.rate.toFixed(4)} ${_toCountry.currencyCode} • Updated ${DateFormat('dd MMM, HH:mm').format(unitConv.rate.fetchedAt.toLocal())}'
                      : (_statusError ??
                            'Rate unavailable — tap refresh for live rates'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
                ),
              ),
              if (unitConv != null) ...[
                const SizedBox(width: 5),
                StatusBadge.fromFreshness(context, freshness),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactCurrencyBox extends StatelessWidget {
  const _CompactCurrencyBox({
    required this.country,
    required this.controller,
    required this.onChanged,
    required this.onPickCountry,
  });

  final CountryInfo country;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onPickCountry;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Flag + Country name directly above text field card
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 3),
          child: Row(
            children: [
              Text(country.flag, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  '${country.name} (${country.currencyCode})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Stretched compact input card with right-side dropdown arrow
        Container(
          height: 38,
          decoration: BoxDecoration(
            color: tokens.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.border, width: 0.9),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 8,
                    ),
                    prefixText: '${country.currencySymbol} ',
                    prefixStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                    hintText: '0.00',
                  ),
                  onChanged: onChanged,
                ),
              ),
              InkWell(
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(10),
                ),
                onTap: onPickCountry,
                child: SizedBox(
                  width: 28,
                  height: 38,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 19,
                    color: tokens.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Comprehensive Money Analysis Card on Home using real fl_chart visualizations.
class _HomeMoneyAnalysisCard extends StatelessWidget {
  const _HomeMoneyAnalysisCard({
    required this.reporting,
    required this.cashFlow,
    required this.topCats,
    required this.catById,
    required this.periodLabel,
    required this.onOpenAnalysis,
  });

  final String reporting;
  final CashFlowSummary cashFlow;
  final List<MapEntry<String, BigInt>> topCats;
  final Map<String, String> catById;
  final String periodLabel;
  final VoidCallback onOpenAnalysis;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final incMinor = cashFlow.income.minorUnits;
    final expMinor = cashFlow.expense.minorUnits;
    final maxMinor = incMinor > expMinor ? incMinor : expMinor;
    final hasAny = incMinor > BigInt.zero || expMinor > BigInt.zero;
    final incFrac = maxMinor > BigInt.zero
        ? (incMinor.toDouble() / maxMinor.toDouble()).clamp(0.0, 1.0)
        : 0.0;
    final expFrac = maxMinor > BigInt.zero
        ? (expMinor.toDouble() / maxMinor.toDouble()).clamp(0.0, 1.0)
        : 0.0;
    final savingsRate = incMinor > BigInt.zero
        ? ((incMinor - expMinor).toDouble() / incMinor.toDouble() * 100)
        : null;

    final chartCats = topCats.take(4).toList();
    final totalCatMinor = topCats.fold<BigInt>(
      BigInt.zero,
      (sum, e) => sum + e.value,
    );

    return CompactPanel(
      onTap: onOpenAnalysis,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_rounded, size: 16, color: tokens.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Money Analysis • $periodLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Text(
                'Details',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: tokens.primary,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!hasAny)
            Text(
              'Add income or expenses in $reporting to view your live cash-flow chart.',
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            )
          else ...[
            // Received / Spent / Net Flow ratio row
            Row(
              children: [
                Expanded(
                  child: _MiniFlowStat(
                    label: 'Income',
                    value: cashFlow.income.format(),
                    color: tokens.income,
                    ratio: incFrac,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniFlowStat(
                    label: 'Expense',
                    value: cashFlow.expense.format(),
                    color: tokens.expense,
                    ratio: expFrac,
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Net Flow',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    Text(
                      cashFlow.netFlow.format(showSign: true),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: cashFlow.netFlow.isNegative
                            ? tokens.expense
                            : tokens.income,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (savingsRate != null)
                      Text(
                        '${savingsRate.toStringAsFixed(0)}% saved',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: savingsRate >= 0
                              ? tokens.income
                              : tokens.expense,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (chartCats.isNotEmpty && totalCatMinor > BigInt.zero) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 82,
                    height: 82,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 21,
                        sectionsSpace: 2,
                        sections: [
                          for (var i = 0; i < chartCats.length; i++)
                            PieChartSectionData(
                              value: chartCats[i].value.toDouble(),
                              radius: 17,
                              showTitle: false,
                              color: tokens
                                  .chartPalette[i % tokens.chartPalette.length],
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
                        for (var i = 0; i < chartCats.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color:
                                        tokens.chartPalette[i %
                                            tokens.chartPalette.length],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    catById[chartCats[i].key] ??
                                        'Uncategorized',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(chartCats[i].value.toDouble() / totalCatMinor.toDouble() * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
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
            ],
          ],
        ],
      ),
    );
  }
}

class _MiniFlowStat extends StatelessWidget {
  const _MiniFlowStat({
    required this.label,
    required this.value,
    required this.color,
    required this.ratio,
  });

  final String label;
  final String value;
  final Color color;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Column(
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
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: color.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
