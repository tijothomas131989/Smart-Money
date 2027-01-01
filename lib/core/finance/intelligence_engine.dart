import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'domain_models.dart';
import 'financial_engine.dart';
import 'money.dart';

/// Persistent Saving Target Goal stored in `app_preferences` (`saving_goals_json`).
class SavingGoalItem extends Equatable {
  const SavingGoalItem({
    required this.id,
    required this.name,
    required this.currencyCode,
    required this.targetMinor,
    required this.savedMinor,
    this.targetDate,
  });

  final String id;
  final String name;
  final String currencyCode;
  final BigInt targetMinor;
  final BigInt savedMinor;
  final DateTime? targetDate;

  Money get targetMoney => Money.fromMinor(targetMinor, currencyCode);
  Money get savedMoney => Money.fromMinor(savedMinor, currencyCode);
  Money get remainingMoney => Money.fromMinor(
    targetMinor > savedMinor ? targetMinor - savedMinor : BigInt.zero,
    currencyCode,
  );
  double get progress => targetMinor <= BigInt.zero
      ? 0.0
      : (savedMinor.toDouble() / targetMinor.toDouble()).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'currencyCode': currencyCode,
    'targetMinor': targetMinor.toString(),
    'savedMinor': savedMinor.toString(),
    'targetDate': targetDate?.toUtc().toIso8601String(),
  };

  factory SavingGoalItem.fromJson(Map<String, dynamic> m) => SavingGoalItem(
    id: (m['id'] as String?) ?? '',
    name: (m['name'] as String?) ?? 'Goal',
    currencyCode: ((m['currencyCode'] as String?) ?? 'EUR').toUpperCase(),
    targetMinor: BigInt.tryParse('${m['targetMinor'] ?? '0'}') ?? BigInt.zero,
    savedMinor: BigInt.tryParse('${m['savedMinor'] ?? '0'}') ?? BigInt.zero,
    targetDate: DateTime.tryParse('${m['targetDate'] ?? ''}')?.toUtc(),
  );

  static List<SavingGoalItem> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (m) => SavingGoalItem.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .where((g) => g.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static String encodeList(List<SavingGoalItem> goals) =>
      jsonEncode(goals.map((g) => g.toJson()).toList());

  @override
  List<Object?> get props => [
    id,
    name,
    currencyCode,
    targetMinor,
    savedMinor,
    targetDate,
  ];
}

class MonthlyFlowBucket {
  const MonthlyFlowBucket({
    required this.label,
    required this.sortKey,
    required this.incomeMinor,
    required this.expenseMinor,
  });

  final String label;
  final DateTime sortKey;
  final BigInt incomeMinor;
  final BigInt expenseMinor;
  BigInt get netMinor => incomeMinor - expenseMinor;
}

class AutoBudgetRow {
  const AutoBudgetRow({
    required this.categoryId,
    required this.categoryName,
    required this.suggestedMonthlyCap,
    required this.actualSpent,
    required this.historicalAvg,
  });

  final String categoryId;
  final String categoryName;
  final Money suggestedMonthlyCap;
  final Money actualSpent;
  final Money historicalAvg;

  double get utilization => suggestedMonthlyCap.minorUnits <= BigInt.zero
      ? 0.0
      : (actualSpent.minorUnits.toDouble() /
            suggestedMonthlyCap.minorUnits.toDouble());
  bool get isOverBudget =>
      actualSpent.minorUnits > suggestedMonthlyCap.minorUnits;
}

class PurchaseIntelligenceEntry {
  const PurchaseIntelligenceEntry({
    required this.transactionId,
    required this.rawName,
    required this.categoryName,
    required this.occurredAt,
    required this.amount,
    required this.quantity,
  });

  final String transactionId;
  final String rawName;
  final String categoryName;
  final DateTime occurredAt;
  final Money amount;
  final double quantity;
}

class PurchaseIntelligenceGroup {
  const PurchaseIntelligenceGroup({
    required this.groupName,
    required this.totalSpent,
    required this.purchaseCount,
    required this.totalQuantity,
    required this.averagePrice,
    required this.minPrice,
    required this.maxPrice,
    required this.categoriesSpanned,
    required this.entries,
  });

  final String groupName;
  final Money totalSpent;
  final int purchaseCount;
  final double totalQuantity;
  final Money averagePrice;
  final Money minPrice;
  final Money maxPrice;
  final List<String> categoriesSpanned;
  final List<PurchaseIntelligenceEntry> entries;
}

