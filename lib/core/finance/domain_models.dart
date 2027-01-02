import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:equatable/equatable.dart';

import 'money.dart';
import 'scaled_decimal.dart';

// ---------------------------------------------------------------------------
// Enums (single authoritative domain definitions)
// ---------------------------------------------------------------------------

enum AccountType {
  cash('cash', 'Cash & Wallet'),
  bank('bank', 'Bank / Savings'),
  digitalWallet('wallet', 'Digital Wallet'),
  creditCard('credit_card', 'Credit Card'),
  personal('personal', 'Personal Account'),
  professional('professional', 'Professional / Business'),
  investmentPlatform('investment_platform', 'Investment Platform'),
  loan('loan', 'Loan Account'),
  other('other', 'Other Account');

  const AccountType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  bool get isLiability =>
      this == AccountType.creditCard || this == AccountType.loan;

  bool get isCashEquivalent =>
      this == AccountType.cash ||
      this == AccountType.bank ||
      this == AccountType.digitalWallet ||
      this == AccountType.personal ||
      this == AccountType.professional ||
      this == AccountType.other;

  static AccountType fromDb(String value) => AccountType.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => AccountType.other,
  );
}

enum AccountStatus {
  active('active', 'Active'),
  archived('archived', 'Archived');

  const AccountStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AccountStatus fromDb(String value) => AccountStatus.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => AccountStatus.active,
  );
}

enum TransactionType {
  income('income', 'Money received'),
  expense('expense', 'Money spent'),
  transfer('transfer', 'Transfer');

  const TransactionType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static TransactionType fromDb(String value) =>
      TransactionType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => TransactionType.expense,
      );
}

enum CategoryKind {
  income('income', 'Income'),
  expense('expense', 'Expense'),
  investment('investment', 'Investment'),
  loan('loan', 'Loan');

  const CategoryKind(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static CategoryKind fromDb(String value) => CategoryKind.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => CategoryKind.expense,
  );
}

enum AllocationMethod {
  equal('equal', 'Equal split'),
  custom('custom', 'Custom amounts'),
  quantity('quantity', 'By quantity'),
  itemSpecific('item_specific', 'Item specific');

  const AllocationMethod(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AllocationMethod fromDb(String value) =>
      AllocationMethod.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => AllocationMethod.equal,
      );
}

enum SharedPeriodStatus {
  open('open', 'Open'),
  closed('closed', 'Closed');

  const SharedPeriodStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static SharedPeriodStatus fromDb(String value) =>
      SharedPeriodStatus.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SharedPeriodStatus.open,
      );
}

enum SettlementStatus {
  unpaid('unpaid', 'Unpaid'),
  partiallySettled('partially_settled', 'Partly settled'),
  settled('settled', 'Settled');

  const SettlementStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;
}

enum InvestmentGroup {
  profitableVenture('profitable_venture', 'Profitable Venture'),
  shareMarket('share_market', 'Share Market'),
  crypto('crypto', 'Crypto / Bitcoin'),
  nonProfitable('non_profitable', 'Non-Profitable / Other'),
  charity('charity', 'Charity / Donation');

  const InvestmentGroup(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static InvestmentGroup fromDb(String value) =>
      InvestmentGroup.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => InvestmentGroup.nonProfitable,
      );
}

enum ValuationSource {
  manual('manual', 'Manual entry'),
  imported('imported', 'Imported'),
  verified('verified', 'Verified source');

  const ValuationSource(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ValuationSource fromDb(String value) =>
      ValuationSource.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => ValuationSource.manual,
      );
}

enum LoanType {
  personal('personal', 'Personal Loan'),
  money('money', 'Money Loan'),
  business('business', 'Business Loan'),
  car('car', 'Car Loan'),
  house('house', 'House Loan'),
  gold('gold', 'Gold Loan'),
  farm('farm', 'Farm / Agri Loan'),
  education('education', 'Education Loan'),
  other('other', 'Other Loan');

