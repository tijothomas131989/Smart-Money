import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/logging/app_logger.dart';

import '../helpers/test_db.dart';

void main() {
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

  test('cross-currency transfer with fee posts balanced legs, passes audit, and reverses atomically', () async {
    final eurAcc = (await repo.saveAccount(
      name: 'EU Checking',
      type: AccountType.bank,
      currencyCode: 'EUR',
      openingBalance: Money.fromIntMinor(100000, 'EUR'), // 1,000.00 EUR
      ownerPersonIds: const [],
    )).valueOrNull!;
    final inrAcc = (await repo.saveAccount(
      name: 'India NRE',
      type: AccountType.bank,
      currencyCode: 'INR',
      openingBalance: Money.fromIntMinor(500000, 'INR'), // 5,000.00 INR
      ownerPersonIds: const [],
    )).valueOrNull!;

    final txRes = await repo.createTransaction(
      type: TransactionType.transfer,
      amount: Money.fromIntMinor(10000, 'EUR'), // 100.00 EUR
      destinationAmount: Money.fromIntMinor(920000, 'INR'), // 9,200.00 INR
      transferFee: Money.fromIntMinor(250, 'EUR'), // 2.50 EUR fee
      occurredAt: DateTime.utc(2027, 1, 2),
      sourceAccountId: eurAcc.id,
      destinationAccountId: inrAcc.id,
      description: 'Remittance home',
      idempotencyKey: 'fx-test-1',
    );
    expect(txRes.isSuccess, isTrue, reason: txRes.failureOrNull?.message);

    // Verify exact balances
    final snap1 = (await repo.loadSnapshot()).valueOrNull!;
    final eurBal1 = FinancialEngine.calculateAccountBalance(
      account: snap1.accounts.firstWhere((a) => a.id == eurAcc.id),
      allTransactions: snap1.transactions,
    );
    final inrBal1 = FinancialEngine.calculateAccountBalance(
      account: snap1.accounts.firstWhere((a) => a.id == inrAcc.id),
      allTransactions: snap1.transactions,
    );
    expect(eurBal1.currentBalance.minorUnits, BigInt.from(89750)); // 897.50
    expect(
      inrBal1.currentBalance.minorUnits,
      BigInt.from(1420000),
    ); // 14,200.00

    // Verify 12-check financial audit passes ledger_integrity, currency_integrity & transfer_classification
    final audit = FinancialEngine.runFinancialAudit(
      runId: 'test-fx-audit',
      accounts: snap1.accounts,
      transactions: snap1.transactions,
      loans: snap1.loans,
      periods: snap1.periods,
      batches: snap1.batches,
      settlements: snap1.settlements,
      exchangeRates: snap1.exchangeRates,
      databaseIntegrityOk: true,
      databaseIntegrityMessage: 'ok',
      now: DateTime.utc(2027, 1, 2),
    );
    for (final key in [
      'ledger_integrity',
      'currency_integrity',
      'transfer_classification',
    ]) {
      final f = audit.findings.firstWhere((x) => x.checkKey == key);
      expect(f.status, AuditStatus.pass, reason: '$key: ${f.summary}');
    }

    // Atomic reversal of the IN leg reverses OUT + IN + FEE legs
    final inLeg = snap1.transactions.firstWhere(
      (t) => t.idempotencyKey == 'fxfer:fx-test-1:in',
    );
    final revRes = await repo.reverseTransaction(
      id: inLeg.id,
      reason: 'Bank cancelled transfer',
    );
    expect(revRes.isSuccess, isTrue);

    final snap2 = (await repo.loadSnapshot()).valueOrNull!;
    final eurBal2 = FinancialEngine.calculateAccountBalance(
      account: snap2.accounts.firstWhere((a) => a.id == eurAcc.id),
      allTransactions: snap2.transactions,
    );
    final inrBal2 = FinancialEngine.calculateAccountBalance(
      account: snap2.accounts.firstWhere((a) => a.id == inrAcc.id),
      allTransactions: snap2.transactions,
    );
    expect(eurBal2.currentBalance.minorUnits, BigInt.from(100000));
    expect(inrBal2.currentBalance.minorUnits, BigInt.from(500000));
  });

  test('cross-currency loan repayment from EUR bank to INR loan with fee updates & reverses cleanly', () async {
    final eurAcc = (await repo.saveAccount(
      name: 'EU Bank',
      type: AccountType.bank,
      currencyCode: 'EUR',
      openingBalance: Money.fromIntMinor(50000, 'EUR'), // 500.00 EUR
      ownerPersonIds: const [],
    )).valueOrNull!;
    final inrLoan = (await repo.saveLoan(
      name: 'Home Loan',
      loanType: LoanType.house,
      currencyCode: 'INR',
      principal: Money.fromIntMinor(1000000, 'INR'), // 10,000.00 INR
      annualRateBps: 850,
      method: LoanInterestMethod.reducingBalance,
      termMonths: 12,
      startDate: DateTime.utc(2026, 1, 1),
    )).valueOrNull!;

    final repRes = await repo.recordLoanRepayment(
      loanId: inrLoan.id,
      paymentAccountId: eurAcc.id,
      paidAt: DateTime.utc(2027, 1, 2),
      total: Money.fromIntMinor(460000, 'INR'), // 4,600.00 INR credited
      principalPart: Money.fromIntMinor(460000, 'INR'),
      interestPart: Money.zero('INR'),
      penaltyPart: Money.zero('INR'),
      feePart: Money.zero('INR'),
      paymentAccountAmount: Money.fromIntMinor(5000, 'EUR'), // 50.00 EUR sent
      transferFee: Money.fromIntMinor(150, 'EUR'), // 1.50 EUR fee
      idempotencyKey: 'loan-fx-1',
    );
    expect(repRes.isSuccess, isTrue, reason: repRes.failureOrNull?.message);

    final snap1 = (await repo.loadSnapshot()).valueOrNull!;
    final eurBal1 = FinancialEngine.calculateAccountBalance(
      account: snap1.accounts.firstWhere((a) => a.id == eurAcc.id),
      allTransactions: snap1.transactions,
    );
    final loanPos1 = FinancialEngine.calculateLoanPosition(
      snap1.loans.firstWhere((l) => l.id == inrLoan.id),
    );
    expect(eurBal1.currentBalance.minorUnits, BigInt.from(44850)); // 448.50 EUR
    expect(
      loanPos1.remainingPrincipal.minorUnits,
      BigInt.from(540000),
    ); // 5,400.00 INR

    // Reverse repayment restores both EUR bank and INR loan remaining principal
    final revRes = await repo.reverseLoanRepayment(
      id: repRes.valueOrNull!.id,
      reason: 'Entered wrong date',
    );
    expect(revRes.isSuccess, isTrue);

    final snap2 = (await repo.loadSnapshot()).valueOrNull!;
    final eurBal2 = FinancialEngine.calculateAccountBalance(
      account: snap2.accounts.firstWhere((a) => a.id == eurAcc.id),
      allTransactions: snap2.transactions,
    );
    final loanPos2 = FinancialEngine.calculateLoanPosition(
      snap2.loans.firstWhere((l) => l.id == inrLoan.id),
    );
    expect(eurBal2.currentBalance.minorUnits, BigInt.from(50000));
    expect(loanPos2.remainingPrincipal.minorUnits, BigInt.from(1000000));
  });
}
