import '../errors/app_failure.dart';
import 'domain_models.dart';
import 'money.dart';
import 'scaled_decimal.dart';

/// Pure-Dart draft item for creating a shared purchase batch atomically.
class SharedItemDraft {
  const SharedItemDraft({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.allocationMethod,
    required this.participants,
  });

  final String name;
  final ScaledDecimal quantity;
  final Money unitPrice;
  final Money total;
  final AllocationMethod allocationMethod;
  final List<SharedItemParticipantDraft> participants;
}

/// Pure-Dart draft item for linking line items to a single expense transaction.
class PurchaseItemDraft {
  const PurchaseItemDraft({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.total,
  });

  final String name;
  final ScaledDecimal quantity;
  final String unit;
  final Money unitPrice;
  final Money total;
}

/// Immutable snapshot of all persisted financial state for consistent
/// single-pass calculation across Home, Analysis, Reports, and Audit.
class FinancialSnapshot {
  const FinancialSnapshot({
    required this.currencies,
    required this.people,
    required this.households,
    required this.memberships,
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.periods,
    required this.batches,
    required this.settlements,
    required this.investments,
    required this.loans,
    required this.exchangeRates,
    required this.preferences,
  });

  final List<CurrencySpec> currencies;
  final List<PersonEntity> people;
  final List<HouseholdEntity> households;
  final List<HouseholdMembershipEntity> memberships;
  final List<AccountEntity> accounts;
  final List<CategoryEntity> categories;
  final List<TransactionEntity> transactions;
  final List<SharedExpensePeriodEntity> periods;
  final List<SharedPurchaseBatchEntity> batches;
  final List<SettlementEntity> settlements;
  final List<InvestmentEntity> investments;
  final List<LoanEntity> loans;
  final List<ExchangeRateRecord> exchangeRates;
  final Map<String, String> preferences;
}

/// Single pure-Dart repository contract for Smart Money persistence.
/// Zero Flutter, SQLite, or HTTP imports.
abstract class SmartMoneyRepository {
  // Snapshot & preferences
  Future<Result<FinancialSnapshot>> loadSnapshot();
  Future<Result<Map<String, String>>> getPreferences();
  Future<Result<void>> setPreference(String key, String value);

  // People
  Future<Result<PersonEntity>> savePerson({
    String? id,
    required String name,
    String? phone,
    String? email,
    String? notes,
    bool isSelf = false,
    bool isActive = true,
  });
  Future<Result<void>> setPersonActive(String id, bool isActive);

  // Households & Membership history
  Future<Result<HouseholdEntity>> saveHousehold({
    String? id,
    required String name,
    String? description,
    bool isActive = true,
  });
  Future<Result<void>> addHouseholdMember({
    required String householdId,
    required String personId,
    String role = 'member',
  });
  Future<Result<void>> removeHouseholdMember({required String membershipId});

  // Categories
  Future<Result<CategoryEntity>> saveCategory({
    String? id,
    required String name,
    required CategoryKind kind,
    String iconKey = 'category',
  });
  Future<Result<void>> setCategoryArchived(String id, bool archived);

  // Accounts
  Future<Result<AccountEntity>> saveAccount({
    String? id,
    required String name,
    required AccountType type,
    String? institution,
    required String currencyCode,
    required Money openingBalance,
    Money? creditLimit,
    String? householdId,
    required List<String> ownerPersonIds,
    String? notes,
  });
  Future<Result<void>> setAccountStatus(String id, AccountStatus status);

  // Transactions (Income, Expense, Transfer, Purchase Items)
  Future<Result<TransactionEntity>> createTransaction({
    required TransactionType type,
    required Money amount,
    required DateTime occurredAt,
    String? categoryId,
    String? sourceAccountId,
    String? destinationAccountId,
    String? personId,
    String? householdId,
    required String description,
    String? notes,
    String? idempotencyKey,
    List<PurchaseItemDraft> purchaseItems = const [],
    Money? destinationAmount,
    Money? transferFee,
  });
  Future<Result<TransactionEntity>> updateTransaction({
    required String id,
    required Money amount,
    required DateTime occurredAt,
    String? categoryId,
    String? sourceAccountId,
    String? destinationAccountId,
    String? personId,
    String? householdId,
    required String description,
    String? notes,
  });
  Future<Result<void>> reverseTransaction({
    required String id,
    required String reason,
  });