class FinancialPredictionSummary {
  const FinancialPredictionSummary({
    required this.monthsAnalyzed,
    required this.confidence,
    required this.avgMonthlyIncome,
    required this.avgMonthlyExpense,
    required this.avgMonthlySavings,
    required this.nextMonthIncome,
    required this.nextMonthExpense,
    required this.nextMonthSavings,
    required this.oneYearIncome,
    required this.oneYearExpense,
    required this.oneYearSavings,
    required this.projectedBalances12m,
  });

  final int monthsAnalyzed;
  final String confidence; // 'Low', 'Moderate', 'Good'
  final Money avgMonthlyIncome;
  final Money avgMonthlyExpense;
  final Money avgMonthlySavings;
  final Money nextMonthIncome;
  final Money nextMonthExpense;
  final Money nextMonthSavings;
  final Money oneYearIncome;
  final Money oneYearExpense;
  final Money oneYearSavings;
  final List<Money> projectedBalances12m;
}

/// Pure-Dart financial & purchase intelligence engine (zero Flutter/SQLite/HTTP).
class IntelligenceEngine {
  IntelligenceEngine._();

  // Common semantic product families compiled across ANY user-chosen categories.
  static const List<(String group, List<String> keywords)> _productFamilies = [
    ('Juice', ['juice', 'smoothie', 'nectar', 'squash']),
    (
      'Milk & Dairy',
      [
        'milk',
        'curd',
        'yogurt',
        'yoghurt',
        'butter',
        'cheese',
        'paneer',
        'ghee',
        'cream',
      ],
    ),
    (
      'Coffee & Tea',
      ['coffee', 'espresso', 'latte', 'cappuccino', 'tea', 'chai', 'matcha'],
    ),
    (
      'Bread & Bakery',
      [
        'bread',
        'bun',
        'croissant',
        'cake',
        'pastry',
        'muffin',
        'bakery',
        'toast',
      ],
    ),
    (
      'Rice & Grains',
      [
        'rice',
        'biryani',
        'wheat',
        'atta',
        'flour',
        'oats',
        'pasta',
        'noodle',
        'spaghetti',
      ],
    ),
    ('Eggs', ['egg']),
    (
      'Fruit',
      [
        'apple',
        'banana',
        'orange',
        'grape',
        'mango',
        'berry',
        'melon',
        'lemon',
        'lime',
        'fruit',
        'kiwi',
        'pear',
        'peach',
      ],
    ),
    (
      'Vegetables',
      [
        'vegetable',
        'veggie',
        'tomato',
        'onion',
        'potato',
        'carrot',
        'cucumber',
        'pepper',
        'spinach',
        'cabbage',
        'garlic',
        'ginger',
        'broccoli',
      ],
    ),
    (
      'Meat & Seafood',
      [
        'chicken',
        'beef',
        'pork',
        'mutton',
        'lamb',
        'fish',
        'salmon',
        'tuna',
        'shrimp',
        'prawn',
        'meat',
      ],
    ),
    ('Cooking Oil', ['oil', 'olive oil', 'sunflower oil', 'coconut oil']),
    (
      'Snacks & Sweets',
      [
        'chocolate',
        'candy',
        'biscuit',
        'cookie',
        'chips',
        'snack',
        'ice cream',
        'sweet',
        'dessert',
      ],
    ),
    (
      'Water & Drinks',
      [
        'water',
        'soda',
        'cola',
        'soft drink',
        'energy drink',
        'drink',
        'beverage',
      ],
    ),
    (
      'Spices & Pantry',
      [
        'salt',
        'sugar',
        'pepper',
        'spice',
        'masala',
        'sauce',
        'ketchup',
        'honey',
        'jam',
        'vinegar',
      ],
    ),
    (
      'Personal Care',
      [
        'soap',
        'shampoo',
        'toothpaste',
        'brush',
        'deodorant',
        'lotion',
        'perfume',
        'tissue',
        'wipes',
      ],
    ),
    (
      'Cleaning & Home',
      [
        'detergent',
        'cleaner',
        'dishwash',
        'bleach',
        'trash bag',
        'laundry',
        'sponge',
      ],
    ),
    (
      'Medicine & Health',
      [
        'medicine',
        'tablet',
        'vitamin',
        'pharmacy',
        'doctor',
        'clinic',
        'hospital',
        'bandage',
      ],
    ),
    (
      'Fuel & Transport',
      [
        'petrol',
        'diesel',
        'fuel',
        'gas',
        'taxi',
        'uber',
        'bus',
        'train',
        'parking',
        'toll',
      ],
    ),
    (
      'Phone & Internet',
      [
        'internet',
        'wifi',
        'wi-fi',
        'mobile',
        'recharge',
        'sim',
        'broadband',
        'data pack',
      ],
    ),
    (
      'Electricity & Utilities',
      [
        'electricity',
        'electric',
        'power bill',
        'water bill',
        'gas bill',
        'utility',
      ],
    ),
  ];

