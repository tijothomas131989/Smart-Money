import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../backup/legacy_backup_codec.dart';
import '../errors/app_failure.dart';
import '../finance/country_catalog.dart';
import '../finance/domain_models.dart';
import '../finance/financial_engine.dart';
import '../finance/money.dart';
import '../finance/repository_contract.dart';
import '../finance/scaled_decimal.dart';
import '../finance/user_profile.dart';
import '../logging/app_logger.dart';
import 'app_database.dart';

/// Authoritative SQLite implementation of [SmartMoneyRepository].
/// All multi-record mutations run inside atomic SQLite transactions.
class SqliteSmartMoneyRepository implements SmartMoneyRepository {
  SqliteSmartMoneyRepository({required this.appDb, required this.logger}) {
    logger.attachIncidentSink(_persistIncident);
  }

  final AppDatabase appDb;
  final AppLogger logger;
  static const _uuid = Uuid();

  Database get _db => appDb.db;

  String _nowIso() => DateTime.now().toUtc().toIso8601String();
  DateTime _parseDt(String iso) => DateTime.parse(iso).toUtc();

  Future<void> _logChange(
    DatabaseExecutor ex,
    String entityType,
    String entityId,
    String action,
    String summary,
  ) async {
    await ex.insert('change_history', {
      'id': _uuid.v4(),
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'summary': AppLogger.redact(summary),
      'occurred_at': _nowIso(),
    });
  }

  Future<void> _persistIncident(LogEntry entry) async {
    try {
      await _db.insert('incident_logs', {
        'id': _uuid.v4(),
        'severity': entry.severity.name.toUpperCase(),
        'area': entry.area,
        'message': entry.message,
        'likely_cause': entry.likelyCause,
        'resolution_hint': entry.resolutionHint,
        'is_resolved': 0,
        'occurred_at': entry.occurredAt.toIso8601String(),
      });
    } catch (_) {
      // Never recurse if DB itself is closed during shutdown.
    }
  }

  @override
  Future<Result<FinancialSnapshot>> loadSnapshot() async {
    try {
      final currenciesRows = await _db.query(
        'currencies',
        orderBy: 'is_common DESC, code ASC',
      );
      final peopleRows = await _db.query(
        'people',
        orderBy: 'is_self DESC, name ASC',
      );
      final householdRows = await _db.query('households', orderBy: 'name ASC');
      final memberRows = await _db.query(
        'household_memberships',
        orderBy: 'joined_at DESC',
      );
      final accountRows = await _db.query(
        'accounts',
        orderBy: 'status ASC, name ASC',
      );
      final ownerRows = await _db.query('account_owners');
      final catRows = await _db.query(
        'categories',
        orderBy: 'kind ASC, name ASC',
      );
      final txRows = await _db.query(
        'transactions',
        orderBy: 'occurred_at DESC, created_at DESC',
      );
      final pItemRows = await _db.query('purchase_items');
      final periodRows = await _db.query(
        'shared_expense_periods',
        orderBy: 'start_date DESC',
      );
      final batchRows = await _db.query(
        'shared_purchase_batches',
        orderBy: 'occurred_at DESC',
      );
      final sItemRows = await _db.query('shared_purchase_items');
      final sPartRows = await _db.query('shared_item_participants');
      final sAllocRows = await _db.query('shared_allocations');
      final settlementRows = await _db.query(
        'settlements',
        orderBy: 'settled_at DESC',
      );
      final invRows = await _db.query('investments', orderBy: 'name ASC');
      final invValRows = await _db.query(
        'investment_valuations',
        orderBy: 'valued_at DESC',
      );
      final loanRows = await _db.query(
        'loans',
        orderBy: 'status ASC, name ASC',
      );
      final repRows = await _db.query(
        'loan_repayments',
        orderBy: 'paid_at DESC',
      );
      final fxRows = await _db.query('exchange_rates');
      final prefRows = await _db.query('app_preferences');

      final currencies = currenciesRows
          .map(
            (r) => CurrencySpec(
              code: r['code'] as String,
              name: r['name'] as String,
              symbol: r['symbol'] as String,
              precision: r['precision'] as int,
              isCommon: (r['is_common'] as int) == 1,
            ),
          )
          .toList();

      final people = peopleRows.map(_mapPerson).toList();
      final households = householdRows.map(_mapHousehold).toList();
      final memberships = memberRows
          .map(
            (r) => HouseholdMembershipEntity(
              id: r['id'] as String,
              householdId: r['household_id'] as String,
              personId: r['person_id'] as String,
              role: r['role'] as String,
              joinedAt: _parseDt(r['joined_at'] as String),
              leftAt: r['left_at'] == null
                  ? null
                  : _parseDt(r['left_at'] as String),
              isActive: (r['is_active'] as int) == 1,
            ),
          )
          .toList();

      final ownersByAccount = <String, List<String>>{};
      for (final o in ownerRows) {
        ownersByAccount
            .putIfAbsent(o['account_id'] as String, () => [])
            .add(o['person_id'] as String);
      }

      final accounts = accountRows.map((r) {
        final code = r['currency_code'] as String;
        final id = r['id'] as String;
        return AccountEntity(
          id: id,
          name: r['name'] as String,
          type: AccountType.fromDb(r['type'] as String),
          institution: r['institution'] as String?,
          currencyCode: code,
          openingBalance: Money.fromMinor(
            BigInt.parse(r['opening_balance_minor'] as String),
            code,
          ),
          creditLimit: r['credit_limit_minor'] == null
              ? null
              : Money.fromMinor(
                  BigInt.parse(r['credit_limit_minor'] as String),
                  code,
                ),
          householdId: r['household_id'] as String?,
          ownerPersonIds: ownersByAccount[id] ?? const [],
          status: AccountStatus.fromDb(r['status'] as String),
          notes: r['notes'] as String?,
          createdAt: _parseDt(r['created_at'] as String),
          updatedAt: _parseDt(r['updated_at'] as String),
        );
      }).toList();

      final categories = catRows
          .map(
            (r) => CategoryEntity(
              id: r['id'] as String,
              name: r['name'] as String,
              kind: CategoryKind.fromDb(r['kind'] as String),
              iconKey: r['icon_key'] as String,
              isSystem: (r['is_system'] as int) == 1,
              isArchived: (r['is_archived'] as int) == 1,
              createdAt: _parseDt(r['created_at'] as String),
            ),
          )
          .toList();

      final pItemsByTx = <String, List<PurchaseItemEntity>>{};
      final txCurrById = {
        for (final r in txRows) r['id'] as String: r['currency_code'] as String,
      };
      for (final r in pItemRows) {
        final txId = r['transaction_id'] as String;
        final code = txCurrById[txId] ?? 'INR';
        pItemsByTx
            .putIfAbsent(txId, () => [])
            .add(
              PurchaseItemEntity(
                id: r['id'] as String,
                transactionId: txId,
                productId: r['product_id'] as String?,
                name: r['name'] as String,
                quantity: ScaledDecimal.fromStorageString(
                  r['quantity_scaled'] as String,
                ),
                unit: r['unit'] as String,
                unitPrice: Money.fromMinor(
                  BigInt.parse(r['unit_price_minor'] as String),
                  code,
                ),
                total: Money.fromMinor(
                  BigInt.parse(r['total_minor'] as String),
                  code,
                ),
              ),
            );
      }

      final transactions = txRows.map((r) {
        final id = r['id'] as String;
        final code = r['currency_code'] as String;
        return TransactionEntity(
          id: id,
          type: TransactionType.fromDb(r['type'] as String),
          amount: Money.fromMinor(
            BigInt.parse(r['amount_minor'] as String),
            code,
          ),
          occurredAt: _parseDt(r['occurred_at'] as String),
          categoryId: r['category_id'] as String?,
          sourceAccountId: r['source_account_id'] as String?,
          destinationAccountId: r['destination_account_id'] as String?,
          personId: r['person_id'] as String?,
          householdId: r['household_id'] as String?,
          description: r['description'] as String,
          notes: r['notes'] as String?,
          idempotencyKey: r['idempotency_key'] as String?,
          linkedBatchId: r['linked_batch_id'] as String?,
          linkedLoanRepaymentId: r['linked_loan_repayment_id'] as String?,
          linkedInvestmentId: r['linked_investment_id'] as String?,
          linkedSettlementId: r['linked_settlement_id'] as String?,
          isReversed: (r['is_reversed'] as int) == 1,
          reversedByTxId: r['reversed_by_tx_id'] as String?,
          reversalReason: r['reversal_reason'] as String?,
          items: pItemsByTx[id] ?? const [],
          createdAt: _parseDt(r['created_at'] as String),
          updatedAt: _parseDt(r['updated_at'] as String),
        );
      }).toList();

      final periods = periodRows
          .map(
            (r) => SharedExpensePeriodEntity(
              id: r['id'] as String,
              name: r['name'] as String,
              householdId: r['household_id'] as String?,
              currencyCode: r['currency_code'] as String,
              startDate: _parseDt(r['start_date'] as String),
              endDate: _parseDt(r['end_date'] as String),
              status: SharedPeriodStatus.fromDb(r['status'] as String),
              closedAt: r['closed_at'] == null
                  ? null
                  : _parseDt(r['closed_at'] as String),
              notes: r['notes'] as String?,
              createdAt: _parseDt(r['created_at'] as String),
              updatedAt: _parseDt(r['updated_at'] as String),
            ),
          )
          .toList();

      final batchCurr = {
        for (final r in batchRows)
          r['id'] as String: r['currency_code'] as String,
      };
      final itemCurr = <String, String>{};
      final partsByItem = <String, List<SharedItemParticipantEntity>>{};
      for (final r in sItemRows) {
        itemCurr[r['id'] as String] =
            batchCurr[r['batch_id'] as String] ?? 'INR';
      }
      for (final r in sPartRows) {
        final itemId = r['item_id'] as String;
        final code = itemCurr[itemId] ?? 'INR';
        partsByItem
            .putIfAbsent(itemId, () => [])
            .add(
              SharedItemParticipantEntity(
                id: r['id'] as String,
                itemId: itemId,
                personId: r['person_id'] as String,
                quantity: r['quantity_scaled'] == null
                    ? null
                    : ScaledDecimal.fromStorageString(
                        r['quantity_scaled'] as String,
                      ),
                allocated: Money.fromMinor(
                  BigInt.parse(r['allocated_minor'] as String),
                  code,
                ),
                roundingAdjustmentMinor: BigInt.parse(
                  r['rounding_adjustment_minor'] as String,
                ),
              ),
            );
      }

      final itemsByBatch = <String, List<SharedPurchaseItemEntity>>{};
      for (final r in sItemRows) {
        final id = r['id'] as String;
        final batchId = r['batch_id'] as String;
        final code = batchCurr[batchId] ?? 'INR';
        itemsByBatch
            .putIfAbsent(batchId, () => [])
            .add(
              SharedPurchaseItemEntity(
                id: id,
                batchId: batchId,
                productId: r['product_id'] as String?,
                name: r['name'] as String,
                quantity: ScaledDecimal.fromStorageString(
                  r['quantity_scaled'] as String,
                ),
                unitPrice: Money.fromMinor(
                  BigInt.parse(r['unit_price_minor'] as String),
                  code,
                ),
                total: Money.fromMinor(
                  BigInt.parse(r['total_minor'] as String),
                  code,
                ),
                allocationMethod: AllocationMethod.fromDb(
                  r['allocation_method'] as String,
                ),
                participants: partsByItem[id] ?? const [],
              ),
            );
      }

      final allocsByBatch = <String, List<SharedAllocationEntity>>{};
      for (final r in sAllocRows) {
        final batchId = r['batch_id'] as String;
        final code = batchCurr[batchId] ?? 'INR';
        allocsByBatch
            .putIfAbsent(batchId, () => [])
            .add(
              SharedAllocationEntity(
                id: r['id'] as String,
                batchId: batchId,
                personId: r['person_id'] as String,
                allocated: Money.fromMinor(
                  BigInt.parse(r['allocated_minor'] as String),
                  code,
                ),
                roundingAdjustmentMinor: BigInt.parse(
                  r['rounding_adjustment_minor'] as String,
                ),
                isPayer: (r['is_payer'] as int) == 1,
              ),
            );
      }

      final batches = batchRows.map((r) {
        final id = r['id'] as String;
        final code = r['currency_code'] as String;
        return SharedPurchaseBatchEntity(
          id: id,
          periodId: r['period_id'] as String,
          payerPersonId: r['payer_person_id'] as String,
          paymentAccountId: r['payment_account_id'] as String,
          linkedTransactionId: r['linked_transaction_id'] as String,
          currencyCode: code,
          total: Money.fromMinor(
            BigInt.parse(r['total_minor'] as String),
            code,
          ),
          occurredAt: _parseDt(r['occurred_at'] as String),
          description: r['description'] as String,
          notes: r['notes'] as String?,
          status: r['status'] as String,
          items: itemsByBatch[id] ?? const [],
          allocations: allocsByBatch[id] ?? const [],
          createdAt: _parseDt(r['created_at'] as String),
          updatedAt: _parseDt(r['updated_at'] as String),
        );
      }).toList();

      final settlements = settlementRows
          .map(
            (r) => SettlementEntity(
              id: r['id'] as String,
              periodId: r['period_id'] as String,
              batchId: r['batch_id'] as String?,
              fromPersonId: r['from_person_id'] as String,
              toPersonId: r['to_person_id'] as String,
              amount: Money.fromMinor(
                BigInt.parse(r['amount_minor'] as String),
                r['currency_code'] as String,
              ),
              destinationAccountId: r['destination_account_id'] as String?,
              linkedTransactionId: r['linked_transaction_id'] as String?,
              settledAt: _parseDt(r['settled_at'] as String),
              notes: r['notes'] as String?,
              status: r['status'] as String,
            ),
          )
          .toList();

      final invCurr = {
        for (final r in invRows)
          r['id'] as String: r['currency_code'] as String,
      };
      final valsByInv = <String, List<InvestmentValuationEntity>>{};
      for (final r in invValRows) {
        final invId = r['investment_id'] as String;
        final code = invCurr[invId] ?? 'INR';
        valsByInv
            .putIfAbsent(invId, () => [])
            .add(
              InvestmentValuationEntity(
                id: r['id'] as String,
                investmentId: invId,
                value: Money.fromMinor(
                  BigInt.parse(r['value_minor'] as String),
                  code,
                ),
                valuedAt: _parseDt(r['valued_at'] as String),
                source: ValuationSource.fromDb(r['source'] as String),
                notes: r['notes'] as String?,
                createdAt: _parseDt(r['created_at'] as String),
              ),
            );
      }

      final investments = invRows.map((r) {
        final id = r['id'] as String;
        final code = r['currency_code'] as String;
        final feesRaw = r['fees_minor'] as String?;
        final unitPriceRaw = r['unit_price_minor'] as String?;
        final startRaw = r['start_date'] as String?;
        final matRaw = r['maturity_date'] as String?;
        final compRaw = r['compounding_frequency'] as String?;
        final payoutRaw = r['payout_frequency'] as String?;
        final riskRaw = r['risk_level'] as String?;
        final accTypeRaw = r['account_type'] as String?;
        return InvestmentEntity(
          id: id,
          name: r['name'] as String,
          groupType: InvestmentGroup.fromDb(r['group_type'] as String),
          accountType: accTypeRaw == null
              ? null
              : InvestmentAccountType.fromDb(accTypeRaw),
          institution: r['institution'] as String?,
          accountNumber: r['account_number'] as String?,
          countryName: r['country_name'] as String?,
          accountId: r['account_id'] as String?,
          personId: r['person_id'] as String?,
          householdId: r['household_id'] as String?,
          currencyCode: code,
          investedAmount: Money.fromMinor(
            BigInt.parse(r['invested_minor'] as String),
            code,
          ),
          fees: feesRaw == null
              ? null
              : Money.fromMinor(BigInt.parse(feesRaw), code),
          units: (r['units'] as num?)?.toDouble(),
          unitPrice: unitPriceRaw == null
              ? null
              : Money.fromMinor(BigInt.parse(unitPriceRaw), code),
          startDate: startRaw == null ? null : _parseDt(startRaw),
          tenureMonths: r['tenure_months'] as int?,
          maturityDate: matRaw == null ? null : _parseDt(matRaw),
          expectedRateBps: r['expected_rate_bps'] as int?,
          compoundingFrequency: compRaw == null
              ? PaymentFrequency.quarterly
              : PaymentFrequency.fromDb(compRaw),
          payoutFrequency: InvestmentPayoutFrequency.fromDb(payoutRaw),
          riskLevel: InvestmentRiskLevel.fromDb(riskRaw),
          details: InvestmentDetails.fromJsonString(
            r['details_json'] as String?,
          ),
          notes: r['notes'] as String?,
          status: r['status'] as String,
          valuations: valsByInv[id] ?? const [],
          createdAt: _parseDt(r['created_at'] as String),
          updatedAt: _parseDt(r['updated_at'] as String),
        );
      }).toList();

      final loanCurr = {
        for (final r in loanRows)
          r['id'] as String: r['currency_code'] as String,
      };
      final repsByLoan = <String, List<LoanRepaymentEntity>>{};
      for (final r in repRows) {
        final loanId = r['loan_id'] as String;
        final code = loanCurr[loanId] ?? 'INR';
        repsByLoan
            .putIfAbsent(loanId, () => [])
            .add(
              LoanRepaymentEntity(
                id: r['id'] as String,
                loanId: loanId,
                paymentAccountId: r['payment_account_id'] as String?,
                linkedTransactionId: r['linked_transaction_id'] as String?,
                paidAt: _parseDt(r['paid_at'] as String),
                total: Money.fromMinor(
                  BigInt.parse(r['total_minor'] as String),
                  code,
                ),
                principalPart: Money.fromMinor(
                  BigInt.parse(r['principal_minor'] as String),
                  code,
                ),
                interestPart: Money.fromMinor(
                  BigInt.parse(r['interest_minor'] as String),
                  code,
                ),
                penaltyPart: Money.fromMinor(
                  BigInt.parse(r['penalty_minor'] as String),
                  code,
                ),
                feePart: Money.fromMinor(
                  BigInt.parse(r['fee_minor'] as String),
                  code,
                ),
                notes: r['notes'] as String?,
                status: r['status'] as String,
              ),
            );
      }

      final loans = loanRows.map((r) {
        final id = r['id'] as String;
        final code = r['currency_code'] as String;
        return LoanEntity(
          id: id,
          name: r['name'] as String,
          loanType: LoanType.fromDb(r['loan_type'] as String),
          institution: r['institution'] as String?,
          accountNumber: r['account_number'] as String?,
          countryName: r['country_name'] as String?,
          accountId: r['account_id'] as String?,
          personId: r['person_id'] as String?,
          householdId: r['household_id'] as String?,
          currencyCode: code,
          principal: Money.fromMinor(
            BigInt.parse(r['principal_minor'] as String),
            code,
          ),
          annualRateBps: r['annual_rate_bps'] as int,
          rateBasis: InterestRateBasis.fromDb(r['rate_basis'] as String?),
          statedRateBps: r['stated_rate_bps'] as int?,
          method: LoanInterestMethod.fromDb(r['method'] as String),
          accrualFrequency: PaymentFrequency.fromDb(
            r['accrual_frequency'] as String,
          ),
          paymentFrequency: PaymentFrequency.fromDb(
            r['payment_frequency'] as String,
          ),
          termMonths: r['term_months'] as int,
          emi: Money.fromMinor(BigInt.parse(r['emi_minor'] as String), code),
          startDate: _parseDt(r['start_date'] as String),
          endDate: r['end_date'] == null
              ? null
              : _parseDt(r['end_date'] as String),
          nextDueDate: r['next_due_date'] == null
              ? null
              : _parseDt(r['next_due_date'] as String),
          status: LoanStatus.fromDb(r['status'] as String),
          collateral: LoanCollateral.fromJsonString(
            r['collateral_json'] as String?,
          ),
          notes: r['notes'] as String?,
          repayments: repsByLoan[id] ?? const [],
          createdAt: _parseDt(r['created_at'] as String),
          updatedAt: _parseDt(r['updated_at'] as String),
        );
      }).toList();

      final rates = fxRows
          .map(
            (r) => ExchangeRateRecord(
              baseCurrency: r['base_currency'] as String,
              quoteCurrency: r['quote_currency'] as String,
              rate: ScaledDecimal.fromStorageString(r['rate_scaled'] as String),
              provider: r['provider'] as String,
              fetchedAt: _parseDt(r['fetched_at'] as String),
              sourceType: r['source_type'] as String,
            ),
          )
          .toList();

      final prefs = {
        for (final r in prefRows) r['key'] as String: r['value'] as String,
      };

      return Success(
        FinancialSnapshot(
          currencies: currencies,
          people: people,
          households: households,
          memberships: memberships,
          accounts: accounts,
          categories: categories,
          transactions: transactions,
          periods: periods,
          batches: batches,
          settlements: settlements,
          investments: investments,
          loans: loans,
          exchangeRates: rates,
          preferences: prefs,
        ),
      );
    } catch (e) {
      logger.error('repository', 'Failed to load snapshot', cause: e);
      return FailureResult(
        DatabaseFailure('Could not load financial data.', cause: e),
      );
    }
  }

