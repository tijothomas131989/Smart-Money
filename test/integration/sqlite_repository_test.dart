import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/finance/repository_contract.dart';
import 'package:smart_money/core/finance/scaled_decimal.dart';
import 'package:smart_money/core/logging/app_logger.dart';
import 'package:smart_money/core/security/security_service.dart';

import '../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late SqliteSmartMoneyRepository repo;
  late AppLogger logger;

  setUp(() async {
    logger = AppLogger();
    db = await openTestDatabase(logger: logger);
    repo = SqliteSmartMoneyRepository(appDb: db, logger: logger);
  });

  tearDown(() async {
    await db.close();
  });

  test('full end-to-end accounting, shared expenses, settlement, loan, audit & encrypted backup flow', () async {
    // 1. Save People (separate from household membership)
    final p1 = (await repo.savePerson(name: 'Asha', isSelf: true)).valueOrNull!;
    final p2 = (await repo.savePerson(name: 'Rahul')).valueOrNull!;
    final p3 = (await repo.savePerson(name: 'Vikram')).valueOrNull!;

    // 2. Household + membership history
    final hh = (await repo.saveHousehold(name: 'Flat 302')).valueOrNull!;
    expect(
      (await repo.addHouseholdMember(
        householdId: hh.id,
        personId: p1.id,
      )).isSuccess,
      isTrue,
    );
    expect(
      (await repo.addHouseholdMember(
        householdId: hh.id,
        personId: p2.id,
      )).isSuccess,
      isTrue,
    );

    // 3. Create Accounts
    final bank = (await repo.saveAccount(
      name: 'Main Bank',
      type: AccountType.bank,
      currencyCode: 'INR',
      openingBalance: Money.parse('10000', 'INR'),
      ownerPersonIds: [p1.id],
    )).valueOrNull!;
    final cash = (await repo.saveAccount(
      name: 'Cash Wallet',
      type: AccountType.cash,
      currencyCode: 'INR',
      openingBalance: Money.parse('2000', 'INR'),
      ownerPersonIds: [p1.id],
    )).valueOrNull!;

    // 4. Income, Expense, and Transfer (transfer must NOT count as income/expense)
    expect(
      (await repo.createTransaction(
        type: TransactionType.income,
        amount: Money.parse('50000', 'INR'),
        occurredAt: DateTime.utc(2027, 1, 2),
        destinationAccountId: bank.id,
        description: 'Monthly Salary',
        idempotencyKey: 'sal-1',
      )).isSuccess,
      isTrue,
    );
    // Duplicate submission blocked by idempotency key!
    expect(
      (await repo.createTransaction(
        type: TransactionType.income,
        amount: Money.parse('50000', 'INR'),
        occurredAt: DateTime.utc(2027, 1, 2),
        destinationAccountId: bank.id,
        description: 'Monthly Salary',
        idempotencyKey: 'sal-1',
      )).isFailure,
      isTrue,
    );
    expect(
      (await repo.createTransaction(
        type: TransactionType.transfer,
        amount: Money.parse('5000', 'INR'),
        occurredAt: DateTime.utc(2027, 1, 3),
        sourceAccountId: bank.id,
        destinationAccountId: cash.id,
        description: 'ATM Withdrawal',
      )).isSuccess,
      isTrue,
    );

    // 5. Shared Expense Period & Multi-item batch with DIFFERENT participants per item!
    final period = (await repo.saveSharedPeriod(
      name: 'Jan 2027 Flat',
      householdId: hh.id,
      currencyCode: 'INR',
      startDate: DateTime.utc(2027, 1, 1),
      endDate: DateTime.utc(2027, 1, 31),
    )).valueOrNull!;

    // Asha pays 900 total: Milk 300 shared by Asha/Rahul/Vikram (100 each), Cleaning 600 shared by Asha/Rahul (300 each)
    final batch = (await repo.createSharedPurchaseBatch(
      periodId: period.id,
      payerPersonId: p1.id,
      paymentAccountId: bank.id,
      currencyCode: 'INR',
      occurredAt: DateTime.utc(2027, 1, 4),
      description: 'Groceries & Cleaning',
      householdId: hh.id,
      items: [
        SharedItemDraft(
          name: 'Milk',
          quantity: ScaledDecimal.fromInt(3),
          unitPrice: Money.parse('100', 'INR'),
          total: Money.parse('300', 'INR'),
          allocationMethod: AllocationMethod.equal,
          participants: [
            SharedItemParticipantDraft(personId: p1.id),
            SharedItemParticipantDraft(personId: p2.id),
            SharedItemParticipantDraft(personId: p3.id),
          ],
        ),
        SharedItemDraft(
          name: 'Cleaning Supplies',
          quantity: ScaledDecimal.fromInt(2),
          unitPrice: Money.parse('300', 'INR'),
          total: Money.parse('600', 'INR'),
          allocationMethod: AllocationMethod.equal,
          participants: [
            SharedItemParticipantDraft(personId: p1.id),
            SharedItemParticipantDraft(personId: p2.id),
          ],
        ),
      ],
    )).valueOrNull!;
    expect(batch.total.toPlainString(), '900.00');

    // 6. Partial Settlement: Rahul pays Asha 150 into Main Bank (must NOT count as income!)
    final settlement = (await repo.recordSettlement(
      periodId: period.id,
      fromPersonId: p2.id,
      toPersonId: p1.id,
      amount: Money.parse('150', 'INR'),
      destinationAccountId: bank.id,
      settledAt: DateTime.utc(2027, 1, 5),
    )).valueOrNull!;
    expect(settlement.amount.toPlainString(), '150.00');

    // 7. Loan + Split Repayment (auto-closes when principal paid >= original)
    final loan = (await repo.saveLoan(
      name: 'Bike Loan',
      loanType: LoanType.car,
      currencyCode: 'INR',
      principal: Money.parse('10000', 'INR'),
      annualRateBps: 1000,
      method: LoanInterestMethod.reducingBalance,
      termMonths: 12,
      startDate: DateTime.utc(2027, 1, 1),
    )).valueOrNull!;
    final rep = (await repo.recordLoanRepayment(
      loanId: loan.id,
      paymentAccountId: bank.id,
      paidAt: DateTime.utc(2027, 1, 6),
      total: Money.parse('10500', 'INR'),
      principalPart: Money.parse('10000', 'INR'),
      interestPart: Money.parse('500', 'INR'),
      penaltyPart: Money.zero('INR'),
      feePart: Money.zero('INR'),
    )).valueOrNull!;

    // 8. Verify Snapshot Accounting Invariants
    final snap = (await repo.loadSnapshot()).valueOrNull!;
    final bankBal = FinancialEngine.calculateAccountBalance(
      account: bank,
      allTransactions: snap.transactions,
    );
    final cashBal = FinancialEngine.calculateAccountBalance(
      account: cash,
      allTransactions: snap.transactions,
    );
    expect(bankBal.currentBalance.toPlainString(), '43750.00');
    expect(cashBal.currentBalance.toPlainString(), '7000.00');

    final cf = FinancialEngine.calculateCashFlow(
      currencyCode: 'INR',
      transactions: snap.transactions,
    );
    expect(cf.income.toPlainString(), '50000.00');
    expect(cf.expense.toPlainString(), '11400.00');
    expect(cf.transferVolume.toPlainString(), '5000.00');

    // Shared period balances
    final pBals = FinancialEngine.calculatePeriodBalances(
      period: snap.periods.first,
      batches: snap.batches,
      settlements: snap.settlements,
    );
    expect(
      pBals.firstWhere((r) => r.personId == p1.id).dueToReceive.toPlainString(),
      '350.00',
    );
    expect(
      pBals
          .firstWhere((r) => r.personId == p2.id)
          .outstandingOwed
          .toPlainString(),
      '250.00',
    );
    expect(
      pBals.firstWhere((r) => r.personId == p2.id).status,
      SettlementStatus.partiallySettled,
    );
    expect(
      pBals
          .firstWhere((r) => r.personId == p3.id)
          .outstandingOwed
          .toPlainString(),
      '100.00',
    );
    expect(snap.loans.first.status, LoanStatus.closed);

    // 9. Remove Rahul from household -> historical allocation MUST remain intact!
    final rahulMem = snap.memberships.firstWhere((m) => m.personId == p2.id);
    expect(
      (await repo.removeHouseholdMember(membershipId: rahulMem.id)).isSuccess,
      isTrue,
    );

    // 10. Closing shared period must reject new purchase batches!
    expect(
      (await repo.setSharedPeriodStatus(
        period.id,
        SharedPeriodStatus.closed,
      )).isSuccess,
      isTrue,
    );
    expect(
      (await repo.createSharedPurchaseBatch(
        periodId: period.id,
        payerPersonId: p1.id,
        paymentAccountId: bank.id,
        currencyCode: 'INR',
        occurredAt: DateTime.utc(2027, 1, 10),
        description: 'Should fail on closed period',
        items: [
          SharedItemDraft(
            name: 'Bread',
            quantity: ScaledDecimal.fromInt(1),
            unitPrice: Money.parse('50', 'INR'),
            total: Money.parse('50', 'INR'),
            allocationMethod: AllocationMethod.equal,
            participants: [SharedItemParticipantDraft(personId: p1.id)],
          ),
        ],
      )).isFailure,
      isTrue,
    );

    // 11. Reversing loan repayment reopens the loan!
    expect(
      (await repo.reverseLoanRepayment(
        id: rep.id,
        reason: 'Entered wrong amount',
      )).isSuccess,
      isTrue,
    );
    expect(
      (await repo.loadSnapshot()).valueOrNull!.loans.first.status,
      LoanStatus.active,
    );

    // 12. Reversing settlement restores Rahul's owed amount to 400.00!
    expect(
      (await repo.reverseSettlement(
        id: settlement.id,
        reason: 'Bounced transfer',
      )).isSuccess,
      isTrue,
    );
    final afterRev = (await repo.loadSnapshot()).valueOrNull!;
    final rahulAfter = FinancialEngine.calculatePeriodBalances(
      period: afterRev.periods.first,
      batches: afterRev.batches,
      settlements: afterRev.settlements,
    ).firstWhere((r) => r.personId == p2.id);
    expect(rahulAfter.outstandingOwed.toPlainString(), '400.00');
    expect(rahulAfter.status, SettlementStatus.unpaid);

    // 13. Run 12-Check Financial Audit -> zero FAILs!
    final audit = (await repo.runAndPersistAudit()).valueOrNull!;
    expect(audit.findings.length, 12);
    expect(audit.failCount, 0);

    // 14. Encrypted Backup (AES-256-GCM) -> wrong passphrase fails -> TAMPER fails -> restore succeeds!
    final sec = SecurityService(logger: logger);
    final raw = (await repo.exportRawDatabaseJson()).valueOrNull!;
    final encRes = await sec.encryptBackup(
      payload: raw,
      passphrase: 'StrongPassword99',
    );
    expect(encRes.isSuccess, isTrue);
    final (envelope, _) = encRes.valueOrNull!;

    // Wrong passphrase must fail
    expect(
      (await sec.decryptBackup(
        envelopeJson: envelope,
        passphrase: 'WrongPassword',
      )).isFailure,
      isTrue,
    );

    // Tampered checksum / ciphertext must fail
    final parsed = jsonDecode(envelope) as Map<String, dynamic>;
    parsed['checksumSha256'] = '0' * 64;
    expect(
      (await sec.decryptBackup(
        envelopeJson: jsonEncode(parsed),
        passphrase: 'StrongPassword99',
      )).isFailure,
      isTrue,
    );

    // Erase all data -> DB now empty -> restore cleanly
    expect((await repo.eraseAllUserData()).isSuccess, isTrue);
    expect(
      (await repo.loadSnapshot()).valueOrNull!.transactions.isEmpty,
      isTrue,
    );

    final dec = (await sec.decryptBackup(
      envelopeJson: envelope,
      passphrase: 'StrongPassword99',
    )).valueOrNull!;
    expect((await repo.restoreFromRawDatabaseJson(dec.$1)).isSuccess, isTrue);
    final restored = (await repo.loadSnapshot()).valueOrNull!;
    expect(restored.accounts.length, 2);
    expect(restored.batches.length, 1);
    expect(restored.loans.first.status, LoanStatus.active);
  });

  test('persistent file DB survives close/reopen and batch reversal rolls back linked payer expense', () async {
    final tmpDir = await Directory.systemTemp.createTemp('sm_db_test_');
    addTearDown(() async {
      if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    });
    final filePath = '${tmpDir.path}/persist.db';

    final db1 = await openTestDatabase(filePath: filePath);
    final repo1 = SqliteSmartMoneyRepository(appDb: db1, logger: AppLogger());
    final person = (await repo1.savePerson(
      name: 'Maya',
      isSelf: true,
    )).valueOrNull!;
    final acct = (await repo1.saveAccount(
      name: 'Savings',
      type: AccountType.bank,
      currencyCode: 'INR',
      openingBalance: Money.parse('5000', 'INR'),
      ownerPersonIds: [person.id],
    )).valueOrNull!;
    final period = (await repo1.saveSharedPeriod(
      name: 'Mar 2027',
      currencyCode: 'INR',
      startDate: DateTime.utc(2027, 3, 1),
      endDate: DateTime.utc(2027, 3, 31),
    )).valueOrNull!;
    final batch = (await repo1.createSharedPurchaseBatch(
      periodId: period.id,
      payerPersonId: person.id,
      paymentAccountId: acct.id,
      currencyCode: 'INR',
      occurredAt: DateTime.utc(2027, 3, 2),
      description: 'Dinner Split',
      items: [
        SharedItemDraft(
          name: 'Dinner',
          quantity: ScaledDecimal.fromInt(1),
          unitPrice: Money.parse('1000', 'INR'),
          total: Money.parse('1000', 'INR'),
          allocationMethod: AllocationMethod.equal,
          participants: [SharedItemParticipantDraft(personId: person.id)],
        ),
      ],
    )).valueOrNull!;
    await db1.close();

    // Reopen from disk -> data must survive identically!
    final db2 = await openTestDatabase(filePath: filePath);
    final repo2 = SqliteSmartMoneyRepository(appDb: db2, logger: AppLogger());
    final snap2 = (await repo2.loadSnapshot()).valueOrNull!;
    expect(snap2.accounts.length, 1);
    expect(snap2.batches.length, 1);
    expect(
      FinancialEngine.calculateAccountBalance(
        account: snap2.accounts.first,
        allTransactions: snap2.transactions,
      ).currentBalance.toPlainString(),
      '4000.00',
    );

    // Reverse batch -> linked payer expense transaction must ALSO reverse atomically!
    expect(
      (await repo2.reverseSharedBatch(
        id: batch.id,
        reason: 'Cancelled order',
      )).isSuccess,
      isTrue,
    );
    final snap3 = (await repo2.loadSnapshot()).valueOrNull!;
    expect(snap3.batches.first.status, 'reversed');
    expect(snap3.transactions.first.isReversed, isTrue);
    expect(
      FinancialEngine.calculateAccountBalance(
        account: snap3.accounts.first,
        allTransactions: snap3.transactions,
      ).currentBalance.toPlainString(),
      '5000.00',
    );
    await db2.close();
  });
}
