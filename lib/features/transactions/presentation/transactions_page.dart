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

enum _PeriodMode { month, year, custom, all }

enum _SortMode { newest, oldest, highest, lowest }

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
  _PeriodMode _periodMode = _PeriodMode.month;
  _SortMode _sortMode = _SortMode.newest;
  late int _selectedYear;
  late DateTime _selectedMonth;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _shiftPeriod(int delta) {
    setState(() {
      if (_periodMode == _PeriodMode.year) {
        _selectedYear += delta;
      } else {
        _periodMode = _PeriodMode.month;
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
        final allScopedTx = ref.watch(filteredTransactionsProvider);
        final foreignTxCount = allScopedTx
            .where((t) => !t.isReversed && t.amount.currencyCode != reporting)
            .length;
        final scopedTx = allScopedTx
            .where((t) => t.amount.currencyCode == reporting)
            .toList();
        final accountBalances = ref.watch(accountBalancesProvider);
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

        // Live Current Balance across active cash/bank/wallet accounts in reporting currency ONLY
        // (origin/foreign-currency accounts are managed separately inside Accounts → Account Details)
        var currentBalMinor = BigInt.zero;
        for (final ab in accountBalances) {
          if (ab.account.status != AccountStatus.active) continue;
          if (!ab.account.type.isCashEquivalent) continue;
          if (ab.currentBalance.currencyCode == reporting) {
            currentBalMinor += ab.currentBalance.minorUnits;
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
              switch (_periodMode) {
                case _PeriodMode.month:
                  if (localDt.year != _selectedMonth.year ||
                      localDt.month != _selectedMonth.month) {
                    return false;
                  }
                  break;
                case _PeriodMode.year:
                  if (localDt.year != _selectedYear) return false;
                  break;
                case _PeriodMode.custom:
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
                  }
                  break;
                case _PeriodMode.all:
                  break;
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
            }).toList()..sort((a, b) {
              return switch (_sortMode) {
                _SortMode.newest => b.occurredAt.compareTo(a.occurredAt),
                _SortMode.oldest => a.occurredAt.compareTo(b.occurredAt),
                _SortMode.highest => b.amount.minorUnits.compareTo(
                  a.amount.minorUnits,
                ),
                _SortMode.lowest => a.amount.minorUnits.compareTo(
                  b.amount.minorUnits,
                ),
              };
            });

        final periodCashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: filtered,
        );

        final periodLabel = switch (_periodMode) {
          _PeriodMode.month => DateFormat('MMMM yyyy').format(_selectedMonth),
          _PeriodMode.year => 'Year $_selectedYear',
          _PeriodMode.custom =>
            _dateRange != null
                ? '${DateFormat('dd MMM yy').format(_dateRange!.start)} – ${DateFormat('dd MMM yy').format(_dateRange!.end)}'
                : 'Custom Range',
          _PeriodMode.all => 'All Months',
        };

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: Column(
            children: [
              // Smoothly expandable Search bar
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: searchOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                        child: TextField(
                          controller: _searchCtrl,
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

              // Smoothly expandable Filter drawer (Year / Month / Custom / All + Sort)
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
                              const Text(
                                'Period',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  ChoiceChip(
                                    label: const Text(
                                      'Month',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected: _periodMode == _PeriodMode.month,
                                    onSelected: (_) => setState(
                                      () => _periodMode = _PeriodMode.month,
                                    ),
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'Year',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected: _periodMode == _PeriodMode.year,
                                    onSelected: (_) => setState(
                                      () => _periodMode = _PeriodMode.year,
                                    ),
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'Custom',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected: _periodMode == _PeriodMode.custom,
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
                                          _periodMode = _PeriodMode.custom;
                                        });
                                      }
                                    },
                                  ),
                                  ChoiceChip(
                                    label: const Text(
                                      'All Time',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    selected: _periodMode == _PeriodMode.all,
                                    onSelected: (_) => setState(
                                      () => _periodMode = _PeriodMode.all,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'Type & Sort',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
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
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  for (final sm in const [
                                    (_SortMode.newest, 'Newest'),
                                    (_SortMode.oldest, 'Oldest'),
                                    (_SortMode.highest, 'Highest'),
                                    (_SortMode.lowest, 'Lowest'),
                                  ])
                                    ChoiceChip(
                                      label: Text(
                                        sm.$2,
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                      selected: _sortMode == sm.$1,
                                      onSelected: (_) =>
                                          setState(() => _sortMode = sm.$1),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.person_outline,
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

              // Period switcher + 3 EQUAL height/width KPI cards (NO "Live now" text!)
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
                            tooltip: 'Previous period',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                _periodMode == _PeriodMode.all ||
                                    _periodMode == _PeriodMode.custom
                                ? null
                                : () => _shiftPeriod(-1),
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              size: 20,
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => setState(() {
                                _periodMode = _periodMode == _PeriodMode.month
                                    ? _PeriodMode.year
                                    : (_periodMode == _PeriodMode.year
                                          ? _PeriodMode.all
                                          : _PeriodMode.month);
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text(
                                  periodLabel,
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
                            tooltip: 'Next period',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                _periodMode == _PeriodMode.all ||
                                    _periodMode == _PeriodMode.custom
                                ? null
                                : () => _shiftPeriod(1),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _EqualKpiTile(
                              label: 'Income ($reporting)',
                              value: periodCashFlow.income.format(),
                              valueColor: tokens.income,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: _EqualKpiTile(
                              label: 'Expense ($reporting)',
                              value: periodCashFlow.expense.format(),
                              valueColor: tokens.expense,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: _EqualKpiTile(
                              label: 'Current Balance',
                              value: currentBalance.format(),
                              valueColor: currentBalance.isNegative
                                  ? tokens.expense
                                  : tokens.primary,
                            ),
                          ),
                        ],
                      ),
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
                            title: 'No records in $periodLabel',
                            message: scopedTx.isEmpty
                                ? 'Tap the central + button to record your first income, expense or transfer.'
                                : 'Switch months/years above, tap "All Time" in Filter, or clear filters.',
                            actionLabel: scopedTx.isEmpty
                                ? 'Add Expense'
                                : 'Show All Time',
                            onAction: scopedTx.isEmpty
                                ? () => context.push(
                                    '/forms/transaction?type=expense',
                                  )
                                : () => setState(() {
                                    _periodMode = _PeriodMode.all;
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
                        itemCount:
                            filtered.length + (foreignTxCount > 0 ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 1),
                        itemBuilder: (ctx, i) {
                          if (foreignTxCount > 0 && i == filtered.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => context.go('/accounts'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.transfer.withValues(
                                      alpha: tokens.isDark ? 0.16 : 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: tokens.transfer.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.public_rounded,
                                        size: 15,
                                        color: tokens.transfer,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '$foreignTxCount other-currency record(s) are managed separately inside Accounts.',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 16,
                                        color: tokens.transfer,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }
                          final tx = filtered[i];
                          final acct = tx.type == TransactionType.transfer
                              ? (tx.sourceAccountId != null &&
                                        tx.destinationAccountId != null
                                    ? '${accById[tx.sourceAccountId] ?? 'Account'} → ${accById[tx.destinationAccountId] ?? 'Account'}'
                                    : tx.sourceAccountId != null
                                    ? '${accById[tx.sourceAccountId] ?? 'Account'} → FX Transfer'
                                    : 'FX Transfer → ${accById[tx.destinationAccountId] ?? 'Account'}')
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
    final reporting = ref.read(reportingCurrencyProvider);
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
                    'More Filters',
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
                      for (final a
                          in (snap.accounts as List<AccountEntity>).where(
                            (a) => a.currencyCode == reporting,
                          ))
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
                            _periodMode = _PeriodMode.month;
                            _sortMode = _SortMode.newest;
                            _includeReversed = false;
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

class _EqualKpiTile extends StatelessWidget {
  const _EqualKpiTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