  /// Classifies any raw product/description text into a smart cross-category group name.
  static String classifyProductGroup(String rawText) {
    final cleaned = rawText
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(
          RegExp(r'\b\d+(\.\d+)?(kg|g|ml|l|ltr|pcs|pc|pack|x)?\b'),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Other Purchases';

    for (final (group, keywords) in _productFamilies) {
      for (final kw in keywords) {
        if (cleaned == kw ||
            cleaned.contains(' $kw') ||
            cleaned.startsWith('$kw ') ||
            cleaned.contains('${kw}s')) {
          return group;
        }
      }
    }

    // Fallback: singularize trailing word and title-case
    final tokens = cleaned
        .split(' ')
        .where(
          (w) =>
              w.length >= 2 &&
              !const {'the', 'and', 'for', 'buy', 'from', 'with'}.contains(w),
        )
        .toList();
    if (tokens.isEmpty) return 'Other Purchases';
    final normalized = tokens.take(2).map(_singularize).join(' ');
    return _titleCase(normalized);
  }

  static String _singularize(String word) {
    if (word.length > 4 && word.endsWith('ies')) {
      return '${word.substring(0, word.length - 3)}y';
    }
    if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) {
      return word.substring(0, word.length - 1);
    }
    return word;
  }

  static String _titleCase(String s) => s
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  /// Compiles cross-category Purchase Intelligence groups for [transactions].
  static List<PurchaseIntelligenceGroup> buildPurchaseIntelligence({
    required List<TransactionEntity> transactions,
    required Map<String, String> categoryNamesById,
    required String currencyCode,
  }) {
    final buckets = <String, List<PurchaseIntelligenceEntry>>{};

    for (final tx in transactions) {
      if (tx.isReversed || !tx.countsAsExpense) continue;
      if (tx.amount.currencyCode != currencyCode) continue;
      final catName = categoryNamesById[tx.categoryId] ?? 'Uncategorized';

      if (tx.items.isNotEmpty) {
        for (final item in tx.items) {
          final group = classifyProductGroup(item.name);
          buckets
              .putIfAbsent(group, () => [])
              .add(
                PurchaseIntelligenceEntry(
                  transactionId: tx.id,
                  rawName: item.name,
                  categoryName: catName,
                  occurredAt: tx.occurredAt,
                  amount: item.total,
                  quantity: math.max(0.01, item.quantity.toDisplayDouble()),
                ),
              );
        }
      } else if (tx.description.trim().isNotEmpty) {
        final group = classifyProductGroup(tx.description);
        // Extract leading quantity if written like "2 Milk"
        final qtyMatch = RegExp(r'^(\d+(?:\.\d+)?)\s+')
            .firstMatch(tx.description.trim());
        final qty = qtyMatch != null
            ? (double.tryParse(qtyMatch.group(1)!) ?? 1.0)
            : 1.0;
        buckets
            .putIfAbsent(group, () => [])
            .add(
              PurchaseIntelligenceEntry(
                transactionId: tx.id,
                rawName: tx.description,
                categoryName: catName,
                occurredAt: tx.occurredAt,
                amount: tx.amount,
                quantity: qty > 0 ? qty : 1.0,
              ),
            );
      }
    }

    final groups = <PurchaseIntelligenceGroup>[];
    for (final entry in buckets.entries) {
      final list = entry.value
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      var totalMinor = BigInt.zero;
      var totalQty = 0.0;
      BigInt? minMinor;
      BigInt? maxMinor;
      final cats = <String>{};

      for (final e in list) {
        totalMinor += e.amount.minorUnits;
        totalQty += e.quantity;
        if (minMinor == null || e.amount.minorUnits < minMinor) {
          minMinor = e.amount.minorUnits;
        }
        if (maxMinor == null || e.amount.minorUnits > maxMinor) {
          maxMinor = e.amount.minorUnits;
        }
        cats.add(e.categoryName);
      }
      final avgMinor = list.isEmpty
          ? BigInt.zero
          : totalMinor ~/ BigInt.from(list.length);
      groups.add(
        PurchaseIntelligenceGroup(
          groupName: entry.key,
          totalSpent: Money.fromMinor(totalMinor, currencyCode),
          purchaseCount: list.length,
          totalQuantity: totalQty,
          averagePrice: Money.fromMinor(avgMinor, currencyCode),
          minPrice: Money.fromMinor(minMinor ?? BigInt.zero, currencyCode),
          maxPrice: Money.fromMinor(maxMinor ?? BigInt.zero, currencyCode),
          categoriesSpanned: cats.toList()..sort(),
          entries: list,
        ),
      );
    }

    groups.sort(
      (a, b) => b.totalSpent.minorUnits.compareTo(a.totalSpent.minorUnits),
    );
    return groups;
  }

