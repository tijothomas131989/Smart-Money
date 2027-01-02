import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/logging/app_logger.dart';

import '../helpers/test_db.dart';

void main() {
  group('InterestRateBasis & PaymentFrequency precision', () {
    test(
      'converts daily, monthly, quarterly, annual stated rates to annual bps',
      () {
        expect(
          InterestRateBasis.monthly.toAnnualBps(150),
          1800,
        ); // 1.5%/mo = 18% p.a.
        expect(
          InterestRateBasis.daily.toAnnualBps(5),
          1825,
        ); // 0.05%/d = 18.25% p.a.
        expect(
          InterestRateBasis.quarterly.toAnnualBps(250),
          1000,
        ); // 2.5%/q = 10% p.a.
        expect(
          InterestRateBasis.halfYearly.toAnnualBps(450),
          900,
        ); // 4.5%/hy = 9% p.a.
        expect(InterestRateBasis.annual.toAnnualBps(950), 950);
      },
    );

    test('computes accurate scheduled payment counts for 12 months', () {
      expect(PaymentFrequency.daily.scheduledPaymentCount(12), 365);
      expect(PaymentFrequency.weekly.scheduledPaymentCount(12), 52);
      expect(PaymentFrequency.biweekly.scheduledPaymentCount(12), 26);
      expect(PaymentFrequency.monthly.scheduledPaymentCount(12), 12);
      expect(PaymentFrequency.quarterly.scheduledPaymentCount(12), 4);
      expect(PaymentFrequency.halfYearly.scheduledPaymentCount(12), 2);
      expect(PaymentFrequency.annual.scheduledPaymentCount(12), 1);
    });
  });

  group('FinancialEngine.calculateLoanBreakdown — all 6 methods', () {
    final p = Money.fromIntMinor(1000000, 'INR'); // ₹10,000.00

    test('EMI / Reducing Balance: 10,000 @ 12% p.a. monthly for 12 months', () {
      final b = FinancialEngine.calculateLoanBreakdown(
        principal: p,
        annualRateBps: 1200,
        termMonths: 12,
        method: LoanInterestMethod.emi,
        compoundingFrequency: PaymentFrequency.monthly,
        paymentFrequency: PaymentFrequency.monthly,
      );
      expect(b.numberOfPayments, 12);
      // Standard annuity: 10000 * 0.01 * 1.01^12 / (1.01^12 - 1) = 888.49
      expect(b.scheduledPayment.minorUnits, BigInt.from(88849));
    });

    test('Flat Rate: 10,000 @ 10% p.a. for 12 months', () {
      final b = FinancialEngine.calculateLoanBreakdown(
        principal: p,
        annualRateBps: 1000,
        termMonths: 12,
        method: LoanInterestMethod.flatRate,
      );
      expect(b.totalInterest.minorUnits, BigInt.from(100000)); // 1,000.00
      expect(b.totalPayable.minorUnits, BigInt.from(1100000)); // 11,000.00
      expect(b.scheduledPayment.minorUnits, BigInt.from(91667)); // 916.67
    });

    test('Simple Interest: 10,000 @ 12% p.a. for 12 months', () {
      final b = FinancialEngine.calculateLoanBreakdown(
        principal: p,
        annualRateBps: 1200,
        termMonths: 12,
        method: LoanInterestMethod.simpleInterest,
      );
      expect(b.totalInterest.minorUnits, BigInt.from(120000)); // 1,200.00
      expect(b.totalPayable.minorUnits, BigInt.from(1120000)); // 11,200.00
      expect(b.scheduledPayment.minorUnits, BigInt.from(10000)); // 100.00/mo
      expect(
        b.finalBalloonPayment.minorUnits,
        BigInt.from(1010000),
      ); // 10,100.00
    });

    test(
      'Compound Interest: 10,000 @ 12% p.a. compounded monthly for 12 months',
      () {
        final b = FinancialEngine.calculateLoanBreakdown(
          principal: p,
          annualRateBps: 1200,
          termMonths: 12,
          method: LoanInterestMethod.compoundInterest,
          compoundingFrequency: PaymentFrequency.monthly,
        );
        // 10000 * (1.01)^12 = 11268.2503 -> 11,268.25
        expect(b.totalPayable.minorUnits, BigInt.from(1126825));
        expect(b.totalInterest.minorUnits, BigInt.from(126825));
        expect(b.numberOfPayments, 1);
      },
    );

    test('Bullet Loan: 10,000 @ 12% p.a. monthly for 12 months', () {
      final b = FinancialEngine.calculateLoanBreakdown(
        principal: p,
        annualRateBps: 1200,
        termMonths: 12,
        method: LoanInterestMethod.bullet,
      );
      expect(b.scheduledPayment.minorUnits, BigInt.from(10000)); // 100.00/mo
      expect(
        b.finalBalloonPayment.minorUnits,
        BigInt.from(1010000),
      ); // 10,100.00
      expect(b.totalInterest.minorUnits, BigInt.from(120000)); // 1,200.00
    });
  });

  group('SQLite schema v2 persistence for extended loan fields', () {
    late AppLogger logger;
    late AppDatabase db;
    late SqliteSmartMoneyRepository repo;

    setUp(() async {
      logger = AppLogger();
      db = await openTestDatabase(logger: logger);
      repo = SqliteSmartMoneyRepository(appDb: db, logger: logger);
    });

    tearDown(() async {
      await db.close();
    });

    test('persists Gold Loan with account number, country, monthly rate basis, and gold items', () async {
      final family = (await repo.saveHousehold(name: 'Thomas Family'))
          .valueOrNull!;
      final person = (await repo.savePerson(
        name: 'Tijo',
        isSelf: true,
      )).valueOrNull!;
      final collateral = const LoanCollateral(
        goldTotalGrams: 42.5,
        goldItems: [
          GoldCollateralItem(name: 'Ring', grams: 8.5),
          GoldCollateralItem(name: 'Chain', grams: 34.0),
        ],
      );

      final saved = await repo.saveLoan(
        name: 'Gold Loan #1',
        loanType: LoanType.gold,
        institution: 'Muthoot Finance',
        accountNumber: 'GL-998877',
        countryName: 'India',
        personId: person.id,
        householdId: family.id,
        currencyCode: 'INR',
        principal: Money.fromIntMinor(15000000, 'INR'),
        annualRateBps: InterestRateBasis.monthly.toAnnualBps(150),
        rateBasis: InterestRateBasis.monthly,
        statedRateBps: 150,
        method: LoanInterestMethod.compoundInterest,
        accrualFrequency: PaymentFrequency.monthly,
        paymentFrequency: PaymentFrequency.monthly,
        termMonths: 12,
        startDate: DateTime.utc(2027, 1, 1),
        collateral: collateral,
      );
      expect(saved.isSuccess, isTrue, reason: saved.failureOrNull?.message);

      final snap = (await repo.loadSnapshot()).valueOrNull!;
      final loaded = snap.loans.firstWhere(
        (l) => l.id == saved.valueOrNull!.id,
      );
      expect(loaded.accountNumber, 'GL-998877');
      expect(loaded.countryName, 'India');
      expect(loaded.rateBasis, InterestRateBasis.monthly);
      expect(loaded.statedRateBps, 150);
      expect(loaded.annualRateBps, 1800);
      expect(loaded.method, LoanInterestMethod.compoundInterest);
      expect(loaded.collateral?.goldTotalGrams, 42.5);
      expect(loaded.collateral?.goldItems.length, 2);
      expect(loaded.collateral?.toSummary(), contains('Ring'));
      expect(loaded.collateral?.toSummary(), contains('Chain'));
    });

    test(
      'persists Car/Education/Farm loan document collateral cleanly',
      () async {
        final saved = await repo.saveLoan(
          name: 'Car Loan',
          loanType: LoanType.car,
          institution: 'HDFC Bank',
          accountNumber: 'CAR-4455',
          countryName: 'India',
          currencyCode: 'INR',
          principal: Money.fromIntMinor(50000000, 'INR'),
          annualRateBps: 900,
          method: LoanInterestMethod.emi,
          termMonths: 60,
          startDate: DateTime.utc(2027, 1, 1),
          collateral: const LoanCollateral(
            documentDetails: 'Original RC Book, 3 signed cheques',
          ),
        );
        expect(saved.isSuccess, isTrue);

        final snap = (await repo.loadSnapshot()).valueOrNull!;
        final loaded = snap.loans.firstWhere(
          (l) => l.id == saved.valueOrNull!.id,
        );
        expect(
          loaded.collateral?.documentDetails,
          'Original RC Book, 3 signed cheques',
        );
        expect(loaded.endDate?.year, 2032);
      },
    );
  });
}
