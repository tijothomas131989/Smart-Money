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

class InvestmentFormPage extends ConsumerStatefulWidget {
  const InvestmentFormPage({super.key, this.editId});

  /// When provided, loads the existing investment and updates all v3 fields in place.
  final String? editId;

  @override
  ConsumerState<InvestmentFormPage> createState() => _InvestmentFormPageState();
}

class _InvestmentFormPageState extends ConsumerState<InvestmentFormPage> {
  // Common identity & capital controllers
  final _nameCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _accNumCtrl = TextEditingController();
  final _investedCtrl = TextEditingController();
  final _feesCtrl = TextEditingController();
  final _expectedRateCtrl = TextEditingController();
  final _tenureCtrl = TextEditingController();
  final _unitsCtrl = TextEditingController();
  final _unitPriceCtrl = TextEditingController();
  final _valuationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Category/account-type specific detail controllers
  final _tickerCtrl = TextEditingController();
  final _exchangeCtrl = TextEditingController();
  final _dividendYieldCtrl = TextEditingController();
  final _schemeCtrl = TextEditingController();
  final _employerMatchCtrl = TextEditingController();
  final _periodicContribCtrl = TextEditingController();
  final _taxSectionCtrl = TextEditingController();
  final _networkCtrl = TextEditingController();
  final _walletHintCtrl = TextEditingController();
  final _stakingApyCtrl = TextEditingController();
  final _tdsCtrl = TextEditingController();
  final _unitLabelCtrl = TextEditingController(text: 'g');
  final _purityCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _holdingCostCtrl = TextEditingController();
  final _docDetailsCtrl = TextEditingController();
  final _recipientOrgCtrl = TextEditingController();
  final _regIdCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _deductionPctCtrl = TextEditingController(text: '100');
  final _entityNameCtrl = TextEditingController();
  final _equityPctCtrl = TextEditingController();
  final _roleCtrl = TextEditingController();
  final _revenueShareCtrl = TextEditingController();
  final _nomineeCtrl = TextEditingController();

  InvestmentGroup _group = InvestmentGroup.shareMarket;
  InvestmentAccountType _accountType = InvestmentAccountType.brokerage;
  InvestmentRiskLevel _riskLevel = InvestmentRiskLevel.moderate;
  PaymentFrequency _compoundingFreq = PaymentFrequency.quarterly;
  InvestmentPayoutFrequency _payoutFreq = InvestmentPayoutFrequency.atMaturity;
  PaymentFrequency _contribFreq = PaymentFrequency.monthly;
  ValuationSource _source = ValuationSource.manual;

  String _assetSubtype = 'Stock';
  String _taxStatus = 'Taxable';
  String _walletType = 'Custodial Exchange';
  String _depositSubtype = 'Fixed Deposit';
  String _physicalSubtype = 'Gold';
  bool _autoRenew = false;
  bool _taxDeductible = false;
  bool _isRecurring = false;

  String? _countryName;
  String? _currency;
  String? _accountId;
  String? _personId;
  String? _householdId;
  DateTime _startDate = DateTime.now();
  DateTime? _manualMaturityDate;
  bool _recordFundingTx = false;
  bool _hydratedExisting = false;
  bool _saving = false;
  String? _error;

