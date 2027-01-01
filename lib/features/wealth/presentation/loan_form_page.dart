import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/scaled_decimal.dart';

class LoanFormPage extends ConsumerStatefulWidget {
  const LoanFormPage({super.key});

  @override
  ConsumerState<LoanFormPage> createState() => _LoanFormPageState();
}

class _LoanFormPageState extends ConsumerState<LoanFormPage> {
  final _nameCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _principalCtrl = TextEditingController();
  final _rateCtrl = TextEditingController(text: '9.5');
  final _termCtrl = TextEditingController(text: '36');
  final _notesCtrl = TextEditingController();
  LoanType _type = LoanType.personal;
  LoanInterestMethod _method = LoanInterestMethod.reducingBalance;
  PaymentFrequency _freq = PaymentFrequency.monthly;
  String? _currency;
  String? _personId;
  DateTime _startDate = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instCtrl.dispose();
    _principalCtrl.dispose();
    _rateCtrl.dispose();
    _termCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    _currency ??= ref.watch(reportingCurrencyProvider);

    final previewPrincipal = Money.tryParse(_principalCtrl.text, _currency!);
    final previewRate = ScaledDecimal.tryParse(_rateCtrl.text);
    final previewTerm = int.tryParse(_termCtrl.text);
    Money? previewEmi;
    if (previewPrincipal != null &&
        previewPrincipal.isPositive &&
        previewRate != null &&
        previewTerm != null &&
        previewTerm > 0) {
      previewEmi = FinancialEngine.calculateLoanEmi(
        principal: previewPrincipal,
        annualRateBps: (previewRate.toDisplayDouble() * 100).round(),
        termMonths: previewTerm,
        method: _method,
        frequency: _freq,
      );
    }

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Add Loan'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Loan name *',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<LoanType>(
                              initialValue: _type,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Loan type',
                              ),
                              items: LoanType.values
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(t.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _type = v ?? _type),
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
                              onChanged: (v) =>
                                  setState(() => _currency = v ?? _currency),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _instCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Lender / bank / institution',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _principalCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Principal ($_currency) *',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(_currency!)} ',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _rateCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Rate % p.a.',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<LoanInterestMethod>(
                              initialValue: _method,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Interest method',
                              ),
                              items: LoanInterestMethod.values
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _method = v ?? _method),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _termCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Term (months)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<PaymentFrequency>(
                              initialValue: _freq,
                              decoration: const InputDecoration(
                                labelText: 'Frequency',
                              ),
                              items: PaymentFrequency.values
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(f.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _freq = v ?? _freq),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final p = await showDatePicker(
                                  context: context,
                                  initialDate: _startDate,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2040),
                                );
                                if (p != null) setState(() => _startDate = p);
                              },
                              icon: const Icon(Icons.calendar_today, size: 14),
                              label: Text(
                                'Start ${DateFormat('dd MMM yy').format(_startDate)}',
                                style: const TextStyle(fontSize: 10.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (snap.people.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _personId,
                          decoration: const InputDecoration(
                            labelText: 'Borrower / Owner',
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
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
                if (previewEmi != null) ...[
                  const SizedBox(height: 8),
                  CompactPanel(
                    useSelectedGradient: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Estimated ${_freq.label} Installment',
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.textSecondary,
                          ),
                        ),
                        Text(
                          previewEmi.format(),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: tokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Save Loan'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final principal = Money.tryParse(_principalCtrl.text, _currency!);
    if (principal == null || !principal.isPositive) {
      setState(() => _error = 'Enter a valid principal amount.');
      return;
    }
    final rate = ScaledDecimal.tryParse(_rateCtrl.text) ?? ScaledDecimal.zero;
    final term = int.tryParse(_termCtrl.text) ?? 0;
    if (term <= 0) {
      setState(() => _error = 'Enter a valid term in months.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .saveLoan(
          name: _nameCtrl.text,
          loanType: _type,
          institution: _instCtrl.text,
          personId: _personId,
          currencyCode: _currency!,
          principal: principal,
          annualRateBps: (rate.toDisplayDouble() * 100).round(),
          method: _method,
          accrualFrequency: _freq,
          paymentFrequency: _freq,
          termMonths: term,
          startDate: _startDate,
          notes: _notesCtrl.text,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (loan) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) context.pushReplacement('/wealth/loans/${loan.id}');
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}
