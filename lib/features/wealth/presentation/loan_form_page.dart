import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/country_catalog.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/scaled_decimal.dart';

class LoanFormPage extends ConsumerStatefulWidget {
  const LoanFormPage({super.key});

  @override
  ConsumerState<LoanFormPage> createState() => _LoanFormPageState();
}

class _GoldItemDraft {
  final nameCtrl = TextEditingController();
  final gramsCtrl = TextEditingController();
  final notesCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    gramsCtrl.dispose();
    notesCtrl.dispose();
  }
}

class _LoanFormPageState extends ConsumerState<LoanFormPage> {
  final _nameCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _accNumCtrl = TextEditingController();
  final _principalCtrl = TextEditingController();
  final _rateCtrl = TextEditingController(text: '9.5');
  final _termCtrl = TextEditingController(text: '36');
  final _goldTotalGramsCtrl = TextEditingController();
  final _docDetailsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final List<_GoldItemDraft> _goldItems = [_GoldItemDraft()];

  LoanType _type = LoanType.personal;
  LoanInterestMethod _method = LoanInterestMethod.emi;
  InterestRateBasis _rateBasis = InterestRateBasis.annual;
  PaymentFrequency _compoundingFreq = PaymentFrequency.monthly;
  PaymentFrequency _paymentFreq = PaymentFrequency.monthly;
  String? _countryName;
  String? _currency;
  String? _personId;
  String? _householdId;
  DateTime _startDate = DateTime.now();
  DateTime? _manualEndDate;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instCtrl.dispose();
    _accNumCtrl.dispose();
    _principalCtrl.dispose();
    _rateCtrl.dispose();
    _termCtrl.dispose();
    _goldTotalGramsCtrl.dispose();
    _docDetailsCtrl.dispose();
    _notesCtrl.dispose();
    for (final g in _goldItems) {
      g.dispose();
    }
    super.dispose();
  }

  DateTime _computedEndDate(int termMonths) => DateTime(
    _startDate.year,
    _startDate.month + (termMonths > 0 ? termMonths : 0),
    _startDate.day,
  );

  void _syncGoldTotalFromItems() {
    var sum = 0.0;
    for (final g in _goldItems) {
      sum += double.tryParse(g.gramsCtrl.text.trim()) ?? 0.0;
    }
    if (sum > 0) {
      _goldTotalGramsCtrl.text = sum.toStringAsFixed(2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final profile = ref.watch(userProfileProvider);

    // Initialize country + currency cleanly from user profile / reporting currency
    if (_countryName == null) {
      final fallbackCountry = profile.currentResidenceCountry.trim().isNotEmpty
          ? profile.currentResidenceCountry.trim()
          : CountryCatalog.primaryForCurrency(
              ref.read(reportingCurrencyProvider),
            ).name;
      final info = CountryCatalog.byName(fallbackCountry);
      _countryName = info.name;
      _currency = info.currencyCode;
    }
    _currency ??= ref.watch(reportingCurrencyProvider);

    final termMonths = int.tryParse(_termCtrl.text.trim()) ?? 0;
    final endDate = _manualEndDate ?? _computedEndDate(termMonths);
    final statedRate =
        ScaledDecimal.tryParse(_rateCtrl.text.trim()) ?? ScaledDecimal.zero;
    final statedRateBps = (statedRate.toDisplayDouble() * 100).round();
    final annualRateBps = _rateBasis.toAnnualBps(statedRateBps);
    final principal = Money.tryParse(_principalCtrl.text.trim(), _currency!);

    final LoanCalculationBreakdown? breakdown =
        (principal != null && principal.isPositive && termMonths > 0)
        ? FinancialEngine.calculateLoanBreakdown(
            principal: principal,
            annualRateBps: annualRateBps,
            termMonths: termMonths,
            method: _method,
            compoundingFrequency: _compoundingFreq,
            paymentFrequency: _paymentFreq,
            startDate: _startDate,
          )
        : null;

    final isGold = _type == LoanType.gold;

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Add Loan'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
              children: [
                // 1. Loan Identity & Ownership
                const CompactSectionHeader(title: '1. Loan Identity & Lender'),
                CompactPanel(
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Loan name / purpose *',
                          hintText: 'e.g. SBI Gold Loan, Home Mortgage',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _instCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Loan providing company or bank name',
                          hintText: 'e.g. State Bank of India, Muthoot Finance',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<LoanType>(
                              initialValue: _type,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Loan type *',
                              ),
                              items: LoanType.values
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(
                                        t.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _type = v ?? _type),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _accNumCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Account number',
                                hintText: 'Loan A/C #',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue: _personId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Person (borrower)',
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('Unspecified'),
                                ),
                                for (final p in snap.people)
                                  DropdownMenuItem(
                                    value: p.id,
                                    child: Text(
                                      p.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _personId = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue: _householdId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Family / Household',
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('None (personal)'),
                                ),
                                for (final h in snap.households)
                                  DropdownMenuItem(
                                    value: h.id,
                                    child: Text(
                                      h.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _householdId = v),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 2. Country, Currency & Amount
                const CompactSectionHeader(
                  title: '2. Country, Currency & Principal',
                ),
                CompactPanel(
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue:
                            CountryCatalog.countries.any(
                              (c) => c.name == _countryName,
                            )
                            ? _countryName
                            : CountryCatalog.countries.first.name,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Country of loan borrowing *',
                          helperText:
                              'Automatically sets loan currency to $_currency',
                        ),
                        items: CountryCatalog.countries
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.name,
                                child: Text(
                                  '${c.flag} ${c.name} (${c.currencyCode} ${c.currencySymbol})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val == null) return;
                          final info = CountryCatalog.byName(val);
                          setState(() {
                            _countryName = info.name;
                            _currency = info.currencyCode;
                          });
                        },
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
                                labelText: 'Loan amount ($_currency) *',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(_currency!)} ',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _termCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Months to finish *',
                              ),
                              onChanged: (_) => setState(() {
                                // Auto-recalculate end date when months change
                                _manualEndDate = null;
                              }),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 3. Interest Method, Rate Basis, Computation & Payment Frequency
                const CompactSectionHeader(
                  title: '3. Method, Interest Rate & Frequencies',
                ),
                CompactPanel(
                  child: Column(
                    children: [
                      DropdownButtonFormField<LoanInterestMethod>(
                        initialValue: _method,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Loan method *',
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
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _rateCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText:
                                    'Interest rate % (${_rateBasis.label}) *',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<InterestRateBasis>(
                              initialValue: _rateBasis,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Interest rate basis *',
                              ),
                              items: InterestRateBasis.values
                                  .map(
                                    (b) => DropdownMenuItem(
                                      value: b,
                                      child: Text(b.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _rateBasis = v ?? _rateBasis;
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Equivalent nominal annual rate: ${(annualRateBps / 100).toStringAsFixed(2)}% p.a.',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<PaymentFrequency>(
                              initialValue: _compoundingFreq,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Interest computation basis *',
                              ),
                              items: PaymentFrequency.values
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(f.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(
                                () => _compoundingFreq = v ?? _compoundingFreq,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<PaymentFrequency>(
                              initialValue: _paymentFreq,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Payment frequency *',
                              ),
                              items: PaymentFrequency.values
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(f.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(
                                () => _paymentFreq = v ?? _paymentFreq,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final p = await showDatePicker(
                                  context: context,
                                  initialDate: _startDate,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2045),
                                );
                                if (p != null) {
                                  setState(() {
                                    _startDate = p;
                                    _manualEndDate = null;
                                  });
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 14),
                              label: Text(
                                'Start: ${DateFormat('dd MMM yy').format(_startDate)}',
                                style: const TextStyle(fontSize: 10.5),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final p = await showDatePicker(
                                  context: context,
                                  initialDate: endDate,
                                  firstDate: _startDate,
                                  lastDate: DateTime(2065),
                                );
                                if (p != null) {
                                  setState(() => _manualEndDate = p);
                                }
                              },
                              icon: const Icon(
                                Icons.event_available_outlined,
                                size: 14,
                              ),
                              label: Text(
                                'End: ${DateFormat('dd MMM yy').format(endDate)}',
                                style: const TextStyle(fontSize: 10.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 4. Collateral / Gold / Given Documents
                CompactSectionHeader(
                  title: isGold
                      ? '4. Pledged Gold Details'
                      : '4. Collateral & Given Documents',
                ),
                CompactPanel(
                  child: isGold
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _goldTotalGramsCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Total gold weight (grams)',
                                hintText: 'Auto-sums from items below',
                                suffixText: 'g',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Gold items (ring, chain, bangle...)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => setState(
                                    () => _goldItems.add(_GoldItemDraft()),
                                  ),
                                  icon: const Icon(Icons.add, size: 15),
                                  label: const Text('Add item'),
                                ),
                              ],
                            ),
                            for (var i = 0; i < _goldItems.length; i++) ...[
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: _goldItems[i].nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Item name',
                                        hintText: 'Ring / Chain / Bangle',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: TextField(
                                      controller: _goldItems[i].gramsCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Grams',
                                      ),
                                      onChanged: (_) =>
                                          setState(_syncGoldTotalFromItems),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                    ),
                                    onPressed: _goldItems.length == 1
                                        ? null
                                        : () => setState(() {
                                            _goldItems[i].dispose();
                                            _goldItems.removeAt(i);
                                            _syncGoldTotalFromItems();
                                          }),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                            ],
                          ],
                        )
                      : TextField(
                          controller: _docDetailsCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Given documents / collateral details',
                            hintText: 'e.g. Car RC book, Title deed, Signed cheques, Promissory note',
                          ),
                        ),
                ),

                // Optional Notes
                const SizedBox(height: 8),
                CompactPanel(
                  child: TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Additional notes (optional)',
                    ),
                  ),
                ),

                // 5. Live Transparent Calculation Summary
                if (breakdown != null) ...[
                  const CompactSectionHeader(
                    title: '5. Live Calculation Preview',
                  ),
                  CompactPanel(
                    useSelectedGradient: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _method == LoanInterestMethod.compoundInterest
                                    ? 'Maturity Amount'
                                    : _method == LoanInterestMethod.bullet ||
                                          _method ==
                                              LoanInterestMethod.simpleInterest
                                    ? 'Periodic Interest (${_paymentFreq.label})'
                                    : 'Estimated ${_paymentFreq.label} Payment',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                            Text(
                              breakdown.scheduledPayment.format(),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: tokens.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: SummaryMetricTile(
                                label: 'Total Interest',
                                value: breakdown.totalInterest.format(),
                                valueColor: tokens.expense,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: SummaryMetricTile(
                                label: 'Total Payable',
                                value: breakdown.totalPayable.format(),
                                valueColor: tokens.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '• Formula: ${breakdown.formulaLabel}',
                          style: TextStyle(
                            fontSize: 10,
                            color: tokens.textSecondary,
                          ),
                        ),
                        Text(
                          '• Installments: ${breakdown.numberOfPayments} × ${_paymentFreq.label}  •  Period rate: ${breakdown.periodRatePercent.toStringAsFixed(4)}%',
                          style: TextStyle(
                            fontSize: 10,
                            color: tokens.textSecondary,
                          ),
                        ),
                        if (_method == LoanInterestMethod.bullet ||
                            _method == LoanInterestMethod.simpleInterest)
                          Text(
                            '• Final maturity payment (incl. principal): ${breakdown.finalBalloonPayment.format()}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        Text(
                          '• Expected closing date: ${DateFormat('dd MMM yyyy').format(endDate)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: tokens.textSecondary,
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
    final principal = Money.tryParse(_principalCtrl.text.trim(), _currency!);
    if (principal == null || !principal.isPositive) {
      setState(() => _error = 'Enter a valid loan amount greater than zero.');
      return;
    }
    final term = int.tryParse(_termCtrl.text.trim()) ?? 0;
    if (term <= 0) {
      setState(() => _error = 'Enter valid months to finish (at least 1).');
      return;
    }
    final statedRate =
        ScaledDecimal.tryParse(_rateCtrl.text.trim()) ?? ScaledDecimal.zero;
    if (statedRate.isNegative) {
      setState(() => _error = 'Interest rate cannot be negative.');
      return;
    }
    final statedRateBps = (statedRate.toDisplayDouble() * 100).round();
    final annualRateBps = _rateBasis.toAnnualBps(statedRateBps);
    final endDate = _manualEndDate ?? _computedEndDate(term);

    LoanCollateral? collateral;
    if (_type == LoanType.gold) {
      final items = _goldItems
          .where((g) => g.nameCtrl.text.trim().isNotEmpty)
          .map(
            (g) => GoldCollateralItem(
              name: g.nameCtrl.text.trim(),
              grams: double.tryParse(g.gramsCtrl.text.trim()),
              notes: g.notesCtrl.text.trim().isEmpty
                  ? null
                  : g.notesCtrl.text.trim(),
            ),
          )
          .toList();
      final totalGrams = double.tryParse(_goldTotalGramsCtrl.text.trim());
      collateral = LoanCollateral(goldTotalGrams: totalGrams, goldItems: items);
      if (collateral.isEmpty) collateral = null;
    } else if (_docDetailsCtrl.text.trim().isNotEmpty) {
      collateral = LoanCollateral(documentDetails: _docDetailsCtrl.text.trim());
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
          accountNumber: _accNumCtrl.text,
          countryName: _countryName,
          personId: _personId,
          householdId: _householdId,
          currencyCode: _currency!,
          principal: principal,
          annualRateBps: annualRateBps,
          rateBasis: _rateBasis,
          statedRateBps: statedRateBps,
          method: _method,
          accrualFrequency: _compoundingFreq,
          paymentFrequency: _paymentFreq,
          termMonths: term,
          startDate: _startDate,
          endDate: endDate,
          collateral: collateral,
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
