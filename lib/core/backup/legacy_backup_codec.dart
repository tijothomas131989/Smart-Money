import 'dart:convert';

import 'package:intl/intl.dart';

import '../finance/country_catalog.dart';
import '../finance/domain_models.dart';
import '../finance/financial_engine.dart';
import '../finance/money.dart';
import '../finance/repository_contract.dart';
import '../finance/user_profile.dart';

/// Detected backup summary shown to the user before confirming restore.
class LegacyBackupPreview {
  const LegacyBackupPreview({
    required this.format,
    required this.profileName,
    required this.currencyCode,
    required this.residenceCountry,
    required this.themeName,
    required this.houseCount,
    required this.personCount,
    required this.categoryCount,
    required this.transactionCount,
    required this.loanCount,
    required this.loanRepaymentCount,
    required this.investmentCount,
  });

  final String format; // 'smart_money_json' or 'encrypted_smbak'
  final String profileName;
  final String currencyCode;
  final String residenceCountry;
  final String themeName;
  final int houseCount;
  final int personCount;
  final int categoryCount;
  final int transactionCount;
  final int loanCount;
  final int loanRepaymentCount;
  final int investmentCount;

  String get summaryLine =>
      '$houseCount house(s) • $personCount people • $categoryCount categories • '
      '$transactionCount transaction(s) • $loanCount loan(s)'
      '${investmentCount > 0 ? ' • $investmentCount investment(s)' : ''}';
}

/// Codec for the standard Smart Money JSON backup schema:
/// `{ settings, profile, houses, persons, categories, transactions, loans, loan_repayments, investments, budgets, saving_goals }`.
class LegacyBackupCodec {
  LegacyBackupCodec._();

  static const Set<String> _signatureKeys = {
    'transactions',
    'categories',
    'persons',
    'houses',
  };

  /// Returns true if [decoded] matches the Smart Money portable JSON backup format.
  static bool isLegacyBackup(Object? decoded) {
    if (decoded is! Map) return false;
    final keys = decoded.keys.map((e) => e.toString()).toSet();
    return _signatureKeys.every(keys.contains) &&
        (decoded['transactions'] is List) &&
        (decoded['categories'] is List);
  }

  /// Returns true if [raw] looks like our AES-256-GCM `.smbak` encrypted envelope.
  static bool isEncryptedEnvelope(Object? decoded) {
    if (decoded is! Map) return false;
    return decoded.containsKey('ciphertext') &&
        decoded.containsKey('salt') &&
        decoded.containsKey('nonce');
  }

  static LegacyBackupPreview previewLegacy(Map<String, dynamic> data) {
    final settings = _asMap(data['settings']);
    final profile = _asMap(data['profile']);
    final rawCurrency =
        (settings['currencyCode'] as String?) ??
        (settings['currencySymbol'] as String?) ??
        'INR';
    return LegacyBackupPreview(
      format: 'smart_money_json',
      profileName: (profile['name'] as String?)?.trim() ?? '',
      currencyCode: CountryCatalog.resolveCurrencyCode(rawCurrency),
      residenceCountry:
          (profile['currentResidence'] as String?)?.trim().isNotEmpty == true
          ? (profile['currentResidence'] as String).trim()
          : ((settings['currencyCountry'] as String?)?.trim() ?? 'India'),
      themeName: (settings['themeName'] as String?)?.trim() ?? '',
      houseCount: _asList(data['houses']).length,
      personCount: _asList(data['persons']).length,
      categoryCount: _asList(data['categories']).length,
      transactionCount: _asList(data['transactions']).length,
      loanCount: _asList(data['loans']).length,
      loanRepaymentCount: _asList(data['loan_repayments']).length,
      investmentCount: _asList(data['investments']).length,
    );
  }