  const LoanType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LoanType fromDb(String value) => LoanType.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => LoanType.personal,
  );
}

enum LoanInterestMethod {
  emi('emi', 'EMI (Equated Installment)'),
  reducingBalance('reducing_balance', 'Reducing Balance Loan'),
  flatRate('flat_rate', 'Flat Rate Loan'),
  simpleInterest('simple_interest', 'Simple Interest Loan'),
  compoundInterest('compound_interest', 'Compound Interest Loan'),
  bullet('bullet', 'Bullet Loan (Interest-only)');

  const LoanInterestMethod(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LoanInterestMethod fromDb(String value) =>
      LoanInterestMethod.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => LoanInterestMethod.reducingBalance,
      );
}

enum InterestRateBasis {
  daily('daily', 'Daily', 365),
  weekly('weekly', 'Weekly', 52),
  monthly('monthly', 'Monthly', 12),
  quarterly('quarterly', 'Quarterly', 4),
  halfYearly('half_yearly', 'Half-Yearly', 2),
  annual('annual', 'Annual', 1);

  const InterestRateBasis(this.dbValue, this.label, this.periodsPerYear);
  final String dbValue;
  final String label;
  final int periodsPerYear;

  /// Converts a stated rate in bps (e.g. 150 = 1.50% per [this] basis)
  /// to the nominal annual rate in bps (e.g. 1800 = 18.00% p.a.).
  int toAnnualBps(int statedRateBps) => statedRateBps * periodsPerYear;

  static InterestRateBasis fromDb(String? value) =>
      InterestRateBasis.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => InterestRateBasis.annual,
      );
}

enum PaymentFrequency {
  daily('daily', 'Daily', 365),
  weekly('weekly', 'Weekly', 52),
  biweekly('biweekly', 'Biweekly', 26),
  monthly('monthly', 'Monthly', 12),
  quarterly('quarterly', 'Quarterly', 4),
  halfYearly('half_yearly', 'Half-Yearly', 2),
  annual('annual', 'Yearly', 1);

  const PaymentFrequency(this.dbValue, this.label, this.periodsPerYear);
  final String dbValue;
  final String label;
  final int periodsPerYear;

  int scheduledPaymentCount(int termMonths) {
    if (termMonths <= 0) return 0;
    return switch (this) {
      PaymentFrequency.daily => ((termMonths * 365) / 12).round().clamp(
        1,
        36500,
      ),
      PaymentFrequency.weekly => ((termMonths * 52) / 12).round().clamp(
        1,
        10400,
      ),
      PaymentFrequency.biweekly => ((termMonths * 26) / 12).round().clamp(
        1,
        5200,
      ),
      PaymentFrequency.monthly => termMonths,
      PaymentFrequency.quarterly => (termMonths / 3).ceil().clamp(1, 1200),
      PaymentFrequency.halfYearly => (termMonths / 6).ceil().clamp(1, 600),
      PaymentFrequency.annual => (termMonths / 12).ceil().clamp(1, 300),
    };
  }

  DateTime addInterval(DateTime base, int steps) {
    final b = base.toUtc();
    return switch (this) {
      PaymentFrequency.daily => b.add(Duration(days: steps)),
      PaymentFrequency.weekly => b.add(Duration(days: steps * 7)),
      PaymentFrequency.biweekly => b.add(Duration(days: steps * 14)),
      PaymentFrequency.monthly => DateTime.utc(b.year, b.month + steps, b.day),
      PaymentFrequency.quarterly => DateTime.utc(
        b.year,
        b.month + (steps * 3),
        b.day,
      ),
      PaymentFrequency.halfYearly => DateTime.utc(
        b.year,
        b.month + (steps * 6),
        b.day,
      ),
      PaymentFrequency.annual => DateTime.utc(b.year + steps, b.month, b.day),
    };
  }