  /// Aggregates active transactions into chronological monthly buckets.
  static List<MonthlyFlowBucket> buildMonthlyBuckets({
    required List<TransactionEntity> transactions,
    required String currencyCode,
  }) {
    final map = <String, ({DateTime key, BigInt inc, BigInt exp})>{};
    for (final tx in transactions) {
      if (tx.isReversed || tx.amount.currencyCode != currencyCode) continue;
      final dt = tx.occurredAt.toLocal();
      final k = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      final cur =
          map[k] ??
          (
            key: DateTime(dt.year, dt.month, 1),
            inc: BigInt.zero,
            exp: BigInt.zero,
          );
      map[k] = (
        key: cur.key,
        inc: cur.inc + (tx.countsAsIncome ? tx.amount.minorUnits : BigInt.zero),
        exp:
            cur.exp + (tx.countsAsExpense ? tx.amount.minorUnits : BigInt.zero),
      );
    }
    const shortMonths = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final sorted = map.values.toList()..sort((a, b) => a.key.compareTo(b.key));
    return sorted
        .map(
          (v) => MonthlyFlowBucket(
            label: '${shortMonths[v.key.month]} ${v.key.year % 100}',
            sortKey: v.key,
            incomeMinor: v.inc,
            expenseMinor: v.exp,
          ),
        )
        .toList();
  }

