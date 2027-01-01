import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/finance/intelligence_engine.dart';
import 'package:smart_money/core/finance/money.dart';
import 'package:smart_money/core/finance/scaled_decimal.dart';

void main() {
  TransactionEntity makeTx({
    required String id,
    required TransactionType type,
    required int minorUnits,
    required DateTime occurredAt,
    String currency = 'EUR',
    String? categoryId,
    String description = '',
    List<PurchaseItemEntity> items = const [],
    bool isReversed = false,
  }) {
    return TransactionEntity(
      id: id,
      type: type,
      amount: Money.fromIntMinor(minorUnits, currency),
      occurredAt: occurredAt,
      categoryId: categoryId,
      description: description,
      items: items,
      isReversed: isReversed,
      createdAt: occurredAt,
      updatedAt: occurredAt,
    );
  }

  group('IntelligenceEngine.classifyProductGroup', () {
    test('compiles Juice variants ahead of Fruit family', () {
      expect(IntelligenceEngine.classifyProductGroup('Apple Juice'), 'Juice');
      expect(
        IntelligenceEngine.classifyProductGroup('Orange Juice 1L'),
        'Juice',
      );
      expect(
        IntelligenceEngine.classifyProductGroup('Mixed Berry Smoothie'),
        'Juice',
      );
      expect(IntelligenceEngine.classifyProductGroup('Fresh Apple'), 'Fruit');
    });

    test('singularizes and title-cases unknown product names', () {
      expect(
        IntelligenceEngine.classifyProductGroup('ceramic mugs'),
        'Ceramic Mug',
      );
      expect(IntelligenceEngine.classifyProductGroup('   '), 'Other Purchases');
    });
  });

  group('IntelligenceEngine.buildPurchaseIntelligence', () {
    test('groups cross-category juice items and computes exact totals, count, average, min/max', () {
      final t1 = DateTime.utc(2027, 1, 5);
      final t2 = DateTime.utc(2027, 1, 12);
      final t3 = DateTime.utc(2027, 1, 18);

      final transactions = [
        makeTx(
          id: 'tx1',
          type: TransactionType.expense,
          minorUnits: 300,
          occurredAt: t1,
          categoryId: 'groceries',
          description: 'Apple Juice',
        ),
        makeTx(
          id: 'tx2',
          type: TransactionType.expense,
          minorUnits: 500,
          occurredAt: t2,
          categoryId: 'food',
          description: 'Orange Juice',
        ),
        makeTx(
          id: 'tx3',
          type: TransactionType.expense,
          minorUnits: 700,
          occurredAt: t3,
          categoryId: 'drinks',
          description: '2 Milk packs',
        ),
        makeTx(
          id: 'tx4',
          type: TransactionType.expense,
          minorUnits: 999,
          occurredAt: t3,
          categoryId: 'food',
          description: 'Apple Juice',
          isReversed: true,
        ),
        makeTx(
          id: 'tx5',
          type: TransactionType.income,
          minorUnits: 50000,
          occurredAt: t1,
          categoryId: 'salary',
          description: 'Salary',
        ),
      ];

      final groups = IntelligenceEngine.buildPurchaseIntelligence(
        transactions: transactions,
        categoryNamesById: const {
          'groceries': 'Groceries',
          'food': 'Food & Dining',
          'drinks': 'Drinks',
          'salary': 'Salary',
        },
        currencyCode: 'EUR',
      );

      expect(groups.length, 2);

      final juice = groups.firstWhere((g) => g.groupName == 'Juice');
      expect(juice.totalSpent.minorUnits, BigInt.from(800));
      expect(juice.purchaseCount, 2);
      expect(juice.averagePrice.minorUnits, BigInt.from(400));
      expect(juice.minPrice.minorUnits, BigInt.from(300));
      expect(juice.maxPrice.minorUnits, BigInt.from(500));
      expect(juice.categoriesSpanned, ['Food & Dining', 'Groceries']);
      expect(juice.entries.first.transactionId, 'tx2'); // newest first

      final milk = groups.firstWhere((g) => g.groupName == 'Milk & Dairy');
      expect(milk.totalQuantity, 2.0);
      expect(milk.purchaseCount, 1);
    });

    test('uses line items when present instead of transaction description', () {
      final t = DateTime.utc(2027, 1, 10);
      final tx = makeTx(
        id: 'tx-items',
        type: TransactionType.expense,
        minorUnits: 1200,
        occurredAt: t,
        categoryId: 'mart',
        description: 'Supermarket run',
        items: [
          PurchaseItemEntity(
            id: 'i1',
            transactionId: 'tx-items',
            name: 'Mango Juice',
            quantity: ScaledDecimal.fromInt(2),
            unit: 'btl',
            unitPrice: Money.fromIntMinor(250, 'EUR'),
            total: Money.fromIntMinor(500, 'EUR'),
          ),
          PurchaseItemEntity(
            id: 'i2',
            transactionId: 'tx-items',
            name: 'Filter Coffee',
            quantity: ScaledDecimal.fromInt(1),
            unit: 'pack',
            unitPrice: Money.fromIntMinor(700, 'EUR'),
            total: Money.fromIntMinor(700, 'EUR'),
          ),
        ],
      );

      final groups = IntelligenceEngine.buildPurchaseIntelligence(
        transactions: [tx],
        categoryNamesById: const {'mart': 'Supermarket'},
        currencyCode: 'EUR',
      );

      expect(groups.map((g) => g.groupName).toSet(), {'Juice', 'Coffee & Tea'});
      final juice = groups.firstWhere((g) => g.groupName == 'Juice');
      expect(juice.totalSpent.minorUnits, BigInt.from(500));
      expect(juice.totalQuantity, 2.0);
    });
  });

  group('IntelligenceEngine.generateAutoBudgets', () {
    test('sets suggested cap to 95% of historical monthly average scaled to period', () {
      final all = [
        makeTx(
          id: 'a1',
          type: TransactionType.expense,
          minorUnits: 10000,
          occurredAt: DateTime.utc(2026, 11, 5),
          categoryId: 'food',
        ),
        makeTx(
          id: 'a2',
          type: TransactionType.expense,
          minorUnits: 20000,
          occurredAt: DateTime.utc(2026, 12, 5),
          categoryId: 'food',
        ),
      ];
      final period = [
        makeTx(
          id: 'p1',
          type: TransactionType.expense,
          minorUnits: 16000,
          occurredAt: DateTime.utc(2027, 1, 5),
          categoryId: 'food',
        ),
      ];

      final rows = IntelligenceEngine.generateAutoBudgets(
        allTransactions: all,
        periodTransactions: period,
        categoryNamesById: const {'food': 'Food'},
        currencyCode: 'EUR',
        periodMonths: 1,
      );

      expect(rows.length, 1);
      // Historical avg = (10000 + 20000) / 2 = 15000; 95% = 14250
      expect(rows.first.historicalAvg.minorUnits, BigInt.from(15000));
      expect(rows.first.suggestedMonthlyCap.minorUnits, BigInt.from(14250));
      expect(rows.first.actualSpent.minorUnits, BigInt.from(16000));
      expect(rows.first.isOverBudget, isTrue);
    });
  });

  group('IntelligenceEngine.buildPredictions', () {
    test('handles empty data honestly with Low confidence', () {
      final balance = Money.fromIntMinor(25000, 'EUR');
      final p = IntelligenceEngine.buildPredictions(
        allTransactions: const [],
        currentBalance: balance,
        currencyCode: 'EUR',
      );
      expect(p.monthsAnalyzed, 0);
      expect(p.confidence, 'Low');
      expect(p.nextMonthSavings.isZero, isTrue);
      expect(p.projectedBalances12m.length, 12);
      expect(p.projectedBalances12m.last.minorUnits, BigInt.from(25000));
    });

    test('projects next month, 1 year, and 12-month trajectory with Good confidence', () {
      final txs = <TransactionEntity>[];
      for (var m = 1; m <= 6; m++) {
        txs.add(
          makeTx(
            id: 'inc-$m',
            type: TransactionType.income,
            minorUnits: 300000,
            occurredAt: DateTime.utc(2026, m, 1),
          ),
        );
        txs.add(
          makeTx(
            id: 'exp-$m',
            type: TransactionType.expense,
            minorUnits: 200000,
            occurredAt: DateTime.utc(2026, m, 15),
          ),
        );
      }

      final p = IntelligenceEngine.buildPredictions(
        allTransactions: txs,
        currentBalance: Money.fromIntMinor(500000, 'EUR'),
        currencyCode: 'EUR',
      );

      expect(p.monthsAnalyzed, 6);
      expect(p.confidence, 'Good');
      expect(p.nextMonthIncome.minorUnits, BigInt.from(300000));
      expect(p.nextMonthExpense.minorUnits, BigInt.from(200000));
      expect(p.nextMonthSavings.minorUnits, BigInt.from(100000));
      expect(p.oneYearSavings.minorUnits, BigInt.from(1200000));
      expect(p.projectedBalances12m.length, 12);
      expect(p.projectedBalances12m.first.minorUnits, BigInt.from(600000));
      expect(p.projectedBalances12m.last.minorUnits, BigInt.from(1700000));
    });
  });

  group('SavingGoalItem JSON persistence', () {
    test('round-trips list cleanly and skips malformed entries', () {
      final goals = [
        SavingGoalItem(
          id: 'g1',
          name: 'Emergency Fund',
          currencyCode: 'EUR',
          targetMinor: BigInt.from(1000000),
          savedMinor: BigInt.from(250000),
          targetDate: DateTime.utc(2027, 12, 31),
        ),
      ];
      final encoded = SavingGoalItem.encodeList(goals);
      final decoded = SavingGoalItem.decodeList(encoded);
      expect(decoded, goals);
      expect(decoded.first.progress, closeTo(0.25, 0.0001));
      expect(decoded.first.remainingMoney.minorUnits, BigInt.from(750000));
      expect(SavingGoalItem.decodeList('not-json'), isEmpty);
      expect(SavingGoalItem.decodeList(null), isEmpty);
    });
  });

  group('IntelligenceEngine.buildHumanSummary', () {
    test('writes honest empty-period summary', () {
      final summary = IntelligenceEngine.buildHumanSummary(
        periodLabel: 'January 2027',
        cashFlow: FinancialEngine.calculateCashFlow(
          currencyCode: 'EUR',
          transactions: const [],
        ),
        reportingCurrency: 'EUR',
        topCategoryName: null,
        topCategoryAmount: null,
        topProduct: null,
        activeLoanCount: 0,
        currentBalance: Money.fromIntMinor(10000, 'EUR'),
      );
      expect(
        summary,
        contains('No income or spending records were found for January 2027'),
      );
      expect(summary, contains('100.00'));
    });

    test('includes savings rate, top category, top product, and loan note', () {
      final txs = [
        makeTx(
          id: 'i1',
          type: TransactionType.income,
          minorUnits: 200000,
          occurredAt: DateTime.utc(2027, 1, 1),
        ),
        makeTx(
          id: 'e1',
          type: TransactionType.expense,
          minorUnits: 50000,
          occurredAt: DateTime.utc(2027, 1, 2),
          categoryId: 'groceries',
          description: 'Apple Juice',
        ),
      ];
      final pi = IntelligenceEngine.buildPurchaseIntelligence(
        transactions: txs,
        categoryNamesById: const {'groceries': 'Groceries'},
        currencyCode: 'EUR',
      );
      final summary = IntelligenceEngine.buildHumanSummary(
        periodLabel: 'January 2027',
        cashFlow: FinancialEngine.calculateCashFlow(
          currencyCode: 'EUR',
          transactions: txs,
        ),
        reportingCurrency: 'EUR',
        topCategoryName: 'Groceries',
        topCategoryAmount: Money.fromIntMinor(50000, 'EUR'),
        topProduct: pi.first,
        activeLoanCount: 2,
        currentBalance: Money.fromIntMinor(150000, 'EUR'),
      );
      expect(summary, contains('75% of income'));
      expect(summary, contains('Groceries'));
      expect(summary, contains('Juice'));
      expect(summary, contains('2 active loans'));
    });
  });
}
