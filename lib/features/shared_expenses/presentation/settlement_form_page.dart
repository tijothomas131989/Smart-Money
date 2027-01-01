import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';

class SettlementFormPage extends ConsumerStatefulWidget {
  const SettlementFormPage({
    super.key,
    this.initialPeriodId,
    this.initialFromPersonId,
    this.initialToPersonId,
    this.initialAmount,
  });

  final String? initialPeriodId;
  final String? initialFromPersonId;
  final String? initialToPersonId;
  final String? initialAmount;

  @override
  ConsumerState<SettlementFormPage> createState() => _SettlementFormPageState();
}

class _SettlementFormPageState extends ConsumerState<SettlementFormPage> {
  String? _periodId;
  String? _fromPersonId;
  String? _toPersonId;
  String? _destAccountId;
  DateTime _date = DateTime.now();
  late final TextEditingController _amountCtrl;
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  String? _error;
  late final String _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _periodId = widget.initialPeriodId;
    _fromPersonId = widget.initialFromPersonId;
    _toPersonId = widget.initialToPersonId;
    _amountCtrl = TextEditingController(text: widget.initialAmount ?? '');
    _idempotencyKey = const Uuid().v4();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Record Settlement'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            if (snap.periods.isEmpty || snap.people.length < 2) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: CompactEmptyState(
                    icon: Icons.handshake_outlined,
                    title: 'Nothing to settle yet',
                    message: 'Add at least two people and a shared expense period first.',
                  ),
                ),
              );
            }
            _periodId ??= snap.periods.first.id;
            final period = snap.periods.firstWhere(
              (p) => p.id == _periodId,
              orElse: () => snap.periods.first,
            );
            final matchingAccounts = snap.accounts
                .where(
                  (a) =>
                      a.status == AccountStatus.active &&
                      a.currencyCode == period.currencyCode,
                )
                .toList();

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                const CompactPanel(
                  useSelectedGradient: true,
                  child: Text(
                    'A settlement clears an amount owed from a shared purchase. It is tracked separately and NEVER counted as new income.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                const SizedBox(height: 8),
                CompactPanel(
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: period.id,
                        decoration: const InputDecoration(
                          labelText: 'Shared period *',
                        ),
                        items: snap.periods
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text('${p.name} (${p.currencyCode})'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() {
                          _periodId = v;
                          _destAccountId = null;
                        }),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue: _fromPersonId,
                        decoration: const InputDecoration(
                          labelText: 'Who is paying back? *',
                        ),
                        items: snap.people
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _fromPersonId = v),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue: _toPersonId,
                        decoration: const InputDecoration(
                          labelText: 'Paid to (recipient)? *',
                        ),
                        items: snap.people
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _toPersonId = v),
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
                                labelText: 'Amount (${period.currencyCode}) *',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(period.currencyCode)} ',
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
                      DropdownButtonFormField<String?>(
                        initialValue: _destAccountId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Deposit into account (optional)',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Track balance only (no account link)'),
                          ),
                          for (final a in matchingAccounts)
                            DropdownMenuItem(
                              value: a.id,
                              child: Text('${a.name} (${a.currencyCode})'),
                            ),
                        ],
                        onChanged: (v) => setState(() => _destAccountId = v),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _submit(period.id, period.currencyCode),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saving ? 'Recording...' : 'Record Settlement'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _submit(String periodId, String currency) async {
    if (_fromPersonId == null || _toPersonId == null) {
      setState(() => _error = 'Select both payer and recipient.');
      return;
    }
    final amount = Money.tryParse(_amountCtrl.text, currency);
    if (amount == null || !amount.isPositive) {
      setState(() => _error = 'Enter a valid amount greater than zero.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .recordSettlement(
          periodId: periodId,
          fromPersonId: _fromPersonId!,
          toPersonId: _toPersonId!,
          amount: amount,
          destinationAccountId: _destAccountId,
          settledAt: _date,
          notes: _notesCtrl.text,
          idempotencyKey: _idempotencyKey,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Settlement recorded.')));
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/shared/periods/$periodId');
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