  // Shared Expenses & Settlements (Atomic!)
  Future<Result<SharedExpensePeriodEntity>> saveSharedPeriod({
    String? id,
    required String name,
    String? householdId,
    required String currencyCode,
    required DateTime startDate,
    required DateTime endDate,
    String? notes,
  });
  Future<Result<void>> setSharedPeriodStatus(
    String periodId,
    SharedPeriodStatus status, {
    String? reason,
  });
  Future<Result<SharedPurchaseBatchEntity>> createSharedPurchaseBatch({
    required String periodId,
    required String payerPersonId,
    required String paymentAccountId,
    required String currencyCode,
    required DateTime occurredAt,
    required String description,
    String? categoryId,
    String? householdId,
    String? notes,
    String? idempotencyKey,
    required List<SharedItemDraft> items,
  });
  Future<Result<void>> reverseSharedBatch({
    required String id,
    required String reason,
  });
  Future<Result<SettlementEntity>> recordSettlement({
    required String periodId,
    String? batchId,
    required String fromPersonId,
    required String toPersonId,
    required Money amount,
    String? destinationAccountId,
    required DateTime settledAt,
    String? notes,
    String? idempotencyKey,
  });
  Future<Result<void>> reverseSettlement({
    required String id,
    required String reason,
  });

  // Wealth: Investments & Loans
  Future<Result<InvestmentEntity>> saveInvestment({
    String? id,
    required String name,
    required InvestmentGroup groupType,
    InvestmentAccountType? accountType,
    String? institution,
    String? accountNumber,
    String? countryName,
    String? accountId,
    String? personId,
    String? householdId,
    required String currencyCode,
    required Money investedAmount,
    Money? fees,
    double? units,
    Money? unitPrice,
    DateTime? startDate,
    int? tenureMonths,
    DateTime? maturityDate,
    int? expectedRateBps,
    PaymentFrequency compoundingFrequency = PaymentFrequency.quarterly,
    InvestmentPayoutFrequency payoutFrequency =
        InvestmentPayoutFrequency.atMaturity,
    InvestmentRiskLevel riskLevel = InvestmentRiskLevel.moderate,
    InvestmentDetails? details,
    Money? initialValuation,
    ValuationSource initialValuationSource = ValuationSource.manual,
    String? notes,
    bool recordFundingTransaction = false,
  });
  Future<Result<InvestmentValuationEntity>> addInvestmentValuation({
    required String investmentId,
    required Money value,
    required DateTime valuedAt,
    required ValuationSource source,
    String? notes,
  });
  Future<Result<void>> setInvestmentStatus(String id, String status);

  Future<Result<LoanEntity>> saveLoan({
    String? id,
    required String name,
    required LoanType loanType,
    String? institution,
    String? accountNumber,
    String? countryName,
    String? accountId,
    String? personId,
    String? householdId,
    required String currencyCode,
    required Money principal,
    required int annualRateBps,
    InterestRateBasis rateBasis = InterestRateBasis.annual,
    int? statedRateBps,
    required LoanInterestMethod method,
    PaymentFrequency accrualFrequency = PaymentFrequency.monthly,
    PaymentFrequency paymentFrequency = PaymentFrequency.monthly,
    required int termMonths,
    required DateTime startDate,
    DateTime? endDate,
    DateTime? nextDueDate,
    LoanCollateral? collateral,
    String? notes,
  });
  Future<Result<LoanRepaymentEntity>> recordLoanRepayment({
    required String loanId,
    String? paymentAccountId,
    required DateTime paidAt,
    required Money total,
    required Money principalPart,
    required Money interestPart,
    required Money penaltyPart,
    required Money feePart,
    String? notes,
    String? idempotencyKey,
    Money? paymentAccountAmount,
    Money? transferFee,
  });
  Future<Result<void>> reverseLoanRepayment({
    required String id,
    required String reason,
  });
  Future<Result<void>> setLoanStatus(String id, LoanStatus status);

  // Exchange rates
  Future<Result<List<ExchangeRateRecord>>> getExchangeRates();
  Future<Result<void>> upsertExchangeRates(List<ExchangeRateRecord> rates);

  // Audit, Change History, Backup & Diagnostics
  Future<Result<AuditRunEntity>> runAndPersistAudit();
  Future<Result<List<AuditRunEntity>>> getAuditHistory({int limit = 20});
  Future<Result<List<ChangeHistoryEntity>>> getChangeHistory({
    String? entityType,
    String? entityId,
    int limit = 100,
  });
  Future<Result<Map<String, dynamic>>> exportRawDatabaseJson();
  Future<Result<void>> restoreFromRawDatabaseJson(Map<String, dynamic> payload);
  Future<Result<Map<String, int>>> importLegacyBackupJson(
    Map<String, dynamic> payload,
  );
  Future<Result<void>> recordBackupEvent(BackupRecordEntity record);
  Future<Result<List<BackupRecordEntity>>> getBackupHistory({int limit = 30});
  Future<Result<void>> eraseAllUserData();
  Future<Result<Map<String, Object?>>> checkDatabaseHealth();
}
