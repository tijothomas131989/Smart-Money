import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';

class InvestmentFormPage extends ConsumerStatefulWidget {
  const InvestmentFormPage({super.key});

  @override
  ConsumerState<InvestmentFormPage> createState() => _InvestmentFormPageState();
}

class _InvestmentFormPageState extends ConsumerState<InvestmentFormPage> {
  final _nameCtrl = TextEditingController();
  final _investedCtrl = TextEditingController();
  final _valuationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  InvestmentGroup _group = InvestmentGroup.shareMarket;
  ValuationSource _source = ValuationSource.manual;
  String? _accountId;
  String? _personId;
  String? _currency;
  bool _recordFundingTx = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _investedCtrl.dispose();
    _valuationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final defaultCurr = ref.watch(reportingCurrencyProvider);
    _currency ??= defaultCurr;

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Add Investment'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final matchingAccounts = snap.accounts
                .where(
                  (a) =>
                      a.status == AccountStatus.active &&
                      a.currencyCode == _currency,
                )
                .toList();
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Investment name *',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<InvestmentGroup>(
                              initialValue: _group,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Grouping',
                              ),
                              items: InvestmentGroup.values
                                  .map(
                                    (g) => DropdownMenuItem(
                                      value: g,
                                      child: Text(g.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _group = v ?? _group),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _currency,
                              decoration: const InputDecoration(
                                labelText: 'Currency',
                              ),
                              items: snap.currencies
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.code,
                                      child: Text(c.code),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _currency = v ?? _currency;
                                _accountId = null;
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _investedCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Invested principal ($_currency) *',
                          prefixText:
                              '${CurrencyCatalog.symbolOf(_currency!)} ',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _valuationCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Current valuation (optional)',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(_currency!)} ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<ValuationSource>(
                              initialValue: _source,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Source',
                              ),
                              items: ValuationSource.values
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        s.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _source = v ?? _source),
                            ),
                          ),
                        ],
                      ),
                      if (matchingAccounts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _accountId,
                          decoration: const InputDecoration(
                            labelText: 'Linked account (optional)',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('None'),
                            ),
                            for (final a in matchingAccounts)
                              DropdownMenuItem(
                                value: a.id,
                                child: Text('${a.name} (${a.currencyCode})'),
                              ),
                          ],
                          onChanged: (v) => setState(() => _accountId = v),
                        ),
                        if (_accountId != null)
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: _recordFundingTx,
                            title: const Text(
                              'Also deduct invested amount from account',
                              style: TextStyle(fontSize: 12),
                            ),
                            onChanged: (v) =>
                                setState(() => _recordFundingTx = v),
                          ),
                      ],
                      if (snap.people.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _personId,
                          decoration: const InputDecoration(
                            labelText: 'Owner (optional)',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Unspecified'),
                            ),
                            for (final p in snap.people)
                              DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              ),
                          ],
                          onChanged: (v) => setState(() => _personId = v),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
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
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Save Investment'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final code = _currency!;
    final invested = Money.tryParse(_investedCtrl.text, code);
    if (invested == null || invested.isNegative) {
      setState(() => _error = 'Enter a valid invested principal amount.');
      return;
    }
    final valuation = _valuationCtrl.text.trim().isEmpty
        ? null
        : Money.tryParse(_valuationCtrl.text, code);
    if (_valuationCtrl.text.trim().isNotEmpty && valuation == null) {
      setState(() => _error = 'Enter a valid current valuation amount.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .saveInvestment(
          name: _nameCtrl.text,
          groupType: _group,
          accountId: _accountId,
          personId: _personId,
          currencyCode: code,
          investedAmount: invested,
          initialValuation: valuation,
          initialValuationSource: _source,
          notes: _notesCtrl.text,
          recordFundingTransaction: _recordFundingTx,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (inv) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) context.pushReplacement('/wealth/investments/${inv.id}');
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}
