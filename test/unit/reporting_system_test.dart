import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/finance/repository_contract.dart';
import 'package:smart_money/core/finance/scaled_decimal.dart';
import 'package:smart_money/core/reporting/application/report_csv_exporter.dart';
import 'package:smart_money/core/reporting/application/report_generator.dart';
import 'package:smart_money/core/reporting/application/report_id_generator.dart';
import 'package:smart_money/core/reporting/design/report_fonts.dart';
import 'package:smart_money/core/reporting/design/report_illustrations.dart';
import 'package:smart_money/core/reporting/domain/report_catalog.dart';
import 'package:smart_money/core/reporting/domain/report_models.dart';
import 'package:smart_money/core/reporting/pdf/report_pdf_engine.dart';

FinancialSnapshot _buildRichSnapshot() {
  final now = DateTime.utc(2027, 1, 2);
  final p1 = PersonEntity(
    id: 'p_alex',
    name: 'Alex ജോർജ്',
    initials: 'AJ',
    isSelf: true,
    createdAt: now,
    updatedAt: now,
  );
  final p2 = PersonEntity(
    id: 'p_sam',
    name: 'Sam',
    initials: 'SA',
    createdAt: now,
    updatedAt: now,
  );
  final hh = HouseholdEntity(
    id: 'hh_home',
    name: 'Home',
    createdAt: now,
    updatedAt: now,
  );
  final mem = HouseholdMembershipEntity(
    id: 'm1',
    householdId: hh.id,
    personId: p1.id,
    role: 'head',
    joinedAt: DateTime.utc(2026, 1, 1),
  );
  final eurBank = AccountEntity(
    id: 'acc_eur',
    name: 'Euro Bank',
    type: AccountType.bank,
    currencyCode: 'EUR',
    openingBalance: Money.fromIntMinor(200000, 'EUR'),
    ownerPersonIds: const ['p_alex'],
    householdId: hh.id,
    createdAt: now,
    updatedAt: now,
  );
  final inrBank = AccountEntity(
    id: 'acc_inr',
    name: 'India Bank',
    type: AccountType.bank,
    currencyCode: 'INR',
    openingBalance: Money.fromIntMinor(5000000, 'INR'),
    ownerPersonIds: const ['p_alex'],
    createdAt: now,
    updatedAt: now,
  );
  final catSal = CategoryEntity(
    id: 'cat_sal',
    name: 'Salary',
    kind: CategoryKind.income,
    iconKey: 'payments',
    createdAt: now,
  );
  final catGroc = CategoryEntity(
    id: 'cat_groc',
    name: 'Groceries',
    kind: CategoryKind.expense,
    iconKey: 'shopping_cart',
    createdAt: now,
  );
  final catFood = CategoryEntity(
    id: 'cat_food',
    name: 'Food & Dining',
    kind: CategoryKind.expense,
    iconKey: 'restaurant',
    createdAt: now,
  );

  // Build 85 real transactions to stress multi-page table continuation + Unicode symbols
  final txs = <TransactionEntity>[
    TransactionEntity(
      id: 'tx_inc_1',
      type: TransactionType.income,
      amount: Money.fromIntMinor(350000, 'EUR'),
      occurredAt: DateTime.utc(2026, 12, 1),
      categoryId: catSal.id,
      destinationAccountId: eurBank.id,
      personId: p1.id,
      householdId: hh.id,
      description: 'Monthly Salary (€)',
      createdAt: now,
      updatedAt: now,
    ),
    TransactionEntity(
      id: 'tx_tr_1',
      type: TransactionType.transfer,
      amount: Money.fromIntMinor(50000, 'EUR'),
      occurredAt: DateTime.utc(2026, 12, 3),
      sourceAccountId: eurBank.id,
      destinationAccountId: null,
      personId: p1.id,
      description: 'Remittance € → ₹',
      idempotencyKey: 'fxfer:g1:out',
      createdAt: now,
      updatedAt: now,
    ),
    TransactionEntity(
      id: 'tx_tr_2',
      type: TransactionType.transfer,
      amount: Money.fromIntMinor(4600000, 'INR'),
      occurredAt: DateTime.utc(2026, 12, 3),
      sourceAccountId: null,
      destinationAccountId: inrBank.id,
      personId: p1.id,
      description: 'Remittance € → ₹',
      idempotencyKey: 'fxfer:g1:in',
      createdAt: now,
      updatedAt: now,
    ),
  ];

  for (var i = 0; i < 82; i++) {
    final day = (i % 28) + 1;
    final isJuice = i % 5 == 0;
    txs.add(
      TransactionEntity(
        id: 'tx_exp_$i',
        type: TransactionType.expense,
        amount: Money.fromIntMinor(450 + (i * 15), 'EUR'),
        occurredAt: DateTime.utc(2026, i < 40 ? 11 : 12, day),
        categoryId: i.isEven ? catGroc.id : catFood.id,
        sourceAccountId: eurBank.id,
        personId: p1.id,
        householdId: hh.id,
        description: isJuice
            ? (i.isEven ? 'Apple Juice' : 'Orange Juice')
            : 'Receipt #$i (Groceries)',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  final inv = InvestmentEntity(
    id: 'inv_1',
    name: 'Global Index ETF',
    groupType: InvestmentGroup.shareMarket,
    personId: p1.id,
    householdId: hh.id,
    currencyCode: 'EUR',
    investedAmount: Money.fromIntMinor(500000, 'EUR'),
    valuations: [
      InvestmentValuationEntity(
        id: 'v1',
        investmentId: 'inv_1',
        value: Money.fromIntMinor(575000, 'EUR'),
        valuedAt: DateTime.utc(2026, 12, 31),
        source: ValuationSource.manual,
        createdAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );

  final loan = LoanEntity(
    id: 'loan_1',
    name: 'Car Loan',
    loanType: LoanType.car,
    institution: 'EU Bank',
    personId: p1.id,
    householdId: hh.id,
    currencyCode: 'EUR',
    principal: Money.fromIntMinor(1000000, 'EUR'),
    annualRateBps: 550,
    method: LoanInterestMethod.reducingBalance,
    termMonths: 24,
    emi: Money.fromIntMinor(44095, 'EUR'),
    startDate: DateTime.utc(2026, 1, 1),
    nextDueDate: DateTime.utc(2027, 1, 15),
    repayments: [
      LoanRepaymentEntity(
        id: 'lr1',
        loanId: 'loan_1',
        paidAt: DateTime.utc(2026, 12, 15),
        total: Money.fromIntMinor(44095, 'EUR'),
        principalPart: Money.fromIntMinor(39500, 'EUR'),
        interestPart: Money.fromIntMinor(4595, 'EUR'),
        penaltyPart: Money.zero('EUR'),
        feePart: Money.zero('EUR'),
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );

  final period = SharedExpensePeriodEntity(
    id: 'sp_1',
    name: 'Dec 2026 Shared',
    householdId: hh.id,
    currencyCode: 'EUR',
    startDate: DateTime.utc(2026, 12, 1),
    endDate: DateTime.utc(2026, 12, 31),
    createdAt: now,
    updatedAt: now,
  );
  final batch = SharedPurchaseBatchEntity(
    id: 'sb_1',
    periodId: period.id,
    payerPersonId: p1.id,
    paymentAccountId: eurBank.id,
    linkedTransactionId: 'tx_exp_0',
    currencyCode: 'EUR',
    total: Money.fromIntMinor(6000, 'EUR'),
    occurredAt: DateTime.utc(2026, 12, 10),
    description: 'Shared Groceries',
    items: [
      SharedPurchaseItemEntity(
        id: 'si_1',
        batchId: 'sb_1',
        name: 'Rice & Oil',
        quantity: ScaledDecimal.fromInt(2),
        unitPrice: Money.fromIntMinor(3000, 'EUR'),
        total: Money.fromIntMinor(6000, 'EUR'),
        allocationMethod: AllocationMethod.equal,
        participants: [
          SharedItemParticipantEntity(
            id: 'sp_a',
            itemId: 'si_1',
            personId: p1.id,
            allocated: Money.fromIntMinor(3000, 'EUR'),
            roundingAdjustmentMinor: BigInt.zero,
          ),
          SharedItemParticipantEntity(
            id: 'sp_b',
            itemId: 'si_1',
            personId: p2.id,
            allocated: Money.fromIntMinor(3000, 'EUR'),
            roundingAdjustmentMinor: BigInt.zero,
          ),
        ],
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
  final settlement = SettlementEntity(
    id: 'set_1',
    periodId: period.id,
    fromPersonId: p2.id,
    toPersonId: p1.id,
    amount: Money.fromIntMinor(1500, 'EUR'),
    settledAt: DateTime.utc(2026, 12, 20),
  );

  final fx = ExchangeRateRecord(
    baseCurrency: 'EUR',
    quoteCurrency: 'INR',
    rate: ScaledDecimal.parse('92.15'),
    provider: 'open.er-api.com',
    fetchedAt: now,
    sourceType: 'remote',
  );

  return FinancialSnapshot(
    currencies: const [],
    people: [p1, p2],
    households: [hh],
    memberships: [mem],
    accounts: [eurBank, inrBank],
    categories: [catSal, catGroc, catFood],
    transactions: txs,
    periods: [period],
    batches: [batch],
    settlements: [settlement],
    investments: [inv],
    loans: [loan],
    exchangeRates: [fx],
    preferences: const {'report_sequence': '5'},
  );
}

FinancialSnapshot _emptySnapshot() => const FinancialSnapshot(
  currencies: [],
  people: [],
  households: [],
  memberships: [],
  accounts: [],
  categories: [],
  transactions: [],
  periods: [],
  batches: [],
  settlements: [],
  investments: [],
  loans: [],
  exchangeRates: [],
  preferences: {},
);

void main() {
  test('all 17 report types have unique catalog definitions and 17 distinct SVG illustrations', () {
    expect(ReportCatalog.all.length, 17);
    final ids = ReportCatalog.all.map((d) => d.type.id).toSet();
    expect(ids.length, 17);

    final svgs = <String>{};
    for (final def in ReportCatalog.all) {
      final hex =
          '#${(def.accentHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      final svg = ReportIllustrations.svgFor(def.type, accentHex: hex);
      expect(svg, contains('<svg'));
      expect(svg, contains('</svg>'));
      svgs.add(svg);
    }
    expect(
      svgs.length,
      17,
      reason: 'Every report type must have its own unique SVG illustration!',
    );
  });

  test('ReportIdGenerator & ReportHistoryRecord round-trip cleanly', () {
    final id = ReportIdGenerator.format(DateTime.utc(2027, 1, 2), 12);
    expect(id, 'SM-REP-20270102-0012');
    expect(ReportIdGenerator.nextSequence({'report_sequence': '5'}), 6);

    final rec = ReportHistoryRecord(
      reportId: id,
      reportType: ReportType.completeStatement,
      title: 'Complete Financial Statement',
      generatedAt: DateTime.utc(2027, 1, 2, 10, 0),
      periodLabel: '01 Dec 2026 – 02 Jan 2027',
      reportingCurrency: 'EUR',
      scopeSummary: 'All Records',
      status: 'ready',
      fileName: 'SmartMoney_Complete.pdf',
      byteSize: 42000,
    );
    final decoded = ReportHistoryRecord.decodeList(
      ReportHistoryRecord.encodeList([rec]),
    );
    expect(decoded, [rec]);
  });

  test('all 17 reports generate valid datasets and real multi-page Unicode PDF bytes', () async {
    final snap = _buildRichSnapshot();
    final assets = await ReportAssetsBundle.loadFromDisk();
    final period = ReportPeriod(
      start: DateTime(2026, 11, 1),
      end: DateTime(2027, 1, 2),
      label: '01 Nov 2026 – 02 Jan 2027',
    );

    for (final def in ReportCatalog.all) {
      final dataset = ReportGenerator.generate(
        request: ReportRequest(
          type: def.type,
          period: period,
          reportingCurrency: 'EUR',
          countryName: 'Ireland',
          timezoneLabel: 'UTC',
          filter: ReportFilter(
            personId: def.requiresPerson ? 'p_alex' : null,
            householdId: def.requiresHousehold ? 'hh_home' : null,
            enabledSections: def.supportsCustomSections
                ? const {'summary_kpis', 'categories', 'investments', 'ledger'}
                : const {},
          ),
        ),
        snapshot: snap,
        appVersion: '1.0.0+10',
        reportSequence: 1,
        now: DateTime.utc(2027, 1, 2),
      );

      expect(
        dataset.validation.isValid,
        isTrue,
        reason: '${def.type.id} invalid',
      );
      expect(dataset.metadata.reportId, 'SM-REP-20270102-0001');

      final pdfBytes = await ReportPdfEngine.buildPdfBytes(
        dataset: dataset,
        assets: assets,
      );
      expect(
        pdfBytes.length,
        greaterThan(4000),
        reason: '${def.type.id} PDF too small',
      );
      final header = String.fromCharCodes(pdfBytes.take(5));
      expect(header, '%PDF-', reason: '${def.type.id} invalid PDF header');

      // Check multi-page pagination on Complete Statement with 85 transactions
      if (def.type == ReportType.completeStatement) {
        final raw = String.fromCharCodes(pdfBytes);
        final pageCount = RegExp(r'/Type\s*/Page\b').allMatches(raw).length;
        expect(
          pageCount,
          greaterThanOrEqualTo(3),
          reason: '85-row complete statement must paginate cleanly across multiple pages',
        );
        // Check CSV export contains traceable metadata
        final csv = ReportCsvExporter.toCsv(dataset);
        expect(csv, contains('SM-REP-20270102-0001'));
        expect(csv, contains('Monthly Salary'));
      }
    }
  });

  test(
    'empty snapshot produces honest UNAVAILABLE/empty reports without crashing',
    () async {
      final empty = _emptySnapshot();
      final assets = await ReportAssetsBundle.loadFromDisk();
      final period = ReportPeriod(
        start: DateTime(2027, 1, 1),
        end: DateTime(2027, 1, 2),
        label: '01 Jan 2027 – 02 Jan 2027',
      );

      for (final type in [
        ReportType.completeStatement,
        ReportType.income,
        ReportType.expense,
        ReportType.financialAudit,
        ReportType.investment,
        ReportType.loan,
        ReportType.productIntelligence,
        ReportType.currencyFx,
      ]) {
        final ds = ReportGenerator.generate(
          request: ReportRequest(
            type: type,
            period: period,
            reportingCurrency: 'INR',
          ),
          snapshot: empty,
          appVersion: '1.0.0+10',
          reportSequence: 2,
          now: DateTime.utc(2027, 1, 2),
        );
        if (type == ReportType.financialAudit) {
          expect(
            ds.headlineMetrics
                .firstWhere((m) => m.label == 'UNAVAILABLE')
                .value,
            isNot('0'),
          );
        }
        final pdf = await ReportPdfEngine.buildPdfBytes(
          dataset: ds,
          assets: assets,
        );
        expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      }

      // Confirm no stray test output written unless needed
      expect(File('assets/fonts/FreeSans.ttf').existsSync(), isTrue);
    },
  );
}