  /// Maps legacy theme names (e.g. "Forest Green") to our 10 permanent theme family IDs.
  static String mapThemeNameToFamilyId(String? themeName) {
    final lower = (themeName ?? '').trim().toLowerCase();
    if (lower.contains('forest') ||
        lower.contains('emerald') ||
        lower.contains('green')) {
      return 'emerald_forest';
    }
    if (lower.contains('violet') || lower.contains('purple')) {
      return 'pure_violet';
    }
    if (lower.contains('indigo') || lower.contains('ivory')) {
      return 'ivory_indigo';
    }
    if (lower.contains('gold') || lower.contains('amber')) {
      return 'imperial_gold';
    }
    if (lower.contains('ruby') ||
        lower.contains('crimson') ||
        lower.contains('red')) {
      return 'crimson_ruby';
    }
    if (lower.contains('cyan') ||
        lower.contains('teal') ||
        lower.contains('arctic')) {
      return 'arctic_cyan';
    }
    if (lower.contains('sunset') ||
        lower.contains('orange') ||
        lower.contains('volcanic')) {
      return 'volcanic_sunset';
    }
    if (lower.contains('magenta') ||
        lower.contains('orchid') ||
        lower.contains('pink')) {
      return 'orchid_magenta';
    }
    if (lower.contains('citrus') ||
        lower.contains('lime') ||
        lower.contains('botanical')) {
      return 'botanical_citrus';
    }
    return 'royal_sapphire';
  }

  static String mapFamilyIdToThemeName(String? familyId) => switch (familyId) {
    'emerald_forest' => 'Forest Green',
    'pure_violet' => 'Pure Violet',
    'ivory_indigo' => 'Ivory Indigo',
    'imperial_gold' => 'Imperial Gold',
    'crimson_ruby' => 'Crimson Ruby',
    'arctic_cyan' => 'Arctic Cyan',
    'volcanic_sunset' => 'Volcanic Sunset',
    'orchid_magenta' => 'Orchid Magenta',
    'botanical_citrus' => 'Botanical Citrus',
    _ => 'Royal Sapphire',
  };

  static LoanType mapLoanType(String? category, String? loanType) {
    final combined = '${category ?? ''} ${loanType ?? ''}'.toLowerCase();
    if (combined.contains('gold')) return LoanType.gold;
    if (combined.contains('car') ||
        combined.contains('vehicle') ||
        combined.contains('auto')) {
      return LoanType.car;
    }
    if (combined.contains('house') ||
        combined.contains('home') ||
        combined.contains('mortgage') ||
        combined.contains('property')) {
      return LoanType.house;
    }
    if (combined.contains('business')) return LoanType.business;
    if (combined.contains('money') || combined.contains('personal')) {
      return LoanType.personal;
    }
    return LoanType.other;
  }

  static LoanInterestMethod mapInterestMethod(String? loanType) {
    final lower = (loanType ?? '').toLowerCase();
    if (lower.contains('flat')) return LoanInterestMethod.flatRate;
    if (lower.contains('bullet')) return LoanInterestMethod.bullet;
    return LoanInterestMethod.reducingBalance;
  }

  static PaymentFrequency mapPaymentFrequency(String? freq) {
    final lower = (freq ?? '').toLowerCase();
    if (lower.contains('quarter')) return PaymentFrequency.quarterly;
    if (lower.contains('annual') || lower.contains('year')) {
      return PaymentFrequency.annual;
    }
    return PaymentFrequency.monthly;
  }

  /// Parses JSON numbers accurately using decimal string conversion (no double math drift).
  static Money parseMoney(Object? raw, String currencyCode) {
    if (raw == null) return Money.zero(currencyCode);
    final str = raw is num ? _numToPlainDecimal(raw) : raw.toString().trim();
    return Money.tryParse(str, currencyCode) ?? Money.zero(currencyCode);
  }

