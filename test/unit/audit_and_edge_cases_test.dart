import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';

void main() {
  final now = DateTime.utc(2027, 1, 15);

  group('12-Check Financial Audit truthfulness', () {
    test('empty database reports UNAVAILABLE (never fake PASS score)', () {
      final run = FinancialEngine.runFinancialAudit(
        runId: 'empty-1',
        accounts: const [],
        transactions: const [],
        periods: const [],
        batches: const [],
        settlements: const [],
        loans: const [],
        exchangeRates: const [],
        databaseIntegrityOk: true,
        databaseIntegrityMessage: 'ok',
        now: now,
      );
      expect(run.findings.length, 12);
      expect(run.failCount, 0);
      expect(run.warningCount, 0);
      expect(run.unavailableCount, greaterThanOrEqualTo(8));
      expect(
        run.findings
            .firstWhere((f) => f.checkKey == 'principal_equation')
            .status,
        AuditStatus.unavailable,
      );
    });

    test('detects FAIL on orphan ledger tx, currency mismatch, and broken allocation', () {
      final inrAcct = AccountEntity(
        id: 'a1',
        name: 'INR Cash',
        type: AccountType.cash,
        currencyCode: 'INR',
        openingBalance: Money.zero('INR'),
        createdAt: now,
        updatedAt: now,
      );
      final orphanTx = TransactionEntity(
        id: 'tx-orphan',
        type: TransactionType.expense,
        amount: Money.parse('100', 'INR'),
        occurredAt: now,
        sourceAccountId: 'missing-acct',
        description: 'Orphan',
        createdAt: now,
        updatedAt: now,
      );
      final mismatchTx = TransactionEntity(
        id: 'tx-curr',
        type: TransactionType.income,
        amount: Money.parse('50', 'USD'),
        occurredAt: now,
        destinationAccountId: 'a1',
        description: 'Wrong currency',
        createdAt: now,
        updatedAt: now,
      );
      final badBatch = SharedPurchaseBatchEntity(
        id: 'b1',
        periodId: 'p1',
        payerPersonId: 'u1',
        paymentAccountId: 'a1',
        linkedTransactionId: 'tx-orphan',
        currencyCode: 'INR',
        total: Money.parse('500', 'INR'),
        occurredAt: now,
        description: 'Broken Split',
        allocations: [
          SharedAllocationEntity(
            id: 'al1',
            batchId: 'b1',
            personId: 'u1',
            allocated: Money.parse('200', 'INR'),
            roundingAdjustmentMinor: BigInt.zero,
            isPayer: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final run = FinancialEngine.runFinancialAudit(
        runId: 'fail-1',
        accounts: [inrAcct],
        transactions: [orphanTx, mismatchTx],
        periods: const [],
        batches: [badBatch],
        settlements: const [],
        loans: const [],
        exchangeRates: const [],
        databaseIntegrityOk: true,
        databaseIntegrityMessage: 'ok',
        now: now,
      );
      expect(run.overallStatus, AuditStatus.fail);
      expect(
        run.findings.firstWhere((f) => f.checkKey == 'ledger_integrity').status,
        AuditStatus.fail,
      );
      expect(
        run.findings
            .firstWhere((f) => f.checkKey == 'currency_integrity')
            .status,
        AuditStatus.fail,
      );
      expect(
        run.findings
            .firstWhere((f) => f.checkKey == 'shared_allocation')
            .status,
        AuditStatus.fail,
      );
    });

    test('detects WARNING on negative balance, duplicate tx, overdue loan, and extreme rate', () {
      final acct = AccountEntity(
        id: 'a1',
        name: 'Wallet',
        type: AccountType.cash,
        currencyCode: 'INR',
        openingBalance: Money.parse('100', 'INR'),
        createdAt: now,
        updatedAt: now,
      );
      final tx1 = TransactionEntity(
        id: 'd1',
        type: TransactionType.expense,
        amount: Money.parse('200', 'INR'),
        occurredAt: now,
        sourceAccountId: 'a1',
        description: 'Coffee',
        createdAt: now,
        updatedAt: now,
      );
      final tx2 = TransactionEntity(
        id: 'd2',
        type: TransactionType.expense,
        amount: Money.parse('200', 'INR'),
        occurredAt: now,
        sourceAccountId: 'a1',
        description: 'Coffee',
        createdAt: now,
        updatedAt: now,
      );
      final riskyLoan = LoanEntity(
        id: 'l1',
        name: 'High Rate Loan',
        loanType: LoanType.personal,
        currencyCode: 'INR',
        principal: Money.parse('10000', 'INR'),
        annualRateBps: 7500, // 75% > 60% warning threshold
        method: LoanInterestMethod.flatRate,
        termMonths: 12,
        emi: Money.parse('1500', 'INR'),
        startDate: now.subtract(const Duration(days: 60)),
        nextDueDate: now.subtract(const Duration(days: 5)), // Overdue
        createdAt: now,
        updatedAt: now,
      );
      final run = FinancialEngine.runFinancialAudit(
        runId: 'warn-1',
        accounts: [acct],
        transactions: [tx1, tx2],
        periods: const [],
        batches: const [],
        settlements: const [],
        loans: [riskyLoan],
        exchangeRates: const [],
        databaseIntegrityOk: true,
        databaseIntegrityMessage: 'ok',
        now: now,
      );
      expect(
        run.findings.firstWhere((f) => f.checkKey == 'negative_balance').status,
        AuditStatus.warning,
      );
      expect(
        run.findings.firstWhere((f) => f.checkKey == 'duplicate_tx').status,
        AuditStatus.warning,
      );
      expect(
        run.findings.firstWhere((f) => f.checkKey == 'interest_sanity').status,
        AuditStatus.warning,
      );
      expect(
        run.findings.firstWhere((f) => f.checkKey == 'next_due_date').status,
        AuditStatus.warning,
      );
    });
  });

  group('Multi-payer & full settlement reconciliation', () {
    test(
      'different payers across two batches + full settlement reconcile to zero',
      () {
        final period = SharedExpensePeriodEntity(
          id: 'per1',
          name: 'Flat Feb',
          currencyCode: 'INR',
          startDate: DateTime.utc(2027, 2, 1),
          endDate: DateTime.utc(2027, 2, 28),
          createdAt: now,
          updatedAt: now,
        );
        // Batch 1: P1 pays 600, shared by P1 & P2 (300 each)
        final b1 = SharedPurchaseBatchEntity(
          id: 'b1',
          periodId: 'per1',
          payerPersonId: 'p1',
          paymentAccountId: 'a1',
          linkedTransactionId: 't1',
          currencyCode: 'INR',
          total: Money.parse('600', 'INR'),
          occurredAt: now,
          description: 'Groceries',
          allocations: [
            SharedAllocationEntity(
              id: '1',
              batchId: 'b1',
              personId: 'p1',
              allocated: Money.parse('300', 'INR'),
              roundingAdjustmentMinor: BigInt.zero,
              isPayer: true,
            ),
            SharedAllocationEntity(
              id: '2',
              batchId: 'b1',
              personId: 'p2',
              allocated: Money.parse('300', 'INR'),
              roundingAdjustmentMinor: BigInt.zero,
              isPayer: false,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
        // Batch 2: P2 pays 200, ONLY P1 consumes (payer is NOT a participant!)
        final b2 = SharedPurchaseBatchEntity(
          id: 'b2',
          periodId: 'per1',
          payerPersonId: 'p2',
          paymentAccountId: 'a2',
          linkedTransactionId: 't2',
          currencyCode: 'INR',
          total: Money.parse('200', 'INR'),
          occurredAt: now,
          description: 'Pharmacy for P1',
          allocations: [
            SharedAllocationEntity(
              id: '3',
              batchId: 'b2',
              personId: 'p1',
              allocated: Money.parse('200', 'INR'),
              roundingAdjustmentMinor: BigInt.zero,
              isPayer: false,
            ),
            SharedAllocationEntity(
              id: '4',
              batchId: 'b2',
              personId: 'p2',
              allocated: Money.zero('INR'),
              roundingAdjustmentMinor: BigInt.zero,
              isPayer: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
        // Before settlement: P1 paid 600, share 500 -> due 100; P2 paid 200, share 300 -> owes 100
        final before = FinancialEngine.calculatePeriodBalances(
          period: period,
          batches: [b1, b2],
          settlements: const [],
        );
        expect(
          before
              .firstWhere((r) => r.personId == 'p1')
              .dueToReceive
              .toPlainString(),
          '100.00',
        );
        expect(
          before
              .firstWhere((r) => r.personId == 'p2')
              .outstandingOwed
              .toPlainString(),
          '100.00',
        );

        // Full settlement: P2 pays P1 100
        final s = SettlementEntity(
          id: 's1',
          periodId: 'per1',
          fromPersonId: 'p2',
          toPersonId: 'p1',
          amount: Money.parse('100', 'INR'),
          settledAt: now,
        );
        final after = FinancialEngine.calculatePeriodBalances(
          period: period,
          batches: [b1, b2],
          settlements: [s],
        );
        expect(
          after.every((r) => r.status == SettlementStatus.settled),
          isTrue,
        );
        expect(
          after.every((r) => r.outstandingOwed.isZero && r.dueToReceive.isZero),
          isTrue,
        );
      },
    );
  });
}
