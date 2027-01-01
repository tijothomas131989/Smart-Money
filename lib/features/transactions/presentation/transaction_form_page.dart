import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/finance/scaled_decimal.dart';

class TransactionFormPage extends ConsumerStatefulWidget {
  const TransactionFormPage({
    super.key,
    required this.initialType,
    this.includeItems = false,
    this.initialAccountId,
  });

  final TransactionType initialType;
  final bool includeItems;
  final String? initialAccountId;

  @override
  ConsumerState<TransactionFormPage> createState() =>
      _TransactionFormPageState();
}

class _TransactionFormPageState extends ConsumerState<TransactionFormPage> {
  late TransactionType _type;
  late bool _withItems;
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _sourceAccountId;
  String? _destAccountId;
  String? _categoryId;
  String? _personId;
  String? _householdId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _error;
  late final String _idempotencyKey;

  final List<_ItemDraftRow> _itemRows = [];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _withItems = widget.includeItems;
    _idempotencyKey = const Uuid().v4();
    if (_type == TransactionType.income) {
      _destAccountId = widget.initialAccountId;
    } else {
      _sourceAccountId = widget.initialAccountId;
    }
    if (_withItems) {
      _itemRows.add(_ItemDraftRow());
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    for (final r in _itemRows) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: _withItems
              ? 'Add Purchase / Items'
              : switch (_type) {
                  TransactionType.income => 'Add Income',
                  TransactionType.expense => 'Add Expense',
                  TransactionType.transfer => 'Transfer Between Accounts',
                },
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final activeAccounts = snap.accounts
                .where((a) => a.status == AccountStatus.active)
                .toList();
            if (activeAccounts.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: CompactEmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Create an account first',
                    message: 'Transactions need a real account so balances stay accurate.',
                    actionLabel: 'Go to Accounts',
                    onAction: () => context.go('/accounts'),
                  ),
                ),
              );
            }

            final cats = snap.categories
                .where(
                  (c) =>
                      !c.isArchived &&
                      ((_type == TransactionType.income &&
                              c.kind == CategoryKind.income) ||
                          (_type == TransactionType.expense &&
                              c.kind == CategoryKind.expense)),
                )
                .toList();

            final profile = ref.watch(userProfileProvider);
            final expectedCurrency = profile.effectiveCurrencyForDate(
              _date,
              fallbackCurrency: ref.read(reportingCurrencyProvider),
            );
            if (_type != TransactionType.income && _sourceAccountId == null) {
              _sourceAccountId = activeAccounts
                  .where((a) => a.currencyCode == expectedCurrency)
                  .firstOrNull
                  ?.id;
            }
            if (_type != TransactionType.expense && _destAccountId == null) {
              _destAccountId = activeAccounts
                  .where((a) => a.currencyCode == expectedCurrency)
                  .firstOrNull
                  ?.id;
            }

            final selectedAccount = activeAccounts
                .where(
                  (a) =>
                      a.id ==
                      (_type == TransactionType.income
                          ? _destAccountId
                          : _sourceAccountId),
                )
                .firstOrNull;
            final activeCurrency =
                selectedAccount?.currencyCode ?? expectedCurrency;

            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                CompactPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedButton<TransactionType>(
                        segments: const [
                          ButtonSegment(
                            value: TransactionType.expense,
                            label: Text('Expense'),
                          ),
                          ButtonSegment(
                            value: TransactionType.income,
                            label: Text('Income'),
                          ),
                          ButtonSegment(
                            value: TransactionType.transfer,
                            label: Text('Transfer'),
                          ),
                        ],
                        selected: {_type},
                        onSelectionChanged: (s) {
                          setState(() {
                            _type = s.first;
                            _categoryId = null;
                            _error = null;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      if (_type != TransactionType.income)
                        DropdownButtonFormField<String?>(
                          initialValue: _sourceAccountId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _type == TransactionType.transfer
                                ? 'From account *'
                                : 'Paid from account *',
                          ),
                          items: activeAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text('${a.name} (${a.currencyCode})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _sourceAccountId = v),
                        ),
                      if (_type == TransactionType.transfer)
                        const SizedBox(height: 8),
                      if (_type != TransactionType.expense)
                        DropdownButtonFormField<String?>(
                          initialValue: _destAccountId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _type == TransactionType.transfer
                                ? 'To account *'
                                : 'Received into account *',
                          ),
                          items: activeAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text('${a.name} (${a.currencyCode})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _destAccountId = v),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Amount ($activeCurrency) *',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(activeCurrency)} ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate: DateTime(2015),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null) {
                                  final newCurrency = profile
                                      .effectiveCurrencyForDate(
                                        picked,
                                        fallbackCurrency: ref.read(
                                          reportingCurrencyProvider,
                                        ),
                                      );
                                  final matchingAcc = activeAccounts
                                      .where(
                                        (a) => a.currencyCode == newCurrency,
                                      )
                                      .firstOrNull;
                                  setState(() {
                                    _date = picked;
                                    if (matchingAcc != null) {
                                      if (_type == TransactionType.income) {
                                        _destAccountId = matchingAcc.id;
                                      } else if (_type ==
                                          TransactionType.expense) {
                                        _sourceAccountId = matchingAcc.id;
                                      }
                                    }
                                  });
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 14),
                              label: Text(
                                DateFormat('dd MMM yy').format(_date),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _descCtrl,
                        decoration: InputDecoration(
                          labelText: _type == TransactionType.transfer
                              ? 'Description (e.g. Move to savings) *'
                              : 'Description *',
                        ),
                      ),
                      if (_type != TransactionType.transfer) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _categoryId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Uncategorized'),
                            ),
                            for (final c in cats)
                              DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ),
                          ],
                          onChanged: (v) => setState(() => _categoryId = v),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (snap.people.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue: _personId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Person',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text('Unspecified'),
                                  ),
                                  for (final p in snap.people.where(
                                    (x) => x.isActive,
                                  ))
                                    DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.name),
                                    ),
                                ],
                                onChanged: (v) => setState(() => _personId = v),
                              ),
                            ),
                          if (snap.people.isNotEmpty &&
                              snap.households.isNotEmpty)
                            const SizedBox(width: 8),
                          if (snap.households.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue: _householdId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Household',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text('None'),
                                  ),
                                  for (final h in snap.households)
                                    DropdownMenuItem(
                                      value: h.id,
                                      child: Text(h.name),
                                    ),
                                ],
                                onChanged: (v) =>
                                    setState(() => _householdId = v),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                      if (_type == TransactionType.expense) ...[
                        const SizedBox(height: 8),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _withItems,
                          title: const Text(
                            'Include itemised receipt lines',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Linked to this single expense (never double-counted)',
                            style: TextStyle(fontSize: 10.5),
                          ),
                          onChanged: (v) => setState(() {
                            _withItems = v;
                            if (v && _itemRows.isEmpty) {
                              _itemRows.add(_ItemDraftRow());
                            }
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_type == TransactionType.expense && _withItems) ...[
                  CompactSectionHeader(
                    title: 'Purchase Items (${_itemRows.length})',
                    trailing: TextButton.icon(
                      onPressed: () =>
                          setState(() => _itemRows.add(_ItemDraftRow())),
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('Add item'),
                    ),
                  ),
                  for (var i = 0; i < _itemRows.length; i++) ...[
                    CompactPanel(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _itemRows[i].nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Item name *',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                onPressed: _itemRows.length == 1
                                    ? null
                                    : () => setState(() {
                                        _itemRows[i].dispose();
                                        _itemRows.removeAt(i);
                                      }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _itemRows[i].qtyCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Qty',
                                  ),
                                  onChanged: (_) =>
                                      _recalcTotalFromItems(activeCurrency),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _itemRows[i].unitCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Unit',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _itemRows[i].priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'Unit Price ($activeCurrency)',
                                  ),
                                  onChanged: (_) =>
                                      _recalcTotalFromItems(activeCurrency),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _submit(activeCurrency),
                  icon: Icon(
                    _saving ? Icons.hourglass_top : Icons.check_rounded,
                    size: 18,
                  ),
                  label: Text(_saving ? 'Saving...' : 'Save Record'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _recalcTotalFromItems(String currency) {
    var total = Money.zero(currency);
    for (final r in _itemRows) {
      final qty = ScaledDecimal.tryParse(r.qtyCtrl.text) ?? ScaledDecimal.zero;
      final unit = Money.tryParse(r.priceCtrl.text, currency);
      if (unit != null && qty.isPositive) {
        total += unit.multiplyByDecimal(qty);
      }
    }
    if (total.isPositive) {
      _amountCtrl.text = total.toPlainString();
    }
  }

  Future<void> _submit(String currency) async {
    final amount = Money.tryParse(_amountCtrl.text, currency);
    if (amount == null || !amount.isPositive) {
      setState(() => _error = 'Enter a valid amount greater than zero.');
      return;
    }
    final purchaseDrafts = <PurchaseItemDraft>[];
    if (_type == TransactionType.expense && _withItems) {
      for (final r in _itemRows) {
        final name = r.nameCtrl.text.trim();
        final qty = ScaledDecimal.tryParse(r.qtyCtrl.text);
        final price = Money.tryParse(r.priceCtrl.text, currency);
        if (name.isEmpty ||
            qty == null ||
            !qty.isPositive ||
            price == null ||
            !price.isPositive) {
          setState(
            () => _error =
                'Complete name, quantity, and unit price for all items.',
          );
          return;
        }
        purchaseDrafts.add(
          PurchaseItemDraft(
            name: name,
            quantity: qty,
            unit: r.unitCtrl.text.trim().isEmpty
                ? 'pcs'
                : r.unitCtrl.text.trim(),
            unitPrice: price,
            total: price.multiplyByDecimal(qty),
          ),
        );
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .createTransaction(
          type: _type,
          amount: amount,
          occurredAt: _date,
          categoryId: _type == TransactionType.transfer ? null : _categoryId,
          sourceAccountId: _type == TransactionType.income
              ? null
              : _sourceAccountId,
          destinationAccountId: _type == TransactionType.expense
              ? null
              : _destAccountId,
          personId: _personId,
          householdId: _householdId,
          description: _descCtrl.text,
          notes: _notesCtrl.text,
          idempotencyKey: _idempotencyKey,
          purchaseItems: purchaseDrafts,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Saved to ledger.')));
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/transactions');
          }
        }
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}

class _ItemDraftRow {
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitCtrl = TextEditingController(text: 'pcs');
  final priceCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();
  }
}
