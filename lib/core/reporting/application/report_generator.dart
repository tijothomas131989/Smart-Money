import 'package:intl/intl.dart';

import '../../finance/financial_engine.dart';
import '../../finance/repository_contract.dart';
import '../design/report_design_tokens.dart';
import '../domain/report_catalog.dart';
import '../domain/report_models.dart';
import 'report_builders_core.dart';
import 'report_builders_extended.dart';
import 'report_id_generator.dart';

/// Unified pure-Dart reporting orchestrator converting a [ReportRequest] and
/// real [FinancialSnapshot] into a validated, format-agnostic [ReportDataset].
class ReportGenerator {
  ReportGenerator._();

  static ReportDataset generate({
    required ReportRequest request,
    required FinancialSnapshot snapshot,
    required String appVersion,
    required int reportSequence,
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toUtc();
    final def = ReportCatalog.byType(request.type);
    final reporting = request.reportingCurrency.toUpperCase();
    final filter = request.filter;

    // 1. Validate request before aggregating
    final errors = <String>[];
    final warnings = <String>[];
    if (def.supportsPeriod && !request.period.isValid) {
      errors.add('End date cannot be earlier than start date.');
    }
    if (def.requiresPerson && filter.personId == null) {
      warnings.add('No specific person selected — showing all people.');
    }
    if (def.requiresHousehold && filter.householdId == null) {
      warnings.add('No specific household selected — showing all households.');
    }

    // 2. Scope entities strictly (explicit ownership vs membership)
    final accById = {for (final a in snapshot.accounts) a.id: a};
    final catById = {for (final c in snapshot.categories) c.id: c.name};
    final personById = {for (final p in snapshot.people) p.id: p.name};
    final householdById = {for (final h in snapshot.households) h.id: h.name};

    final scopedAccounts = snapshot.accounts.where((a) {
      if (filter.accountId != null && a.id != filter.accountId) return false;
      if (filter.personId != null &&
          !a.ownerPersonIds.contains(filter.personId)) {
        return false;
      }
      if (filter.householdId != null && a.householdId != filter.householdId) {
        return false;
      }
      return true;
    }).toList();

    final scopedTxAllTime = snapshot.transactions.where((t) {
      if (filter.personId != null && t.personId != filter.personId) {
        return false;
      }
      if (filter.householdId != null && t.householdId != filter.householdId) {
        return false;
      }
      return true;
    }).toList();

    final periodTx = scopedTxAllTime.where((t) {
      if (def.supportsPeriod && !request.period.contains(t.occurredAt)) {
        return false;
      }
      if (!filter.includeReversed && t.isReversed) return false;
      if (filter.accountId != null &&
          t.sourceAccountId != filter.accountId &&
          t.destinationAccountId != filter.accountId) {
        return false;
      }
      if (filter.categoryId != null && t.categoryId != filter.categoryId) {
        return false;
      }
      if (filter.transactionTypeFilter != null &&
          t.type.dbValue != filter.transactionTypeFilter) {
        return false;
      }
      return true;
    }).toList()..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final scopedInvestments = snapshot.investments.where((i) {
      if (filter.personId != null && i.personId != filter.personId) {
        return false;
      }
      if (filter.householdId != null && i.householdId != filter.householdId) {
        return false;
      }
      return true;
    }).toList();

    final scopedLoans = snapshot.loans.where((l) {
      if (filter.personId != null && l.personId != filter.personId) {
        return false;
      }
      if (filter.householdId != null && l.householdId != filter.householdId) {
        return false;
      }
      return true;
    }).toList();

    final scopedPeriods = snapshot.periods.where((p) {
      if (filter.householdId != null && p.householdId != filter.householdId) {
        return false;
      }
      return true;
    }).toList();
    final periodIds = {for (final p in scopedPeriods) p.id};
    final scopedBatches = snapshot.batches
        .where((b) => periodIds.contains(b.periodId))
        .toList();
    final scopedSettlements = snapshot.settlements
        .where((s) => periodIds.contains(s.periodId))
        .toList();

    // 3. Authoritative FinancialEngine calculations (single source of truth)
    final accountBalances = scopedAccounts
        .map(
          (a) => FinancialEngine.calculateAccountBalance(
            account: a,
            allTransactions: snapshot.transactions,
          ),
        )
        .toList();
    final loanPositions = scopedLoans
        .map(FinancialEngine.calculateLoanPosition)
        .toList();
    final invPerfs = scopedInvestments
        .map(FinancialEngine.calculateInvestmentPerformance)
        .toList();
    final cashFlow = FinancialEngine.calculateCashFlow(
      currencyCode: reporting,
      transactions: periodTx,
    );
    final netWorth = FinancialEngine.calculateNetWorth(
      reportingCurrency: reporting,
      accountBalances: accountBalances,
      investments: scopedInvestments,
      loanPositions: loanPositions,
      sharedBalancesForScope: const [],
      rates: snapshot.exchangeRates,
    );

    if (netWorth.missingRateCurrencies.isNotEmpty) {
      warnings.add(
        'Missing FX rates for ${netWorth.missingRateCurrencies.join(', ')} — excluded from consolidated $reporting totals.',
      );
    }

    final context = ReportContext(
      request: request,
      snapshot: snapshot,
      now: ts,
      reporting: reporting,
      dateFmt: DateFormat(request.dateFormatPattern),
      accounts: scopedAccounts,
      transactions: scopedTxAllTime,
      periodTransactions: periodTx,
      investments: scopedInvestments,
      loans: scopedLoans,
      periods: scopedPeriods,
      batches: scopedBatches,
      settlements: scopedSettlements,
      accById: accById,
      catById: catById,
      personById: personById,
      householdById: householdById,
      accountBalances: accountBalances,
      loanPositions: loanPositions,
      invPerformances: invPerfs,
      cashFlow: cashFlow,
      netWorth: netWorth,
    );

    // 4. Dispatch to dedicated report builder
    final out = switch (request.type) {
      ReportType.completeStatement => ReportBuildersCore.buildCompleteStatement(
        context,
      ),
      ReportType.income => ReportBuildersCore.buildIncome(context),
      ReportType.expense => ReportBuildersCore.buildExpense(context),
      ReportType.transactionHistory =>
        ReportBuildersCore.buildTransactionHistory(context),
      ReportType.account => ReportBuildersCore.buildAccount(context),
      ReportType.sharedExpenses => ReportBuildersCore.buildSharedExpenses(
        context,
      ),
      ReportType.settlements => ReportBuildersCore.buildSettlements(context),
      ReportType.investment => ReportBuildersCore.buildInvestment(context),
      ReportType.loan => ReportBuildersCore.buildLoan(context),
      ReportType.productIntelligence =>
        ReportBuildersExtended.buildProductIntelligence(context),
      ReportType.individualProfile =>
        ReportBuildersExtended.buildIndividualProfile(context),
      ReportType.household => ReportBuildersExtended.buildHousehold(context),
      ReportType.categoryAnalysis =>
        ReportBuildersExtended.buildCategoryAnalysis(context),
      ReportType.financialAudit => ReportBuildersExtended.buildFinancialAudit(
        context,
      ),
      ReportType.currencyFx => ReportBuildersExtended.buildCurrencyFx(context),
      ReportType.savingsCashFlow => ReportBuildersExtended.buildSavingsCashFlow(
        context,
      ),
      ReportType.customStatement => ReportBuildersExtended.buildCustomStatement(
        context,
      ),
    };

    // 5. Traceable metadata timestamps (distinct concepts!)
    DateTime? latestFxTs;
    for (final r in snapshot.exchangeRates) {
      if (latestFxTs == null || r.fetchedAt.isAfter(latestFxTs)) {
        latestFxTs = r.fetchedAt;
      }
    }
    DateTime? latestValTs;
    for (final inv in scopedInvestments) {
      for (final v in inv.valuations) {
        if (latestValTs == null || v.valuedAt.isAfter(latestValTs)) {
          latestValTs = v.valuedAt;
        }
      }
    }

    final scopeParts = <String>[
      if (filter.personId != null)
        'Person: ${personById[filter.personId] ?? filter.personId}',
      if (filter.householdId != null)
        'Household: ${householdById[filter.householdId] ?? filter.householdId}',
      if (scopePartsEmpty(filter)) 'All Records',
    ];
    final filterParts = <String>[
      if (filter.accountId != null)
        'Account: ${accById[filter.accountId]?.name ?? filter.accountId}',
      if (filter.categoryId != null)
        'Category: ${catById[filter.categoryId] ?? filter.categoryId}',
      if (filter.transactionTypeFilter != null)
        'Type: ${filter.transactionTypeFilter}',
      if (filter.productKeyword != null && filter.productKeyword!.isNotEmpty)
        'Product: "${filter.productKeyword}"',
      if (filter.includeReversed) 'Incl. Reversed',
    ];

    final reportId = ReportIdGenerator.format(ts, reportSequence);
    final metadata = ReportMetadata(
      reportId: reportId,
      reportType: request.type,
      reportTitle: def.type.title,
      appVersion: appVersion,
      engineVersion: ReportDesignTokens.engineVersion,
      generatedAt: ts,
      timezoneLabel: request.timezoneLabel,
      periodLabel: def.supportsPeriod ? request.period.label : 'Full Snapshot',
      reportingCurrency: reporting,
      countryName: request.countryName,
      dataAsOf: def.supportsPeriod ? request.period.end : ts,
      valuationTimestamp: latestValTs,
      exchangeRateTimestamp: latestFxTs,
      scopeSummary: scopeParts.join(', '),
      appliedFiltersSummary: filterParts.isEmpty
          ? 'None'
          : filterParts.join(' • '),
      quotation: def.quotation,
    );

    final status = errors.isNotEmpty
        ? ReportGenerationStatus.invalid
        : (warnings.isNotEmpty
              ? ReportGenerationStatus.warning
              : (periodTx.isEmpty &&
                        scopedAccounts.isEmpty &&
                        scopedLoans.isEmpty &&
                        scopedInvestments.isEmpty
                    ? ReportGenerationStatus.empty
                    : ReportGenerationStatus.ready));

    return ReportDataset(
      definition: def,
      metadata: metadata,
      orientation: request.orientation ?? def.defaultOrientation,
      status: status,
      validation: ReportValidationResult(errors: errors, warnings: warnings),
      headlineMetrics: out.headlines,
      sections: out.sections,
      verificationNotes: out.verificationNotes,
      csvTitle: def.type.title,
      csvHeaders: out.csvHeaders,
      csvRows: out.csvRows,
    );
  }

  static bool scopePartsEmpty(ReportFilter f) =>
      f.personId == null && f.householdId == null;
}
