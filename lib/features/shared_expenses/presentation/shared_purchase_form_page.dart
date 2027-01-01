import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/finance/scaled_decimal.dart';

class SharedPurchaseFormPage extends ConsumerStatefulWidget {
  const SharedPurchaseFormPage({super.key, this.initialPeriodId});
  final String? initialPeriodId;

  @override
  ConsumerState<SharedPurchaseFormPage> createState() =>
      _SharedPurchaseFormPageState();
}

class _SharedPurchaseFormPageState
    extends ConsumerState<SharedPurchaseFormPage> {
  String? _periodId;
  String? _payerPersonId;
  String? _paymentAccountId;
  String? _householdId;
  DateTime _date = DateTime.now();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final List<_SharedItemRow> _items = [_SharedItemRow()];
  bool _saving = false;
  String? _error;
  late final String _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _periodId = widget.initialPeriodId;
    _idempotencyKey = const Uuid().v4();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _notesCtrl.dispose();
    for (final it in _items) {
      it.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Add Shared Purchase'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final openPeriods = snap.periods
                .where((p) => p.status == SharedPeriodStatus.open)
                .toList();
            final activePeople = snap.people.where((p) => p.isActive).toList();
            final activeAccounts = snap.accounts
                .where(
                  (a) =>
                      a.status == AccountStatus.active && !a.type.isLiability ||
                      a.type == AccountType.creditCard,
                )
                .toList();

            if (activePeople.isEmpty ||
                activeAccounts.isEmpty ||
                openPeriods.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: CompactEmptyState(
                    icon: Icons.diversity_3_outlined,
                    title: 'Setup needed before splitting',
                    message: [
                      if (activePeople.isEmpty)
                        '• Add at least 1 saved person in People',
                      if (activeAccounts.isEmpty)
                        '• Create a payment account in Accounts',
                      if (openPeriods.isEmpty)
                        '• Create an open Shared Expense Period in Accounts',
                    ].join('\n'),
                    actionLabel: activePeople.isEmpty
                        ? 'Add People'
                        : 'Go to Accounts',
                    onAction: () => context.push(
                      activePeople.isEmpty ? '/people' : '/accounts',
                    ),
                  ),
                ),
              );
            }

            _periodId ??= openPeriods.first.id;
            final period = openPeriods.firstWhere(
              (p) => p.id == _periodId,
              orElse: () => openPeriods.first,
            );
            final matchingAccounts = activeAccounts
                .where((a) => a.currencyCode == period.currencyCode)
                .toList();
            final currency = period.currencyCode;
            _payerPersonId ??=
                activePeople.where((p) => p.isSelf).firstOrNull?.id ??
                activePeople.first.id;
            if (_paymentAccountId == null ||
                !matchingAccounts.any((a) => a.id == _paymentAccountId)) {
              _paymentAccountId = matchingAccounts.isNotEmpty
                  ? matchingAccounts.first.id
                  : null;
            }
            final personById = {for (final p in snap.people) p.id: p};

            // Live allocation preview computed strictly by FinancialEngine!
            final previewByPerson = <String, BigInt>{};
            final roundingByPerson = <String, BigInt>{};
            var previewTotal = Money.zero(currency);
            final previewWarnings = <String>[];

            for (final row in _items) {
              final qty =
                  ScaledDecimal.tryParse(row.qtyCtrl.text) ?? ScaledDecimal.one;
              final unitPrice = Money.tryParse(row.priceCtrl.text, currency);
              if (unitPrice == null ||
                  !unitPrice.isPositive ||
                  !qty.isPositive) {
                continue;
              }
              final total = unitPrice.multiplyByDecimal(qty);
              previewTotal += total;
              if (row.participantIds.isEmpty) {
                previewWarnings.add(
                  'Select people for "${row.nameCtrl.text.isEmpty ? 'item' : row.nameCtrl.text}"',
                );
                continue;
              }
              try {
                final drafts = row.participantIds.map((pid) {
                  final customVal = Money.tryParse(
                    row.customCtrls[pid]?.text,
                    currency,
                  );
                  final qVal = ScaledDecimal.tryParse(
                    row.partQtyCtrls[pid]?.text,
                  );
                  return SharedItemParticipantDraft(
                    personId: pid,
                    customAmount: customVal,
                    quantity: qVal,
                  );
                }).toList();
                final allocs = FinancialEngine.allocateSharedItem(
                  itemTotal: total,
                  method: row.method,
                  participants: drafts,
                );
                for (final a in allocs) {
                  previewByPerson[a.personId] =
                      (previewByPerson[a.personId] ?? BigInt.zero) +
                      a.allocated.minorUnits;
                  roundingByPerson[a.personId] =
                      (roundingByPerson[a.personId] ?? BigInt.zero) +
                      a.roundingAdjustmentMinor;
                }
              } on ArgumentError catch (e) {
                previewWarnings.add(
                  '${row.nameCtrl.text.isEmpty ? 'Item' : row.nameCtrl.text}: ${e.message}',
                );
              }
            }

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: period.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Shared Expense Period *',
                        ),
                        items: openPeriods
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text('${p.name} (${p.currencyCode})'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _periodId = v),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _payerPersonId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Paid by *',
                              ),
                              items: activePeople
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _payerPersonId = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null) {
                                  setState(() => _date = picked);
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
                      if (matchingAccounts.isEmpty)
                        CompactErrorState(
                          message:
                              'No active account in $currency. Create a $currency account first.',
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _paymentAccountId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Payment account ($currency) *',
                          ),
                          items: matchingAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text('${a.name} (${a.type.label})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _paymentAccountId = v),
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _descCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Purchase title / store (e.g. Weekly groceries) *',
                        ),
                      ),
                      if (snap.households.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _householdId,
                          decoration: const InputDecoration(
                            labelText: 'Household (optional)',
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
                          onChanged: (v) => setState(() => _householdId = v),
                        ),
                      ],
                    ],
                  ),
                ),

                CompactSectionHeader(
                  title: 'Items & Per-Item Sharing (${_items.length})',
                  subtitle: 'Different items can be shared by different people',
                  trailing: TextButton.icon(
                    onPressed: () =>
                        setState(() => _items.add(_SharedItemRow())),
                    icon: const Icon(Icons.add, size: 15),
                    label: const Text('Add item'),
                  ),
                ),

                for (var i = 0; i < _items.length; i++)
                  _buildItemCard(i, _items[i], activePeople, currency, tokens),

                CompactSectionHeader(
                  title: 'Live Allocation Preview',
                  subtitle:
                      '1 payer outflow (${previewTotal.format()}); shares tracked as receivables',
                ),
                CompactPanel(
                  useSelectedGradient: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Batch total',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.textSecondary,
                            ),
                          ),
                          Text(
                            previewTotal.format(),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: tokens.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (previewByPerson.isNotEmpty) const Divider(height: 12),
                      for (final e in previewByPerson.entries) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${personById[e.key]?.name ?? 'Person'}${e.key == _payerPersonId ? ' (payer)' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if ((roundingByPerson[e.key] ?? BigInt.zero) !=
                                  BigInt.zero)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    '(${(roundingByPerson[e.key] ?? BigInt.zero) > BigInt.zero ? '+' : ''}${roundingByPerson[e.key]} minor)',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: tokens.warning,
                                    ),
                                  ),
                                ),
                              Text(
                                Money.fromMinor(e.value, currency).format(),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      for (final w in previewWarnings)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '• $w',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.warning,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Batch notes (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _saving || matchingAccounts.isEmpty
                      ? null
                      : () => _saveBatch(period.id, currency),
                  icon: Icon(
                    _saving ? Icons.hourglass_top : Icons.check_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _saving ? 'Saving batch...' : 'Save Shared Purchase Batch',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildItemCard(
    int idx,
    _SharedItemRow row,
    List<PersonEntity> people,
    String currency,
    SmartMoneyTokens tokens,
  ) {
    final qty = ScaledDecimal.tryParse(row.qtyCtrl.text) ?? ScaledDecimal.zero;
    final price = Money.tryParse(row.priceCtrl.text, currency);
    final lineTotal = (price != null && qty.isPositive)
        ? price.multiplyByDecimal(qty)
        : Money.zero(currency);

    return CompactPanel(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: row.nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Item ${idx + 1} name *',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                lineTotal.format(),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                ),
              ),
              if (_items.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => setState(() {
                    row.dispose();
                    _items.removeAt(idx);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: row.qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Qty'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: row.priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Unit price ($currency)',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<AllocationMethod>(
                  initialValue: row.method,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Split method'),
                  items: AllocationMethod.values
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(
                            m.label,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setState(() => row.method = v ?? row.method),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text(
                'Shared by:',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(() {
                  row.participantIds
                    ..clear()
                    ..addAll(people.map((p) => p.id));
                  row.ensureControllers(people);
                }),
                child: const Text('All', style: TextStyle(fontSize: 10.5)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(() => row.participantIds.clear()),
                child: const Text('Clear', style: TextStyle(fontSize: 10.5)),
              ),
            ],
          ),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final p in people)
                FilterChip(
                  label: Text(p.name, style: const TextStyle(fontSize: 11)),
                  selected: row.participantIds.contains(p.id),
                  onSelected: (sel) => setState(() {
                    if (sel) {
                      row.participantIds.add(p.id);
                      row.ensureControllers([p]);
                    } else {
                      row.participantIds.remove(p.id);
                    }
                  }),
                ),
            ],
          ),
          if (row.participantIds.isNotEmpty &&
              (row.method == AllocationMethod.custom ||
                  row.method == AllocationMethod.quantity)) ...[
            const SizedBox(height: 6),
            for (final pid in row.participantIds) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        people.firstWhere((p) => p.id == pid).name,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: row.method == AllocationMethod.custom
                            ? row.customCtrls.putIfAbsent(
                                pid,
                                () => TextEditingController(),
                              )
                            : row.partQtyCtrls.putIfAbsent(
                                pid,
                                () => TextEditingController(text: '1'),
                              ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: row.method == AllocationMethod.custom
                              ? 'Amount ($currency)'
                              : 'Units',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _saveBatch(String periodId, String currency) async {
    if (_payerPersonId == null || _paymentAccountId == null) {
      setState(() => _error = 'Choose payer and payment account.');
      return;
    }
    final drafts = <SharedItemDraft>[];
    for (final row in _items) {
      final name = row.nameCtrl.text.trim();
      final qty = ScaledDecimal.tryParse(row.qtyCtrl.text);
      final unit = Money.tryParse(row.priceCtrl.text, currency);
      if (name.isEmpty ||
          qty == null ||
          !qty.isPositive ||
          unit == null ||
          !unit.isPositive) {
        setState(
          () => _error =
              'Enter valid name, quantity, and unit price for every item.',
        );
        return;
      }
      if (row.participantIds.isEmpty) {
        setState(() => _error = 'Select at least one person sharing "$name".');
        return;
      }
      final parts = row.participantIds.map((pid) {
        return SharedItemParticipantDraft(
          personId: pid,
          customAmount: row.method == AllocationMethod.custom
              ? Money.tryParse(row.customCtrls[pid]?.text, currency)
              : null,
          quantity: row.method == AllocationMethod.quantity
              ? ScaledDecimal.tryParse(row.partQtyCtrls[pid]?.text)
              : null,
        );
      }).toList();
      drafts.add(
        SharedItemDraft(
          name: name,
          quantity: qty,
          unitPrice: unit,
          total: unit.multiplyByDecimal(qty),
          allocationMethod: row.method,
          participants: parts,
        ),
      );
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .createSharedPurchaseBatch(
          periodId: periodId,
          payerPersonId: _payerPersonId!,
          paymentAccountId: _paymentAccountId!,
          currencyCode: currency,
          occurredAt: _date,
          description: _descCtrl.text,
          householdId: _householdId,
          notes: _notesCtrl.text,
          idempotencyKey: _idempotencyKey,
          items: drafts,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (batch) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Shared purchase batch saved atomically.'),
            ),
          );
          context.pushReplacement('/shared/batches/${batch.id}');
        }
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}

class _SharedItemRow {
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController();
  AllocationMethod method = AllocationMethod.equal;
  final Set<String> participantIds = {};
  final Map<String, TextEditingController> customCtrls = {};
  final Map<String, TextEditingController> partQtyCtrls = {};

  void ensureControllers(List<PersonEntity> people) {
    for (final p in people) {
      customCtrls.putIfAbsent(p.id, () => TextEditingController());
      partQtyCtrls.putIfAbsent(p.id, () => TextEditingController(text: '1'));
    }
  }

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    for (final c in customCtrls.values) {
      c.dispose();
    }
    for (final c in partQtyCtrls.values) {
      c.dispose();
    }
  }
}