  static const _brokerageSubtypes = [
    'Stock',
    'ETF',
    'Mutual Fund',
    'Bond / G-Sec',
    'REIT / InvIT',
    'Index Fund',
  ];
  static const _taxStatuses = [
    'Taxable',
    'Tax-Exempt',
    'Long-Term Capital Gains',
    'Tax-Deferred',
  ];
  static const _walletTypes = [
    'Custodial Exchange',
    'Hardware Wallet',
    'Self-Custody Software',
    'Cold Storage',
  ];
  static const _depositSubtypes = [
    'Fixed Deposit',
    'Recurring Deposit',
    'Term Deposit',
    'Certificate of Deposit (CD)',
    'High-Yield Savings',
    'Treasury Bill',
  ];
  static const _physicalSubtypes = [
    'Gold',
    'Silver',
    'Real Estate',
    'Land / Plot',
    'Cash Reserve',
    'Collectible / Art',
  ];

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _instCtrl,
      _accNumCtrl,
      _investedCtrl,
      _feesCtrl,
      _expectedRateCtrl,
      _tenureCtrl,
      _unitsCtrl,
      _unitPriceCtrl,
      _valuationCtrl,
      _notesCtrl,
      _tickerCtrl,
      _exchangeCtrl,
      _dividendYieldCtrl,
      _schemeCtrl,
      _employerMatchCtrl,
      _periodicContribCtrl,
      _taxSectionCtrl,
      _networkCtrl,
      _walletHintCtrl,
      _stakingApyCtrl,
      _tdsCtrl,
      _unitLabelCtrl,
      _purityCtrl,
      _locationCtrl,
      _holdingCostCtrl,
      _docDetailsCtrl,
      _recipientOrgCtrl,
      _regIdCtrl,
      _purposeCtrl,
      _deductionPctCtrl,
      _entityNameCtrl,
      _equityPctCtrl,
      _roleCtrl,
      _revenueShareCtrl,
      _nomineeCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrateFromExisting(InvestmentEntity inv) {
    if (_hydratedExisting) return;
    _hydratedExisting = true;
    _nameCtrl.text = inv.name;
    _group = inv.groupType;
    _accountType = inv.effectiveAccountType;
    _instCtrl.text = inv.institution ?? '';
    _accNumCtrl.text = inv.accountNumber ?? '';
    _countryName = inv.countryName;
    _currency = inv.currencyCode;
    _accountId = inv.accountId;
    _personId = inv.personId;
    _householdId = inv.householdId;
    _investedCtrl.text = inv.investedAmount.toPlainString();
    if (inv.fees != null && inv.fees!.isPositive) {
      _feesCtrl.text = inv.fees!.toPlainString();
    }
    if (inv.units != null && inv.units! > 0) {
      _unitsCtrl.text = inv.units!.toString();
    }
    if (inv.unitPrice != null && inv.unitPrice!.isPositive) {
      _unitPriceCtrl.text = inv.unitPrice!.toPlainString();
    }
    if (inv.startDate != null) _startDate = inv.startDate!.toLocal();
    if (inv.tenureMonths != null && inv.tenureMonths! > 0) {
      _tenureCtrl.text = inv.tenureMonths!.toString();
    }
    _manualMaturityDate = inv.maturityDate?.toLocal();
    if (inv.expectedRateBps != null && inv.expectedRateBps! > 0) {
      _expectedRateCtrl.text = (inv.expectedRateBps! / 100.0).toStringAsFixed(
        2,
      );
    }
    _compoundingFreq = inv.compoundingFrequency;
    _payoutFreq = inv.payoutFrequency;
    _riskLevel = inv.riskLevel;
    _notesCtrl.text = inv.notes ?? '';

    final d = inv.details;
    if (d != null) {
      if (d.assetSubtype != null) {
        if (_brokerageSubtypes.contains(d.assetSubtype)) {
          _assetSubtype = d.assetSubtype!;
        } else if (_physicalSubtypes.contains(d.assetSubtype)) {
          _physicalSubtype = d.assetSubtype!;
        }
      }
      _tickerCtrl.text = d.tickerSymbol ?? d.coinSymbol ?? '';
      _exchangeCtrl.text = d.exchange ?? '';
      _dividendYieldCtrl.text = d.dividendYieldPct?.toString() ?? '';
      if (d.taxStatus != null && _taxStatuses.contains(d.taxStatus)) {
        _taxStatus = d.taxStatus!;
      }
      _schemeCtrl.text = d.schemeName ?? '';
      _employerMatchCtrl.text = d.employerMatchPct?.toString() ?? '';
      _periodicContribCtrl.text = d.periodicContribution?.toString() ?? '';
      if (d.contributionFrequency != null) {
        _contribFreq = PaymentFrequency.fromDb(d.contributionFrequency!);
      }
      _taxSectionCtrl.text = d.taxBenefitSection ?? '';
      _networkCtrl.text = d.network ?? '';
      if (d.walletType != null && _walletTypes.contains(d.walletType)) {
        _walletType = d.walletType!;
      }
      _walletHintCtrl.text = d.walletAddressHint ?? '';
      _stakingApyCtrl.text = d.stakingApyPct?.toString() ?? '';
      if (d.depositSubtype != null &&
          _depositSubtypes.contains(d.depositSubtype)) {
        _depositSubtype = d.depositSubtype!;
      }
      _autoRenew = d.autoRenew;
      _tdsCtrl.text = d.tdsTaxPct?.toString() ?? '';
      if (d.unitLabel != null) _unitLabelCtrl.text = d.unitLabel!;
      _purityCtrl.text = d.purityOrGrade ?? '';
      _locationCtrl.text = d.locationOrStorage ?? '';
      _holdingCostCtrl.text = d.annualHoldingCost?.toString() ?? '';
      _docDetailsCtrl.text = d.documentDetails ?? d.agreementDetails ?? '';
      _recipientOrgCtrl.text = d.recipientOrg ?? '';
      _regIdCtrl.text = d.registrationId ?? '';
      _purposeCtrl.text = d.purpose ?? '';
      _taxDeductible = d.taxDeductible;
      if (d.deductionPercent != null) {
        _deductionPctCtrl.text = d.deductionPercent!.toStringAsFixed(0);
      }
      _isRecurring = d.isRecurring;
      _entityNameCtrl.text = d.entityName ?? '';
      _equityPctCtrl.text = d.equityPercent?.toString() ?? '';
      _roleCtrl.text = d.role ?? '';
      _revenueShareCtrl.text = d.revenueSharePct?.toString() ?? '';
      _nomineeCtrl.text = d.nomineeName ?? '';
    }
  }

