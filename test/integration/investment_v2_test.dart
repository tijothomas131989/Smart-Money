import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/logging/app_logger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_db.dart';

void main() {
  group('Investment v2 calculation engine', () {
    test('brokerage cost basis, break-even unit price, ROI & CAGR', () {
      final invested = Money.tryParse('10000', 'USD')!;
      final fees = Money.tryParse('50', 'USD')!;
      final current = Money.tryParse('12060', 'USD')!;
      final start = DateTime.utc(2026, 1, 1);
      final valued = DateTime.utc(2027, 1, 1); // 365 days

      final bd = FinancialEngine.calculateInvestmentBreakdown(
        investedAmount: invested,
        fees: fees,
        units: 100,
        currentValuation: current,
        startDate: start,
        valuationDate: valued,
        accountType: InvestmentAccountType.brokerage,
      );

      expect(bd.costBasis.toPlainString(), '10050.00');
      expect(bd.breakEvenUnitPrice, closeTo(100.50, 0.0001));
      expect(bd.hasValuation, isTrue);
      expect(bd.gainLoss!.toPlainString(), '2060.00');
      expect(bd.roiPercent, closeTo(20.60, 0.01));
      expect(bd.netGainAfterFees!.toPlainString(), '2010.00');
      expect(bd.netRoiAfterFeesPercent, closeTo(20.00, 0.01));
      expect(bd.cagrPercent, closeTo(20.00, 0.05));
      expect(bd.projectedMaturityValue, isNull);
    });

    test('savings FD quarterly compounding + TDS tax withholding', () {
      final invested = Money.tryParse('100000', 'INR')!;
      final bd = FinancialEngine.calculateInvestmentBreakdown(
        investedAmount: invested,
        startDate: DateTime.utc(2026, 1, 1),
        tenureMonths: 12,
        expectedRateBps: 800, // 8.00% p.a.
        compoundingFrequency: PaymentFrequency.quarterly,
        accountType: InvestmentAccountType.savingsFd,
        tdsTaxPct: 10.0,
      );

      // A = 100000 * (1 + 0.08/4)^4 = 108243.216 -> 108243.22
      expect(bd.hasValuation, isFalse);
      expect(bd.projectedTotalContributed!.toPlainString(), '100000.00');
      expect(
        bd.projectedMaturityValue!.toDisplayDouble(),
        closeTo(108243.22, 0.05),
      );
      expect(
        bd.projectedInterestOrReturn!.toDisplayDouble(),
        closeTo(8243.22, 0.05),
      );
      expect(bd.projectedTaxWithheld!.toDisplayDouble(), closeTo(824.32, 0.05));
      expect(
        bd.projectedAfterTaxReturn!.toDisplayDouble(),
        closeTo(7418.89, 0.05),
      );
      expect(bd.maturityDate, DateTime.utc(2027, 1, 1));
    });

    test('retirement lump sum + recurring monthly contribution projection', () {
      final invested = Money.tryParse('50000', 'INR')!;
      final bd = FinancialEngine.calculateInvestmentBreakdown(
        investedAmount: invested,
        startDate: DateTime.utc(2026, 1, 1),
        tenureMonths: 12,
        expectedRateBps: 1200, // 12% p.a.
        compoundingFrequency: PaymentFrequency.monthly,
        accountType: InvestmentAccountType.retirement,
        periodicContribution: 1000,
        contributionFrequency: PaymentFrequency.monthly,
      );

      // Total contributed = 50000 + 12*1000 = 62000
      expect(bd.projectedTotalContributed!.toPlainString(), '62000.00');
      // Lump FV = 50000 * (1.01)^12 = 56341.25
      // Annuity FV = 1000 * ((1.01)^12 - 1) / 0.01 = 12682.50
      // Total FV = 69023.75
      expect(
        bd.projectedMaturityValue!.toDisplayDouble(),
        closeTo(69023.75, 0.50),
      );
    });

    test('charitable contribution calculates tax deduction and stays excluded from net worth', () {
      final amount = Money.tryParse('10000', 'INR')!;
      final bd = FinancialEngine.calculateInvestmentBreakdown(
        investedAmount: amount,
        accountType: InvestmentAccountType.charitable,
        isCharity: true,
        taxDeductible: true,
        deductionPercent: 50,
      );

      expect(bd.estimatedTaxDeduction!.toPlainString(), '5000.00');
      expect(bd.projectedMaturityValue, isNull);

      final charity = InvestmentEntity(
        id: 'c1',
        name: 'Food Relief NGO',
        groupType: InvestmentGroup.nonProfitable,
        accountType: InvestmentAccountType.charitable,
        currencyCode: 'INR',
        investedAmount: amount,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      expect(charity.isCharity, isTrue);

      final nw = FinancialEngine.calculateNetWorth(
        reportingCurrency: 'INR',
        accountBalances: const [],
        investments: [charity],
        loanPositions: const [],
        sharedBalancesForScope: const [],
        rates: const [],
      );
      expect(nw.investmentAssets.isZero, isTrue);
    });
  });

  group('Investment v2 SQLite schema v3 persistence', () {
    late AppDatabase appDb;
    late SqliteSmartMoneyRepository repo;

    setUp(() async {
      appDb = await openTestDatabase();
      repo = SqliteSmartMoneyRepository(appDb: appDb, logger: AppLogger());
    });

    tearDown(() async {
      await appDb.close();
    });

    test('round-trips all 7 account types, details_json, edit, and funding tx with fees', () async {
      expect(appDb.schemaVersion, 3);

      final accRes = await repo.saveAccount(
        name: 'Primary Bank',
        type: AccountType.bank,
        currencyCode: 'INR',
        openingBalance: Money.tryParse('500000', 'INR')!,
        ownerPersonIds: const [],
      );
      final bankId = accRes.valueOrNull!.id;

      // 1. Brokerage with funding transaction (invested + fees deducted!)
      final brkRes = await repo.saveInvestment(
        name: 'Nifty 50 ETF',
        groupType: InvestmentGroup.shareMarket,
        accountType: InvestmentAccountType.brokerage,
        institution: 'Zerodha',
        accountNumber: 'DEMAT-1234',
        countryName: 'India',
        accountId: bankId,
        currencyCode: 'INR',
        investedAmount: Money.tryParse('25000', 'INR')!,
        fees: Money.tryParse('120', 'INR')!,
        units: 100,
        unitPrice: Money.tryParse('250', 'INR')!,
        startDate: DateTime.utc(2026, 1, 15),
        riskLevel: InvestmentRiskLevel.high,
        details: const InvestmentDetails(
          assetSubtype: 'ETF',
          tickerSymbol: 'NIFTYBEES',
          exchange: 'NSE',
          dividendYieldPct: 1.2,
          taxStatus: 'Long-Term Capital Gains',
          nomineeName: 'Spouse',
        ),
        initialValuation: Money.tryParse('27500', 'INR')!,
        recordFundingTransaction: true,
      );
      expect(brkRes.isSuccess, isTrue);

      // 2. Retirement
      await repo.saveInvestment(
        name: 'PPF Account',
        groupType: InvestmentGroup.retirement,
        accountType: InvestmentAccountType.retirement,
        institution: 'SBI',
        countryName: 'India',
        currencyCode: 'INR',
        investedAmount: Money.tryParse('150000', 'INR')!,
        expectedRateBps: 710,
        tenureMonths: 180,
        compoundingFrequency: PaymentFrequency.annual,
        details: const InvestmentDetails(
          schemeName: 'PPF',
          taxBenefitSection: '80C',
          periodicContribution: 12500,
          contributionFrequency: 'monthly',
        ),
      );

      // 3. Crypto
      await repo.saveInvestment(
        name: 'Bitcoin Cold Vault',
        groupType: InvestmentGroup.crypto,
        accountType: InvestmentAccountType.cryptoWallet,
        institution: 'Ledger',
        countryName: 'United States',
        currencyCode: 'USD',
        investedAmount: Money.tryParse('5000', 'USD')!,
        units: 0.05,
        riskLevel: InvestmentRiskLevel.veryHigh,
        details: const InvestmentDetails(
          coinSymbol: 'BTC',
          network: 'Bitcoin',
          walletType: 'Hardware Wallet',
          walletAddressHint: '...9f3a',
        ),
      );

      // 4. Savings / FD
      await repo.saveInvestment(
        name: 'HDFC 1Y FD',
        groupType: InvestmentGroup.fixedDeposit,
        accountType: InvestmentAccountType.savingsFd,
        institution: 'HDFC Bank',
        accountNumber: 'FD-9988',
        countryName: 'India',
        currencyCode: 'INR',
        investedAmount: Money.tryParse('100000', 'INR')!,
        expectedRateBps: 725,
        tenureMonths: 12,
        startDate: DateTime.utc(2026, 6, 1),
        compoundingFrequency: PaymentFrequency.quarterly,
        riskLevel: InvestmentRiskLevel.low,
        details: const InvestmentDetails(
          depositSubtype: 'Fixed Deposit',
          tdsTaxPct: 10,
          autoRenew: true,
        ),
      );

      // 5. Physical Gold
      await repo.saveInvestment(
        name: '24K Gold Coin',
        groupType: InvestmentGroup.preciousMetals,
        accountType: InvestmentAccountType.cashPhysical,
        countryName: 'India',
        currencyCode: 'INR',
        investedAmount: Money.tryParse('70000', 'INR')!,
        units: 10,
        details: const InvestmentDetails(
          assetSubtype: 'Gold',
          unitLabel: 'g',
          purityOrGrade: '24K 999',
          locationOrStorage: 'Bank Locker',
          documentDetails: 'Assay Cert #A102',
        ),
      );

      // 6. Charitable
      await repo.saveInvestment(
        name: 'Education Relief',
        groupType: InvestmentGroup.charity,
        accountType: InvestmentAccountType.charitable,
        countryName: 'India',
        currencyCode: 'INR',
        investedAmount: Money.tryParse('10000', 'INR')!,
        details: const InvestmentDetails(
          recipientOrg: 'Care Trust',
          registrationId: '80G-4412',
          purpose: 'Scholarships',
          taxDeductible: true,
          deductionPercent: 50,
          isRecurring: true,
        ),
      );

      // 7. Business / Venture
      await repo.saveInvestment(
        name: 'Coffee Roastery',
        groupType: InvestmentGroup.profitableVenture,
        accountType: InvestmentAccountType.businessVenture,
        countryName: 'India',
        currencyCode: 'INR',
        investedAmount: Money.tryParse('200000', 'INR')!,
        details: const InvestmentDetails(
          entityName: 'BeanCraft LLP',
          equityPercent: 15,
          role: 'Silent Partner',
          revenueSharePct: 10,
          agreementDetails: 'Deed signed 2026',
        ),
      );

      final snap = (await repo.loadSnapshot()).valueOrNull!;
      expect(snap.investments.length, 7);

      final brk = snap.investments.firstWhere((i) => i.name == 'Nifty 50 ETF');
      expect(brk.effectiveAccountType, InvestmentAccountType.brokerage);
      expect(brk.institution, 'Zerodha');
      expect(brk.accountNumber, 'DEMAT-1234');
      expect(brk.fees!.toPlainString(), '120.00');
      expect(brk.units, 100);
      expect(brk.details!.tickerSymbol, 'NIFTYBEES');
      expect(brk.details!.exchange, 'NSE');
      expect(brk.valuations.length, 1);

      // Funding tx should equal 25000 + 120 = 25120
      final fundTx = snap.transactions.firstWhere(
        (t) => t.linkedInvestmentId == brk.id,
      );
      expect(fundTx.amount.toPlainString(), '25120.00');

      final fd = snap.investments.firstWhere((i) => i.name == 'HDFC 1Y FD');
      expect(fd.maturityDate, DateTime.utc(2027, 6, 1));
      expect(fd.details!.autoRenew, isTrue);
      expect(fd.details!.tdsTaxPct, 10);

      final gold = snap.investments.firstWhere(
        (i) => i.name == '24K Gold Coin',
      );
      expect(gold.details!.purityOrGrade, '24K 999');
      expect(gold.details!.unitLabel, 'g');

      // In-place edit updates metadata without wiping valuation history
      final updRes = await repo.saveInvestment(
        id: brk.id,
        name: 'Nifty 50 ETF (Updated)',
        groupType: brk.groupType,
        accountType: brk.effectiveAccountType,
        institution: 'Zerodha Coin',
        accountNumber: brk.accountNumber,
        countryName: brk.countryName,
        currencyCode: brk.currencyCode,
        investedAmount: brk.investedAmount,
        fees: brk.fees,
        units: 105,
        details: brk.details,
      );
      expect(updRes.isSuccess, isTrue);

      final snap2 = (await repo.loadSnapshot()).valueOrNull!;
      final brk2 = snap2.investments.firstWhere((i) => i.id == brk.id);
      expect(brk2.name, 'Nifty 50 ETF (Updated)');
      expect(brk2.institution, 'Zerodha Coin');
      expect(brk2.units, 105);
      expect(brk2.valuations.length, 1);
    });

    test('migrates legacy v2 investments table cleanly to v3', () async {
      sqfliteFfiInit();
      final tmpDir = await Directory.systemTemp.createTemp('sm_inv_mig_');
      final dbPath = '${tmpDir.path}/legacy_v2.db';
      try {
        final legacyDb = await databaseFactoryFfi.openDatabase(dbPath);
        await legacyDb.execute('''
          CREATE TABLE currencies (
            code TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            symbol TEXT NOT NULL,
            precision INTEGER NOT NULL,
            is_common INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await legacyDb.insert('currencies', {
          'code': 'INR',
          'name': 'Indian Rupee',
          'symbol': '₹',
          'precision': 2,
          'is_common': 1,
        });
        await legacyDb.execute('''
          CREATE TABLE app_preferences (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await legacyDb.execute('''
          CREATE TABLE categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            kind TEXT NOT NULL,
            icon_key TEXT NOT NULL DEFAULT 'category',
            is_system INTEGER NOT NULL DEFAULT 0,
            is_archived INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL
          )
        ''');
        await legacyDb.execute('''
          CREATE TABLE investments (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            group_type TEXT NOT NULL,
            account_id TEXT,
            person_id TEXT,
            household_id TEXT,
            currency_code TEXT NOT NULL,
            invested_minor TEXT NOT NULL,
            notes TEXT,
            status TEXT NOT NULL DEFAULT 'active',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await legacyDb.insert('investments', {
          'id': 'legacy-1',
          'name': 'Old Shares',
          'group_type': 'share_market',
          'currency_code': 'INR',
          'invested_minor': '500000',
          'status': 'active',
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        });
        await legacyDb.execute('PRAGMA user_version = 2');
        await legacyDb.close();

        final migrated = await AppDatabase.openWithFactory(
          factory: databaseFactoryFfi,
          filePath: dbPath,
        );
        try {
          expect(migrated.schemaVersion, 3);
          final info = await migrated.db.rawQuery(
            'PRAGMA table_info(investments)',
          );
          final colNames = {for (final r in info) r['name'] as String};
          expect(
            colNames,
            containsAll([
              'account_type',
              'institution',
              'account_number',
              'country_name',
              'fees_minor',
              'units',
              'unit_price_minor',
              'start_date',
              'tenure_months',
              'maturity_date',
              'expected_rate_bps',
              'compounding_frequency',
              'payout_frequency',
              'risk_level',
              'details_json',
            ]),
          );
          final rows = await migrated.db.query(
            'investments',
            where: 'id = ?',
            whereArgs: ['legacy-1'],
          );
          expect(rows.length, 1);
          expect(rows.first['name'], 'Old Shares');
          expect(rows.first['account_type'], 'other');
          expect(rows.first['compounding_frequency'], 'quarterly');
          expect(rows.first['payout_frequency'], 'at_maturity');
          expect(rows.first['risk_level'], 'moderate');
        } finally {
          await migrated.close();
        }
      } finally {
        if (tmpDir.existsSync()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });
  });
}