  PersonEntity _mapPerson(Map<String, Object?> r) => PersonEntity(
    id: r['id'] as String,
    name: r['name'] as String,
    initials: r['initials'] as String,
    phone: r['phone'] as String?,
    email: r['email'] as String?,
    notes: r['notes'] as String?,
    isActive: (r['is_active'] as int) == 1,
    isSelf: (r['is_self'] as int) == 1,
    createdAt: _parseDt(r['created_at'] as String),
    updatedAt: _parseDt(r['updated_at'] as String),
  );

  HouseholdEntity _mapHousehold(Map<String, Object?> r) => HouseholdEntity(
    id: r['id'] as String,
    name: r['name'] as String,
    description: r['description'] as String?,
    isActive: (r['is_active'] as int) == 1,
    createdAt: _parseDt(r['created_at'] as String),
    updatedAt: _parseDt(r['updated_at'] as String),
  );

  @override
  Future<Result<Map<String, String>>> getPreferences() async {
    try {
      final rows = await _db.query('app_preferences');
      return Success({
        for (final r in rows) r['key'] as String: r['value'] as String,
      });
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Failed to read preferences.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setPreference(String key, String value) async {
    try {
      await _db.insert('app_preferences', {
        'key': key,
        'value': value,
        'updated_at': _nowIso(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Failed to save preference.', cause: e),
      );
    }
  }

  @override
  Future<Result<PersonEntity>> savePerson({
    String? id,
    required String name,
    String? phone,
    String? email,
    String? notes,
    bool isSelf = false,
    bool isActive = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Person name is required.'));
    }
    try {
      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final personId = id ?? _uuid.v4();
      final initials = PersonEntity.deriveInitials(trimmed);

      await _db.transaction((txn) async {
        if (isSelf) {
          await txn.update('people', {'is_self': 0});
        }
        if (id == null) {
          await txn.insert('people', {
            'id': personId,
            'name': trimmed,
            'initials': initials,
            'phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
            'email': email?.trim().isEmpty == true ? null : email?.trim(),
            'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
            'is_active': isActive ? 1 : 0,
            'is_self': isSelf ? 1 : 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          await _logChange(
            txn,
            'person',
            personId,
            'create',
            'Added person $trimmed',
          );
        } else {
          await txn.update(
            'people',
            {
              'name': trimmed,
              'initials': initials,
              'phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
              'email': email?.trim().isEmpty == true ? null : email?.trim(),
              'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
              'is_active': isActive ? 1 : 0,
              'is_self': isSelf ? 1 : 0,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [personId],
          );
          await _logChange(
            txn,
            'person',
            personId,
            'update',
            'Updated person $trimmed',
          );
        }
      });

      return Success(
        PersonEntity(
          id: personId,
          name: trimmed,
          initials: initials,
          phone: phone?.trim(),
          email: email?.trim(),
          notes: notes?.trim(),
          isActive: isActive,
          isSelf: isSelf,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      logger.error('people', 'Failed to save person', cause: e);
      return FailureResult(DatabaseFailure('Could not save person.', cause: e));
    }
  }

  @override
  Future<Result<void>> setPersonActive(String id, bool isActive) async {
    try {
      await _db.transaction((txn) async {
        await txn.update(
          'people',
          {'is_active': isActive ? 1 : 0, 'updated_at': _nowIso()},
          where: 'id = ?',
          whereArgs: [id],
        );
        await _logChange(
          txn,
          'person',
          id,
          isActive ? 'reactivate' : 'archive',
          'Set person active=$isActive',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update person status.', cause: e),
      );
    }
  }

  @override
  Future<Result<HouseholdEntity>> saveHousehold({
    String? id,
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('Household name is required.'),
      );
    }
    try {
      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final hhId = id ?? _uuid.v4();

      await _db.transaction((txn) async {
        if (id == null) {
          await txn.insert('households', {
            'id': hhId,
            'name': trimmed,
            'description': description?.trim().isEmpty == true
                ? null
                : description?.trim(),
            'is_active': isActive ? 1 : 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          await _logChange(
            txn,
            'household',
            hhId,
            'create',
            'Created household $trimmed',
          );
        } else {
          await txn.update(
            'households',
            {
              'name': trimmed,
              'description': description?.trim().isEmpty == true
                  ? null
                  : description?.trim(),
              'is_active': isActive ? 1 : 0,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [hhId],
          );
          await _logChange(
            txn,
            'household',
            hhId,
            'update',
            'Updated household $trimmed',
          );
        }
      });

      return Success(
        HouseholdEntity(
          id: hhId,
          name: trimmed,
          description: description?.trim(),
          isActive: isActive,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not save household.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> addHouseholdMember({
    required String householdId,
    required String personId,
    String role = 'member',
  }) async {
    try {
      final existing = await _db.query(
        'household_memberships',
        where: 'household_id = ? AND person_id = ? AND is_active = 1',
        whereArgs: [householdId, personId],
      );
      if (existing.isNotEmpty) {
        return const FailureResult(
          ConflictFailure('This person is already an active member.'),
        );
      }
      await _db.transaction((txn) async {
        final mid = _uuid.v4();
        await txn.insert('household_memberships', {
          'id': mid,
          'household_id': householdId,
          'person_id': personId,
          'role': role,
          'joined_at': _nowIso(),
          'left_at': null,
          'is_active': 1,
        });
        await _logChange(
          txn,
          'household',
          householdId,
          'add_member',
          'Added member $personId',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not add member to household.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> removeHouseholdMember({
    required String membershipId,
  }) async {
    try {
      // Soft-leave: NEVER deletes historical membership or shared allocations!
      await _db.transaction((txn) async {
        await txn.update(
          'household_memberships',
          {'is_active': 0, 'left_at': _nowIso()},
          where: 'id = ?',
          whereArgs: [membershipId],
        );
        await _logChange(
          txn,
          'household_membership',
          membershipId,
          'leave',
          'Ended active membership while preserving history.',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not remove member.', cause: e),
      );
    }
  }

  @override
  Future<Result<CategoryEntity>> saveCategory({
    String? id,
    required String name,
    required CategoryKind kind,
    String iconKey = 'category',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('Category name is required.'),
      );
    }
    try {
      final now = DateTime.now().toUtc();
      final catId = id ?? _uuid.v4();
      await _db.transaction((txn) async {
        if (id == null) {
          await txn.insert('categories', {
            'id': catId,
            'name': trimmed,
            'kind': kind.dbValue,
            'icon_key': iconKey,
            'is_system': 0,
            'is_archived': 0,
            'created_at': now.toIso8601String(),
          });
        } else {
          await txn.update(
            'categories',
            {'name': trimmed, 'kind': kind.dbValue, 'icon_key': iconKey},
            where: 'id = ?',
            whereArgs: [catId],
          );
        }
      });
      return Success(
        CategoryEntity(
          id: catId,
          name: trimmed,
          kind: kind,
          iconKey: iconKey,
          createdAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not save category.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setCategoryArchived(String id, bool archived) async {
    try {
      await _db.update(
        'categories',
        {'is_archived': archived ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update category.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('Account name is required.'),
      );
    }
    final code = currencyCode.trim().toUpperCase();
    if (openingBalance.currencyCode != code) {
      return const FailureResult(
        CurrencyMismatchFailure(
          'Opening balance currency must match account currency.',
        ),
      );
    }
    if (creditLimit != null && creditLimit.currencyCode != code) {
      return const FailureResult(
        CurrencyMismatchFailure(
          'Credit limit currency must match account currency.',
        ),
      );
    }
    try {
      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final accId = id ?? _uuid.v4();
      final distinctOwners = ownerPersonIds.toSet().toList();

      await _db.transaction((txn) async {
        if (id == null) {
          await txn.insert('accounts', {
            'id': accId,
            'name': trimmed,
            'type': type.dbValue,
            'institution': institution?.trim().isEmpty == true
                ? null
                : institution?.trim(),
            'currency_code': code,
            'opening_balance_minor': openingBalance.minorUnits.toString(),
            'credit_limit_minor': creditLimit?.minorUnits.toString(),
            'household_id': householdId,
            'status': 'active',
            'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          await _logChange(
            txn,
            'account',
            accId,
            'create',
            'Created ${type.label} account $trimmed ($code)',
          );
        } else {
          await txn.update(
            'accounts',
            {
              'name': trimmed,
              'type': type.dbValue,
              'institution': institution?.trim().isEmpty == true
                  ? null
                  : institution?.trim(),
              'opening_balance_minor': openingBalance.minorUnits.toString(),
              'credit_limit_minor': creditLimit?.minorUnits.toString(),
              'household_id': householdId,
              'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [accId],
          );
          await txn.delete(
            'account_owners',
            where: 'account_id = ?',
            whereArgs: [accId],
          );
          await _logChange(
            txn,
            'account',
            accId,
            'update',
            'Updated account $trimmed',
          );
        }
        final shareBps = distinctOwners.isEmpty
            ? 10000
            : (10000 ~/ distinctOwners.length);
        for (final pid in distinctOwners) {
          await txn.insert('account_owners', {
            'account_id': accId,
            'person_id': pid,
            'ownership_share_bps': shareBps,
          });
        }
      });

      return Success(
        AccountEntity(
          id: accId,
          name: trimmed,
          type: type,
          institution: institution?.trim(),
          currencyCode: code,
          openingBalance: openingBalance,
          creditLimit: creditLimit,
          householdId: householdId,
          ownerPersonIds: distinctOwners,
          notes: notes?.trim(),
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      logger.error('accounts', 'Failed to save account', cause: e);
      return FailureResult(
        DatabaseFailure('Could not save account.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setAccountStatus(String id, AccountStatus status) async {
    try {
      await _db.transaction((txn) async {
        await txn.update(
          'accounts',
          {'status': status.dbValue, 'updated_at': _nowIso()},
          where: 'id = ?',
          whereArgs: [id],
        );
        await _logChange(
          txn,
          'account',
          id,
          status.dbValue,
          'Account marked ${status.label}',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update account status.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    if (!amount.isPositive) {
      return const FailureResult(
        ValidationFailure('Amount must be greater than zero.'),
      );
    }
    final desc = description.trim();
    if (desc.isEmpty) {
      return const FailureResult(ValidationFailure('Description is required.'));
    }
    if (type == TransactionType.income && destinationAccountId == null) {
      return const FailureResult(
        ValidationFailure('Choose an account receiving the money.'),
      );
    }
    if (type == TransactionType.expense && sourceAccountId == null) {
      return const FailureResult(
        ValidationFailure('Choose the account paid from.'),
      );
    }
    if (type == TransactionType.transfer) {
      if (sourceAccountId == null || destinationAccountId == null) {
        return const FailureResult(
          ValidationFailure('Choose both source and destination accounts.'),
        );
      }
      if (sourceAccountId == destinationAccountId) {
        return const FailureResult(
          ValidationFailure('Source and destination accounts must differ.'),
        );
      }
    }
    final hasFee =
        type == TransactionType.transfer &&
        transferFee != null &&
        transferFee.isPositive;
    if (transferFee != null && transferFee.isNegative) {
      return const FailureResult(
        ValidationFailure('Transfer fee cannot be negative.'),
      );
    }

    try {
      // Idempotency guard preventing duplicate submissions across plain & fxfer legs!
      if (idempotencyKey != null) {
        final existing = await _db.query(
          'transactions',
          where: 'idempotency_key = ? OR idempotency_key LIKE ?',
          whereArgs: [idempotencyKey, 'fxfer:$idempotencyKey:%'],
        );
        if (existing.isNotEmpty) {
          return const FailureResult(
            ConflictFailure('This transaction was already submitted.'),
          );
        }
      }

      // Enforce account currency integrity (with explicit dual-leg FX transfers)!
      String? srcCurrency;
      String? srcName;
      String? dstCurrency;
      String? dstName;
      if (sourceAccountId != null) {
        final acc = await _db.query(
          'accounts',
          columns: ['name', 'currency_code'],
          where: 'id = ?',
          whereArgs: [sourceAccountId],
        );
        if (acc.isEmpty) {
          return const FailureResult(
            NotFoundFailure('Source account not found.'),
          );
        }
        srcCurrency = acc.first['currency_code'] as String;
        srcName = acc.first['name'] as String;
        if (srcCurrency != amount.currencyCode) {
          return FailureResult(
            CurrencyMismatchFailure(
              'Amount currency (${amount.currencyCode}) must match source account ($srcCurrency).',
            ),
          );
        }
      }
      if (destinationAccountId != null) {
        final acc = await _db.query(
          'accounts',
          columns: ['name', 'currency_code'],
          where: 'id = ?',
          whereArgs: [destinationAccountId],
        );
        if (acc.isEmpty) {
          return const FailureResult(
            NotFoundFailure('Destination account not found.'),
          );
        }
        dstCurrency = acc.first['currency_code'] as String;
        dstName = acc.first['name'] as String;
        if (type != TransactionType.transfer &&
            dstCurrency != amount.currencyCode) {
          return FailureResult(
            CurrencyMismatchFailure(
              'Amount currency (${amount.currencyCode}) must match destination account ($dstCurrency).',
            ),
          );
        }
      }

      final isCrossCurrencyTransfer =
          type == TransactionType.transfer &&
          srcCurrency != null &&
          dstCurrency != null &&
          srcCurrency != dstCurrency;

      if (isCrossCurrencyTransfer) {
        if (destinationAmount == null || !destinationAmount.isPositive) {
          return FailureResult(
            ValidationFailure(
              'Enter the exact amount received in $dstCurrency.',
            ),
          );
        }
        if (destinationAmount.currencyCode != dstCurrency) {
          return FailureResult(
            CurrencyMismatchFailure(
              'Received amount currency (${destinationAmount.currencyCode}) must match destination account ($dstCurrency).',
            ),
          );
        }
      }
      if (hasFee && transferFee.currencyCode != amount.currencyCode) {
        return FailureResult(
          CurrencyMismatchFailure(
            'Transfer fee currency (${transferFee.currencyCode}) must match source account (${amount.currencyCode}).',
          ),
        );
      }

      // Validate linked purchase items sum cleanly if provided
      if (purchaseItems.isNotEmpty) {
        var sum = Money.zero(amount.currencyCode);
        for (final item in purchaseItems) {
          if (item.total.currencyCode != amount.currencyCode) {
            return const FailureResult(
              CurrencyMismatchFailure(
                'Item currency must match purchase currency.',
              ),
            );
          }
          sum += item.total;
        }
        if (sum != amount) {
          return FailureResult(
            ValidationFailure(
              'Purchase items total (${sum.format()}) must match transaction amount (${amount.format()}).',
            ),
          );
        }
      }

      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final txId = _uuid.v4();
      final groupKey = idempotencyKey ?? _uuid.v4();
      final useFxGroup = isCrossCurrencyTransfer || hasFee;
      final outKey = isCrossCurrencyTransfer
          ? 'fxfer:$groupKey:out'
          : (hasFee ? 'fxfer:$groupKey:same' : idempotencyKey);
      final savedItems = <PurchaseItemEntity>[];

      final userNotes = notes?.trim() ?? '';
      String? buildCombinedNotes({String? extra}) {
        final parts = <String>[];
        if (userNotes.isNotEmpty) parts.add(userNotes);
        if (extra != null && extra.isNotEmpty) parts.add(extra);
        return parts.isEmpty ? null : parts.join('\n');
      }

      final fxSummary = isCrossCurrencyTransfer
          ? () {
              final implied =
                  destinationAmount!.toDisplayDouble() /
                  amount.toDisplayDouble();
              final feeTxt = hasFee ? ' • Fee: ${transferFee.format()}' : '';
              return 'FX Transfer ($srcName → $dstName): ${amount.format()} → ${destinationAmount.format()}$feeTxt • Rate: 1 ${amount.currencyCode} = ${implied.toStringAsFixed(4)} ${destinationAmount.currencyCode}';
            }()
          : (hasFee ? 'Transfer fee: ${transferFee.format()}' : null);

      final primaryNotes = buildCombinedNotes(extra: fxSummary);

      await _db.transaction((txn) async {
        await txn.insert('transactions', {
          'id': txId,
          'type': type.dbValue,
          'amount_minor': amount.minorUnits.toString(),
          'currency_code': amount.currencyCode,
          'occurred_at': occurredAt.toUtc().toIso8601String(),
          'category_id': categoryId,
          'source_account_id': sourceAccountId,
          'destination_account_id': isCrossCurrencyTransfer
              ? null
              : destinationAccountId,
          'person_id': personId,
          'household_id': householdId,
          'description': desc,
          'notes': primaryNotes,
          'idempotency_key': outKey,
          'is_reversed': 0,
          'created_at': nowIso,
          'updated_at': nowIso,
        });

        // Cross-currency destination credit leg (exact manual amount in dest currency)
        if (isCrossCurrencyTransfer) {
          final inTxId = _uuid.v4();
          await txn.insert('transactions', {
            'id': inTxId,
            'type': TransactionType.transfer.dbValue,
            'amount_minor': destinationAmount!.minorUnits.toString(),
            'currency_code': destinationAmount.currencyCode,
            'occurred_at': occurredAt.toUtc().toIso8601String(),
            'category_id': null,
            'source_account_id': null,
            'destination_account_id': destinationAccountId,
            'person_id': personId,
            'household_id': householdId,
            'description': desc,
            'notes': primaryNotes,
            'idempotency_key': 'fxfer:$groupKey:in',
            'is_reversed': 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          await _logChange(
            txn,
            'transaction',
            inTxId,
            'create',
            'FX Transfer in: $desc (${destinationAmount.format()})',
          );
        }

        // Optional transfer fee expense leg in source/main currency
        if (hasFee) {
          final feeTxId = _uuid.v4();
          await txn.insert('transactions', {
            'id': feeTxId,
            'type': TransactionType.expense.dbValue,
            'amount_minor': transferFee.minorUnits.toString(),
            'currency_code': transferFee.currencyCode,
            'occurred_at': occurredAt.toUtc().toIso8601String(),
            'category_id': 'cat_other_exp',
            'source_account_id': sourceAccountId,
            'destination_account_id': null,
            'person_id': personId,
            'household_id': householdId,
            'description': 'Transfer fee: $desc',
            'notes': buildCombinedNotes(
              extra: useFxGroup
                  ? 'Linked fee for transfer ($srcName → $dstName)'
                  : null,
            ),
            'idempotency_key': 'fxfer:$groupKey:fee',
            'is_reversed': 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          await _logChange(
            txn,
            'transaction',
            feeTxId,
            'create',
            'Transfer fee: $desc (${transferFee.format()})',
          );
        }

        for (final item in purchaseItems) {
          final productId = await _upsertProduct(
            txn,
            item.name,
            item.unit,
            categoryId,
          );
          final itemId = _uuid.v4();
          await txn.insert('purchase_items', {
            'id': itemId,
            'transaction_id': txId,
            'product_id': productId,
            'name': item.name.trim(),
            'quantity_scaled': item.quantity.toStorageString(),
            'unit': item.unit.trim().isEmpty ? 'pcs' : item.unit.trim(),
            'unit_price_minor': item.unitPrice.minorUnits.toString(),
            'total_minor': item.total.minorUnits.toString(),
          });
          savedItems.add(
            PurchaseItemEntity(
              id: itemId,
              transactionId: txId,
              productId: productId,
              name: item.name.trim(),
              quantity: item.quantity,
              unit: item.unit,
              unitPrice: item.unitPrice,
              total: item.total,
            ),
          );
        }

        await _logChange(
          txn,
          'transaction',
          txId,
          'create',
          isCrossCurrencyTransfer
              ? 'Recorded FX Transfer: $desc (${amount.format()} → ${destinationAmount!.format()})'
              : 'Recorded ${type.label}: $desc (${amount.currencyCode})',
        );
      });

      return Success(
        TransactionEntity(
          id: txId,
          type: type,
          amount: amount,
          occurredAt: occurredAt.toUtc(),
          categoryId: categoryId,
          sourceAccountId: sourceAccountId,
          destinationAccountId: isCrossCurrencyTransfer
              ? null
              : destinationAccountId,
          personId: personId,
          householdId: householdId,
          description: desc,
          notes: primaryNotes,
          idempotencyKey: outKey,
          items: savedItems,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      logger.error('transactions', 'Failed to create transaction', cause: e);
      return FailureResult(
        DatabaseFailure('Could not record transaction.', cause: e),
      );
    }
  }

  Future<String> _upsertProduct(
    DatabaseExecutor ex,
    String name,
    String unit,
    String? categoryId,
  ) async {
    final trimmed = name.trim();
    final existing = await ex.query(
      'products',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [trimmed],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return existing.first['id'] as String;
    }
    final id = _uuid.v4();
    await ex.insert('products', {
      'id': id,
      'name': trimmed,
      'default_unit': unit.trim().isEmpty ? 'pcs' : unit.trim(),
      'category_id': categoryId,
      'created_at': _nowIso(),
    });
    return id;
  }

  @override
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
  }) async {
    if (!amount.isPositive) {
      return const FailureResult(
        ValidationFailure('Amount must be greater than zero.'),
      );
    }
    if (description.trim().isEmpty) {
      return const FailureResult(ValidationFailure('Description is required.'));
    }
    try {
      final rows = await _db.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (rows.isEmpty) {
        return const FailureResult(NotFoundFailure('Transaction not found.'));
      }
      final existing = rows.first;
      if ((existing['is_reversed'] as int) == 1) {
        return const FailureResult(
          ConflictFailure('Reversed transactions cannot be edited.'),
        );
      }
      if (existing['linked_batch_id'] != null ||
          existing['linked_settlement_id'] != null ||
          existing['linked_loan_repayment_id'] != null) {
        return const FailureResult(
          ConflictFailure(
            'Linked shared-purchase, settlement, or loan transactions must be adjusted from their parent record.',
          ),
        );
      }

      final now = DateTime.now().toUtc();
      await _db.transaction((txn) async {
        await txn.update(
          'transactions',
          {
            'amount_minor': amount.minorUnits.toString(),
            'occurred_at': occurredAt.toUtc().toIso8601String(),
            'category_id': categoryId,
            'source_account_id': sourceAccountId,
            'destination_account_id': destinationAccountId,
            'person_id': personId,
            'household_id': householdId,
            'description': description.trim(),
            'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        await _logChange(
          txn,
          'transaction',
          id,
          'update',
          'Edited transaction: ${description.trim()}',
        );
      });

      return Success(
        TransactionEntity(
          id: id,
          type: TransactionType.fromDb(existing['type'] as String),
          amount: amount,
          occurredAt: occurredAt.toUtc(),
          categoryId: categoryId,
          sourceAccountId: sourceAccountId,
          destinationAccountId: destinationAccountId,
          personId: personId,
          householdId: householdId,
          description: description.trim(),
          notes: notes?.trim(),
          createdAt: _parseDt(existing['created_at'] as String),
          updatedAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update transaction.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> reverseTransaction({
    required String id,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return const FailureResult(
        ValidationFailure('Please provide a reason for reversing this record.'),
      );
    }
    try {
      await _db.transaction((txn) async {
        final rows = await txn.query(
          'transactions',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isEmpty) throw const NotFoundFailure('Transaction not found.');
        final r = rows.first;
        if ((r['is_reversed'] as int) == 1) {
          throw const ConflictFailure('Transaction is already reversed.');
        }
        final nowIso = _nowIso();
        await txn.update(
          'transactions',
          {
            'is_reversed': 1,
            'reversal_reason': cleanReason,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        final idemKey = r['idempotency_key'] as String?;
        if (idemKey != null && idemKey.startsWith('fxfer:')) {
          final lastColon = idemKey.lastIndexOf(':');
          if (lastColon > 6) {
            final prefix = idemKey.substring(0, lastColon + 1);
            await txn.update(
              'transactions',
              {
                'is_reversed': 1,
                'reversal_reason': cleanReason,
                'updated_at': nowIso,
              },
              where: 'idempotency_key LIKE ? AND is_reversed = 0',
              whereArgs: ['$prefix%'],
            );
          }
        }
        if (r['linked_batch_id'] != null) {
          await txn.update(
            'shared_purchase_batches',
            {'status': 'reversed', 'updated_at': nowIso},
            where: 'id = ?',
            whereArgs: [r['linked_batch_id']],
          );
        }
        if (r['linked_settlement_id'] != null) {
          await txn.update(
            'settlements',
            {'status': 'reversed'},
            where: 'id = ?',
            whereArgs: [r['linked_settlement_id']],
          );
        }
        if (r['linked_loan_repayment_id'] != null) {
          final repId = r['linked_loan_repayment_id'];
          await txn.update(
            'loan_repayments',
            {'status': 'reversed'},
            where: 'id = ?',
            whereArgs: [repId],
          );
          await txn.update(
            'transactions',
            {
              'is_reversed': 1,
              'reversal_reason': cleanReason,
              'updated_at': nowIso,
            },
            where: 'linked_loan_repayment_id = ? AND is_reversed = 0',
            whereArgs: [repId],
          );
        }
        await _logChange(
          txn,
          'transaction',
          id,
          'reverse',
          'Reversed: $cleanReason',
        );
      });
      return const Success(null);
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not reverse transaction.', cause: e),
      );
    }
  }

  @override
  Future<Result<SharedExpensePeriodEntity>> saveSharedPeriod({
    String? id,
    required String name,
    String? householdId,
    required String currencyCode,
    required DateTime startDate,
    required DateTime endDate,
    String? notes,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Period name is required.'));
    }
    if (endDate.isBefore(startDate)) {
      return const FailureResult(
        ValidationFailure('End date cannot be earlier than start date.'),
      );
    }
    try {
      final now = DateTime.now().toUtc();
      final pid = id ?? _uuid.v4();
      final code = currencyCode.trim().toUpperCase();
      await _db.transaction((txn) async {
        if (id == null) {
          await txn.insert('shared_expense_periods', {
            'id': pid,
            'name': trimmed,
            'household_id': householdId,
            'currency_code': code,
            'start_date': startDate.toUtc().toIso8601String(),
            'end_date': endDate.toUtc().toIso8601String(),
            'status': 'open',
            'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          });
          await _logChange(
            txn,
            'shared_period',
            pid,
            'create',
            'Created period $trimmed ($code)',
          );
        } else {
          await txn.update(
            'shared_expense_periods',
            {
              'name': trimmed,
              'household_id': householdId,
              'start_date': startDate.toUtc().toIso8601String(),
              'end_date': endDate.toUtc().toIso8601String(),
              'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
              'updated_at': now.toIso8601String(),
            },
            where: 'id = ?',
            whereArgs: [pid],
          );
          await _logChange(
            txn,
            'shared_period',
            pid,
            'update',
            'Updated period $trimmed',
          );
        }
      });
      return Success(
        SharedExpensePeriodEntity(
          id: pid,
          name: trimmed,
          householdId: householdId,
          currencyCode: code,
          startDate: startDate.toUtc(),
          endDate: endDate.toUtc(),
          notes: notes?.trim(),
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not save shared expense period.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setSharedPeriodStatus(
    String periodId,
    SharedPeriodStatus status, {
    String? reason,
  }) async {
    try {
      await _db.transaction((txn) async {
        final nowIso = _nowIso();
        await txn.update(
          'shared_expense_periods',
          {
            'status': status.dbValue,
            'closed_at': status == SharedPeriodStatus.closed ? nowIso : null,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [periodId],
        );
        await _logChange(
          txn,
          'shared_period',
          periodId,
          status == SharedPeriodStatus.closed ? 'close' : 'reopen',
          reason?.trim().isNotEmpty == true
              ? 'Status -> ${status.label}: ${reason!.trim()}'
              : 'Status -> ${status.label}',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update period status.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    final desc = description.trim();
    if (desc.isEmpty) {
      return const FailureResult(
        ValidationFailure('Purchase description is required.'),
      );
    }
    if (items.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one item to the shared purchase.'),
      );
    }
    final code = currencyCode.trim().toUpperCase();

    try {
      final periodRows = await _db.query(
        'shared_expense_periods',
        where: 'id = ?',
        whereArgs: [periodId],
      );
      if (periodRows.isEmpty) {
        return const FailureResult(
          NotFoundFailure('Selected shared period not found.'),
        );
      }
      if (periodRows.first['status'] == 'closed') {
        return const FailureResult(
          ConflictFailure(
            'This shared period is closed. Reopen it or pick an open period.',
          ),
        );
      }
      if (periodRows.first['currency_code'] != code) {
        return FailureResult(
          CurrencyMismatchFailure(
            'Batch currency ($code) must match period currency (${periodRows.first['currency_code']}).',
          ),
        );
      }

      final accRows = await _db.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [paymentAccountId],
      );
      if (accRows.isEmpty) {
        return const FailureResult(
          NotFoundFailure('Payment account not found.'),
        );
      }
      if (accRows.first['currency_code'] != code) {
        return FailureResult(
          CurrencyMismatchFailure(
            'Payment account currency (${accRows.first['currency_code']}) must match purchase currency ($code).',
          ),
        );
      }

      // Compute authoritative batch total & per-item allocations BEFORE DB commit.
      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final batchId = _uuid.v4();
      final txId = _uuid.v4();
      var batchTotal = Money.zero(code);
      final savedItems = <SharedPurchaseItemEntity>[];

      for (final draft in items) {
        if (draft.name.trim().isEmpty) {
          return const FailureResult(
            ValidationFailure('Every item must have a name.'),
          );
        }
        if (!draft.total.isPositive) {
          return FailureResult(
            ValidationFailure(
              'Item "${draft.name}" must have a positive total.',
            ),
          );
        }
        if (draft.participants.isEmpty) {
          return FailureResult(
            ValidationFailure(
              'Select at least one person sharing "${draft.name}".',
            ),
          );
        }
        if (draft.total.currencyCode != code) {
          return const FailureResult(
            CurrencyMismatchFailure('All items must match the batch currency.'),
          );
        }
        final computed = FinancialEngine.allocateSharedItem(
          itemTotal: draft.total,
          method: draft.allocationMethod,
          participants: draft.participants,
        );
        final itemId = _uuid.v4();
        savedItems.add(
          SharedPurchaseItemEntity(
            id: itemId,
            batchId: batchId,
            name: draft.name.trim(),
            quantity: draft.quantity,
            unitPrice: draft.unitPrice,
            total: draft.total,
            allocationMethod: draft.allocationMethod,
            participants: computed
                .map(
                  (c) => SharedItemParticipantEntity(
                    id: _uuid.v4(),
                    itemId: itemId,
                    personId: c.personId,
                    quantity: c.quantity,
                    allocated: c.allocated,
                    roundingAdjustmentMinor: c.roundingAdjustmentMinor,
                  ),
                )
                .toList(),
          ),
        );
        batchTotal += draft.total;
      }

      final allocations = FinancialEngine.aggregateBatchAllocations(
        batchId: batchId,
        payerPersonId: payerPersonId,
        currencyCode: code,
        items: savedItems,
        idGenerator: (_) => _uuid.v4(),
      );

      // Atomic commit: ONE payer outflow transaction + batch + items + participants + allocations!
      await _db.transaction((txn) async {
        await txn.insert('transactions', {
          'id': txId,
          'type': TransactionType.expense.dbValue,
          'amount_minor': batchTotal.minorUnits.toString(),
          'currency_code': code,
          'occurred_at': occurredAt.toUtc().toIso8601String(),
          'category_id': categoryId ?? 'cat_shared',
          'source_account_id': paymentAccountId,
          'destination_account_id': null,
          'person_id': payerPersonId,
          'household_id': householdId,
          'description': desc,
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'idempotency_key': idempotencyKey,
          'linked_batch_id': batchId,
          'is_reversed': 0,
          'created_at': nowIso,
          'updated_at': nowIso,
        });

        await txn.insert('shared_purchase_batches', {
          'id': batchId,
          'period_id': periodId,
          'payer_person_id': payerPersonId,
          'payment_account_id': paymentAccountId,
          'linked_transaction_id': txId,
          'currency_code': code,
          'total_minor': batchTotal.minorUnits.toString(),
          'occurred_at': occurredAt.toUtc().toIso8601String(),
          'description': desc,
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'status': 'active',
          'created_at': nowIso,
          'updated_at': nowIso,
        });

        for (final item in savedItems) {
          final productId = await _upsertProduct(
            txn,
            item.name,
            'pcs',
            categoryId ?? 'cat_shared',
          );
          await txn.insert('shared_purchase_items', {
            'id': item.id,
            'batch_id': batchId,
            'product_id': productId,
            'name': item.name,
            'quantity_scaled': item.quantity.toStorageString(),
            'unit_price_minor': item.unitPrice.minorUnits.toString(),
            'total_minor': item.total.minorUnits.toString(),
            'allocation_method': item.allocationMethod.dbValue,
          });
          for (final part in item.participants) {
            await txn.insert('shared_item_participants', {
              'id': part.id,
              'item_id': item.id,
              'person_id': part.personId,
              'quantity_scaled': part.quantity?.toStorageString(),
              'allocated_minor': part.allocated.minorUnits.toString(),
              'rounding_adjustment_minor': part.roundingAdjustmentMinor
                  .toString(),
            });
          }
        }

        for (final alloc in allocations) {
          await txn.insert('shared_allocations', {
            'id': alloc.id,
            'batch_id': batchId,
            'person_id': alloc.personId,
            'allocated_minor': alloc.allocated.minorUnits.toString(),
            'rounding_adjustment_minor': alloc.roundingAdjustmentMinor
                .toString(),
            'is_payer': alloc.isPayer ? 1 : 0,
          });
        }

        await _logChange(
          txn,
          'shared_batch',
          batchId,
          'create',
          'Created shared batch "$desc" with ${savedItems.length} item(s) totalling ${batchTotal.currencyCode} ${batchTotal.toPlainString()}.',
        );
      });

      return Success(
        SharedPurchaseBatchEntity(
          id: batchId,
          periodId: periodId,
          payerPersonId: payerPersonId,
          paymentAccountId: paymentAccountId,
          linkedTransactionId: txId,
          currencyCode: code,
          total: batchTotal,
          occurredAt: occurredAt.toUtc(),
          description: desc,
          notes: notes?.trim(),
          items: savedItems,
          allocations: allocations,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } on ArgumentError catch (e) {
      return FailureResult(ValidationFailure(e.message.toString()));
    } catch (e) {
      logger.error(
        'shared_expenses',
        'Batch save failed and rolled back',
        cause: e,
      );
      return FailureResult(
        DatabaseFailure('Could not save shared purchase batch.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> reverseSharedBatch({
    required String id,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return const FailureResult(
        ValidationFailure('Please provide a reason for reversing this batch.'),
      );
    }
    try {
      await _db.transaction((txn) async {
        final rows = await txn.query(
          'shared_purchase_batches',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isEmpty) {
          throw const NotFoundFailure('Shared purchase batch not found.');
        }
        final batch = rows.first;
        if (batch['status'] == 'reversed') {
          throw const ConflictFailure(
            'Shared purchase batch is already reversed.',
          );
        }
        final nowIso = _nowIso();
        await txn.update(
          'shared_purchase_batches',
          {'status': 'reversed', 'updated_at': nowIso},
          where: 'id = ?',
          whereArgs: [id],
        );
        final linkedTxId = batch['linked_transaction_id'] as String?;
        if (linkedTxId != null) {
          await txn.update(
            'transactions',
            {
              'is_reversed': 1,
              'reversal_reason': cleanReason,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [linkedTxId],
          );
        }
        await _logChange(
          txn,
          'shared_batch',
          id,
          'reverse',
          'Reversed shared batch: $cleanReason',
        );
      });
      return const Success(null);
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not reverse shared purchase batch.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    if (!amount.isPositive) {
      return const FailureResult(
        ValidationFailure('Settlement amount must be greater than zero.'),
      );
    }
    if (fromPersonId == toPersonId) {
      return const FailureResult(
        ValidationFailure('Payer and recipient must be different people.'),
      );
    }
    try {
      final nowIso = _nowIso();
      final settlementId = _uuid.v4();
      String? linkedTxId;

      await _db.transaction((txn) async {
        // Optional account movement linked with linked_settlement_id so it is NEVER counted as income!
        if (destinationAccountId != null) {
          final acc = await txn.query(
            'accounts',
            columns: ['currency_code'],
            where: 'id = ?',
            whereArgs: [destinationAccountId],
          );
          if (acc.isEmpty) {
            throw const NotFoundFailure('Destination account not found.');
          }
          if (acc.first['currency_code'] != amount.currencyCode) {
            throw const CurrencyMismatchFailure(
              'Account currency must match settlement currency.',
            );
          }
          linkedTxId = _uuid.v4();
          await txn.insert('transactions', {
            'id': linkedTxId,
            'type': TransactionType.income.dbValue,
            'amount_minor': amount.minorUnits.toString(),
            'currency_code': amount.currencyCode,
            'occurred_at': settledAt.toUtc().toIso8601String(),
            'category_id': 'cat_shared',
            'source_account_id': null,
            'destination_account_id': destinationAccountId,
            'person_id': toPersonId,
            'household_id': null,
            'description': 'Shared expense settlement received',
            'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
            'idempotency_key': idempotencyKey,
            'linked_settlement_id': settlementId,
            'is_reversed': 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
        }

        await txn.insert('settlements', {
          'id': settlementId,
          'period_id': periodId,
          'batch_id': batchId,
          'from_person_id': fromPersonId,
          'to_person_id': toPersonId,
          'amount_minor': amount.minorUnits.toString(),
          'currency_code': amount.currencyCode,
          'destination_account_id': destinationAccountId,
          'linked_transaction_id': linkedTxId,
          'settled_at': settledAt.toUtc().toIso8601String(),
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'status': 'active',
        });

        await _logChange(
          txn,
          'settlement',
          settlementId,
          'create',
          'Recorded settlement of ${amount.currencyCode} ${amount.toPlainString()}',
        );
      });

      return Success(
        SettlementEntity(
          id: settlementId,
          periodId: periodId,
          batchId: batchId,
          fromPersonId: fromPersonId,
          toPersonId: toPersonId,
          amount: amount,
          destinationAccountId: destinationAccountId,
          linkedTransactionId: linkedTxId,
          settledAt: settledAt.toUtc(),
          notes: notes?.trim(),
        ),
      );
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not record settlement.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> reverseSettlement({
    required String id,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return const FailureResult(
        ValidationFailure(
          'Please provide a reason for reversing this settlement.',
        ),
      );
    }
    try {
      await _db.transaction((txn) async {
        final rows = await txn.query(
          'settlements',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isEmpty) {
          throw const NotFoundFailure('Settlement record not found.');
        }
        final s = rows.first;
        if (s['status'] == 'reversed') {
          throw const ConflictFailure('Settlement is already reversed.');
        }
        final nowIso = _nowIso();
        await txn.update(
          'settlements',
          {'status': 'reversed'},
          where: 'id = ?',
          whereArgs: [id],
        );
        final linkedTxId = s['linked_transaction_id'] as String?;
        if (linkedTxId != null) {
          await txn.update(
            'transactions',
            {
              'is_reversed': 1,
              'reversal_reason': cleanReason,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [linkedTxId],
          );
        }
        await _logChange(
          txn,
          'settlement',
          id,
          'reverse',
          'Reversed settlement: $cleanReason',
        );
      });
      return const Success(null);
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not reverse settlement.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('Investment name is required.'),
      );
    }
    if (investedAmount.isNegative) {
      return const FailureResult(
        ValidationFailure('Invested amount cannot be negative.'),
      );
    }
    if (fees != null && fees.isNegative) {
      return const FailureResult(ValidationFailure('Fees cannot be negative.'));
    }
    if (units != null && units < 0) {
      return const FailureResult(
        ValidationFailure('Units / quantity cannot be negative.'),
      );
    }
    if (unitPrice != null && unitPrice.isNegative) {
      return const FailureResult(
        ValidationFailure('Unit price cannot be negative.'),
      );
    }
    if (expectedRateBps != null && expectedRateBps < 0) {
      return const FailureResult(
        ValidationFailure('Expected annual rate cannot be negative.'),
      );
    }
    if (tenureMonths != null && tenureMonths < 0) {
      return const FailureResult(
        ValidationFailure('Tenure months cannot be negative.'),
      );
    }
    final code = currencyCode.trim().toUpperCase();
    final effAccountType = accountType ?? groupType.defaultAccountType;
    final cleanInst = institution?.trim().isEmpty == true
        ? null
        : institution?.trim();
    final cleanAccNum = accountNumber?.trim().isEmpty == true
        ? null
        : accountNumber?.trim();
    final cleanCountry = countryName?.trim().isEmpty == true
        ? null
        : countryName?.trim();
    final cleanNotes = notes?.trim().isEmpty == true ? null : notes?.trim();
    final detailsJson = details?.toJsonString();
    final effectiveStart = startDate?.toUtc();
    final effectiveMaturity =
        maturityDate?.toUtc() ??
        (effectiveStart != null && tenureMonths != null && tenureMonths > 0
            ? DateTime.utc(
                effectiveStart.year,
                effectiveStart.month + tenureMonths,
                effectiveStart.day,
              )
            : null);

    try {
      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final invId = id ?? _uuid.v4();
      final savedVals = <InvestmentValuationEntity>[];

      final sharedCols = <String, Object?>{
        'name': trimmed,
        'group_type': groupType.dbValue,
        'account_type': effAccountType.dbValue,
        'institution': cleanInst,
        'account_number': cleanAccNum,
        'country_name': cleanCountry,
        'account_id': accountId,
        'person_id': personId,
        'household_id': householdId,
        'invested_minor': investedAmount.minorUnits.toString(),
        'fees_minor': fees?.minorUnits.toString(),
        'units': units,
        'unit_price_minor': unitPrice?.minorUnits.toString(),
        'start_date': effectiveStart?.toIso8601String(),
        'tenure_months': tenureMonths,
        'maturity_date': effectiveMaturity?.toIso8601String(),
        'expected_rate_bps': expectedRateBps,
        'compounding_frequency': compoundingFrequency.dbValue,
        'payout_frequency': payoutFrequency.dbValue,
        'risk_level': riskLevel.dbValue,
        'details_json': detailsJson,
        'notes': cleanNotes,
        'updated_at': nowIso,
      };

      await _db.transaction((txn) async {
        if (id == null) {
          await txn.insert('investments', {
            'id': invId,
            'currency_code': code,
            'status': 'active',
            'created_at': nowIso,
            ...sharedCols,
          });
          if (initialValuation != null) {
            final vid = _uuid.v4();
            await txn.insert('investment_valuations', {
              'id': vid,
              'investment_id': invId,
              'value_minor': initialValuation.minorUnits.toString(),
              'valued_at': (effectiveStart ?? now).toIso8601String(),
              'source': initialValuationSource.dbValue,
              'notes': 'Initial valuation',
              'created_at': nowIso,
            });
            savedVals.add(
              InvestmentValuationEntity(
                id: vid,
                investmentId: invId,
                value: initialValuation,
                valuedAt: effectiveStart ?? now,
                source: initialValuationSource,
                notes: 'Initial valuation',
                createdAt: now,
              ),
            );
          }
          final totalOutflow = fees != null && fees.isPositive
              ? investedAmount + fees
              : investedAmount;
          if (recordFundingTransaction &&
              accountId != null &&
              totalOutflow.isPositive) {
            final isCharity =
                groupType == InvestmentGroup.charity ||
                effAccountType == InvestmentAccountType.charitable;
            final isCrypto =
                groupType == InvestmentGroup.crypto ||
                effAccountType == InvestmentAccountType.cryptoWallet;
            final feeNote = fees != null && fees.isPositive
                ? ' (incl. fees ${fees.format()})'
                : '';
            await txn.insert('transactions', {
              'id': _uuid.v4(),
              'type': TransactionType.expense.dbValue,
              'amount_minor': totalOutflow.minorUnits.toString(),
              'currency_code': code,
              'occurred_at': (effectiveStart ?? now).toIso8601String(),
              'category_id': isCharity
                  ? 'cat_inv_charity'
                  : (isCrypto ? 'cat_inv_crypto' : 'cat_inv_equity'),
              'source_account_id': accountId,
              'person_id': personId,
              'household_id': householdId,
              'description': 'Investment contribution: $trimmed$feeNote',
              'linked_investment_id': invId,
              'is_reversed': 0,
              'created_at': nowIso,
              'updated_at': nowIso,
            });
          }
          await _logChange(
            txn,
            'investment',
            invId,
            'create',
            'Added investment $trimmed (${effAccountType.label})',
          );
        } else {
          await txn.update(
            'investments',
            {'currency_code': code, ...sharedCols},
            where: 'id = ?',
            whereArgs: [invId],
          );
          await _logChange(
            txn,
            'investment',
            invId,
            'update',
            'Updated investment $trimmed (${effAccountType.label})',
          );
        }
      });

      return Success(
        InvestmentEntity(
          id: invId,
          name: trimmed,
          groupType: groupType,
          accountType: effAccountType,
          institution: cleanInst,
          accountNumber: cleanAccNum,
          countryName: cleanCountry,
          accountId: accountId,
          personId: personId,
          householdId: householdId,
          currencyCode: code,
          investedAmount: investedAmount,
          fees: fees,
          units: units,
          unitPrice: unitPrice,
          startDate: effectiveStart,
          tenureMonths: tenureMonths,
          maturityDate: effectiveMaturity,
          expectedRateBps: expectedRateBps,
          compoundingFrequency: compoundingFrequency,
          payoutFrequency: payoutFrequency,
          riskLevel: riskLevel,
          details: details?.isEmpty == true ? null : details,
          notes: cleanNotes,
          valuations: savedVals,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not save investment.', cause: e),
      );
    }
  }

  @override
  Future<Result<InvestmentValuationEntity>> addInvestmentValuation({
    required String investmentId,
    required Money value,
    required DateTime valuedAt,
    required ValuationSource source,
    String? notes,
  }) async {
    if (value.isNegative) {
      return const FailureResult(
        ValidationFailure('Valuation cannot be negative.'),
      );
    }
    try {
      final now = DateTime.now().toUtc();
      final vid = _uuid.v4();
      await _db.transaction((txn) async {
        await txn.insert('investment_valuations', {
          'id': vid,
          'investment_id': investmentId,
          'value_minor': value.minorUnits.toString(),
          'valued_at': valuedAt.toUtc().toIso8601String(),
          'source': source.dbValue,
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'created_at': now.toIso8601String(),
        });
        await _logChange(
          txn,
          'investment',
          investmentId,
          'valuation',
          'Recorded ${source.label} valuation ${value.currencyCode} ${value.toPlainString()}',
        );
      });
      return Success(
        InvestmentValuationEntity(
          id: vid,
          investmentId: investmentId,
          value: value,
          valuedAt: valuedAt.toUtc(),
          source: source,
          notes: notes?.trim(),
          createdAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not add valuation.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setInvestmentStatus(String id, String status) async {
    try {
      await _db.update(
        'investments',
        {'status': status, 'updated_at': _nowIso()},
        where: 'id = ?',
        whereArgs: [id],
      );
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update investment status.', cause: e),
      );
    }
  }

  @override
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
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Loan name is required.'));
    }
    if (!principal.isPositive) {
      return const FailureResult(
        ValidationFailure('Principal amount must be positive.'),
      );
    }
    if (termMonths <= 0) {
      return const FailureResult(
        ValidationFailure('Loan term must be at least 1 month.'),
      );
    }
    final code = currencyCode.trim().toUpperCase();
    final emi = FinancialEngine.calculateLoanEmi(
      principal: principal,
      annualRateBps: annualRateBps,
      termMonths: termMonths,
      method: method,
      frequency: paymentFrequency,
      compoundingFrequency: accrualFrequency,
    );
    final computedEndDate =
        endDate?.toUtc() ??
        DateTime.utc(
          startDate.year,
          startDate.month + termMonths,
          startDate.day,
        );
    final due =
        nextDueDate?.toUtc() ?? paymentFrequency.addInterval(startDate, 1);

    try {
      final now = DateTime.now().toUtc();
      final loanId = id ?? _uuid.v4();
      final cleanAccNo = accountNumber?.trim().isEmpty == true
          ? null
          : accountNumber?.trim();
      final cleanCountry = countryName?.trim().isEmpty == true
          ? null
          : countryName?.trim();
      final colJson = collateral?.toJsonString();
      await _db.transaction((txn) async {
        final data = {
          'name': trimmed,
          'loan_type': loanType.dbValue,
          'institution': institution?.trim().isEmpty == true
              ? null
              : institution?.trim(),
          'account_number': cleanAccNo,
          'country_name': cleanCountry,
          'account_id': accountId,
          'person_id': personId,
          'household_id': householdId,
          'currency_code': code,
          'principal_minor': principal.minorUnits.toString(),
          'annual_rate_bps': annualRateBps,
          'rate_basis': rateBasis.dbValue,
          'stated_rate_bps': statedRateBps ?? annualRateBps,
          'method': method.dbValue,
          'accrual_frequency': accrualFrequency.dbValue,
          'payment_frequency': paymentFrequency.dbValue,
          'term_months': termMonths,
          'emi_minor': emi.minorUnits.toString(),
          'start_date': startDate.toUtc().toIso8601String(),
          'end_date': computedEndDate.toIso8601String(),
          'next_due_date': due.toIso8601String(),
          'collateral_json': colJson,
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'updated_at': now.toIso8601String(),
        };
        if (id == null) {
          await txn.insert('loans', {
            'id': loanId,
            ...data,
            'status': 'active',
            'created_at': now.toIso8601String(),
          });
          await _logChange(
            txn,
            'loan',
            loanId,
            'create',
            'Created ${loanType.label}: $trimmed',
          );
        } else {
          await txn.update('loans', data, where: 'id = ?', whereArgs: [loanId]);
          await _logChange(
            txn,
            'loan',
            loanId,
            'update',
            'Updated loan $trimmed',
          );
        }
      });

      return Success(
        LoanEntity(
          id: loanId,
          name: trimmed,
          loanType: loanType,
          institution: institution?.trim(),
          accountNumber: cleanAccNo,
          countryName: cleanCountry,
          accountId: accountId,
          personId: personId,
          householdId: householdId,
          currencyCode: code,
          principal: principal,
          annualRateBps: annualRateBps,
          rateBasis: rateBasis,
          statedRateBps: statedRateBps ?? annualRateBps,
          method: method,
          accrualFrequency: accrualFrequency,
          paymentFrequency: paymentFrequency,
          termMonths: termMonths,
          emi: emi,
          startDate: startDate.toUtc(),
          endDate: computedEndDate,
          nextDueDate: due,
          collateral: collateral,
          notes: notes?.trim(),
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (e) {
      return FailureResult(DatabaseFailure('Could not save loan.', cause: e));
    }
  }

  @override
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
  }) async {
    if (!FinancialEngine.isRepaymentSplitValid(
      total: total,
      principal: principalPart,
      interest: interestPart,
      penalty: penaltyPart,
      fee: feePart,
    )) {
      return const FailureResult(
        ValidationFailure(
          'Repayment parts (Principal + Interest + Penalty + Fee) must equal total paid.',
        ),
      );
    }
    if (transferFee != null && transferFee.isNegative) {
      return const FailureResult(
        ValidationFailure('Transfer fee cannot be negative.'),
      );
    }
    try {
      final repId = _uuid.v4();
      final nowIso = _nowIso();
      String? txId;

      await _db.transaction((txn) async {
        final loanRows = await txn.query(
          'loans',
          where: 'id = ?',
          whereArgs: [loanId],
        );
        if (loanRows.isEmpty) throw const NotFoundFailure('Loan not found.');
        final loan = loanRows.first;
        if (loan['currency_code'] != total.currencyCode) {
          throw const CurrencyMismatchFailure(
            'Repayment currency must match loan currency.',
          );
        }

        if (paymentAccountId != null) {
          final acc = await txn.query(
            'accounts',
            columns: ['name', 'currency_code'],
            where: 'id = ?',
            whereArgs: [paymentAccountId],
          );
          if (acc.isEmpty) {
            throw const NotFoundFailure('Payment account not found.');
          }
          final accCurrency = acc.first['currency_code'] as String;
          final accName = acc.first['name'] as String;
          final isCrossCurrency = accCurrency != total.currencyCode;
          final Money debitAmount;
          if (isCrossCurrency) {
            if (paymentAccountAmount == null ||
                !paymentAccountAmount.isPositive) {
              throw ValidationFailure(
                'Enter the exact amount deducted from $accName ($accCurrency).',
              );
            }
            if (paymentAccountAmount.currencyCode != accCurrency) {
              throw CurrencyMismatchFailure(
                'Payment account amount currency (${paymentAccountAmount.currencyCode}) must match $accName ($accCurrency).',
              );
            }
            debitAmount = paymentAccountAmount;
          } else {
            debitAmount = total;
          }

          final hasFee = transferFee != null && transferFee.isPositive;
          if (hasFee && transferFee.currencyCode != accCurrency) {
            throw CurrencyMismatchFailure(
              'Transfer fee currency (${transferFee.currencyCode}) must match $accName ($accCurrency).',
            );
          }

          final userNotes = notes?.trim() ?? '';
          final noteParts = <String>[
            if (userNotes.isNotEmpty) userNotes,
            if (isCrossCurrency)
              'Loan FX Payment ($accName → ${loan['name']}): ${debitAmount.format()} → ${total.format()}${hasFee ? ' • Fee: ${transferFee.format()}' : ''}'
            else if (hasFee)
              'Transfer fee: ${transferFee.format()}',
          ];
          final combinedNotes = noteParts.isEmpty ? null : noteParts.join('\n');

          txId = _uuid.v4();
          await txn.insert('transactions', {
            'id': txId,
            'type': TransactionType.expense.dbValue,
            'amount_minor': debitAmount.minorUnits.toString(),
            'currency_code': debitAmount.currencyCode,
            'occurred_at': paidAt.toUtc().toIso8601String(),
            'category_id': 'cat_loan_emi',
            'source_account_id': paymentAccountId,
            'person_id': loan['person_id'],
            'household_id': loan['household_id'],
            'description': 'Loan repayment: ${loan['name']}',
            'notes': combinedNotes,
            'idempotency_key': idempotencyKey,
            'linked_loan_repayment_id': repId,
            'is_reversed': 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });

          if (hasFee) {
            final feeTxId = _uuid.v4();
            await txn.insert('transactions', {
              'id': feeTxId,
              'type': TransactionType.expense.dbValue,
              'amount_minor': transferFee.minorUnits.toString(),
              'currency_code': transferFee.currencyCode,
              'occurred_at': paidAt.toUtc().toIso8601String(),
              'category_id': 'cat_other_exp',
              'source_account_id': paymentAccountId,
              'person_id': loan['person_id'],
              'household_id': loan['household_id'],
              'description': 'Transfer fee: Loan repayment (${loan['name']})',
              'notes': combinedNotes,
              'idempotency_key': idempotencyKey != null
                  ? '$idempotencyKey:fee'
                  : null,
              'linked_loan_repayment_id': repId,
              'is_reversed': 0,
              'created_at': nowIso,
              'updated_at': nowIso,
            });
          }
        }

        await txn.insert('loan_repayments', {
          'id': repId,
          'loan_id': loanId,
          'payment_account_id': paymentAccountId,
          'linked_transaction_id': txId,
          'paid_at': paidAt.toUtc().toIso8601String(),
          'total_minor': total.minorUnits.toString(),
          'principal_minor': principalPart.minorUnits.toString(),
          'interest_minor': interestPart.minorUnits.toString(),
          'penalty_minor': penaltyPart.minorUnits.toString(),
          'fee_minor': feePart.minorUnits.toString(),
          'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'status': 'active',
        });

        // Advance next due date and auto-close when principal paid >= original principal.
        final allReps = await txn.query(
          'loan_repayments',
          where: 'loan_id = ? AND status = ?',
          whereArgs: [loanId, 'active'],
        );
        var pPaid = BigInt.zero;
        for (final r in allReps) {
          pPaid += BigInt.parse(r['principal_minor'] as String);
        }
        final origP = BigInt.parse(loan['principal_minor'] as String);
        final freq = PaymentFrequency.fromDb(
          loan['payment_frequency'] as String,
        );
        final currDue = loan['next_due_date'] == null
            ? paidAt.toUtc()
            : _parseDt(loan['next_due_date'] as String);
        final nextDue = DateTime.utc(
          currDue.year,
          currDue.month + (12 ~/ freq.periodsPerYear),
          currDue.day,
        );
        final newStatus = pPaid >= origP ? 'closed' : 'active';
        await txn.update(
          'loans',
          {
            'next_due_date': newStatus == 'closed'
                ? null
                : nextDue.toIso8601String(),
            'status': newStatus,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [loanId],
        );

        await _logChange(
          txn,
          'loan',
          loanId,
          'repayment',
          'Paid ${total.currencyCode} ${total.toPlainString()} (P: ${principalPart.toPlainString()}, I: ${interestPart.toPlainString()})',
        );
      });

      return Success(
        LoanRepaymentEntity(
          id: repId,
          loanId: loanId,
          paymentAccountId: paymentAccountId,
          linkedTransactionId: txId,
          paidAt: paidAt.toUtc(),
          total: total,
          principalPart: principalPart,
          interestPart: interestPart,
          penaltyPart: penaltyPart,
          feePart: feePart,
          notes: notes?.trim(),
        ),
      );
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not record loan repayment.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> reverseLoanRepayment({
    required String id,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return const FailureResult(
        ValidationFailure(
          'Please provide a reason for reversing this repayment.',
        ),
      );
    }
    try {
      await _db.transaction((txn) async {
        final rows = await txn.query(
          'loan_repayments',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isEmpty) {
          throw const NotFoundFailure('Loan repayment not found.');
        }
        final rep = rows.first;
        if (rep['status'] == 'reversed') {
          throw const ConflictFailure('Loan repayment is already reversed.');
        }
        final loanId = rep['loan_id'] as String;
        final nowIso = _nowIso();
        await txn.update(
          'loan_repayments',
          {'status': 'reversed'},
          where: 'id = ?',
          whereArgs: [id],
        );
        // Reverse all linked ledger entries (repayment leg + optional transfer fee leg)
        await txn.update(
          'transactions',
          {
            'is_reversed': 1,
            'reversal_reason': cleanReason,
            'updated_at': nowIso,
          },
          where: 'linked_loan_repayment_id = ? AND is_reversed = 0',
          whereArgs: [id],
        );
        final linkedTxId = rep['linked_transaction_id'] as String?;
        if (linkedTxId != null) {
          await txn.update(
            'transactions',
            {
              'is_reversed': 1,
              'reversal_reason': cleanReason,
              'updated_at': nowIso,
            },
            where: 'id = ? AND is_reversed = 0',
            whereArgs: [linkedTxId],
          );
        }
        // Recalculate loan status after reversal
        final loanRows = await txn.query(
          'loans',
          where: 'id = ?',
          whereArgs: [loanId],
        );
        if (loanRows.isNotEmpty) {
          final activeReps = await txn.query(
            'loan_repayments',
            where: 'loan_id = ? AND status = ?',
            whereArgs: [loanId, 'active'],
          );
          var pPaid = BigInt.zero;
          for (final r in activeReps) {
            pPaid += BigInt.parse(r['principal_minor'] as String);
          }
          final origP = BigInt.parse(
            loanRows.first['principal_minor'] as String,
          );
          final nextStatus = pPaid >= origP ? 'closed' : 'active';
          await txn.update(
            'loans',
            {'status': nextStatus, 'updated_at': nowIso},
            where: 'id = ?',
            whereArgs: [loanId],
          );
        }
        await _logChange(
          txn,
          'loan',
          loanId,
          'reverse_repayment',
          'Reversed repayment $id: $cleanReason',
        );
      });
      return const Success(null);
    } on AppFailure catch (f) {
      return FailureResult(f);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not reverse loan repayment.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setLoanStatus(String id, LoanStatus status) async {
    try {
      await _db.transaction((txn) async {
        await txn.update(
          'loans',
          {'status': status.dbValue, 'updated_at': _nowIso()},
          where: 'id = ?',
          whereArgs: [id],
        );
        await _logChange(
          txn,
          'loan',
          id,
          status.dbValue,
          'Loan status set to ${status.label}',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not update loan status.', cause: e),
      );
    }
  }

  @override
  Future<Result<List<ExchangeRateRecord>>> getExchangeRates() async {
    try {
      final rows = await _db.query('exchange_rates');
      return Success(
        rows
            .map(
              (r) => ExchangeRateRecord(
                baseCurrency: r['base_currency'] as String,
                quoteCurrency: r['quote_currency'] as String,
                rate: ScaledDecimal.fromStorageString(
                  r['rate_scaled'] as String,
                ),
                provider: r['provider'] as String,
                fetchedAt: _parseDt(r['fetched_at'] as String),
                sourceType: r['source_type'] as String,
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not read cached FX rates.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> upsertExchangeRates(
    List<ExchangeRateRecord> rates,
  ) async {
    try {
      final batch = _db.batch();
      for (final r in rates) {
        batch.insert('exchange_rates', {
          'base_currency': r.baseCurrency,
          'quote_currency': r.quoteCurrency,
          'rate_scaled': r.rate.toStorageString(),
          'provider': r.provider,
          'fetched_at': r.fetchedAt.toUtc().toIso8601String(),
          'source_type': r.sourceType,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not cache exchange rates.', cause: e),
      );
    }
  }

  @override
  Future<Result<AuditRunEntity>> runAndPersistAudit() async {
    try {
      final snapResult = await loadSnapshot();
      if (snapResult.isFailure) return FailureResult(snapResult.failureOrNull!);
      final snap = snapResult.valueOrNull!;
      final (dbOk, dbMsg) = await appDb.runIntegrityCheck();
      final run = FinancialEngine.runFinancialAudit(
        runId: _uuid.v4(),
        accounts: snap.accounts,
        transactions: snap.transactions,
        periods: snap.periods,
        batches: snap.batches,
        settlements: snap.settlements,
        loans: snap.loans,
        exchangeRates: snap.exchangeRates,
        databaseIntegrityOk: dbOk,
        databaseIntegrityMessage: dbMsg,
      );

      await _db.transaction((txn) async {
        await txn.insert('audit_runs', {
          'id': run.id,
          'ran_at': run.ranAt.toIso8601String(),
          'overall_status': run.overallStatus.dbValue,
          'pass_count': run.passCount,
          'warning_count': run.warningCount,
          'fail_count': run.failCount,
          'unavailable_count': run.unavailableCount,
          'duration_ms': run.durationMs,
        });
        for (final f in run.findings) {
          await txn.insert('audit_findings', {
            'id': f.id,
            'run_id': run.id,
            'check_key': f.checkKey,
            'check_name': f.checkName,
            'status': f.status.dbValue,
            'summary': f.summary,
            'evidence_json': f.evidenceJson,
          });
        }
      });
      return Success(run);
    } catch (e) {
      logger.error('audit', 'Audit run failed', cause: e);
      return FailureResult(
        DatabaseFailure('Financial audit failed to execute.', cause: e),
      );
    }
  }

  @override
  Future<Result<List<AuditRunEntity>>> getAuditHistory({int limit = 20}) async {
    try {
      final runs = await _db.query(
        'audit_runs',
        orderBy: 'ran_at DESC',
        limit: limit,
      );
      final out = <AuditRunEntity>[];
      for (final r in runs) {
        final runId = r['id'] as String;
        final fRows = await _db.query(
          'audit_findings',
          where: 'run_id = ?',
          whereArgs: [runId],
        );
        out.add(
          AuditRunEntity(
            id: runId,
            ranAt: _parseDt(r['ran_at'] as String),
            overallStatus: AuditStatus.fromDb(r['overall_status'] as String),
            passCount: r['pass_count'] as int,
            warningCount: r['warning_count'] as int,
            failCount: r['fail_count'] as int,
            unavailableCount: r['unavailable_count'] as int,
            durationMs: r['duration_ms'] as int,
            findings: fRows
                .map(
                  (f) => AuditFindingEntity(
                    id: f['id'] as String,
                    runId: runId,
                    checkKey: f['check_key'] as String,
                    checkName: f['check_name'] as String,
                    status: AuditStatus.fromDb(f['status'] as String),
                    summary: f['summary'] as String,
                    evidenceJson: f['evidence_json'] as String,
                  ),
                )
                .toList(),
          ),
        );
      }
      return Success(out);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not load audit history.', cause: e),
      );
    }
  }

  @override
  Future<Result<List<ChangeHistoryEntity>>> getChangeHistory({
    String? entityType,
    String? entityId,
    int limit = 100,
  }) async {
    try {
      String? where;
      List<Object?>? args;
      if (entityType != null && entityId != null) {
        where = 'entity_type = ? AND entity_id = ?';
        args = [entityType, entityId];
      } else if (entityType != null) {
        where = 'entity_type = ?';
        args = [entityType];
      }
      final rows = await _db.query(
        'change_history',
        where: where,
        whereArgs: args,
        orderBy: 'occurred_at DESC',
        limit: limit,
      );
      return Success(
        rows
            .map(
              (r) => ChangeHistoryEntity(
                id: r['id'] as String,
                entityType: r['entity_type'] as String,
                entityId: r['entity_id'] as String,
                action: r['action'] as String,
                summary: r['summary'] as String,
                occurredAt: _parseDt(r['occurred_at'] as String),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not load change history.', cause: e),
      );
    }
  }

  static const List<String> _backupTablesOrdered = [
    'currencies',
    'people',
    'households',
    'household_memberships',
    'accounts',
    'account_owners',
    'categories',
    'products',
    'transactions',
    'purchase_items',
    'shared_expense_periods',
    'shared_purchase_batches',
    'shared_purchase_items',
    'shared_item_participants',
    'shared_allocations',
    'settlements',
    'investments',
    'investment_valuations',
    'loans',
    'loan_repayments',
    'exchange_rates',
    'change_history',
    'audit_runs',
    'audit_findings',
    'app_preferences',
  ];

  @override
  Future<Result<Map<String, dynamic>>> exportRawDatabaseJson() async {
    try {
      final tables = <String, List<Map<String, Object?>>>{};
      for (final table in _backupTablesOrdered) {
        tables[table] = await _db.query(table);
      }
      return Success({
        'app': 'Smart Money',
        'schemaVersion': appDb.schemaVersion,
        'exportedAt': _nowIso(),
        'tables': tables,
      });
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not export database.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> restoreFromRawDatabaseJson(
    Map<String, dynamic> payload,
  ) async {
    final schemaVersion = payload['schemaVersion'];
    final tables = payload['tables'];
    if (payload['app'] != 'Smart Money' ||
        schemaVersion is! int ||
        tables is! Map) {
      return const FailureResult(
        CorruptionFailure('Invalid backup format or unrecognized file.'),
      );
    }
    if (schemaVersion > appDb.schemaVersion) {
      return FailureResult(
        ValidationFailure(
          'Backup schema v$schemaVersion is newer than supported v${appDb.schemaVersion}.',
        ),
      );
    }
    try {
      await _db.transaction((txn) async {
        await txn.execute('PRAGMA foreign_keys = OFF');
        for (final table in _backupTablesOrdered.reversed) {
          await txn.delete(table);
        }
        for (final table in _backupTablesOrdered) {
          final rows = tables[table];
          if (rows is List) {
            for (final row in rows) {
              if (row is Map) {
                await txn.insert(
                  table,
                  row.map((k, v) => MapEntry(k.toString(), v)),
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }
          }
        }
        await txn.execute('PRAGMA foreign_keys = ON');
        await _logChange(
          txn,
          'backup',
          'restore',
          'restore',
          'Restored backup schema v$schemaVersion',
        );
      });
      return const Success(null);
    } catch (e) {
      logger.error(
        'backup',
        'Restore failed and rolled back cleanly',
        cause: e,
      );
      return FailureResult(
        DatabaseFailure(
          'Restore failed; existing data was kept intact.',
          cause: e,
        ),
      );
    }
  }

  @override
  Future<Result<Map<String, int>>> importLegacyBackupJson(
    Map<String, dynamic> payload,
  ) async {
    if (!LegacyBackupCodec.isLegacyBackup(payload)) {
      return const FailureResult(
        CorruptionFailure('Unrecognized Smart Money JSON backup structure.'),
      );
    }

    String initials(String name) {
      final parts = name
          .trim()
          .split(RegExp(r'\s+'))
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.isEmpty) return 'SM';
      if (parts.length == 1) {
        return parts.first
            .substring(0, parts.first.length >= 2 ? 2 : 1)
            .toUpperCase();
      }
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }

    Map<String, dynamic> asMap(Object? r) =>
        r is Map ? r.map((k, v) => MapEntry(k.toString(), v)) : const {};
    List<dynamic> asList(Object? r) => r is List ? r : const [];

    try {
      final settings = asMap(payload['settings']);
      final profile = asMap(payload['profile']);
      final housesRaw = asList(payload['houses']);
      final personsRaw = asList(payload['persons']);
      final catsRaw = asList(payload['categories']);
      final txRaw = asList(payload['transactions']);
      final loansRaw = asList(payload['loans']);
      final invRaw = asList(payload['investments']);

      final currencyCode = CountryCatalog.resolveCurrencyCode(
        (settings['currencyCode'] as String?) ??
            (settings['currencySymbol'] as String?) ??
            'INR',
      );
      final residenceCountry =
          (profile['currentResidence'] as String?)?.trim().isNotEmpty == true
          ? (profile['currentResidence'] as String).trim()
          : ((settings['currencyCountry'] as String?)?.trim().isNotEmpty == true
                ? (settings['currencyCountry'] as String).trim()
                : CountryCatalog.primaryForCurrency(currencyCode).name);
      final originCountry =
          (profile['countryOfOrigin'] as String?)?.trim().isNotEmpty == true
          ? (profile['countryOfOrigin'] as String).trim()
          : residenceCountry;
      final profileName = (profile['name'] as String?)?.trim() ?? '';
      final profileEmail = (profile['email'] as String?)?.trim() ?? '';
      final profilePhone = (profile['phone'] as String?)?.trim() ?? '';
      final profileAvatar = (profile['avatarUri'] as String?)?.trim() ?? '';
      final isDark = settings['isDarkTheme'] == true;
      final themeFamilyId = LegacyBackupCodec.mapThemeNameToFamilyId(
        settings['themeName'] as String?,
      );

      final counts = <String, int>{
        'houses': 0,
        'people': 0,
        'categories': 0,
        'transactions': 0,
        'loans': 0,
        'investments': 0,
      };

      await _db.transaction((txn) async {
        final nowIso = _nowIso();
        await txn.execute('PRAGMA foreign_keys = OFF');
        for (final table in _backupTablesOrdered.reversed) {
          if (table == 'currencies' || table == 'categories') continue;
          await txn.delete(table);
        }
        await txn.delete('categories', where: 'is_system = 0');
        await txn.execute('PRAGMA foreign_keys = ON');

        // Ensure base reporting currency exists in currencies table.
        final spec = CurrencyCatalog.lookup(currencyCode);
        await txn.insert('currencies', {
          'code': spec.code,
          'name': spec.name,
          'symbol': spec.symbol,
          'precision': spec.precision,
          'is_common': spec.isCommon ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        // 1. Houses -> households
        final houseIdByName = <String, String>{};
        for (final item in housesRaw) {
          final m = asMap(item);
          final name = (m['name'] as String?)?.trim() ?? '';
          if (name.isEmpty) continue;
          final key = name.toLowerCase();
          if (houseIdByName.containsKey(key)) continue;
          final id = _uuid.v4();
          await txn.insert('households', {
            'id': id,
            'name': name,
            'description': null,
            'is_active': 1,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          houseIdByName[key] = id;
          counts['houses'] = counts['houses']! + 1;
        }

        // 2. Persons -> people
        final personIdByName = <String, String>{};
        String? selfPersonId;
        for (final item in personsRaw) {
          final m = asMap(item);
          final name = (m['name'] as String?)?.trim() ?? '';
          if (name.isEmpty) continue;
          final key = name.toLowerCase();
          if (personIdByName.containsKey(key)) continue;
          final id = _uuid.v4();
          final isSelf =
              profileName.isNotEmpty && key == profileName.toLowerCase();
          if (isSelf) selfPersonId = id;
          await txn.insert('people', {
            'id': id,
            'name': name,
            'initials': initials(name),
            'phone': isSelf && profilePhone.isNotEmpty ? profilePhone : null,
            'email': isSelf && profileEmail.isNotEmpty ? profileEmail : null,
            'notes': null,
            'is_active': 1,
            'is_self': isSelf ? 1 : 0,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          personIdByName[key] = id;
          counts['people'] = counts['people']! + 1;
        }
        if (selfPersonId == null && profileName.isNotEmpty) {
          final id = _uuid.v4();
          selfPersonId = id;
          await txn.insert('people', {
            'id': id,
            'name': profileName,
            'initials': initials(profileName),
            'phone': profilePhone.isNotEmpty ? profilePhone : null,
            'email': profileEmail.isNotEmpty ? profileEmail : null,
            'notes': null,
            'is_active': 1,
            'is_self': 1,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          personIdByName[profileName.toLowerCase()] = id;
          counts['people'] = counts['people']! + 1;
        }

        // Link self person to every imported household if present.
        if (selfPersonId != null) {
          for (final hid in houseIdByName.values) {
            await txn.insert('household_memberships', {
              'id': _uuid.v4(),
              'household_id': hid,
              'person_id': selfPersonId,
              'role': 'member',
              'joined_at': nowIso,
              'left_at': null,
              'is_active': 1,
            });
          }
        }

        // 3. Categories (preserve existing system categories, deduplicate case-insensitively)
        final catIdByKey = <String, String>{};
        final existingCats = await txn.query('categories');
        for (final row in existingCats) {
          final k =
              '${row['kind']}:${(row['name'] as String).trim().toLowerCase()}';
          catIdByKey[k] = row['id'] as String;
        }
        Future<String> ensureCategory(String name, String kind) async {
          final clean = name.trim().isEmpty ? 'Other' : name.trim();
          final key = '$kind:${clean.toLowerCase()}';
          final existing = catIdByKey[key];
          if (existing != null) return existing;
          final id = _uuid.v4();
          await txn.insert('categories', {
            'id': id,
            'name': clean,
            'kind': kind,
            'icon_key': kind == 'income' ? 'payments' : 'receipt_long',
            'is_system': 0,
            'is_archived': 0,
            'created_at': nowIso,
          });
          catIdByKey[key] = id;
          counts['categories'] = counts['categories']! + 1;
          return id;
        }

        for (final item in catsRaw) {
          final m = asMap(item);
          final name = (m['name'] as String?)?.trim() ?? '';
          if (name.isEmpty) continue;
          final kind = (m['isIncome'] == true) ? 'income' : 'expense';
          await ensureCategory(name, kind);
        }

        // 4. Primary account in backup currency so ledger balances compute accurately
        final primaryAccountId = _uuid.v4();
        await txn.insert('accounts', {
          'id': primaryAccountId,
          'name': 'Main $currencyCode Account',
          'type': AccountType.bank.dbValue,
          'institution': residenceCountry,
          'currency_code': currencyCode,
          'opening_balance_minor': '0',
          'credit_limit_minor': null,
          'household_id': houseIdByName.values.firstOrNull,
          'status': AccountStatus.active.dbValue,
          'notes': 'Created automatically during Smart Money backup import.',
          'created_at': nowIso,
          'updated_at': nowIso,
        });
        if (selfPersonId != null) {
          await txn.insert('account_owners', {
            'account_id': primaryAccountId,
            'person_id': selfPersonId,
            'ownership_share_bps': 10000,
          });
        }

        // 5. Transactions (Income / Expense / Transfer)
        DateTime? earliestDate;
        for (final item in txRaw) {
          final m = asMap(item);
          final rawType =
              (m['type'] as String?)?.trim().toLowerCase() ?? 'expense';
          final txType = rawType == 'income'
              ? 'income'
              : (rawType == 'transfer' ? 'transfer' : 'expense');
          final amount = LegacyBackupCodec.parseMoney(
            m['amount'],
            currencyCode,
          );
          if (amount.minorUnits <= BigInt.zero) continue;

          final occurredAt = LegacyBackupCodec.parseEpochMs(m['date']);
          if (earliestDate == null || occurredAt.isBefore(earliestDate)) {
            earliestDate = occurredAt;
          }
          final createdAt = LegacyBackupCodec.parseEpochMs(
            m['createdDate'],
            fallback: occurredAt,
          );
          final updatedAt = LegacyBackupCodec.parseEpochMs(
            m['updatedDate'],
            fallback: createdAt,
          );

          final catName = (m['category'] as String?)?.trim() ?? 'Other';
          final catId = txType == 'transfer'
              ? null
              : await ensureCategory(catName, txType);

          final houseName = (m['house'] as String?)?.trim() ?? '';
          String? houseId;
          if (houseName.isNotEmpty) {
            houseId = houseIdByName[houseName.toLowerCase()];
            if (houseId == null) {
              houseId = _uuid.v4();
              await txn.insert('households', {
                'id': houseId,
                'name': houseName,
                'description': null,
                'is_active': 1,
                'created_at': nowIso,
                'updated_at': nowIso,
              });
              houseIdByName[houseName.toLowerCase()] = houseId;
            }
          }

          final personName = (m['person'] as String?)?.trim() ?? '';
          String? personId;
          if (personName.isNotEmpty) {
            personId = personIdByName[personName.toLowerCase()];
            if (personId == null) {
              personId = _uuid.v4();
              await txn.insert('people', {
                'id': personId,
                'name': personName,
                'initials': initials(personName),
                'phone': null,
                'email': null,
                'notes': null,
                'is_active': 1,
                'is_self': 0,
                'created_at': nowIso,
                'updated_at': nowIso,
              });
              personIdByName[personName.toLowerCase()] = personId;
            }
          }

          final desc = (m['description'] as String?)?.trim().isNotEmpty == true
              ? (m['description'] as String).trim()
              : catName;
          final notes = (m['notes'] as String?)?.trim();
          final txId = _uuid.v4();
          await txn.insert('transactions', {
            'id': txId,
            'type': txType,
            'amount_minor': amount.minorUnits.toString(),
            'currency_code': currencyCode,
            'occurred_at': occurredAt.toIso8601String(),
            'category_id': catId,
            'source_account_id': txType == 'income' ? null : primaryAccountId,
            'destination_account_id': txType == 'income'
                ? primaryAccountId
                : null,
            'person_id': personId,
            'household_id': houseId,
            'description': desc,
            'notes': (notes != null && notes.isNotEmpty) ? notes : null,
            'idempotency_key': 'legacy_tx_${m['id'] ?? txId}',
            'linked_batch_id': null,
            'linked_loan_repayment_id': null,
            'linked_investment_id': null,
            'linked_settlement_id': null,
            'is_reversed': 0,
            'reversed_by_tx_id': null,
            'reversal_reason': null,
            'created_at': createdAt.toIso8601String(),
            'updated_at': updatedAt.toIso8601String(),
          });

          final product = (m['recognisedProduct'] as String?)?.trim() ?? '';
          if (txType == 'expense' && product.isNotEmpty) {
            await txn.insert('purchase_items', {
              'id': _uuid.v4(),
              'transaction_id': txId,
              'product_id': null,
              'name': product,
              'quantity_scaled': ScaledDecimal.fromInt(1).toStorageString(),
              'unit': 'unit',
              'unit_price_minor': amount.minorUnits.toString(),
              'total_minor': amount.minorUnits.toString(),
            });
          }
          counts['transactions'] = counts['transactions']! + 1;
        }

        // 6. Loans (preserving exact currency, principal, paid totals & metadata)
        for (final item in loansRaw) {
          final m = asMap(item);
          final loanCur = CountryCatalog.resolveCurrencyCode(
            m['currency'] as String?,
            fallback: currencyCode,
          );
          final lSpec = CurrencyCatalog.lookup(loanCur);
          await txn.insert('currencies', {
            'code': lSpec.code,
            'name': lSpec.name,
            'symbol': lSpec.symbol,
            'precision': lSpec.precision,
            'is_common': lSpec.isCommon ? 1 : 0,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);

          final principal = LegacyBackupCodec.parseMoney(m['amount'], loanCur);
          if (principal.minorUnits <= BigInt.zero) continue;

          final bank = (m['bank'] as String?)?.trim() ?? '';
          final cat = (m['category'] as String?)?.trim() ?? 'Loan';
          final loanTypeEnum = LegacyBackupCodec.mapLoanType(
            cat,
            m['loanType'] as String?,
          );
          final method = LegacyBackupCodec.mapInterestMethod(
            m['loanType'] as String?,
          );
          final freq = LegacyBackupCodec.mapPaymentFrequency(
            m['paymentFrequency'] as String?,
          );
          final rateNum = (m['interestRate'] as num?)?.toDouble() ?? 0.0;
          final rateBps = (rateNum * 100).round();
          final termMonths = ((m['durationMonths'] as num?)?.toInt() ?? 12)
              .clamp(1, 600);
          final startDate = LegacyBackupCodec.parseEpochMs(m['fromDate']);
          final endDate = m['toDate'] != null
              ? LegacyBackupCodec.parseEpochMs(m['toDate'])
              : null;
          final nextDueDate = m['nextDueDate'] != null
              ? LegacyBackupCodec.parseEpochMs(m['nextDueDate'])
              : null;
          final isClosed =
              m['isClosed'] == true ||
              ((m['settlementStatus'] as String?)?.toLowerCase() == 'closed');
          final isDaily =
              m['isDailyInterest'] == true ||
              ((m['interestSchedule'] as String?)?.toLowerCase() == 'daily');

          final emiMoney = FinancialEngine.calculateLoanEmi(
            principal: principal,
            annualRateBps: rateBps,
            termMonths: termMonths,
            method: method,
            frequency: freq,
          );

          final noteParts = <String>[];
          void addNote(String label, Object? val) {
            final s = val?.toString().trim() ?? '';
            if (s.isNotEmpty && s != '0' && s != '0.0') {
              noteParts.add('$label: $s');
            }
          }

          addNote('Category', cat);
          addNote('Account #', m['accountNumber']);
          addNote('Country', m['country']);
          addNote('Gold (g)', m['goldGrams']);
          addNote('Gold Items', m['goldItems']);
          addNote('Lender', m['lenderName']);
          addNote('Collateral', m['collateral']);
          addNote('Property', m['propertyAddress']);
          addNote('Vehicle', m['vehicleModel']);
          addNote('Institution', m['institutionName']);
          addNote('Course', m['courseName']);
          addNote('Business', m['businessName']);
          addNote('Purpose', m['loanPurpose']);

          final personName = (m['person'] as String?)?.trim() ?? '';
          final houseName = (m['house'] as String?)?.trim() ?? '';
          final loanId = _uuid.v4();
          await txn.insert('loans', {
            'id': loanId,
            'name': bank.isNotEmpty ? '$cat — $bank' : cat,
            'loan_type': loanTypeEnum.dbValue,
            'institution': bank.isNotEmpty ? bank : null,
            'account_id': null,
            'person_id': personIdByName[personName.toLowerCase()],
            'household_id': houseIdByName[houseName.toLowerCase()],
            'currency_code': loanCur,
            'principal_minor': principal.minorUnits.toString(),
            'annual_rate_bps': rateBps,
            'method': method.dbValue,
            'accrual_frequency': isDaily ? 'daily' : 'monthly',
            'payment_frequency': freq.dbValue,
            'term_months': termMonths,
            'emi_minor': emiMoney.minorUnits.toString(),
            'start_date': startDate.toIso8601String(),
            'end_date': endDate?.toIso8601String(),
            'next_due_date': nextDueDate?.toIso8601String(),
            'status': isClosed
                ? LoanStatus.closed.dbValue
                : LoanStatus.active.dbValue,
            'notes': noteParts.isNotEmpty ? noteParts.join(' • ') : null,
            'created_at': LegacyBackupCodec.parseEpochMs(
              m['createdDate'],
              fallback: startDate,
            ).toIso8601String(),
            'updated_at': LegacyBackupCodec.parseEpochMs(
              m['updatedDate'],
              fallback: startDate,
            ).toIso8601String(),
          });

          // Preserve cumulative paid principal/interest/penalty/fees from backup
          // without double-counting against bank transactions.
          final prinPaid = LegacyBackupCodec.parseMoney(
            m['totalPrincipalPaid'],
            loanCur,
          );
          final intPaid = LegacyBackupCodec.parseMoney(
            m['totalInterestPaid'],
            loanCur,
          );
          final penPaid = LegacyBackupCodec.parseMoney(
            m['totalPenaltyPaid'],
            loanCur,
          );
          final feePaid = LegacyBackupCodec.parseMoney(
            m['totalExtraChargesPaid'],
            loanCur,
          );
          final totalPaidMinor =
              prinPaid.minorUnits +
              intPaid.minorUnits +
              penPaid.minorUnits +
              feePaid.minorUnits;
          if (totalPaidMinor > BigInt.zero) {
            final paidAt = m['lastPaidDate'] != null
                ? LegacyBackupCodec.parseEpochMs(m['lastPaidDate'])
                : startDate;
            await txn.insert('loan_repayments', {
              'id': _uuid.v4(),
              'loan_id': loanId,
              'payment_account_id': null,
              'linked_transaction_id': null,
              'paid_at': paidAt.toIso8601String(),
              'total_minor': totalPaidMinor.toString(),
              'principal_minor': prinPaid.minorUnits.toString(),
              'interest_minor': intPaid.minorUnits.toString(),
              'penalty_minor': penPaid.minorUnits.toString(),
              'fee_minor': feePaid.minorUnits.toString(),
              'notes': 'Imported cumulative paid total from backup.',
              'status': 'active',
            });
          }
          counts['loans'] = counts['loans']! + 1;
        }

        // 7. Investments (if present in future backups)
        for (final item in invRaw) {
          final m = asMap(item);
          final name = (m['name'] as String?)?.trim() ?? '';
          if (name.isEmpty) continue;
          final invCur = CountryCatalog.resolveCurrencyCode(
            m['currencyCode'] as String?,
            fallback: currencyCode,
          );
          final invested = LegacyBackupCodec.parseMoney(
            m['investedAmount'],
            invCur,
          );
          final invId = _uuid.v4();
          await txn.insert('investments', {
            'id': invId,
            'name': name,
            'group_type':
                (m['groupType'] as String?) ??
                InvestmentGroup.profitableVenture.dbValue,
            'account_id': null,
            'person_id':
                personIdByName[((m['person'] as String?) ?? '').toLowerCase()],
            'household_id':
                houseIdByName[((m['house'] as String?) ?? '').toLowerCase()],
            'currency_code': invCur,
            'invested_minor': invested.minorUnits.toString(),
            'notes': m['notes'] as String?,
            'status': (m['status'] as String?) ?? 'active',
            'created_at': nowIso,
            'updated_at': nowIso,
          });
          if (m['currentValue'] != null) {
            final val = LegacyBackupCodec.parseMoney(m['currentValue'], invCur);
            await txn.insert('investment_valuations', {
              'id': _uuid.v4(),
              'investment_id': invId,
              'value_minor': val.minorUnits.toString(),
              'valued_at': nowIso,
              'source': ValuationSource.imported.dbValue,
              'notes': 'Imported from backup.',
              'created_at': nowIso,
            });
          }
          counts['investments'] = counts['investments']! + 1;
        }

        // 8. Preferences (settings + profile + residence currency history)
        final history = [
          CountryCurrencyPeriod(
            country: residenceCountry,
            currencyCode: currencyCode,
            effectiveDate: earliestDate ?? DateTime.now().toUtc(),
          ),
        ];
        final prefsToSet = <String, String>{
          'theme_family': themeFamilyId,
          'theme_mode': isDark ? 'dark' : 'light',
          'reporting_currency': currencyCode,
          'profile_name': profileName,
          'profile_email': profileEmail,
          'profile_phone': profilePhone,
          'profile_origin_country': originCountry,
          'profile_residence_country': residenceCountry,
          'profile_avatar_path': profileAvatar,
          'profile_onboarded': 'true',
          'country_currency_history': UserProfile.encodeCurrencyHistory(
            history,
          ),
        };
        for (final entry in prefsToSet.entries) {
          await txn.insert('app_preferences', {
            'key': entry.key,
            'value': entry.value,
            'updated_at': nowIso,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }

        await _logChange(
          txn,
          'backup',
          'legacy_import',
          'import',
          'Imported Smart Money JSON backup (${counts['transactions']} tx, ${counts['loans']} loans)',
        );
      });
      return Success(counts);
    } catch (e) {
      logger.error('backup', 'Legacy backup import rolled back', cause: e);
      return FailureResult(
        DatabaseFailure(
          'Import failed; existing data was kept intact.',
          cause: e,
        ),
      );
    }
  }

  @override
  Future<Result<void>> recordBackupEvent(BackupRecordEntity record) async {
    try {
      await _db.insert('backup_records', {
        'id': record.id,
        'operation': record.operation,
        'file_name': record.fileName,
        'schema_version': record.schemaVersion,
        'checksum_sha256': record.checksumSha256,
        'encrypted': record.encrypted ? 1 : 0,
        'status': record.status,
        'error_message': record.errorMessage,
        'created_at': record.createdAt.toUtc().toIso8601String(),
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not record backup event.', cause: e),
      );
    }
  }

  @override
  Future<Result<List<BackupRecordEntity>>> getBackupHistory({
    int limit = 30,
  }) async {
    try {
      final rows = await _db.query(
        'backup_records',
        orderBy: 'created_at DESC',
        limit: limit,
      );
      return Success(
        rows
            .map(
              (r) => BackupRecordEntity(
                id: r['id'] as String,
                operation: r['operation'] as String,
                fileName: r['file_name'] as String,
                schemaVersion: r['schema_version'] as int,
                checksumSha256: r['checksum_sha256'] as String,
                encrypted: (r['encrypted'] as int) == 1,
                status: r['status'] as String,
                errorMessage: r['error_message'] as String?,
                createdAt: _parseDt(r['created_at'] as String),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Could not load backup history.', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> eraseAllUserData() async {
    try {
      await _db.transaction((txn) async {
        await txn.execute('PRAGMA foreign_keys = OFF');
        for (final table in _backupTablesOrdered.reversed) {
          if (table == 'currencies' || table == 'categories') continue;
          await txn.delete(table);
        }
        await txn.delete('categories', where: 'is_system = 0');
        await txn.execute('PRAGMA foreign_keys = ON');
        await _logChange(
          txn,
          'system',
          'erase',
          'erase_all',
          'User erased all local financial records.',
        );
      });
      return const Success(null);
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Failed to erase user data.', cause: e),
      );
    }
  }

  @override
  Future<Result<Map<String, Object?>>> checkDatabaseHealth() async {
    try {
      final (ok, msg) = await appDb.runIntegrityCheck();
      int? fileSizeBytes;
      if (appDb.pathLabel != inMemoryDatabasePath &&
          File(appDb.pathLabel).existsSync()) {
        fileSizeBytes = File(appDb.pathLabel).lengthSync();
      }
      final incidentRows = await _db.query(
        'incident_logs',
        orderBy: 'occurred_at DESC',
        limit: 50,
      );
      final tableCounts = <String, int>{};
      for (final t in const [
        'people',
        'households',
        'accounts',
        'transactions',
        'shared_expense_periods',
        'shared_purchase_batches',
        'settlements',
        'investments',
        'loans',
        'exchange_rates',
        'audit_runs',
      ]) {
        tableCounts[t] =
            Sqflite.firstIntValue(
              await _db.rawQuery('SELECT COUNT(*) FROM $t'),
            ) ??
            0;
      }
      return Success({
        'integrityOk': ok,
        'integrityMessage': msg,
        'schemaVersion': appDb.schemaVersion,
        'fileSizeBytes': fileSizeBytes,
        'tableCounts': tableCounts,
        'incidents': incidentRows,
        'encryptionModel': Platform.isAndroid || Platform.isIOS
            ? 'App-private sandboxed SQLite (allowBackup=false) + AES-256-GCM encrypted backups + platform Keystore secrets'
            : 'Local SQLite file + AES-256-GCM encrypted backups',
      });
    } catch (e) {
      return FailureResult(
        DatabaseFailure('Database health check failed.', cause: e),
      );
    }
  }

  /// Helper to serialize audit evidence safely for diagnostics export.
  static String encodeRedactedDiagnostics(Map<String, Object?> data) =>
      AppLogger.redact(const JsonEncoder.withIndent('  ').convert(data));
}