  static String _numToPlainDecimal(num v) {
    if (v is int) return v.toString();
    final s = v.toString();
    if (!s.contains('e') && !s.contains('E')) return s;
    return v.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static DateTime parseEpochMs(Object? raw, {DateTime? fallback}) {
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true);
    }
    if (raw is String) {
      final parsedInt = int.tryParse(raw);
      if (parsedInt != null) {
        return DateTime.fromMillisecondsSinceEpoch(parsedInt, isUtc: true);
      }
      final parsedIso = DateTime.tryParse(raw);
      if (parsedIso != null) return parsedIso.toUtc();
    }
    return (fallback ?? DateTime.now()).toUtc();
  }

  static String buildBackupFileName(DateTime localNow) {
    final datePart = DateFormat('dd_MMMM_yyyy').format(localNow);
    final timePart = DateFormat('hh.mm_a').format(localNow);
    return 'Smart_Money_Backup_-_${datePart}_at_$timePart.json';
  }

  /// Exports the entire current [FinancialSnapshot] in the exact portable Smart Money JSON format.
  static String exportSnapshotToJson(FinancialSnapshot snap) {
    final prefs = snap.preferences;
    final profile = UserProfile.fromPreferences(prefs);
    final currencyCode =
        prefs['reporting_currency'] ?? profile.currentCurrencyCode;
    final currencySpec = CurrencyCatalog.lookup(currencyCode);
    final residenceInfo = CountryCatalog.byName(
      profile.currentResidenceCountry,
    );
    final isDark = prefs['theme_mode'] == 'dark';

    final houseById = {for (final h in snap.households) h.id: h.name};
    final personById = {for (final p in snap.people) p.id: p.name};
    final catById = {for (final c in snap.categories) c.id: c.name};

    final txList = <Map<String, dynamic>>[];
    for (var i = 0; i < snap.transactions.length; i++) {
      final t = snap.transactions[i];
      if (t.isReversed) continue;
      final firstItem = t.items.isNotEmpty ? t.items.first.name : t.description;
      txList.add({
        'id': i + 1,
        'type': t.type == TransactionType.income
            ? 'Income'
            : (t.type == TransactionType.transfer ? 'Transfer' : 'Expense'),
        'amount': t.amount.toDisplayDouble(),
        'description': t.description,
        'category': catById[t.categoryId] ?? 'Other',
        'house': houseById[t.householdId] ?? '',
        'person': personById[t.personId] ?? profile.fullName,
        'date': t.occurredAt.millisecondsSinceEpoch,
        'notes': t.notes ?? '',
        'createdDate': t.createdAt.millisecondsSinceEpoch,
        'updatedDate': t.updatedAt.millisecondsSinceEpoch,
        'loanId': t.linkedLoanRepaymentId,
        'investmentId': t.linkedInvestmentId,
        'targetCurrencyAmount': null,
        'targetCurrencySymbol': null,
        'recognisedProduct': firstItem,
        'principalPaid': 0,
        'interestPaid': 0,
        'penaltyPaid': 0,
        'feesPaid': 0,
        'remainingPrincipal': 0,
        'outstandingInterest': 0,
        'outstandingBalance': 0,
        'loanProgress': 0,
      });
    }

    final loanList = <Map<String, dynamic>>[];
    for (var i = 0; i < snap.loans.length; i++) {
      final l = snap.loans[i];
      final pos = FinancialEngine.calculateLoanPosition(l);
      final pNum = l.principal.toDisplayDouble();
      final remNum = pos.remainingPrincipal.toDisplayDouble();
      final prinPaidNum = pos.principalPaid.toDisplayDouble();
      final intPaidNum = pos.interestPaid.toDisplayDouble();
      final penPaidNum = pos.penaltiesPaid.toDisplayDouble();
      final feePaidNum = pos.feesPaid.toDisplayDouble();
      loanList.add({
        'id': i + 1,
        'category': l.loanType.label,
        'bank': l.institution ?? l.name,
        'amount': pNum,
        'interestRate': l.annualRateBps / 100.0,
        'durationMonths': l.termMonths,
        'fromDate': l.startDate.millisecondsSinceEpoch,
        'toDate': l.endDate?.millisecondsSinceEpoch,
        'accountNumber': '',
        'remainingBalance': remNum,
        'isDailyInterest': l.accrualFrequency.dbValue == 'daily',
        'country': profile.countryOfOrigin,
        'isClosed': l.status == LoanStatus.closed,
        'lastPaidDate': l.repayments.isNotEmpty
            ? l.repayments.last.paidAt.millisecondsSinceEpoch
            : null,
        'lastPaidAmount': l.repayments.isNotEmpty
            ? l.repayments.last.total.toDisplayDouble()
            : 0,
        'loanType': l.method == LoanInterestMethod.flatRate
            ? 'Flat Rate Loan'
            : (l.method == LoanInterestMethod.bullet
                  ? 'Bullet Loan'
                  : 'Reducing Balance Loan (Declining Balance)'),
        'person': personById[l.personId] ?? profile.fullName,
        'house': houseById[l.householdId] ?? '',
        'interestSchedule': l.accrualFrequency.label,
        'paymentFrequency': l.paymentFrequency.label,
        'nextDueDate': l.nextDueDate?.millisecondsSinceEpoch,
        'totalPrincipalPaid': prinPaidNum,
        'totalInterestPaid': intPaidNum,
        'totalPenaltyPaid': penPaidNum,
        'totalExtraChargesPaid': feePaidNum,
        'initialPrincipalPaid': 0,
        'initialInterestPaid': 0,
        'initialPenaltyPaid': 0,
        'accruedInterest': intPaidNum,
        'outstandingBalance': remNum,
        'daysSinceLastPayment': 0,
        'currency': CurrencyCatalog.lookup(l.currencyCode).symbol.trim(),
        'createdDate': l.createdAt.millisecondsSinceEpoch,
        'updatedDate': l.updatedAt.millisecondsSinceEpoch,
        'settlementStatus': l.status == LoanStatus.closed ? 'Closed' : 'Active',
        'loanPurpose': l.notes ?? '',
      });
    }

    final invList = <Map<String, dynamic>>[];
    for (var i = 0; i < snap.investments.length; i++) {
      final inv = snap.investments[i];
      final perf = FinancialEngine.calculateInvestmentPerformance(inv);
      invList.add({
        'id': i + 1,
        'name': inv.name,
        'groupType': inv.groupType.dbValue,
        'currencyCode': inv.currencyCode,
        'investedAmount': inv.investedAmount.toDisplayDouble(),
        'currentValue': perf.currentValue?.toDisplayDouble(),
        'person': personById[inv.personId] ?? profile.fullName,
        'house': houseById[inv.householdId] ?? '',
        'notes': inv.notes ?? '',
        'status': inv.status,
      });
    }

    final payload = <String, dynamic>{
      'settings': {
        'isDarkTheme': isDark,
        'currencyCode': currencyCode,
        'currencySymbol': currencySpec.symbol.trim(),
        'currencyCountry': residenceInfo.name,
        'themeName': mapFamilyIdToThemeName(prefs['theme_family']),
      },
      'profile': {
        'name': profile.fullName,
        'email': profile.email,
        'phone': profile.phone,
        'country': profile.currentResidenceCountry,
        'countryOfOrigin': profile.countryOfOrigin,
        'currentResidence': profile.currentResidenceCountry,
        'avatarUri': profile.avatarPath,
      },
      'houses': [
        for (final h in snap.households) {'name': h.name},
      ],
      'persons': [
        for (final p in snap.people) {'name': p.name},
      ],
      'categories': [
        for (final c in snap.categories.where(
          (c) =>
              c.kind == CategoryKind.income || c.kind == CategoryKind.expense,
        ))
          {'name': c.name, 'isIncome': c.kind == CategoryKind.income},
      ],
      'transactions': txList,
      'loans': loanList,
      'loan_repayments': <Map<String, dynamic>>[],
      'investments': invList,
      'budgets': <Map<String, dynamic>>[],
      'saving_goals': <Map<String, dynamic>>[],
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Map<String, dynamic> _asMap(Object? raw) =>
      raw is Map ? raw.map((k, v) => MapEntry(k.toString(), v)) : const {};

  static List<dynamic> _asList(Object? raw) => raw is List ? raw : const [];
}