  static PaymentFrequency fromDb(String value) =>
      PaymentFrequency.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => PaymentFrequency.monthly,
      );
}

enum LoanStatus {
  active('active', 'Active'),
  closed('closed', 'Closed'),
  archived('archived', 'Archived');

  const LoanStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LoanStatus fromDb(String value) => LoanStatus.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => LoanStatus.active,
  );
}

enum AuditStatus {
  pass('PASS', 'Pass'),
  warning('WARNING', 'Warning'),
  fail('FAIL', 'Fail'),
  unavailable('UNAVAILABLE', 'Unverified');

  const AuditStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AuditStatus fromDb(String value) => AuditStatus.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => AuditStatus.unavailable,
  );
}

// ---------------------------------------------------------------------------
// Core Entities
// ---------------------------------------------------------------------------

class PersonEntity extends Equatable {
  const PersonEntity({
    required this.id,
    required this.name,
    required this.initials,
    this.phone,
    this.email,
    this.notes,
    this.isActive = true,
    this.isSelf = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String initials;
  final String? phone;
  final String? email;
  final String? notes;
  final bool isActive;
  final bool isSelf;
  final DateTime createdAt;
  final DateTime updatedAt;

  static String deriveInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  List<Object?> get props => [
    id,
    name,
    initials,
    phone,
    email,
    isActive,
    isSelf,
  ];
}

class HouseholdEntity extends Equatable {
  const HouseholdEntity({
    required this.id,
    required this.name,
    this.description,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? description;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [id, name, description, isActive];
}

class HouseholdMembershipEntity extends Equatable {
  const HouseholdMembershipEntity({
    required this.id,
    required this.householdId,
    required this.personId,
    required this.role,
    required this.joinedAt,
    this.leftAt,
    this.isActive = true,
  });

  final String id;
  final String householdId;
  final String personId;
  final String role;
  final DateTime joinedAt;
  final DateTime? leftAt;
  final bool isActive;

  @override
  List<Object?> get props => [
    id,
    householdId,
    personId,
    role,
    joinedAt,
    leftAt,
    isActive,
  ];
}

class AccountOwnerEntity extends Equatable {
  const AccountOwnerEntity({
    required this.accountId,
    required this.personId,
    this.ownershipShareBps = 10000,
  });

  final String accountId;
  final String personId;
  final int ownershipShareBps;

  @override
  List<Object?> get props => [accountId, personId, ownershipShareBps];
}

class AccountEntity extends Equatable {
  const AccountEntity({
    required this.id,
    required this.name,
    required this.type,
    this.institution,
    required this.currencyCode,
    required this.openingBalance,
    this.creditLimit,
    this.householdId,
    this.ownerPersonIds = const [],
    this.status = AccountStatus.active,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final AccountType type;
  final String? institution;
  final String currencyCode;
  final Money openingBalance;
  final Money? creditLimit;
  final String? householdId;
  final List<String> ownerPersonIds;
  final AccountStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
    id,
    name,
    type,
    institution,
    currencyCode,
    openingBalance,
    creditLimit,
    householdId,
    ownerPersonIds,
    status,
  ];
}

class CategoryEntity extends Equatable {
  const CategoryEntity({
    required this.id,
    required this.name,
    required this.kind,
    this.iconKey = 'category',
    this.isSystem = false,
    this.isArchived = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final CategoryKind kind;
  final String iconKey;
  final bool isSystem;
  final bool isArchived;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, name, kind, iconKey, isSystem, isArchived];
}

class PurchaseItemEntity extends Equatable {
  const PurchaseItemEntity({
    required this.id,
    required this.transactionId,
    this.productId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.total,
  });

  final String id;
  final String transactionId;
  final String? productId;
  final String name;
  final ScaledDecimal quantity;
  final String unit;
  final Money unitPrice;
  final Money total;

  @override
  List<Object?> get props => [
    id,
    transactionId,
    name,
    quantity,
    unit,
    unitPrice,
    total,
  ];
}

class TransactionEntity extends Equatable {
  const TransactionEntity({
    required this.id,
    required this.type,
    required this.amount,
    required this.occurredAt,
    this.categoryId,
    this.sourceAccountId,
    this.destinationAccountId,
    this.personId,
    this.householdId,
    required this.description,
    this.notes,
    this.idempotencyKey,
    this.linkedBatchId,
    this.linkedLoanRepaymentId,
    this.linkedInvestmentId,
    this.linkedSettlementId,
    this.isReversed = false,
    this.reversedByTxId,
    this.reversalReason,
    this.items = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final TransactionType type;
  final Money amount;
  final DateTime occurredAt;
  final String? categoryId;
  final String? sourceAccountId;
  final String? destinationAccountId;
  final String? personId;
  final String? householdId;
  final String description;
  final String? notes;
  final String? idempotencyKey;
  final String? linkedBatchId;
  final String? linkedLoanRepaymentId;
  final String? linkedInvestmentId;
  final String? linkedSettlementId;
  final bool isReversed;
  final String? reversedByTxId;
  final String? reversalReason;
  final List<PurchaseItemEntity> items;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Settlement repayments clear receivables — they are NOT counted as new income!
  bool get countsAsIncome =>
      !isReversed &&
      type == TransactionType.income &&
      linkedSettlementId == null;

  /// Transfers are strictly excluded from expense analytics!
  bool get countsAsExpense => !isReversed && type == TransactionType.expense;

  @override
  List<Object?> get props => [
    id,
    type,
    amount,
    occurredAt,
    categoryId,
    sourceAccountId,
    destinationAccountId,
    personId,
    householdId,
    description,
    isReversed,
    linkedBatchId,
    linkedSettlementId,
    linkedLoanRepaymentId,
  ];
}

class SharedExpensePeriodEntity extends Equatable {
  const SharedExpensePeriodEntity({
    required this.id,
    required this.name,
    this.householdId,
    required this.currencyCode,
    required this.startDate,
    required this.endDate,
    this.status = SharedPeriodStatus.open,
    this.closedAt,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? householdId;
  final String currencyCode;
  final DateTime startDate;
  final DateTime endDate;
  final SharedPeriodStatus status;
  final DateTime? closedAt;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
    id,
    name,
    householdId,
    currencyCode,
    startDate,
    endDate,
    status,
  ];
}

class SharedItemParticipantDraft extends Equatable {
  const SharedItemParticipantDraft({
    required this.personId,
    this.quantity,
    this.customAmount,
  });

  final String personId;
  final ScaledDecimal? quantity;
  final Money? customAmount;

  @override
  List<Object?> get props => [personId, quantity, customAmount];
}

class SharedItemParticipantEntity extends Equatable {
  const SharedItemParticipantEntity({
    required this.id,
    required this.itemId,
    required this.personId,
    this.quantity,
    required this.allocated,
    required this.roundingAdjustmentMinor,
  });

  final String id;
  final String itemId;
  final String personId;
  final ScaledDecimal? quantity;
  final Money allocated;
  final BigInt roundingAdjustmentMinor;

  @override
  List<Object?> get props => [
    id,
    itemId,
    personId,
    allocated,
    roundingAdjustmentMinor,
  ];
}

class SharedPurchaseItemEntity extends Equatable {
  const SharedPurchaseItemEntity({
    required this.id,
    required this.batchId,
    this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.allocationMethod,
    this.participants = const [],
  });

  final String id;
  final String batchId;
  final String? productId;
  final String name;
  final ScaledDecimal quantity;
  final Money unitPrice;
  final Money total;
  final AllocationMethod allocationMethod;
  final List<SharedItemParticipantEntity> participants;

  @override
  List<Object?> get props => [
    id,
    batchId,
    name,
    total,
    allocationMethod,
    participants,
  ];
}

class SharedAllocationEntity extends Equatable {
  const SharedAllocationEntity({
    required this.id,
    required this.batchId,
    required this.personId,
    required this.allocated,
    required this.roundingAdjustmentMinor,
    required this.isPayer,
  });

  final String id;
  final String batchId;
  final String personId;
  final Money allocated;
  final BigInt roundingAdjustmentMinor;
  final bool isPayer;

  @override
  List<Object?> get props => [
    id,
    batchId,
    personId,
    allocated,
    roundingAdjustmentMinor,
    isPayer,
  ];
}

class SharedPurchaseBatchEntity extends Equatable {
  const SharedPurchaseBatchEntity({
    required this.id,
    required this.periodId,
    required this.payerPersonId,
    required this.paymentAccountId,
    required this.linkedTransactionId,
    required this.currencyCode,
    required this.total,
    required this.occurredAt,
    required this.description,
    this.notes,
    this.status = 'active',
    this.items = const [],
    this.allocations = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String periodId;
  final String payerPersonId;
  final String paymentAccountId;
  final String linkedTransactionId;
  final String currencyCode;
  final Money total;
  final DateTime occurredAt;
  final String description;
  final String? notes;
  final String status;
  final List<SharedPurchaseItemEntity> items;
  final List<SharedAllocationEntity> allocations;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
    id,
    periodId,
    payerPersonId,
    total,
    status,
    items,
    allocations,
  ];
}

class SettlementEntity extends Equatable {
  const SettlementEntity({
    required this.id,
    required this.periodId,
    this.batchId,
    required this.fromPersonId,
    required this.toPersonId,
    required this.amount,
    this.destinationAccountId,
    this.linkedTransactionId,
    required this.settledAt,
    this.notes,
    this.status = 'active',
  });

  final String id;
  final String periodId;
  final String? batchId;
  final String fromPersonId;
  final String toPersonId;
  final Money amount;
  final String? destinationAccountId;
  final String? linkedTransactionId;
  final DateTime settledAt;
  final String? notes;
  final String status;

  @override
  List<Object?> get props => [
    id,
    periodId,
    batchId,
    fromPersonId,
    toPersonId,
    amount,
    status,
  ];
}

class InvestmentValuationEntity extends Equatable {
  const InvestmentValuationEntity({
    required this.id,
    required this.investmentId,
    required this.value,
    required this.valuedAt,
    required this.source,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String investmentId;
  final Money value;
  final DateTime valuedAt;
  final ValuationSource source;
  final String? notes;
  final DateTime createdAt;

  bool isStaleAt(DateTime now) =>
      now.toUtc().difference(valuedAt.toUtc()).inDays > 30;

  @override
  List<Object?> get props => [id, investmentId, value, valuedAt, source];
}

class InvestmentEntity extends Equatable {
  const InvestmentEntity({
    required this.id,
    required this.name,
    required this.groupType,
    this.accountId,
    this.personId,
    this.householdId,
    required this.currencyCode,
    required this.investedAmount,
    this.notes,
    this.status = 'active',
    this.valuations = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final InvestmentGroup groupType;
  final String? accountId;
  final String? personId;
  final String? householdId;
  final String currencyCode;
  final Money investedAmount;
  final String? notes;
  final String status;
  final List<InvestmentValuationEntity> valuations;
  final DateTime createdAt;
  final DateTime updatedAt;

  InvestmentValuationEntity? get latestValuation {
    if (valuations.isEmpty) return null;
    final sorted = [...valuations]
      ..sort((a, b) => b.valuedAt.compareTo(a.valuedAt));
    return sorted.first;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    groupType,
    investedAmount,
    status,
    valuations,
  ];
}

class LoanRepaymentEntity extends Equatable {
  const LoanRepaymentEntity({
    required this.id,
    required this.loanId,
    this.paymentAccountId,
    this.linkedTransactionId,
    required this.paidAt,
    required this.total,
    required this.principalPart,
    required this.interestPart,
    required this.penaltyPart,
    required this.feePart,
    this.notes,
    this.status = 'active',
  });

  final String id;
  final String loanId;
  final String? paymentAccountId;
  final String? linkedTransactionId;
  final DateTime paidAt;
  final Money total;
  final Money principalPart;
  final Money interestPart;
  final Money penaltyPart;
  final Money feePart;
  final String? notes;
  final String status;

  @override
  List<Object?> get props => [
    id,
    loanId,
    total,
    principalPart,
    interestPart,
    penaltyPart,
    feePart,
    status,
  ];
}

class GoldCollateralItem extends Equatable {
  const GoldCollateralItem({required this.name, this.grams, this.notes});

  final String name;
  final double? grams;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'name': name,
    if (grams != null) 'grams': grams,
    if (notes != null && notes!.isNotEmpty) 'notes': notes,
  };

  factory GoldCollateralItem.fromJson(Map<String, dynamic> m) =>
      GoldCollateralItem(
        name: (m['name'] as String?) ?? '',
        grams: (m['grams'] as num?)?.toDouble(),
        notes: m['notes'] as String?,
      );

  @override
  List<Object?> get props => [name, grams, notes];
}

class LoanCollateral extends Equatable {
  const LoanCollateral({
    this.goldTotalGrams,
    this.goldItems = const [],
    this.documentDetails,
  });

  final double? goldTotalGrams;
  final List<GoldCollateralItem> goldItems;
  final String? documentDetails;

  bool get isEmpty =>
      (goldTotalGrams == null || goldTotalGrams! <= 0) &&
      goldItems.isEmpty &&
      (documentDetails == null || documentDetails!.trim().isEmpty);

  String? toJsonString() {
    if (isEmpty) return null;
    return jsonEncode({
      if (goldTotalGrams != null) 'goldTotalGrams': goldTotalGrams,
      if (goldItems.isNotEmpty)
        'goldItems': goldItems.map((i) => i.toJson()).toList(),
      if (documentDetails != null && documentDetails!.trim().isNotEmpty)
        'documentDetails': documentDetails!.trim(),
    });
  }

  static LoanCollateral? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final itemsRaw = decoded['goldItems'];
      final items = itemsRaw is List
          ? itemsRaw
                .whereType<Map>()
                .map(
                  (m) => GoldCollateralItem.fromJson(
                    m.map((k, v) => MapEntry(k.toString(), v)),
                  ),
                )
                .where((i) => i.name.trim().isNotEmpty)
                .toList()
          : const <GoldCollateralItem>[];
      final col = LoanCollateral(
        goldTotalGrams: (decoded['goldTotalGrams'] as num?)?.toDouble(),
        goldItems: items,
        documentDetails: decoded['documentDetails'] as String?,
      );
      return col.isEmpty ? null : col;
    } catch (_) {
      return null;
    }
  }

  String toSummary() {
    final parts = <String>[];
    if (goldTotalGrams != null && goldTotalGrams! > 0) {
      parts.add('${goldTotalGrams!.toStringAsFixed(2)} g gold');
    }
    if (goldItems.isNotEmpty) {
      parts.add(
        goldItems
            .map(
              (i) => i.grams != null && i.grams! > 0
                  ? '${i.name} (${i.grams!.toStringAsFixed(2)}g)'
                  : i.name,
            )
            .join(', '),
      );
    }
    if (documentDetails != null && documentDetails!.trim().isNotEmpty) {
      parts.add(documentDetails!.trim());
    }
    return parts.join(' • ');
  }

  @override
  List<Object?> get props => [goldTotalGrams, goldItems, documentDetails];
}

class LoanEntity extends Equatable {
  const LoanEntity({
    required this.id,
    required this.name,
    required this.loanType,
    this.institution,
    this.accountNumber,
    this.countryName,
    this.accountId,
    this.personId,
    this.householdId,
    required this.currencyCode,
    required this.principal,
    required this.annualRateBps,
    this.rateBasis = InterestRateBasis.annual,
    this.statedRateBps,
    required this.method,
    this.accrualFrequency = PaymentFrequency.monthly,
    this.paymentFrequency = PaymentFrequency.monthly,
    required this.termMonths,
    required this.emi,
    required this.startDate,
    this.endDate,
    this.nextDueDate,
    this.status = LoanStatus.active,
    this.collateral,
    this.notes,
    this.repayments = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final LoanType loanType;
  final String? institution;
  final String? accountNumber;
  final String? countryName;
  final String? accountId;
  final String? personId;
  final String? householdId;
  final String currencyCode;
  final Money principal;

  /// Effective/nominal annual interest rate in basis points (e.g. 1050 = 10.50% p.a.).
  final int annualRateBps;

  /// Original rate basis chosen by user (Daily, Monthly, Quarterly, Annual, etc.).
  final InterestRateBasis rateBasis;

  /// Stated rate in basis points in [rateBasis] (e.g. 150 = 1.50% per month).
  final int? statedRateBps;
  final LoanInterestMethod method;
  final PaymentFrequency accrualFrequency;
  final PaymentFrequency paymentFrequency;
  final int termMonths;
  final Money emi;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime? nextDueDate;
  final LoanStatus status;
  final LoanCollateral? collateral;
  final String? notes;
  final List<LoanRepaymentEntity> repayments;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Exact stated rate bps falling back to [annualRateBps] for legacy rows.
  int get effectiveStatedRateBps => statedRateBps ?? annualRateBps;

  @override
  List<Object?> get props => [
    id,
    name,
    loanType,
    principal,
    annualRateBps,
    method,
    termMonths,
    emi,
    status,
    repayments,
  ];
}

class AuditFindingEntity extends Equatable {
  const AuditFindingEntity({
    required this.id,
    required this.runId,
    required this.checkKey,
    required this.checkName,
    required this.status,
    required this.summary,
    required this.evidenceJson,
  });

  final String id;
  final String runId;
  final String checkKey;
  final String checkName;
  final AuditStatus status;
  final String summary;
  final String evidenceJson;

  @override
  List<Object?> get props => [id, runId, checkKey, status, summary];
}

class AuditRunEntity extends Equatable {
  const AuditRunEntity({
    required this.id,
    required this.ranAt,
    required this.overallStatus,
    required this.passCount,
    required this.warningCount,
    required this.failCount,
    required this.unavailableCount,
    required this.durationMs,
    this.findings = const [],
  });

  final String id;
  final DateTime ranAt;
  final AuditStatus overallStatus;
  final int passCount;
  final int warningCount;
  final int failCount;
  final int unavailableCount;
  final int durationMs;
  final List<AuditFindingEntity> findings;

  @override
  List<Object?> get props => [
    id,
    ranAt,
    overallStatus,
    passCount,
    warningCount,
    failCount,
    unavailableCount,
  ];
}

class BackupRecordEntity extends Equatable {
  const BackupRecordEntity({
    required this.id,
    required this.operation,
    required this.fileName,
    required this.schemaVersion,
    required this.checksumSha256,
    required this.encrypted,
    required this.status,
    this.errorMessage,
    required this.createdAt,
  });

  final String id;
  final String operation; // 'backup' | 'restore'
  final String fileName;
  final int schemaVersion;
  final String checksumSha256;
  final bool encrypted;
  final String status; // 'success' | 'failed'
  final String? errorMessage;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    operation,
    fileName,
    checksumSha256,
    status,
    createdAt,
  ];
}

class ChangeHistoryEntity extends Equatable {
  const ChangeHistoryEntity({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.summary,
    required this.occurredAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String action;
  final String summary;
  final DateTime occurredAt;

  @override
  List<Object?> get props => [id, entityType, entityId, action, occurredAt];
}