  /// Auto-generates monthly budget targets from the user's real historical spending.
  static List<AutoBudgetRow> generateAutoBudgets({
    required List<TransactionEntity> allTransactions,
    required List<TransactionEntity> periodTransactions,
    required Map<String, String> categoryNamesById,
    required String currencyCode,
    int periodMonths = 1,
  }) {
    final months = <String>{};
    final histTotals = <String, BigInt>{};
    for (final tx in allTransactions) {
      if (tx.isReversed ||
          !tx.countsAsExpense ||
          tx.amount.currencyCode != currencyCode) {
        continue;
      }
      final dt = tx.occurredAt.toLocal();
      months.add('${dt.year}-${dt.month}');
      final catKey = tx.categoryId ?? '_uncat';
      histTotals[catKey] =
          (histTotals[catKey] ?? BigInt.zero) + tx.amount.minorUnits;
    }
    final monthCount = math.max(1, months.length);

    final periodTotals = <String, BigInt>{};
    for (final tx in periodTransactions) {
      if (tx.isReversed ||
          !tx.countsAsExpense ||
          tx.amount.currencyCode != currencyCode) {
        continue;
      }
      final catKey = tx.categoryId ?? '_uncat';
      periodTotals[catKey] =
          (periodTotals[catKey] ?? BigInt.zero) + tx.amount.minorUnits;
    }

    final rows = <AutoBudgetRow>[];
    final sortedCats = histTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in sortedCats.take(6)) {
      final avgMonthlyMinor = e.value ~/ BigInt.from(monthCount);
      // Suggested target = 95% of historical average (gentle saving nudge), scaled to period
      final capMonthlyMinor =
          (avgMonthlyMinor * BigInt.from(95)) ~/ BigInt.from(100);
      final effectiveCap =
          capMonthlyMinor * BigInt.from(math.max(1, periodMonths));
      final actual = periodTotals[e.key] ?? BigInt.zero;
      rows.add(
        AutoBudgetRow(
          categoryId: e.key,
          categoryName: categoryNamesById[e.key] ?? 'Uncategorized',
          suggestedMonthlyCap: Money.fromMinor(
            effectiveCap > BigInt.zero ? effectiveCap : avgMonthlyMinor,
            currencyCode,
          ),
          actualSpent: Money.fromMinor(actual, currencyCode),
          historicalAvg: Money.fromMinor(avgMonthlyMinor, currencyCode),
        ),
      );
    }
    return rows;
  }

  /// Projects next month and 1-year income, spending, savings, and balance path.
  static FinancialPredictionSummary buildPredictions({
    required List<TransactionEntity> allTransactions,
    required Money currentBalance,
    required String currencyCode,
  }) {
    final buckets = buildMonthlyBuckets(
      transactions: allTransactions,
      currencyCode: currencyCode,
    );
    final trailing = buckets.length > 6
        ? buckets.sublist(buckets.length - 6)
        : buckets;
    final n = trailing.length;
    if (n == 0) {
      final z = Money.zero(currencyCode);
      return FinancialPredictionSummary(
        monthsAnalyzed: 0,
        confidence: 'Low',
        avgMonthlyIncome: z,
        avgMonthlyExpense: z,
        avgMonthlySavings: z,
        nextMonthIncome: z,
        nextMonthExpense: z,
        nextMonthSavings: z,
        oneYearIncome: z,
        oneYearExpense: z,
        oneYearSavings: z,
        projectedBalances12m: List.filled(12, currentBalance),
      );
    }

    var sumInc = BigInt.zero;
    var sumExp = BigInt.zero;
    for (final b in trailing) {
      sumInc += b.incomeMinor;
      sumExp += b.expenseMinor;
    }
    final avgInc = sumInc ~/ BigInt.from(n);
    final avgExp = sumExp ~/ BigInt.from(n);
    final avgSav = avgInc - avgExp;

    final balances = <Money>[];
    var running = currentBalance.minorUnits;
    for (var m = 1; m <= 12; m++) {
      running += avgSav;
      balances.add(Money.fromMinor(running, currencyCode));
    }

    final confidence = n >= 5 ? 'Good' : (n >= 2 ? 'Moderate' : 'Low');
    return FinancialPredictionSummary(
      monthsAnalyzed: n,
      confidence: confidence,
      avgMonthlyIncome: Money.fromMinor(avgInc, currencyCode),
      avgMonthlyExpense: Money.fromMinor(avgExp, currencyCode),
      avgMonthlySavings: Money.fromMinor(avgSav, currencyCode),
      nextMonthIncome: Money.fromMinor(avgInc, currencyCode),
      nextMonthExpense: Money.fromMinor(avgExp, currencyCode),
      nextMonthSavings: Money.fromMinor(avgSav, currencyCode),
      oneYearIncome: Money.fromMinor(avgInc * BigInt.from(12), currencyCode),
      oneYearExpense: Money.fromMinor(avgExp * BigInt.from(12), currencyCode),
      oneYearSavings: Money.fromMinor(avgSav * BigInt.from(12), currencyCode),
      projectedBalances12m: balances,
    );
  }

  /// Writes a clear, honest plain-language financial summary from verified data.
  static String buildHumanSummary({
    required String periodLabel,
    required CashFlowSummary cashFlow,
    required String reportingCurrency,
    required String? topCategoryName,
    required Money? topCategoryAmount,
    required PurchaseIntelligenceGroup? topProduct,
    required int activeLoanCount,
    required Money currentBalance,
  }) {
    if (cashFlow.income.isZero && cashFlow.expense.isZero) {
      return 'No income or spending records were found for $periodLabel in $reportingCurrency. '
          'Your current cash & bank balance is ${currentBalance.format()}. '
          'Once you add transactions for this period, Smart Money will explain your cash flow, top habits, and saving momentum here.';
    }

    final buf = StringBuffer();
    final net = cashFlow.netFlow;
    if (net.isNegative) {
      buf.write(
        'During $periodLabel, you spent ${cashFlow.expense.format()} while receiving ${cashFlow.income.format()} '
        '— a shortfall of ${net.abs().format()}. ',
      );
    } else {
      final rate = cashFlow.income.minorUnits > BigInt.zero
          ? ((net.minorUnits.toDouble() /
                        cashFlow.income.minorUnits.toDouble()) *
                    100)
                .round()
          : 0;
      buf.write(
        'During $periodLabel, you earned ${cashFlow.income.format()} and spent ${cashFlow.expense.format()}, '
        'saving ${net.format()}${rate > 0 ? ' ($rate% of income)' : ''}. ',
      );
    }

    if (topCategoryName != null && topCategoryAmount != null) {
      buf.write(
        'Your biggest spending category was $topCategoryName (${topCategoryAmount.format()}). ',
      );
    }
    if (topProduct != null) {
      buf.write(
        'Across purchases, you spent the most on ${topProduct.groupName} '
        '(${topProduct.totalSpent.format()} across ${topProduct.purchaseCount} purchase${topProduct.purchaseCount == 1 ? '' : 's'}). ',
      );
    }
    if (activeLoanCount > 0) {
      buf.write(
        'You currently have $activeLoanCount active loan${activeLoanCount == 1 ? '' : 's'} — keep an eye on upcoming due dates in the Loans section below. ',
      );
    }
    buf.write(
      'Your live cash & bank balance stands at ${currentBalance.format()}.',
    );
    return buf.toString();
  }
}