  DateTime _computedMaturityDate(int tenureMonths) => DateTime(
    _startDate.year,
    _startDate.month + (tenureMonths > 0 ? tenureMonths : 0),
    _startDate.day,
  );

  void _syncInvestedFromUnits() {
    final u = double.tryParse(_unitsCtrl.text.trim());
    final p = double.tryParse(_unitPriceCtrl.text.trim());
    if (u != null && u > 0 && p != null && p > 0) {
      _investedCtrl.text = (u * p).toStringAsFixed(2);
    }
  }

  double? _parseOptDouble(TextEditingController ctrl) {
    final t = ctrl.text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  InvestmentDetails _buildDetails() {
    return switch (_accountType) {
      InvestmentAccountType.brokerage => InvestmentDetails(
        assetSubtype: _assetSubtype,
        tickerSymbol: _tickerCtrl.text,
        exchange: _exchangeCtrl.text,
        dividendYieldPct: _parseOptDouble(_dividendYieldCtrl),
        taxStatus: _taxStatus,
        nomineeName: _nomineeCtrl.text,
      ),
      InvestmentAccountType.retirement => InvestmentDetails(
        schemeName: _schemeCtrl.text,
        employerMatchPct: _parseOptDouble(_employerMatchCtrl),
        contributionFrequency: _parseOptDouble(_periodicContribCtrl) != null
            ? _contribFreq.dbValue
            : null,
        periodicContribution: _parseOptDouble(_periodicContribCtrl),
        taxBenefitSection: _taxSectionCtrl.text,
        nomineeName: _nomineeCtrl.text,
      ),
      InvestmentAccountType.cryptoWallet => InvestmentDetails(
        coinSymbol: _tickerCtrl.text,
        network: _networkCtrl.text,
        walletType: _walletType,
        walletAddressHint: _walletHintCtrl.text,
        stakingApyPct: _parseOptDouble(_stakingApyCtrl),
      ),
      InvestmentAccountType.savingsFd => InvestmentDetails(
        depositSubtype: _depositSubtype,
        contributionFrequency: _parseOptDouble(_periodicContribCtrl) != null
            ? _contribFreq.dbValue
            : null,
        periodicContribution: _parseOptDouble(_periodicContribCtrl),
        autoRenew: _autoRenew,
        tdsTaxPct: _parseOptDouble(_tdsCtrl),
        nomineeName: _nomineeCtrl.text,
      ),
      InvestmentAccountType.cashPhysical => InvestmentDetails(
        assetSubtype: _physicalSubtype,
        unitLabel: _unitLabelCtrl.text,
        purityOrGrade: _purityCtrl.text,
        locationOrStorage: _locationCtrl.text,
        documentDetails: _docDetailsCtrl.text,
        annualHoldingCost: _parseOptDouble(_holdingCostCtrl),
      ),
      InvestmentAccountType.charitable => InvestmentDetails(
        recipientOrg: _recipientOrgCtrl.text,
        registrationId: _regIdCtrl.text,
        purpose: _purposeCtrl.text,
        taxDeductible: _taxDeductible,
        deductionPercent: _taxDeductible
            ? _parseOptDouble(_deductionPctCtrl)
            : null,
        isRecurring: _isRecurring,
      ),
      InvestmentAccountType.businessVenture => InvestmentDetails(
        entityName: _entityNameCtrl.text,
        equityPercent: _parseOptDouble(_equityPctCtrl),
        role: _roleCtrl.text,
        revenueSharePct: _parseOptDouble(_revenueShareCtrl),
        agreementDetails: _docDetailsCtrl.text,
        nomineeName: _nomineeCtrl.text,
      ),
      InvestmentAccountType.other => InvestmentDetails(
        documentDetails: _docDetailsCtrl.text,
        nomineeName: _nomineeCtrl.text,
      ),
    };
  }

  String _providerLabel() => switch (_accountType) {
    InvestmentAccountType.brokerage => 'Broker / Platform / Fund house',
    InvestmentAccountType.retirement => 'Provider / Custodian / Employer',
    InvestmentAccountType.cryptoWallet => 'Exchange / Wallet Provider',
    InvestmentAccountType.savingsFd => 'Bank / Financial Institution',
    InvestmentAccountType.cashPhysical => 'Custodian / Vault / Dealer',
    InvestmentAccountType.charitable => 'Charity / NGO / Trust Name',
    InvestmentAccountType.businessVenture => 'Company / Venture Name',
    InvestmentAccountType.other => 'Provider / Institution',
  };

  String _accountNumberLabel() => switch (_accountType) {
    InvestmentAccountType.brokerage => 'Demat / Folio / Account #',
    InvestmentAccountType.retirement => 'UAN / PRAN / Policy / Account #',
    InvestmentAccountType.cryptoWallet => 'Exchange UID / Ref #',
    InvestmentAccountType.savingsFd => 'FD / RD Receipt / Account #',
    InvestmentAccountType.cashPhysical => 'Deed / Certificate / Serial #',
    InvestmentAccountType.charitable => 'Receipt / Donation Ref #',
    InvestmentAccountType.businessVenture => 'Share Cert / Agreement #',
    InvestmentAccountType.other => 'Account / Reference #',
  };

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final profile = ref.watch(userProfileProvider);
    final isEdit = widget.editId != null;

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: isEdit ? 'Edit Investment' : 'Add Investment',
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            if (isEdit && !_hydratedExisting) {
              final existing = snap.investments
                  .where((i) => i.id == widget.editId)
                  .firstOrNull;
              if (existing != null) _hydrateFromExisting(existing);
            }

            if (_countryName == null) {
              final fallback = profile.currentResidenceCountry.trim().isNotEmpty
                  ? profile.currentResidenceCountry.trim()
                  : CountryCatalog.primaryForCurrency(
                      ref.read(reportingCurrencyProvider),
                    ).name;
              final info = CountryCatalog.byName(fallback);
              _countryName = info.name;
              _currency ??= info.currencyCode;
            }
            _currency ??= ref.watch(reportingCurrencyProvider);

            final curr = _currency!;
            final sym = CurrencyCatalog.symbolOf(curr);
            final isCharity =
                _group == InvestmentGroup.charity ||
                _accountType == InvestmentAccountType.charitable;

            final matchingAccounts = snap.accounts
                .where(
                  (a) =>
                      a.status == AccountStatus.active &&
                      a.currencyCode == curr,
                )
                .toList();

            final invested = Money.tryParse(_investedCtrl.text.trim(), curr);
            final fees = _feesCtrl.text.trim().isEmpty
                ? null
                : Money.tryParse(_feesCtrl.text.trim(), curr);
            final units = _parseOptDouble(_unitsCtrl);
            final tenureMonths = int.tryParse(_tenureCtrl.text.trim());
            final maturityDate =
                _manualMaturityDate ??
                (tenureMonths != null && tenureMonths > 0
                    ? _computedMaturityDate(tenureMonths)
                    : null);
            final expRateDec =
                ScaledDecimal.tryParse(_expectedRateCtrl.text.trim()) ??
                ScaledDecimal.zero;
            final expectedRateBps = expRateDec.toDisplayDouble() > 0
                ? (expRateDec.toDisplayDouble() * 100).round()
                : null;
            final initVal = (!isEdit && _valuationCtrl.text.trim().isNotEmpty)
                ? Money.tryParse(_valuationCtrl.text.trim(), curr)
                : null;

            final InvestmentCalculationBreakdown? breakdown =
                (invested != null && invested.isPositive)
                ? FinancialEngine.calculateInvestmentBreakdown(
                    investedAmount: invested,
                    fees: fees,
                    units: units,
                    currentValuation: initVal,
                    startDate: _startDate,
                    tenureMonths: tenureMonths,
                    maturityDate: maturityDate,
                    expectedRateBps: expectedRateBps,
                    compoundingFrequency: _compoundingFreq,
                    accountType: _accountType,
                    isCharity: isCharity,
                    taxDeductible: _taxDeductible,
                    deductionPercent: _parseOptDouble(_deductionPctCtrl),
                    periodicContribution: _parseOptDouble(_periodicContribCtrl),
                    contributionFrequency: _contribFreq,
                    tdsTaxPct: _parseOptDouble(_tdsCtrl),
                  )
                : null;

            final df = DateFormat('dd MMM yyyy');

            return ListView(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 28),
              children: [
                // 1. Identity & Account Type
                const CompactSectionHeader(
                  title: '1. Investment Identity & Account Type',
                ),
                CompactPanel(
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Investment name *',
                          hintText: 'e.g. Nifty 50 ETF, HDFC FD, Bitcoin Vault',
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<InvestmentGroup>(
                        initialValue: _group,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Investment category *',
                        ),
                        items: InvestmentGroup.values
                            .map(
                              (g) => DropdownMenuItem(
                                value: g,
                                child: Text(
                                  g.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _group = v;
                            _accountType = v.defaultAccountType;
                            if (v == InvestmentGroup.fixedDeposit) {
                              _riskLevel = InvestmentRiskLevel.low;
                              _compoundingFreq = PaymentFrequency.quarterly;
                            } else if (v == InvestmentGroup.retirement) {
                              _riskLevel = InvestmentRiskLevel.moderate;
                              _compoundingFreq = PaymentFrequency.annual;
                            } else if (v == InvestmentGroup.crypto) {
                              _riskLevel = InvestmentRiskLevel.veryHigh;
                            } else if (v == InvestmentGroup.preciousMetals) {
                              _physicalSubtype = 'Gold';
                              _unitLabelCtrl.text = 'g';
                            } else if (v == InvestmentGroup.realEstate) {
                              _physicalSubtype = 'Real Estate';
                              _unitLabelCtrl.text = 'sq.ft';
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<InvestmentAccountType>(
                        initialValue: _accountType,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Account type *',
                        ),
                        items: InvestmentAccountType.values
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
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _accountType = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _instCtrl,
                        decoration: InputDecoration(
                          labelText: _providerLabel(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _accNumCtrl,
                              decoration: InputDecoration(
                                labelText: _accountNumberLabel(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<InvestmentRiskLevel>(
                              initialValue: _riskLevel,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Risk level',
                              ),
                              items: InvestmentRiskLevel.values
                                  .map(
                                    (r) => DropdownMenuItem(
                                      value: r,
                                      child: Text(
                                        r.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _riskLevel = v ?? _riskLevel),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue:
                                  snap.people.any((p) => p.id == _personId)
                                  ? _personId
                                  : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Owner (Person)',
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
                              initialValue:
                                  snap.households.any(
                                    (h) => h.id == _householdId,
                                  )
                                  ? _householdId
                                  : null,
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

                // 2. Country, Currency, Capital & Timeline
                const CompactSectionHeader(
                  title: '2. Country, Currency, Capital & Timeline',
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
                          labelText: 'Country of investment *',
                          helperText:
                              'Automatically sets currency to $curr ($sym)',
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
                            _accountId = null;
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _investedCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: isCharity
                                    ? 'Donation amount ($curr) *'
                                    : 'Invested principal ($curr) *',
                                prefixText: '$sym ',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _feesCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Fees / Charges',
                                prefixText: '$sym ',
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
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _startDate,
                                  firstDate: DateTime(1990),
                                  lastDate: DateTime(2060),
                                );
                                if (picked != null) {
                                  setState(() => _startDate = picked);
                                }
                              },
                              icon: const Icon(Icons.event, size: 15),
                              label: Text(
                                'Start: ${df.format(_startDate)}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          if (!isCharity) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _tenureCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Tenure / lock-in (months)',
                                ),
                                onChanged: (_) => setState(() {
                                  _manualMaturityDate = null;
                                }),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (!isCharity) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final init =
                                      maturityDate ??
                                      _startDate.add(const Duration(days: 365));
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: init,
                                    firstDate: _startDate,
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null) {
                                    setState(
                                      () => _manualMaturityDate = picked,
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.event_available,
                                  size: 15,
                                ),
                                label: Text(
                                  maturityDate == null
                                      ? 'Maturity date (optional)'
                                      : 'Maturity: ${df.format(maturityDate)}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            if (_manualMaturityDate != null)
                              IconButton(
                                tooltip: 'Reset auto-calculated maturity date',
                                icon: const Icon(Icons.refresh, size: 18),
                                onPressed: () =>
                                    setState(() => _manualMaturityDate = null),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _expectedRateCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Expected / FD rate % p.a.',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<PaymentFrequency>(
                                initialValue: _compoundingFreq,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Compounding',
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
                                  () =>
                                      _compoundingFreq = v ?? _compoundingFreq,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<InvestmentPayoutFrequency>(
                          initialValue: _payoutFreq,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Payout / Return frequency',
                          ),
                          items: InvestmentPayoutFrequency.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _payoutFreq = v ?? _payoutFreq),
                        ),
                      ],
                      if (!isEdit && matchingAccounts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue:
                              matchingAccounts.any((a) => a.id == _accountId)
                              ? _accountId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Linked funding account (optional)',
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
                              'Also deduct invested amount + fees from account',
                              style: TextStyle(fontSize: 12),
                            ),
                            onChanged: (v) =>
                                setState(() => _recordFundingTx = v),
                          ),
                      ],
                    ],
                  ),
                ),

                // 3. Account-Type Specific Details (Dynamic!)
                CompactSectionHeader(title: '3. ${_accountType.label} Details'),
                CompactPanel(child: _buildDynamicDetailsPanel(curr, sym)),

                // 4. Optional Current Valuation (create mode only)
                if (!isEdit) ...[
                  const CompactSectionHeader(
                    title: '4. Current Valuation (Optional)',
                  ),
                  CompactPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                                  labelText: 'Current market value ($curr)',
                                  prefixText: '$sym ',
                                ),
                                onChanged: (_) => setState(() {}),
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
                        const SizedBox(height: 5),
                        Text(
                          'Leave blank if unknown. Projected returns are never saved as market valuations.',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 5. Live Calculation Preview Card
                if (breakdown != null) ...[
                  const CompactSectionHeader(
                    title: 'Calculation & Projection Preview',
                  ),
                  _buildPreviewCard(breakdown, tokens, curr, df),
                ],

                // Notes
                const CompactSectionHeader(title: 'Notes (Optional)'),
                CompactPanel(
                  child: TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Additional remarks, conditions, reminders…',
                      border: InputBorder.none,
                    ),
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _submit(isEdit: isEdit),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    _saving
                        ? 'Saving…'
                        : (isEdit ? 'Save Changes' : 'Save Investment'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDynamicDetailsPanel(String curr, String sym) {
    final unitPairRow = Row(
      children: [
        Expanded(
          child: TextField(
            controller: _unitsCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _accountType == InvestmentAccountType.cryptoWallet
                  ? 'Coin quantity'
                  : (_accountType == InvestmentAccountType.cashPhysical
                        ? 'Quantity / Area (${_unitLabelCtrl.text})'
                        : 'Units / Shares'),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _unitPriceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Buy price / unit',
              prefixText: '$sym ',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        IconButton(
          tooltip: 'Fill invested principal = units × price',
          icon: const Icon(Icons.calculate_outlined, size: 20),
          onPressed: () => setState(_syncInvestedFromUnits),
        ),
      ],
    );

    return switch (_accountType) {
      InvestmentAccountType.brokerage => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _assetSubtype,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Asset subtype'),
                  items: _brokerageSubtypes
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _assetSubtype = v ?? _assetSubtype),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _tickerCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Ticker / ISIN',
                    hintText: 'e.g. AAPL, NIFTYBEES',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          unitPairRow,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _exchangeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Exchange',
                    hintText: 'NSE, NASDAQ, NYSE',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _dividendYieldCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Dividend yield %',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _taxStatus,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tax status'),
                  items: _taxStatuses
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _taxStatus = v ?? _taxStatus),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _nomineeCtrl,
                  decoration: const InputDecoration(labelText: 'Nominee'),
                ),
              ),
            ],
          ),
        ],
      ),

      InvestmentAccountType.retirement => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _schemeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Scheme name',
                    hintText: 'PPF, EPF, NPS, 401(k), IRA',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _taxSectionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tax benefit section',
                    hintText: '80C, Pre-Tax, Roth',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _periodicContribCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Recurring contribution',
                    prefixText: '$sym ',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<PaymentFrequency>(
                  initialValue: _contribFreq,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Frequency'),
                  items: PaymentFrequency.values
                      .map(
                        (f) => DropdownMenuItem(value: f, child: Text(f.label)),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _contribFreq = v ?? _contribFreq),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _employerMatchCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Employer match %',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _nomineeCtrl,
                  decoration: const InputDecoration(labelText: 'Nominee'),
                ),
              ),
            ],
          ),
        ],
      ),

      InvestmentAccountType.cryptoWallet => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _tickerCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Coin / Token symbol',
                    hintText: 'BTC, ETH, SOL',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _networkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Network / Chain',
                    hintText: 'Bitcoin, ERC-20, Solana',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          unitPairRow,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _walletType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Wallet type'),
                  items: _walletTypes
                      .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _walletType = v ?? _walletType),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _stakingApyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Staking APY %'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _walletHintCtrl,
            decoration: const InputDecoration(
              labelText: 'Wallet address hint (optional)',
              helperText: 'Last 4–6 characters only — NEVER enter seed phrase or private key',
            ),
          ),
        ],
      ),

      InvestmentAccountType.savingsFd => Column(
        children: [
          DropdownButtonFormField<String>(
            initialValue: _depositSubtype,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Deposit type'),
            items: _depositSubtypes
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (v) =>
                setState(() => _depositSubtype = v ?? _depositSubtype),
          ),
          const SizedBox(height: 8),
          if (_depositSubtype == 'Recurring Deposit') ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _periodicContribCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Installment deposit',
                      prefixText: '$sym ',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<PaymentFrequency>(
                    initialValue: _contribFreq,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Frequency'),
                    items: PaymentFrequency.values
                        .map(
                          (f) =>
                              DropdownMenuItem(value: f, child: Text(f.label)),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _contribFreq = v ?? _contribFreq),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _tdsCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'TDS / Tax withholding %',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _nomineeCtrl,
                  decoration: const InputDecoration(labelText: 'Nominee'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _autoRenew,
            title: const Text(
              'Auto-renew on maturity',
              style: TextStyle(fontSize: 12.5),
            ),
            onChanged: (v) => setState(() => _autoRenew = v),
          ),
        ],
      ),

      InvestmentAccountType.cashPhysical => Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: _physicalSubtype,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Asset subtype'),
                  items: _physicalSubtypes
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _physicalSubtype = v;
                      if (v == 'Gold' || v == 'Silver') {
                        _unitLabelCtrl.text = 'g';
                      } else if (v == 'Real Estate' || v == 'Land / Plot') {
                        _unitLabelCtrl.text = 'sq.ft';
                      } else {
                        _unitLabelCtrl.text = 'pcs';
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _unitLabelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    hintText: 'g / sq.ft',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          unitPairRow,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _purityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Purity / Grade',
                    hintText: '24K, 22K, 999, Freehold',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _holdingCostCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Annual holding cost',
                    prefixText: '$sym ',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _locationCtrl,
            decoration: const InputDecoration(
              labelText: 'Location / Storage / Vault',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _docDetailsCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Documents / Title Deed / Assay Certificate',
            ),
          ),
        ],
      ),

      InvestmentAccountType.charitable => Column(
        children: [
          TextField(
            controller: _recipientOrgCtrl,
            decoration: const InputDecoration(
              labelText: 'Recipient organization / Trust / NGO',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _regIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Registration / Tax ID',
                    hintText: '80G / 501(c)(3) / Reg #',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _purposeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Purpose / Cause',
                  ),
                ),
              ),
            ],
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isRecurring,
            title: const Text(
              'Recurring charitable donation',
              style: TextStyle(fontSize: 12.5),
            ),
            onChanged: (v) => setState(() => _isRecurring = v),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _taxDeductible,
            title: const Text(
              'Tax-deductible contribution',
              style: TextStyle(fontSize: 12.5),
            ),
            onChanged: (v) => setState(() => _taxDeductible = v),
          ),
          if (_taxDeductible)
            TextField(
              controller: _deductionPctCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Eligible deduction % (e.g. 50 or 100)',
              ),
              onChanged: (_) => setState(() {}),
            ),
        ],
      ),

      InvestmentAccountType.businessVenture => Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _entityNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Legal entity / venture name',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _equityPctCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Equity %'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _roleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    hintText: 'Investor, Partner, Founder',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _revenueShareCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Revenue / profit share %',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _docDetailsCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Agreement / Share certificate details',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nomineeCtrl,
            decoration: const InputDecoration(labelText: 'Nominee'),
          ),
        ],
      ),

      InvestmentAccountType.other => Column(
        children: [
          TextField(
            controller: _docDetailsCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Document / Reference details',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nomineeCtrl,
            decoration: const InputDecoration(labelText: 'Nominee'),
          ),
        ],
      ),
    };
  }

  Widget _buildPreviewCard(
    InvestmentCalculationBreakdown b,
    SmartMoneyTokens tokens,
    String curr,
    DateFormat df,
  ) {
    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color ?? tokens.textPrimary,
            ),
          ),
        ],
      ),
    );

    return CompactPanel(
      useSelectedGradient: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 16, color: tokens.primary),
              const SizedBox(width: 6),
              Text(
                'Live Calculation Summary ($curr)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              const Spacer(),
              if (b.projectedMaturityValue != null && !b.hasValuation)
                StatusBadge(
                  label: 'PROJECTED',
                  color: tokens.warning,
                  icon: Icons.auto_graph,
                ),
            ],
          ),
          const Divider(height: 12),
          row('Invested Principal', b.investedAmount.format()),
          if (b.fees.isPositive) row('Fees / Charges', b.fees.format()),
          row('Total Cost Basis', b.costBasis.format(), color: tokens.primary),
          if (b.breakEvenUnitPrice != null)
            row(
              'Break-even / Avg Unit Price',
              '${CurrencyCatalog.symbolOf(curr)}${b.breakEvenUnitPrice!.toStringAsFixed(4)}',
            ),
          if (b.hasValuation && b.currentValue != null) ...[
            const Divider(height: 10),
            row('Current Valuation', b.currentValue!.format()),
            row(
              'Actual Gain / Loss',
              b.gainLoss!.format(showSign: true),
              color: b.gainLoss!.isNegative ? tokens.expense : tokens.income,
            ),
            if (b.roiPercent != null)
              row(
                'Actual ROI',
                '${b.roiPercent! >= 0 ? '+' : ''}${b.roiPercent!.toStringAsFixed(2)}%',
                color: b.roiPercent! < 0 ? tokens.expense : tokens.income,
              ),
            if (b.cagrPercent != null)
              row(
                'Annualized CAGR',
                '${b.cagrPercent! >= 0 ? '+' : ''}${b.cagrPercent!.toStringAsFixed(2)}%',
                color: b.cagrPercent! < 0 ? tokens.expense : tokens.income,
              ),
          ],
          if (b.projectedMaturityValue != null) ...[
            const Divider(height: 10),
            row(
              'Projected Total Contributed',
              b.projectedTotalContributed!.format(),
            ),
            row(
              'Projected Maturity Value',
              b.projectedMaturityValue!.format(),
              color: tokens.income,
            ),
            row(
              'Projected Return / Interest',
              b.projectedInterestOrReturn!.format(showSign: true),
              color: tokens.income,
            ),
            if (b.projectedTaxWithheld != null) ...[
              row(
                'Est. TDS / Tax Withheld',
                '-${b.projectedTaxWithheld!.format()}',
                color: tokens.expense,
              ),
              row(
                'Projected After-Tax Return',
                b.projectedAfterTaxReturn!.format(showSign: true),
                color: tokens.income,
              ),
            ],
            if (b.maturityDate != null)
              row('Expected Maturity Date', df.format(b.maturityDate!)),
          ],
          if (b.estimatedTaxDeduction != null) ...[
            const Divider(height: 10),
            row(
              'Est. Tax Deduction',
              b.estimatedTaxDeduction!.format(),
              color: tokens.income,
            ),
          ],
          const SizedBox(height: 6),
          Text(
            b.formulaLabel,
            style: TextStyle(
              fontSize: 10,
              fontStyle: FontStyle.italic,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit({required bool isEdit}) async {
    final code = _currency!;
    final invested = Money.tryParse(_investedCtrl.text, code);
    if (invested == null || invested.isNegative) {
      setState(() => _error = 'Enter a valid invested principal amount.');
      return;
    }
    Money? fees;
    if (_feesCtrl.text.trim().isNotEmpty) {
      fees = Money.tryParse(_feesCtrl.text, code);
      if (fees == null || fees.isNegative) {
        setState(() => _error = 'Enter a valid fees amount.');
        return;
      }
    }
    final units = _parseOptDouble(_unitsCtrl);
    if (_unitsCtrl.text.trim().isNotEmpty && (units == null || units < 0)) {
      setState(() => _error = 'Enter a valid units / quantity value.');
      return;
    }
    Money? unitPrice;
    if (_unitPriceCtrl.text.trim().isNotEmpty) {
      unitPrice = Money.tryParse(_unitPriceCtrl.text, code);
      if (unitPrice == null || unitPrice.isNegative) {
        setState(() => _error = 'Enter a valid buy price per unit.');
        return;
      }
    }
    final tenureMonths = _tenureCtrl.text.trim().isEmpty
        ? null
        : int.tryParse(_tenureCtrl.text.trim());
    if (_tenureCtrl.text.trim().isNotEmpty &&
        (tenureMonths == null || tenureMonths < 0)) {
      setState(() => _error = 'Enter a valid tenure in months.');
      return;
    }
    int? expectedRateBps;
    if (_expectedRateCtrl.text.trim().isNotEmpty) {
      final dec = ScaledDecimal.tryParse(_expectedRateCtrl.text.trim());
      if (dec == null || dec.toDisplayDouble() < 0) {
        setState(() => _error = 'Enter a valid expected annual rate %.');
        return;
      }
      expectedRateBps = (dec.toDisplayDouble() * 100).round();
    }
    Money? valuation;
    if (!isEdit && _valuationCtrl.text.trim().isNotEmpty) {
      valuation = Money.tryParse(_valuationCtrl.text, code);
      if (valuation == null || valuation.isNegative) {
        setState(() => _error = 'Enter a valid current valuation amount.');
        return;
      }
    }
    final maturityDate =
        _manualMaturityDate ??
        (tenureMonths != null && tenureMonths > 0
            ? _computedMaturityDate(tenureMonths)
            : null);

    setState(() {
      _saving = true;
      _error = null;
    });

    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .saveInvestment(
          id: widget.editId,
          name: _nameCtrl.text,
          groupType: _group,
          accountType: _accountType,
          institution: _instCtrl.text,
          accountNumber: _accNumCtrl.text,
          countryName: _countryName,
          accountId: _accountId,
          personId: _personId,
          householdId: _householdId,
          currencyCode: code,
          investedAmount: invested,
          fees: fees,
          units: units,
          unitPrice: unitPrice,
          startDate: _startDate,
          tenureMonths: tenureMonths,
          maturityDate: maturityDate,
          expectedRateBps: expectedRateBps,
          compoundingFrequency: _compoundingFreq,
          payoutFrequency: _payoutFreq,
          riskLevel: _riskLevel,
          details: _buildDetails(),
          initialValuation: isEdit ? null : valuation,
          initialValuationSource: _source,
          notes: _notesCtrl.text,
          recordFundingTransaction: isEdit ? false : _recordFundingTx,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (inv) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (!mounted) return;
        if (isEdit) {
          context.pop();
        } else {
          context.pushReplacement('/wealth/investments/${inv.id}');
        }
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}
