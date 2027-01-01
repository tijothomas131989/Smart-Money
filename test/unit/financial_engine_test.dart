import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/finance/scaled_decimal.dart';
import 'package:smart_money/core/logging/app_logger.dart';

void main() {
  group('Money & ScaledDecimal precision', () {
    test('avoids floating point drift on 0.10 + 0.20', () {
      final a = Money.parse('0.10', 'USD');
      final b = Money.parse('0.20', 'USD');
      expect((a + b).toPlainString(), '0.30');
      expect((a + b).minorUnits, BigInt.from(30));
    });

    test('supports 0-decimal JPY, 2-decimal INR Indian grouping, and 3-decimal KWD', () {
      expect(Money.parse('12500', 'JPY').format(), '¥12,500');
      expect(Money.parse('1234567.89', 'INR').format(), '₹12,34,567.89');
      expect(Money.parse('12.345', 'KWD').toPlainString(), '12.345');
    });

    test('throws CurrencyMismatchError when adding unlike currencies', () {
      final usd = Money.parse('10', 'USD');
      final inr = Money.parse('100', 'INR');
      expect(() => usd + inr, throwsA(isA<CurrencyMismatchError>()));
    });

    test('parses scientific notation safely from FX JSON numbers', () {
      final dec = ScaledDecimal.parse('1.25e-4');
      expect(dec.toFixed(6), '0.000125');
    });

    test('truthfully labels live vs cached vs stale exchange rates', () {
      final now = DateTime.utc(2027, 1, 10, 12, 0);
      final live = ExchangeRateRecord(
        baseCurrency: 'USD',
        quoteCurrency: 'INR',
        rate: ScaledDecimal.parse('83.5'),
        provider: 'open.er-api.com',
        fetchedAt: now.subtract(const Duration(hours: 2)),
        sourceType: 'remote',
      );
      final cached = ExchangeRateRecord(
        baseCurrency: 'USD',
        quoteCurrency: 'INR',
        rate: ScaledDecimal.parse('83.5'),
        provider: 'open.er-api.com',
        fetchedAt: now.subtract(const Duration(days: 2)),
        sourceType: 'remote',
      );
      final stale = ExchangeRateRecord(
        baseCurrency: 'USD',
        quoteCurrency: 'INR',
        rate: ScaledDecimal.parse('83.5'),
        provider: 'open.er-api.com',
        fetchedAt: now.subtract(const Duration(days: 10)),
        sourceType: 'remote',
      );
      expect(live.freshnessAt(now), RateFreshness.live);
      expect(cached.freshnessAt(now), RateFreshness.cached);
      expect(stale.freshnessAt(now), RateFreshness.stale);
    });

    test('tryConvert supports inverse and USD-pivot cross-rate conversion', () {
      final now = DateTime.utc(2027, 1, 10);
      final rates = [
        ExchangeRateRecord(
          baseCurrency: 'USD',
          quoteCurrency: 'INR',
          rate: ScaledDecimal.parse('80'),
          provider: 'test',
          fetchedAt: now,
          sourceType: 'remote',
        ),
        ExchangeRateRecord(
          baseCurrency: 'USD',
          quoteCurrency: 'EUR',
          rate: ScaledDecimal.parse('0.80'),
          provider: 'test',
          fetchedAt: now,
          sourceType: 'remote',
        ),
      ];
      // Inverse: 800 INR -> 10 USD
      final inv = FinancialEngine.tryConvert(
        amount: Money.parse('800', 'INR'),
        targetCurrency: 'USD',
        rates: rates,
      );
      expect(inv?.converted.toPlainString(), '10.00');
      // Cross via USD: 100 EUR -> 125 USD -> 10,000 INR
      final cross = FinancialEngine.tryConvert(
        amount: Money.parse('100', 'EUR'),
        targetCurrency: 'INR',
        rates: rates,
      );
      expect(cross?.converted.toPlainString(), '10000.00');
      // Missing rate returns null (never invents)
      expect(
        FinancialEngine.tryConvert(
          amount: Money.parse('100', 'GBP'),
          targetCurrency: 'INR',
          rates: rates,
        ),
        isNull,
      );
    });
  });

  group('Account balances & Net Worth', () {
    test('credit card tracks liability and available credit separately', () {
      final now = DateTime.utc(2027, 1, 1);
      final card = AccountEntity(
        id: 'cc1',
        name: 'Visa Platinum',
        type: AccountType.creditCard,
        currencyCode: 'INR',
        openingBalance: Money.parse('5000', 'INR'),
        creditLimit: Money.parse('50000', 'INR'),
        createdAt: now,
        updatedAt: now,
      );
      final txs = [
        TransactionEntity(
          id: 't1',
          type: TransactionType.expense,
          amount: Money.parse('3000', 'INR'),
          occurredAt: now,
          sourceAccountId: 'cc1',
          description: 'Flight',
          createdAt: now,
          updatedAt: now,
        ),
        TransactionEntity(
          id: 't2',
          type: TransactionType.transfer,
          amount: Money.parse('2000', 'INR'),
          occurredAt: now,
          sourceAccountId: 'bank1',
          destinationAccountId: 'cc1',
          description: 'Card bill payment',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final res = FinancialEngine.calculateAccountBalance(
        account: card,
        allTransactions: txs,
      );
      expect(res.liabilityAmount?.toPlainString(), '6000.00');
      expect(res.availableCredit?.toPlainString(), '44000.00');
    });

    test(
      'multi-currency net worth reports missing FX currencies truthfully',
      () {
        final now = DateTime.utc(2027, 1, 1);
        final inrAcct = AccountEntity(
          id: 'a1',
          name: 'INR Bank',
          type: AccountType.bank,
          currencyCode: 'INR',
          openingBalance: Money.parse('10000', 'INR'),
          createdAt: now,
          updatedAt: now,
        );
        final usdAcct = AccountEntity(
          id: 'a2',
          name: 'USD Bank',
          type: AccountType.bank,
          currencyCode: 'USD',
          openingBalance: Money.parse('500', 'USD'),
          createdAt: now,
          updatedAt: now,
        );
        final nw = FinancialEngine.calculateNetWorth(
          reportingCurrency: 'INR',
          accountBalances: [
            FinancialEngine.calculateAccountBalance(
              account: inrAcct,
              allTransactions: const [],
            ),
            FinancialEngine.calculateAccountBalance(
              account: usdAcct,
              allTransactions: const [],
            ),
          ],
          investments: const [],
          loanPositions: const [],
          sharedBalancesForScope: const [],
          rates: const [],
        );
        expect(nw.netWorth.toPlainString(), '10000.00');
        expect(nw.missingRateCurrencies, ['USD']);
      },
    );
  });

  group('Shared Purchase Allocation Engine', () {
    test(
      'equal 3-way split of 100.00 reconciles with explicit rounding residual',
      () {
        final total = Money.parse('100.00', 'USD');
        final res = FinancialEngine.allocateSharedItem(
          itemTotal: total,
          method: AllocationMethod.equal,
          participants: const [
            SharedItemParticipantDraft(personId: 'p1'),
            SharedItemParticipantDraft(personId: 'p2'),
            SharedItemParticipantDraft(personId: 'p3'),
          ],
        );
        expect(res[0].allocated.toPlainString(), '33.34');
        expect(res[0].roundingAdjustmentMinor, BigInt.one);
        expect(res[1].allocated.toPlainString(), '33.33');
        expect(res[2].allocated.toPlainString(), '33.33');
        final sum = res.fold<BigInt>(
          BigInt.zero,
          (acc, r) => acc + r.allocated.minorUnits,
        );
        expect(sum, total.minorUnits);
      },
    );

    test('zero-decimal JPY equal split distributes remainder yen exactly', () {
      final total = Money.parse('1000', 'JPY');
      final res = FinancialEngine.allocateSharedItem(
        itemTotal: total,
        method: AllocationMethod.equal,
        participants: const [
          SharedItemParticipantDraft(personId: 'p1'),
          SharedItemParticipantDraft(personId: 'p2'),
          SharedItemParticipantDraft(personId: 'p3'),
        ],
      );
      expect(res[0].allocated.toPlainString(), '334');
      expect(res[1].allocated.toPlainString(), '333');
      expect(res[2].allocated.toPlainString(), '333');
    });

    test('custom split validates exact total match', () {
      final total = Money.parse('50.00', 'INR');
      expect(
        () => FinancialEngine.allocateSharedItem(
          itemTotal: total,
          method: AllocationMethod.custom,
          participants: [
            SharedItemParticipantDraft(
              personId: 'p1',
              customAmount: Money.parse('20', 'INR'),
            ),
            SharedItemParticipantDraft(
              personId: 'p2',
              customAmount: Money.parse('20', 'INR'),
            ),
          ],
        ),
        throwsArgumentError,
      );
      final ok = FinancialEngine.allocateSharedItem(
        itemTotal: total,
        method: AllocationMethod.custom,
        participants: [
          SharedItemParticipantDraft(
            personId: 'p1',
            customAmount: Money.parse('32.50', 'INR'),
          ),
          SharedItemParticipantDraft(
            personId: 'p2',
            customAmount: Money.parse('17.50', 'INR'),
          ),
        ],
      );
      expect(ok[0].allocated.toPlainString(), '32.50');
      expect(ok[1].allocated.toPlainString(), '17.50');
    });

    test('quantity split distributes weights and rounding cleanly', () {
      final total = Money.parse('100.00', 'EUR');
      final res = FinancialEngine.allocateSharedItem(
        itemTotal: total,
        method: AllocationMethod.quantity,
        participants: [
          SharedItemParticipantDraft(
            personId: 'p1',
            quantity: ScaledDecimal.fromInt(2),
          ),
          SharedItemParticipantDraft(
            personId: 'p2',
            quantity: ScaledDecimal.fromInt(1),
          ),
        ],
      );
      final sum = res.fold<BigInt>(
        BigInt.zero,
        (acc, r) => acc + r.allocated.minorUnits,
      );
      expect(sum, total.minorUnits);
      expect(res[0].allocated.minorUnits > res[1].allocated.minorUnits, isTrue);
    });
  });

  group('Loans & Investments', () {
    test('calculates ROI accurately', () {
      final now = DateTime.utc(2027, 1, 1);
      final inv = InvestmentEntity(
        id: 'i1',
        name: 'Index Fund',
        groupType: InvestmentGroup.shareMarket,
        currencyCode: 'INR',
        investedAmount: Money.parse('10000', 'INR'),
        createdAt: now,
        updatedAt: now,
        valuations: [
          InvestmentValuationEntity(
            id: 'v1',
            investmentId: 'i1',
            value: Money.parse('12500', 'INR'),
            valuedAt: now,
            source: ValuationSource.manual,
            createdAt: now,
          ),
        ],
      );
      final perf = FinancialEngine.calculateInvestmentPerformance(
        inv,
        now: now,
      );
      expect(perf.roiPercent?.toFixed(2), '25.00');
      expect(perf.gainLoss?.toPlainString(), '2500.00');
      expect(perf.isStale, isFalse);
    });

    test(
      'calculates reducing balance, flat rate, and bullet EMIs and schedules',
      () {
        final p = Money.parse('100000', 'INR');
        final redEmi = FinancialEngine.calculateLoanEmi(
          principal: p,
          annualRateBps: 1200,
          termMonths: 12,
          method: LoanInterestMethod.reducingBalance,
        );
        final flatEmi = FinancialEngine.calculateLoanEmi(
          principal: p,
          annualRateBps: 1200,
          termMonths: 12,
          method: LoanInterestMethod.flatRate,
        );
        final bulletEmi = FinancialEngine.calculateLoanEmi(
          principal: p,
          annualRateBps: 1200,
          termMonths: 12,
          method: LoanInterestMethod.bullet,
        );
        expect(redEmi.minorUnits > BigInt.zero, isTrue);
        expect(flatEmi.minorUnits > redEmi.minorUnits, isTrue);
        expect(bulletEmi.toPlainString(), '1000.00');

        expect(
          FinancialEngine.isRepaymentSplitValid(
            total: Money.parse('10500', 'INR'),
            principal: Money.parse('8000', 'INR'),
            interest: Money.parse('2000', 'INR'),
            penalty: Money.parse('300', 'INR'),
            fee: Money.parse('200', 'INR'),
          ),
          isTrue,
        );
        expect(
          FinancialEngine.isRepaymentSplitValid(
            total: Money.parse('10000', 'INR'),
            principal: Money.parse('8000', 'INR'),
            interest: Money.parse('1000', 'INR'),
            penalty: Money.zero('INR'),
            fee: Money.zero('INR'),
          ),
          isFalse,
        );
      },
    );
  });

  group('Logger redaction', () {
    test(
      'redacts PINs, passwords, bearer tokens, and long account numbers',
      () {
        final cleaned = AppLogger.redact(
          'pin=1234 password: mySecretPass token=abc123 Bearer eyJhbGci.xyz account 123456789012',
        );
        expect(cleaned.contains('1234'), isFalse);
        expect(cleaned.contains('mySecretPass'), isFalse);
        expect(cleaned.contains('abc123'), isFalse);
        expect(cleaned.contains('eyJhbGci'), isFalse);
        expect(cleaned.contains('123456789012'), isFalse);
        expect(cleaned.contains('[REDACTED]'), isTrue);
      },
    );
  });
}
