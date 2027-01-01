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
    final dateFmt = ref.watch(dateFormatProvider);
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
        final activeLoans = loanPositions
            .where((l) => l.loan.status == LoanStatus.active)
            .toList();
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

        final now = DateTime.now();
        final todayFormatted = DateFormat('EEEE, dd-MM-yyyy').format(now);
        final monthStart = DateTime.utc(now.year, now.month, 1);
        final monthCashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: scopedTx,
          start: monthStart,
        );

        // Category breakdown for current month (or all time if current month is empty)
        final catTotals = <String, BigInt>{};
        var usedAllTime = false;
        final monthActiveTx = scopedTx
            .where((t) => !t.isReversed && !t.occurredAt.isBefore(monthStart))
            .toList();
        for (final tx in monthActiveTx) {
          if (!tx.countsAsExpense || tx.amount.currencyCode != reporting) {
            continue;
          }
          final key = tx.categoryId ?? '_uncat';
          catTotals[key] =
              (catTotals[key] ?? BigInt.zero) + tx.amount.minorUnits;
        }
        var analysisTxCount = monthActiveTx.length;
        var daysSpan = now.day > 0 ? now.day : 1;
        if (catTotals.isEmpty) {
          usedAllTime = true;
          final allActive = scopedTx.where((t) => !t.isReversed).toList();
          analysisTxCount = allActive.length;
          if (allActive.isNotEmpty) {
            final earliest = allActive
                .map((t) => t.occurredAt)
                .reduce((a, b) => a.isBefore(b) ? a : b);
            final diff = now.toUtc().difference(earliest).inDays;
            daysSpan = diff > 0 ? diff : 1;
          }
          for (final tx in allActive) {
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
            : monthCashFlow;

        final recentTx = scopedTx.where((t) => !t.isReversed).take(5).toList();
        final hasWealth = invPerfs.isNotEmpty || loanPositions.isNotEmpty;

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 22),
            children: [
              // 1. Centered Welcome Message Card (NO Net Worth inside!)
              Opacity(
                opacity: (1.0 - (scrollProgress * 1.15)).clamp(0.0, 1.0),
                child: CompactPanel(
                  useSelectedGradient: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        welcomeMessage,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        todayFormatted,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // 2. Wealth KPI Hero Card directly beneath Welcome card
              if (nw != null) ...[
                CompactPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Net Worth ($reporting)',
                        style: TextStyle(
                          fontSize: 10.5,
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
                            child: _HeroStat(
                              'Assets',
                              nw.totalAssets.format(),
                              tokens.income,
                              Icons.account_balance_wallet_outlined,
                            ),
                          ),
                          Expanded(
                            child: _HeroStat(
                              'Liabilities',
                              nw.totalLiabilities.format(),
                              tokens.expense,
                              Icons.credit_card_outlined,
                            ),
                          ),
                          Expanded(
                            child: _HeroStat(
                              'Receivable',
                              nw.receivables.format(),
                              tokens.transfer,
                              Icons.call_received_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // 3. Compact Horizontal Currency Converter Card (refresh button fixed top-right!)
              _HomeCurrencyConverterCard(
                currencies: snap.currencies,
                rates: snap.exchangeRates,
                defaultFrom: reporting,
                defaultFromCountry: profile.currentResidenceCountry,
              ),
              const SizedBox(height: 8),

              // 4. Detailed Money Analysis Card
              _HomeMoneyAnalysisCard(
                reporting: reporting,
                cashFlow: analysisFlow,
                topCats: topCats,
                catById: catById,
                txCount: analysisTxCount,
                daysSpan: daysSpan,
                periodLabel: usedAllTime
                    ? 'All Time'
                    : DateFormat('MMMM yyyy').format(now),
                onOpenAnalysis: () => context.go('/analysis'),
              ),

              // 5. Attractive Wealth / Loans / Investments Cards (HIDDEN when empty!)
              if (hasWealth) ...[
                if (activeLoans.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _HomeLoansCard(
                    activeLoans: activeLoans,
                    reporting: reporting,
                    totalLiabilities: nw?.loanLiabilities,
                    dateFmt: dateFmt,
                    onViewAll: () => context.go('/wealth'),
                    onTapLoan: (id) => context.push('/wealth/loans/$id'),
                  ),
                ],
                if (invPerfs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _HomeInvestmentsCard(
                    invPerfs: invPerfs,
                    totalValue: nw?.investmentAssets,
                    onViewAll: () => context.go('/wealth'),
                  ),
                ],
              ],

              // 6. Recent Few Transactions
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
                    separatorBuilder: (_, _) => const Divider(height: 1),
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

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.label, this.value, this.color, this.icon);
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Single horizontal Currency Converter card with refresh icon cleanly pinned top-right.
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
          // Full-width Row guarantees refresh button stays strictly at top-right corner!
          Row(
            children: [
              const SizedBox(width: 32),
              Expanded(
                child: Text(
                  'Currency Converter',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                height: 28,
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

/// Rich Money Analysis Card on Home with donut chart, category amounts + %,
/// daily average spend, transaction count, and savings rate.
class _HomeMoneyAnalysisCard extends StatelessWidget {
  const _HomeMoneyAnalysisCard({
    required this.reporting,
    required this.cashFlow,
    required this.topCats,
    required this.catById,
    required this.txCount,
    required this.daysSpan,
    required this.periodLabel,
    required this.onOpenAnalysis,
  });

  final String reporting;
  final CashFlowSummary cashFlow;
  final List<MapEntry<String, BigInt>> topCats;
  final Map<String, String> catById;
  final int txCount;
  final int daysSpan;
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
    final avgDailyMinor = daysSpan > 0
        ? expMinor ~/ BigInt.from(daysSpan)
        : BigInt.zero;
    final avgDailyMoney = Money.fromMinor(avgDailyMinor, reporting);

    final chartCats = topCats.take(5).toList();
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
            const SizedBox(height: 8),
            // Mini insight pills
            Row(
              children: [
                Expanded(
                  child: _MiniPill(
                    icon: Icons.calendar_view_day_rounded,
                    label: 'Avg/day',
                    value: avgDailyMoney.format(),
                    color: tokens.secondary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _MiniPill(
                    icon: Icons.receipt_long_rounded,
                    label: 'Records',
                    value: '$txCount txns',
                    color: tokens.primary,
                  ),
                ),
              ],
            ),
            if (chartCats.isNotEmpty && totalCatMinor > BigInt.zero) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 88,
                    height: 88,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 23,
                        sectionsSpace: 2,
                        sections: [
                          for (var i = 0; i < chartCats.length; i++)
                            PieChartSectionData(
                              value: chartCats[i].value.toDouble(),
                              radius: 18,
                              showTitle: false,
                              color: tokens
                                  .chartPalette[i % tokens.chartPalette.length],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  Money.fromMinor(
                                    chartCats[i].value,
                                    reporting,
                                  ).format(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${(chartCats[i].value.toDouble() / totalCatMinor.toDouble() * 100).round()}%',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textSecondary,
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
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.7),
      ),
      child: Row(
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Detailed attractive Loans card on Home showing per-loan remaining balance,
/// principal-paid progress bar, interest rate, and next due date.
class _HomeLoansCard extends StatelessWidget {
  const _HomeLoansCard({
    required this.activeLoans,
    required this.reporting,
    required this.totalLiabilities,
    required this.dateFmt,
    required this.onViewAll,
    required this.onTapLoan,
  });

  final List<LoanPosition> activeLoans;
  final String reporting;
  final Money? totalLiabilities;
  final String dateFmt;
  final VoidCallback onViewAll;
  final ValueChanged<String> onTapLoan;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final now = DateTime.now().toUtc();

    return CompactPanel(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: tokens.expense.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.account_balance_rounded,
                  size: 16,
                  color: tokens.expense,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Loans (${activeLoans.length})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (totalLiabilities != null)
                      Text(
                        'Total remaining: ${totalLiabilities!.format()} ($reporting)',
                        style: TextStyle(
                          fontSize: 10,
                          color: tokens.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onViewAll,
                child: const Text('View all', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < activeLoans.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Builder(
              builder: (context) {
                final lp = activeLoans[i];
                final totalP = lp.loan.principal.minorUnits.toDouble();
                final paidP = lp.principalPaid.minorUnits.toDouble();
                final pct = totalP > 0 ? (paidP / totalP).clamp(0.0, 1.0) : 0.0;
                final due = lp.loan.nextDueDate;
                final overdue = due != null && due.isBefore(now);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onTapLoan(lp.loan.id),
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: tokens.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: overdue
                            ? tokens.warning.withValues(alpha: 0.55)
                            : tokens.border,
                        width: 0.8,
                      ),
                    ),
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
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              lp.remainingPrincipal.format(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: tokens.expense,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 5,
                            backgroundColor: tokens.expense.withValues(
                              alpha: 0.14,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              tokens.income,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              '${(pct * 100).toStringAsFixed(1)}% paid • ${(lp.loan.annualRateBps / 100).toStringAsFixed(2)}% p.a.',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                            const Spacer(),
                            if (due != null)
                              Text(
                                '${overdue ? 'Overdue ' : 'Due '}${DateFormat(dateFmt).format(due.toLocal())}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: overdue
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: overdue
                                      ? tokens.warning
                                      : tokens.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeInvestmentsCard extends StatelessWidget {
  const _HomeInvestmentsCard({
    required this.invPerfs,
    required this.totalValue,
    required this.onViewAll,
  });

  final List<InvestmentPerformance> invPerfs;
  final Money? totalValue;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      onTap: onViewAll,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: tokens.income.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.show_chart_rounded,
              size: 18,
              color: tokens.income,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Investments (${invPerfs.length} holding${invPerfs.length == 1 ? '' : 's'})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  totalValue != null
                      ? 'Current value: ${totalValue!.format()}'
                      : 'Tap to inspect holdings & valuations',
                  style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: tokens.primary),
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
