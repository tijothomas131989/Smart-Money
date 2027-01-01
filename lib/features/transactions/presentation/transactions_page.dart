import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  TransactionType? _typeFilter;
  String? _accountFilter;
  String? _categoryFilter;
  bool _includeReversed = false;
  bool _newestFirst = true;
  bool _allMonths = false;
  late DateTime _selectedMonth;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _shiftMonth(int delta) {
    setState(() {
      _allMonths = false;
      _dateRange = null;
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);
    final searchOpen = ref.watch(txSearchOpenProvider);
    final filterOpen = ref.watch(txFilterOpenProvider);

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
        final scopedTx = ref.watch(filteredTransactionsProvider);
        final accountBalances = ref.watch(accountBalancesProvider);
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

        // Live Current Balance across active cash/bank/wallet accounts in reporting currency
        var currentBalMinor = BigInt.zero;
        for (final ab in accountBalances) {
          if (ab.account.status != AccountStatus.active) continue;
          if (!ab.account.type.isCashEquivalent) continue;
          if (ab.currentBalance.currencyCode == reporting) {
            currentBalMinor += ab.currentBalance.minorUnits;
          } else {
            final conv = FinancialEngine.tryConvert(
              amount: ab.currentBalance,
              targetCurrency: reporting,
              rates: snap.exchangeRates,
            );
            if (conv != null) {
              currentBalMinor += conv.converted.minorUnits;
            }
          }
        }
        final currentBalance = Money.fromMinor(currentBalMinor, reporting);

        final filtered =
            scopedTx.where((t) {
              if (!_includeReversed && t.isReversed) return false;
              if (_typeFilter != null && t.type != _typeFilter) return false;
              if (_accountFilter != null &&
                  t.sourceAccountId != _accountFilter &&
                  t.destinationAccountId != _accountFilter) {
                return false;
              }
              if (_categoryFilter != null && t.categoryId != _categoryFilter) {
                return false;
              }
              final localDt = t.occurredAt.toLocal();
              if (_dateRange != null) {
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
                if (localDt.isBefore(start) || localDt.isAfter(end)) {
                  return false;
                }
              } else if (!_allMonths) {
                if (localDt.year != _selectedMonth.year ||
                    localDt.month != _selectedMonth.month) {
                  return false;
                }
              }
              if (_search.isNotEmpty) {
                final q = _search.toLowerCase();
                final inDesc = t.description.toLowerCase().contains(q);
                final inCat = (catById[t.categoryId] ?? '')
                    .toLowerCase()
                    .contains(q);
                final inItems = t.items.any(
                  (it) => it.name.toLowerCase().contains(q),
                );
                if (!inDesc && !inCat && !inItems) return false;
              }
              return true;
            }).toList()..sort(
              (a, b) => _newestFirst
                  ? b.occurredAt.compareTo(a.occurredAt)
                  : a.occurredAt.compareTo(b.occurredAt),
            );

        final periodCashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: filtered,
        );

        final monthLabel = _dateRange != null
            ? '${DateFormat('dd MMM').format(_dateRange!.start)} – ${DateFormat('dd MMM yy').format(_dateRange!.end)}'
            : (_allMonths
                  ? 'All Months'
                  : DateFormat('MMMM yyyy').format(_selectedMonth));

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: Column(
            children: [
              // Smoothly expandable Search bar triggered from universal app bar
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: searchOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                        child: TextField(
                          controller: _searchCtrl,
                          autofocus: false,
                          decoration: InputDecoration(
                            hintText: 'Search description, category, item...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: _search.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _search = '');
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (v) => setState(() => _search = v.trim()),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              // Smoothly expandable Filter drawer triggered from universal app bar
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: filterOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                        child: CompactPanel(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: const Text('All'),
                                      selected: _typeFilter == null,
                                      onSelected: (_) =>
                                          setState(() => _typeFilter = null),
                                    ),
                                    const SizedBox(width: 5),
                                    for (final type in TransactionType.values)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 5,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(type.label),
                                          selected: _typeFilter == type,
                                          onSelected: (_) => setState(
                                            () => _typeFilter = type,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  FilterChip(
                                    label: const Text(
                                      'All months',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected: _allMonths,
                                    onSelected: (v) => setState(() {
                                      _allMonths = v;
                                      if (v) _dateRange = null;
                                    }),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.tune_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      scope.label,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    onPressed: () =>
                                        _openScopeSheet(context, snap),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.filter_list,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'More filters',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    onPressed: () =>
                                        _openFilterSheet(context, snap),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.download_outlined,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Export CSV',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    onPressed: filtered.isEmpty
                                        ? null
                                        : () => _exportCsv(
                                            filtered,
                                            accById,
                                            catById,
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

              // Month switcher + Monthly Income / Expense / Live Current Balance
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: Column(
                  children: [
                    CompactPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous month',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _shiftMonth(-1),
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              size: 20,
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  setState(() => _allMonths = !_allMonths),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text(
                                  monthLabel,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Next month',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _shiftMonth(1),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: SummaryMetricTile(
                            label: _allMonths
                                ? 'Income ($reporting)'
                                : 'Month Income',
                            value: periodCashFlow.income.format(),
                            valueColor: tokens.income,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: _allMonths
                                ? 'Expense ($reporting)'
                                : 'Month Expense',
                            value: periodCashFlow.expense.format(),
                            valueColor: tokens.expense,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Current Balance',
                            value: currentBalance.format(),
                            valueColor: currentBalance.isNegative
                                ? tokens.expense
                                : tokens.primary,
                            subValue: 'Live now',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                child: filtered.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(10),
                        children: [
                          CompactEmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: _allMonths
                                ? 'No transactions match'
                                : 'No records in $monthLabel',
                            message: scopedTx.isEmpty
                                ? 'Tap the central + button to record your first income, expense or transfer.'
                                : 'Switch months above, tap "All months" in Filter, or clear filters.',
                            actionLabel: scopedTx.isEmpty
                                ? 'Add Expense'
                                : 'Show All Months',
                            onAction: scopedTx.isEmpty
                                ? () => context.push(
                                    '/forms/transaction?type=expense',
                                  )
                                : () => setState(() {
                                    _allMonths = true;
                                    _search = '';
                                    _searchCtrl.clear();
                                    _typeFilter = null;
                                    _accountFilter = null;
                                    _categoryFilter = null;
                                    _dateRange = null;
                                  }),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(10, 2, 10, 18),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 1),
                        itemBuilder: (ctx, i) {
                          final tx = filtered[i];
                          final acct = tx.type == TransactionType.transfer
                              ? '${accById[tx.sourceAccountId] ?? '?'} → ${accById[tx.destinationAccountId] ?? '?'}'
                              : (accById[tx.sourceAccountId ??
                                        tx.destinationAccountId] ??
                                    'Account');
                          return CompactPanel(
                            padding: EdgeInsets.zero,
                            child: TransactionListRow(
                              tx: tx,
                              accountLabel: acct,
                              categoryLabel: catById[tx.categoryId],
                              onTap: () =>
                                  context.push('/transactions/${tx.id}'),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openScopeSheet(BuildContext context, dynamic snap) async {
    final current = ref.read(appScopeProvider);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Viewing Scope',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ListTile(
                dense: true,
                leading: const Icon(Icons.public, size: 20),
                title: const Text('All records'),
                trailing: current.type == ScopeType.all
                    ? const Icon(Icons.check, size: 18)
                    : null,
                onTap: () {
                  ref.read(appScopeProvider.notifier).setScope(AppScope.all);
                  Navigator.pop(ctx);
                },
              ),
              for (final p in snap.people as List<PersonEntity>)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 12,
                    child: Text(
                      p.initials,
                      style: const TextStyle(fontSize: 9),
                    ),
                  ),
                  title: Text(p.name),
                  trailing:
                      current.type == ScopeType.person && current.id == p.id
                      ? const Icon(Icons.check, size: 18)
                      : null,
                  onTap: () {
                    ref
                        .read(appScopeProvider.notifier)
                        .setScope(
                          AppScope(
                            type: ScopeType.person,
                            id: p.id,
                            label: p.name,
                          ),
                        );
                    Navigator.pop(ctx);
                  },
                ),
              for (final h in snap.households as List<HouseholdEntity>)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.home_work_outlined, size: 20),
                  title: Text(h.name),
                  trailing:
                      current.type == ScopeType.household && current.id == h.id
                      ? const Icon(Icons.check, size: 18)
                      : null,
                  onTap: () {
                    ref
                        .read(appScopeProvider.notifier)
                        .setScope(
                          AppScope(
                            type: ScopeType.household,
                            id: h.id,
                            label: h.name,
                          ),
                        );
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openFilterSheet(BuildContext context, dynamic snap) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filter Transactions',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: _accountFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Account'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All accounts'),
                      ),
                      for (final a in snap.accounts as List<AccountEntity>)
                        DropdownMenuItem(
                          value: a.id,
                          child: Text('${a.name} (${a.currencyCode})'),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _accountFilter = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: _categoryFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All categories'),
                      ),
                      for (final c in snap.categories as List<CategoryEntity>)
                        DropdownMenuItem(
                          value: c.id,
                          child: Text('${c.name} (${c.kind.label})'),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _categoryFilter = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDateRangePicker(
                              context: ctx,
                              firstDate: DateTime(2015),
                              lastDate: DateTime(2035),
                              initialDateRange: _dateRange,
                            );
                            if (picked != null) {
                              setState(() {
                                _dateRange = picked;
                                _allMonths = false;
                              });
                              setModalState(() {});
                            }
                          },
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            _dateRange == null ? 'Date range' : 'Change dates',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() => _newestFirst = !_newestFirst);
                          setModalState(() {});
                        },
                        icon: const Icon(Icons.sort, size: 16),
                        label: Text(_newestFirst ? 'Newest' : 'Oldest'),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _includeReversed,
                    title: const Text(
                      'Show reversed entries',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    onChanged: (v) {
                      setState(() => _includeReversed = v);
                      setModalState(() {});
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _typeFilter = null;
                            _accountFilter = null;
                            _categoryFilter = null;
                            _dateRange = null;
                            _allMonths = false;
                            _includeReversed = false;
                            _newestFirst = true;
                          });
                          Navigator.pop(ctx);
                        },
                        child: const Text('Reset'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv(
    List<TransactionEntity> rows,
    Map<String, String> accById,
    Map<String, String> catById,
  ) async {
    String esc(String s) => '"${s.replaceAll('"', '""')}"';
    final buf = StringBuffer()
      ..writeln(
        'Date,Type,Amount,Currency,Description,Category,Source Account,Destination Account,Reversed,Settlement',
      );
    for (final tx in rows) {
      buf.writeln(
        [
          tx.occurredAt.toIso8601String(),
          tx.type.dbValue,
          tx.amount.toPlainString(),
          tx.amount.currencyCode,
          esc(tx.description),
          esc(catById[tx.categoryId] ?? ''),
          esc(accById[tx.sourceAccountId] ?? ''),
          esc(accById[tx.destinationAccountId] ?? ''),
          tx.isReversed ? 'yes' : 'no',
          tx.linkedSettlementId != null ? 'yes' : 'no',
        ].join(','),
      );
    }
    await SharePlus.instance.share(
      ShareParams(
        text: buf.toString(),
        subject: 'Smart Money Transactions Export (${rows.length} records)',
      ),
    );
  }
}
