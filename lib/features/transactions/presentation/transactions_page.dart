import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  String _search = '';
  TransactionType? _typeFilter;
  String? _accountFilter;
  String? _categoryFilter;
  bool _includeReversed = false;
  bool _newestFirst = true;
  DateTimeRange? _dateRange;

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);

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
        final accById = {for (final a in snap.accounts) a.id: a.name};
        final catById = {for (final c in snap.categories) c.id: c.name};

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
                if (t.occurredAt.toLocal().isBefore(start) ||
                    t.occurredAt.toLocal().isAfter(end)) {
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

        final cashFlow = FinancialEngine.calculateCashFlow(
          currencyCode: reporting,
          transactions: filtered,
        );

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'Search description, category, item...',
                              prefixIcon: Icon(Icons.search, size: 18),
                            ),
                            onChanged: (v) =>
                                setState(() => _search = v.trim()),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.outlined(
                          tooltip: 'Filter',
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          onPressed: () => _openFilterSheet(context, snap),
                        ),
                        IconButton.outlined(
                          tooltip: 'Export CSV',
                          icon: const Icon(Icons.download_outlined, size: 18),
                          onPressed: filtered.isEmpty
                              ? null
                              : () => _exportCsv(filtered, accById, catById),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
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
                          for (final type in TransactionType.values) ...[
                            ChoiceChip(
                              label: Text(type.label),
                              selected: _typeFilter == type,
                              onSelected: (_) =>
                                  setState(() => _typeFilter = type),
                            ),
                            const SizedBox(width: 5),
                          ],
                          if (_dateRange != null)
                            InputChip(
                              label: Text(
                                '${DateFormat('dd MMM').format(_dateRange!.start)}–${DateFormat('dd MMM').format(_dateRange!.end)}',
                              ),
                              onDeleted: () =>
                                  setState(() => _dateRange = null),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Income ($reporting)',
                            value: cashFlow.income.format(),
                            valueColor: tokens.income,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Expense ($reporting)',
                            value: cashFlow.expense.format(),
                            valueColor: tokens.expense,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Transfers',
                            value: cashFlow.transferVolume.format(),
                            valueColor: tokens.transfer,
                            subValue: 'Excluded from P&L',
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
                            title: 'No transactions match',
                            message: scopedTx.isEmpty
                                ? 'Tap the central + button to record your first income, expense or transfer.'
                                : 'Adjust your search or filter settings to see more records.',
                            actionLabel: scopedTx.isEmpty
                                ? 'Add Expense'
                                : 'Clear Filters',
                            onAction: scopedTx.isEmpty
                                ? () => context.push(
                                    '/forms/transaction?type=expense',
                                  )
                                : () => setState(() {
                                    _search = '';
                                    _typeFilter = null;
                                    _accountFilter = null;
                                    _categoryFilter = null;
                                    _dateRange = null;
                                  }),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 18),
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
                              setState(() => _dateRange = picked);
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
