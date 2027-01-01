import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/backup/legacy_backup_codec.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/finance/domain_models.dart';
import 'package:smart_money/core/finance/financial_engine.dart';
import 'package:smart_money/core/logging/app_logger.dart';

import '../helpers/test_db.dart';

void main() {
  test('imports portable Smart Money JSON backup atomically and exports round-trip', () async {
    final logger = AppLogger();
    final db = await openTestDatabase(logger: logger);
    final repo = SqliteSmartMoneyRepository(appDb: db, logger: logger);

    final syntheticBackup = <String, dynamic>{
      'settings': {
        'isDarkTheme': true,
        'currencyCode': 'EUR',
        'currencySymbol': '€',
        'currencyCountry': 'Montenegro',
        'themeName': 'Forest Green',
      },
      'profile': {
        'name': 'Alex Rivera',
        'email': 'alex@example.com',
        'phone': '+38260000000',
        'country': 'Montenegro',
        'countryOfOrigin': 'India',
        'currentResidence': 'Montenegro',
        'avatarUri': '',
      },
      'houses': [
        {'name': 'Coastal Home'},
        {'name': 'Family Home'},
      ],
      'persons': [
        {'name': 'Alex Rivera'},
        {'name': 'Sam Rivera'},
      ],
      'categories': [
        {'name': 'Salary / Wages', 'isIncome': true},
        {'name': 'Groceries', 'isIncome': false},
      ],
      'transactions': [
        {
          'id': 1,
          'type': 'Income',
          'amount': 1200.50,
          'description': 'Monthly Salary',
          'category': 'Salary / Wages',
          'house': 'Coastal Home',
          'person': 'Alex Rivera',
          'date': DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
          'notes': '',
          'createdDate': DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
          'updatedDate': DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
          'recognisedProduct': 'Monthly Salary',
        },
        {
          'id': 2,
          'type': 'Expense',
          'amount': 45.25,
          'description': 'Supermarket',
          'category': 'Groceries',
          'house': 'Coastal Home',
          'person': 'Alex Rivera',
          'date': DateTime.utc(2026, 12, 2).millisecondsSinceEpoch,
          'notes': 'Weekly food',
          'createdDate': DateTime.utc(2026, 12, 2).millisecondsSinceEpoch,
          'updatedDate': DateTime.utc(2026, 12, 2).millisecondsSinceEpoch,
          'recognisedProduct': 'Fresh Milk',
        },
      ],
      'loans': [
        {
          'id': 10,
          'category': 'Gold Loan',
          'bank': 'Sample Bank',
          'amount': 600000,
          'interestRate': 10.25,
          'durationMonths': 12,
          'fromDate': DateTime.utc(2026, 10, 1).millisecondsSinceEpoch,
          'toDate': DateTime.utc(2027, 10, 1).millisecondsSinceEpoch,
          'accountNumber': 'TEST-001',
          'remainingBalance': 589999.79,
          'isDailyInterest': true,
          'country': 'India',
          'isClosed': false,
          'lastPaidDate': DateTime.utc(2026, 11, 1).millisecondsSinceEpoch,
          'loanType': 'Reducing Balance Loan (Declining Balance)',
          'person': 'Sam Rivera',
          'house': 'Family Home',
          'interestSchedule': 'Daily',
          'paymentFrequency': 'Monthly',
          'nextDueDate': DateTime.utc(2027, 1, 2).millisecondsSinceEpoch,
          'totalPrincipalPaid': 10000.21,
          'totalInterestPaid': 5054.79,
          'totalPenaltyPaid': 0,
          'totalExtraChargesPaid': 0,
          'currency': '₹',
          'settlementStatus': 'Active',
          'goldGrams': 50.0,
        },
      ],
      'loan_repayments': [],
      'investments': [],
      'budgets': [],
      'saving_goals': [],
    };

    expect(LegacyBackupCodec.isLegacyBackup(syntheticBackup), isTrue);
    final preview = LegacyBackupCodec.previewLegacy(syntheticBackup);
    expect(preview.transactionCount, 2);
    expect(preview.loanCount, 1);
    expect(preview.currencyCode, 'EUR');

    final importRes = await repo.importLegacyBackupJson(syntheticBackup);
    expect(importRes.isSuccess, isTrue);

    final snap = (await repo.loadSnapshot()).valueOrNull!;
    expect(snap.preferences['theme_family'], 'emerald_forest');
    expect(snap.preferences['theme_mode'], 'dark');
    expect(snap.preferences['reporting_currency'], 'EUR');
    expect(snap.preferences['profile_name'], 'Alex Rivera');
    expect(snap.preferences['profile_onboarded'], 'true');
    expect(snap.households.length, 2);
    expect(snap.people.length, 2);
    expect(snap.transactions.length, 2);
    expect(snap.loans.length, 1);

    final cashFlow = FinancialEngine.calculateCashFlow(
      currencyCode: 'EUR',
      transactions: snap.transactions,
    );
    expect(cashFlow.income.minorUnits, BigInt.from(120050));
    expect(cashFlow.expense.minorUnits, BigInt.from(4525));

    final loan = snap.loans.first;
    expect(loan.currencyCode, 'INR');
    expect(loan.loanType, LoanType.gold);
    final pos = FinancialEngine.calculateLoanPosition(loan);
    expect(pos.remainingPrincipal.minorUnits, BigInt.from(58999979));

    // Export back to portable JSON and confirm signature
    final exportedStr = LegacyBackupCodec.exportSnapshotToJson(snap);
    final exportedJson = jsonDecode(exportedStr) as Map<String, dynamic>;
    expect(LegacyBackupCodec.isLegacyBackup(exportedJson), isTrue);
    expect((exportedJson['transactions'] as List).length, 2);
    expect((exportedJson['loans'] as List).length, 1);

    await db.close();
  });
}
