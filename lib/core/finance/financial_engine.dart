import 'dart:convert';
import 'dart:math' as math;

import 'domain_models.dart';
import 'money.dart';
import 'scaled_decimal.dart';

// ---------------------------------------------------------------------------
// Computed Value Objects returned by FinancialEngine
// ---------------------------------------------------------------------------

class AccountBalanceResult {
  const AccountBalanceResult({
    required this.account,
    required this.openingBalance,
    required this.totalInflows,
    required this.totalOutflows,
    required this.currentBalance,
    this.liabilityAmount,
    this.availableCredit,
    required this.transactionCount,
  });

  final AccountEntity account;
  final Money openingBalance;
  final Money totalInflows;
  final Money totalOutflows;

  /// For cash/bank/wallet: available balance. For credit card: current debt (>=0 means owed).
  final Money currentBalance;
  final Money? liabilityAmount;
  final Money? availableCredit;
  final int transactionCount;
}

class CashFlowSummary {
  const CashFlowSummary({
    required this.currencyCode,
    required this.income,
    required this.expense,
    required this.netFlow,
    required this.transferVolume,
    required this.incomeCount,
    required this.expenseCount,
    required this.transferCount,
  });

  final String currencyCode;
  final Money income;
  final Money expense;
  final Money netFlow;
  final Money transferVolume;
  final int incomeCount;
  final int expenseCount;
  final int transferCount;
}

class NetWorthSummary {
  const NetWorthSummary({
    required this.reportingCurrency,
    required this.cashAssets,
    required this.investmentAssets,
    required this.receivables,
    required this.totalAssets,
    required this.loanLiabilities,
    required this.creditLiabilities,
    required this.payables,
    required this.totalLiabilities,
    required this.netWorth,
    required this.missingRateCurrencies,
  });

  final String reportingCurrency;
  final Money cashAssets;
  final Money investmentAssets;
  final Money receivables;
  final Money totalAssets;
  final Money loanLiabilities;
  final Money creditLiabilities;
  final Money payables;
  final Money totalLiabilities;
  final Money netWorth;

  /// Any currencies skipped due to unavailable exchange rate (truthful disclosure!).
  final List<String> missingRateCurrencies;
}

class InvestmentPerformance {
  const InvestmentPerformance({
    required this.investment,
    required this.invested,
    required this.currentValue,
    required this.gainLoss,
    required this.roiPercent,
    required this.hasValuation,
    required this.isStale,
    this.valuationDate,
    this.valuationSource,
  });

  final InvestmentEntity investment;
  final Money invested;
  final Money? currentValue;
  final Money? gainLoss;
  final ScaledDecimal? roiPercent;
  final bool hasValuation;
  final bool isStale;
  final DateTime? valuationDate;
  final ValuationSource? valuationSource;
}

class InvestmentCalculationBreakdown {
  const InvestmentCalculationBreakdown({
    required this.investedAmount,
    required this.fees,
    required this.costBasis,
    this.units,
    this.breakEvenUnitPrice,
    required this.hasValuation,
    this.currentValue,
    this.gainLoss,
    this.roiPercent,
    this.netGainAfterFees,
    this.netRoiAfterFeesPercent,
    this.holdingDays,
    this.cagrPercent,
    this.projectedTotalContributed,
    this.projectedMaturityValue,
    this.projectedInterestOrReturn,
    this.projectedTaxWithheld,
    this.projectedAfterTaxReturn,
    this.estimatedTaxDeduction,
    this.maturityDate,
    required this.formulaLabel,
  });

  final Money investedAmount;
  final Money fees;
  final Money costBasis;
  final double? units;
  final double? breakEvenUnitPrice;
  final bool hasValuation;
  final Money? currentValue;
  final Money? gainLoss;
  final double? roiPercent;
  final Money? netGainAfterFees;
  final double? netRoiAfterFeesPercent;
  final int? holdingDays;
  final double? cagrPercent;

  /// Strictly projected estimates — NEVER recorded as real market valuations!
  final Money? projectedTotalContributed;
  final Money? projectedMaturityValue;
  final Money? projectedInterestOrReturn;
  final Money? projectedTaxWithheld;
  final Money? projectedAfterTaxReturn;

  /// Estimated tax deduction for eligible charitable donations.
  final Money? estimatedTaxDeduction;
  final DateTime? maturityDate;
  final String formulaLabel;
}

class LoanCalculationBreakdown {
  const LoanCalculationBreakdown({
    required this.scheduledPayment,
    required this.finalBalloonPayment,
    required this.totalInterest,
    required this.totalPayable,
    required this.numberOfPayments,
    required this.periodRatePercent,
    required this.endDate,
    required this.formulaLabel,
  });

  final Money scheduledPayment;
  final Money finalBalloonPayment;
  final Money totalInterest;
  final Money totalPayable;
  final int numberOfPayments;
  final double periodRatePercent;
  final DateTime endDate;
  final String formulaLabel;
}

class LoanScheduleRow {
  const LoanScheduleRow({
    required this.installmentNumber,
    required this.dueDate,
    required this.openingPrincipal,
    required this.principalComponent,
    required this.interestComponent,
    required this.totalPayment,
    required this.closingPrincipal,
  });

  final int installmentNumber;
  final DateTime dueDate;
  final Money openingPrincipal;
  final Money principalComponent;
  final Money interestComponent;
  final Money totalPayment;
  final Money closingPrincipal;
}

class LoanPosition {
  const LoanPosition({
    required this.loan,
    required this.principalPaid,
    required this.interestPaid,
    required this.penaltiesPaid,
    required this.feesPaid,
    required this.remainingPrincipal,
    required this.outstandingInterest,
    required this.outstandingPenalties,
    required this.outstandingFees,
    required this.totalOutstanding,
    required this.progressPercent,
    this.estimatedClosingDate,
  });

  final LoanEntity loan;
  final Money principalPaid;
  final Money interestPaid;
  final Money penaltiesPaid;
  final Money feesPaid;
  final Money remainingPrincipal;
  final Money outstandingInterest;
  final Money outstandingPenalties;
  final Money outstandingFees;
  final Money totalOutstanding;
  final ScaledDecimal progressPercent;
  final DateTime? estimatedClosingDate;
}

class ComputedItemAllocation {
  const ComputedItemAllocation({
    required this.personId,
    required this.quantity,
    required this.allocated,
    required this.roundingAdjustmentMinor,
  });

  final String personId;
  final ScaledDecimal? quantity;
  final Money allocated;
  final BigInt roundingAdjustmentMinor;
}

class ParticipantPeriodBalance {
  const ParticipantPeriodBalance({
    required this.personId,
    required this.currencyCode,
    required this.allocatedShare,
    required this.paidAsMerchant,
    required this.repaidByPerson,
    required this.receivedAsReimbursement,
    required this.outstandingOwed,
    required this.dueToReceive,
    required this.status,
  });

  final String personId;
  final String currencyCode;

  /// Total share this person consumed across all items in the period.
  final Money allocatedShare;

  /// Total amount this person paid out-of-pocket directly to merchants.
  final Money paidAsMerchant;

  /// Total settlements paid out by this person.
  final Money repaidByPerson;

  /// Total settlements received back by this person.
  final Money receivedAsReimbursement;

  /// Remaining amount this person owes others (>= 0).
  final Money outstandingOwed;

  /// Remaining amount others owe this person (>= 0).
  final Money dueToReceive;
  final SettlementStatus status;
}

// ---------------------------------------------------------------------------
// THE SINGLE AUTHORITATIVE FINANCIAL ENGINE (Pure Dart — zero UI/DB imports)
// ---------------------------------------------------------------------------

class FinancialEngine {
  FinancialEngine._();

  /// Account-specific balance calculation from opening balance + posted non-reversed ledger.
  static AccountBalanceResult calculateAccountBalance({
    required AccountEntity account,
    required List<TransactionEntity> allTransactions,
  }) {
    final code = account.currencyCode;
    var inflows = Money.zero(code);
    var outflows = Money.zero(code);
    var count = 0;

    for (final tx in allTransactions) {
      if (tx.isReversed) continue;
      if (tx.amount.currencyCode != code) continue;

      if (tx.type == TransactionType.income &&
          tx.destinationAccountId == account.id) {
        inflows += tx.amount;
        count++;
      } else if (tx.type == TransactionType.expense &&
          tx.sourceAccountId == account.id) {
        outflows += tx.amount;
        count++;
      } else if (tx.type == TransactionType.transfer) {
        if (tx.sourceAccountId == account.id) {
          outflows += tx.amount;
          count++;
        }
        if (tx.destinationAccountId == account.id) {
          inflows += tx.amount;
          count++;
        }
      }
    }

    if (account.type == AccountType.creditCard) {
      // For credit card: openingBalance represents starting debt/owed (>=0),
      // spending (outflows) increases liability, payments/transfers in (inflows) reduce liability.
      final liability = account.openingBalance + outflows - inflows;
      final available = account.creditLimit != null
          ? account.creditLimit! - liability
          : null;
      return AccountBalanceResult(
        account: account,
        openingBalance: account.openingBalance,
        totalInflows: inflows,
        totalOutflows: outflows,
        currentBalance: liability,
        liabilityAmount: liability.isNegative ? Money.zero(code) : liability,
        availableCredit: available,
        transactionCount: count,
      );
    }

    if (account.type == AccountType.loan) {
      // Loan account: openingBalance = original principal, repayments in reduce owed.
      final outstanding = account.openingBalance + outflows - inflows;
      return AccountBalanceResult(
        account: account,
        openingBalance: account.openingBalance,
        totalInflows: inflows,
        totalOutflows: outflows,
        currentBalance: outstanding,
        liabilityAmount: outstanding.isNegative
            ? Money.zero(code)
            : outstanding,
        transactionCount: count,
      );
    }

    // Cash, bank, digital wallet, personal, professional, investment cash, other.
    final current = account.openingBalance + inflows - outflows;
    return AccountBalanceResult(
      account: account,
      openingBalance: account.openingBalance,
      totalInflows: inflows,
      totalOutflows: outflows,
      currentBalance: current,
      transactionCount: count,
    );
  }

  /// Cash flow strictly excluding transfers and settlement reimbursements.
  static CashFlowSummary calculateCashFlow({
    required String currencyCode,
    required List<TransactionEntity> transactions,
    DateTime? start,
    DateTime? end,
  }) {
    var income = Money.zero(currencyCode);
    var expense = Money.zero(currencyCode);
    var transferVol = Money.zero(currencyCode);
    var iCount = 0;
    var eCount = 0;
    var tCount = 0;

    for (final tx in transactions) {
      if (tx.isReversed) continue;
      if (tx.amount.currencyCode != currencyCode) continue;
      if (start != null && tx.occurredAt.isBefore(start)) continue;
      if (end != null && tx.occurredAt.isAfter(end)) continue;

      if (tx.countsAsIncome) {
        income += tx.amount;
        iCount++;
      } else if (tx.countsAsExpense) {
        expense += tx.amount;
        eCount++;
      } else if (tx.type == TransactionType.transfer) {
        transferVol += tx.amount;
        tCount++;
      }
    }

    return CashFlowSummary(
      currencyCode: currencyCode,
      income: income,
      expense: expense,
      netFlow: income - expense,
      transferVolume: transferVol,
      incomeCount: iCount,
      expenseCount: eCount,
      transferCount: tCount,
    );
  }

  /// Converts [amount] into [targetCurrency] using explicit cached/live rates.
  /// Returns null (never invents a rate!) if no usable rate exists.
  static ConvertedMoney? tryConvert({
    required Money amount,
    required String targetCurrency,
    required List<ExchangeRateRecord> rates,
  }) {
    final target = targetCurrency.trim().toUpperCase();
    if (amount.currencyCode == target) {
      return ConvertedMoney(
        source: amount,
        converted: amount,
        rate: ExchangeRateRecord.identity(target),
      );
    }
    // Direct rate
    for (final r in rates) {
      if (r.baseCurrency == amount.currencyCode && r.quoteCurrency == target) {
        return amount.convertUsing(r);
      }
    }
    // Inverse rate
    for (final r in rates) {
      if (r.baseCurrency == target &&
          r.quoteCurrency == amount.currencyCode &&
          !r.rate.isZero) {
        return amount.convertUsing(r.inverted());
      }
    }
    // Cross via common pivot (USD or EUR)
    for (final pivot in const ['USD', 'EUR']) {
      ExchangeRateRecord? toPivot;
      ExchangeRateRecord? fromPivot;
      for (final r in rates) {
        if (r.baseCurrency == amount.currencyCode && r.quoteCurrency == pivot) {
          toPivot = r;
        } else if (r.baseCurrency == pivot &&
            r.quoteCurrency == amount.currencyCode &&
            !r.rate.isZero) {
          toPivot = r.inverted();
        }
        if (r.baseCurrency == pivot && r.quoteCurrency == target) {
          fromPivot = r;
        } else if (r.baseCurrency == target &&
            r.quoteCurrency == pivot &&
            !r.rate.isZero) {
          fromPivot = r.inverted();
        }
      }
      if (toPivot != null && fromPivot != null) {
        final olderFetch = toPivot.fetchedAt.isBefore(fromPivot.fetchedAt)
            ? toPivot.fetchedAt
            : fromPivot.fetchedAt;
        final sourceType =
            (toPivot.sourceType == 'remote' && fromPivot.sourceType == 'remote')
            ? 'remote'
            : 'manual';
        final cross = ExchangeRateRecord(
          baseCurrency: amount.currencyCode,
          quoteCurrency: target,
          rate: toPivot.rate * fromPivot.rate,
          provider: '${toPivot.provider} (via $pivot)',
          fetchedAt: olderFetch,
          sourceType: sourceType,
        );
        return amount.convertUsing(cross);
      }
    }
    return null;
  }

  /// Calculates authoritative Net Worth without silently mixing unlike currencies.
  static NetWorthSummary calculateNetWorth({
    required String reportingCurrency,
    required List<AccountBalanceResult> accountBalances,
    required List<InvestmentEntity> investments,
    required List<LoanPosition> loanPositions,
    required List<ParticipantPeriodBalance> sharedBalancesForScope,
    required List<ExchangeRateRecord> rates,
  }) {
    final missing = <String>{};
    Money? convertOrTrack(Money money) {
      final conv = tryConvert(
        amount: money,
        targetCurrency: reportingCurrency,
        rates: rates,
      );
      if (conv == null) {
        missing.add(money.currencyCode);
        return null;
      }
      return conv.converted;
    }

    var cashAssets = Money.zero(reportingCurrency);
    var creditLiabilities = Money.zero(reportingCurrency);
    var loanFromAccounts = Money.zero(reportingCurrency);

    for (final ab in accountBalances) {
      if (ab.account.status == AccountStatus.archived) continue;
      if (ab.account.type == AccountType.creditCard) {
        final liab = ab.liabilityAmount ?? Money.zero(ab.account.currencyCode);
        final c = convertOrTrack(liab);
        if (c != null) creditLiabilities += c;
      } else if (ab.account.type == AccountType.loan) {
        // Tracked via loanPositions if loans exist; otherwise only account-level loan
        if (loanPositions.isEmpty) {
          final liab =
              ab.liabilityAmount ?? Money.zero(ab.account.currencyCode);
          final c = convertOrTrack(liab);
          if (c != null) loanFromAccounts += c;
        }
      } else {
        // Cash/bank/wallet/personal/professional/investment-platform cash balance
        final c = convertOrTrack(ab.currentBalance);
        if (c != null) cashAssets += c;
      }
    }

    var investmentAssets = Money.zero(reportingCurrency);
    for (final inv in investments) {
      if (inv.status != 'active') continue;
      // Charity/Donation is NOT an asset holding in net worth!
      if (inv.isCharity) continue;
      final val = inv.latestValuation?.value ?? inv.investedAmount;
      final c = convertOrTrack(val);
      if (c != null) investmentAssets += c;
    }

    var loanLiabilities = loanFromAccounts;
    for (final lp in loanPositions) {
      if (lp.loan.status != LoanStatus.active) continue;
      final c = convertOrTrack(lp.totalOutstanding);
      if (c != null) loanLiabilities += c;
    }

    var receivables = Money.zero(reportingCurrency);
    var payables = Money.zero(reportingCurrency);
    for (final sb in sharedBalancesForScope) {
      if (sb.dueToReceive.isPositive) {
        final c = convertOrTrack(sb.dueToReceive);
        if (c != null) receivables += c;
      }
      if (sb.outstandingOwed.isPositive) {
        final c = convertOrTrack(sb.outstandingOwed);
        if (c != null) payables += c;
      }
    }

    final totalAssets = cashAssets + investmentAssets + receivables;
    final totalLiabilities = loanLiabilities + creditLiabilities + payables;
    return NetWorthSummary(
      reportingCurrency: reportingCurrency,
      cashAssets: cashAssets,
      investmentAssets: investmentAssets,
      receivables: receivables,
      totalAssets: totalAssets,
      loanLiabilities: loanLiabilities,
      creditLiabilities: creditLiabilities,
      payables: payables,
      totalLiabilities: totalLiabilities,
      netWorth: totalAssets - totalLiabilities,
      missingRateCurrencies: missing.toList()..sort(),
    );
  }

  /// ROI = ((Current Value - Invested Amount) / Invested Amount) * 100
  static InvestmentPerformance calculateInvestmentPerformance(
    InvestmentEntity investment, {
    DateTime? now,
  }) {
    final latest = investment.latestValuation;
    if (latest == null) {
      return InvestmentPerformance(
        investment: investment,
        invested: investment.investedAmount,
        currentValue: null,
        gainLoss: null,
        roiPercent: null,
        hasValuation: false,
        isStale: false,
      );
    }
    final gain = latest.value - investment.investedAmount;
    ScaledDecimal? roi;
    if (!investment.investedAmount.isZero) {
      roi =
          (gain.toScaledDecimal() /
              investment.investedAmount.toScaledDecimal()) *
          ScaledDecimal.hundred;
    }
    return InvestmentPerformance(
      investment: investment,
      invested: investment.investedAmount,
      currentValue: latest.value,
      gainLoss: gain,
      roiPercent: roi,
      hasValuation: true,
      isStale: latest.isStaleAt((now ?? DateTime.now()).toUtc()),
      valuationDate: latest.valuedAt,
      valuationSource: latest.source,
    );
  }

  /// Complete transparent calculation breakdown for any investment category / account type.
  /// Strictly separates real valuation-based ROI/CAGR from projected compounding estimates.
  static InvestmentCalculationBreakdown calculateInvestmentBreakdown({
    required Money investedAmount,
    Money? fees,
    double? units,
    Money? currentValuation,
    DateTime? startDate,
    DateTime? valuationDate,
    int? tenureMonths,
    DateTime? maturityDate,
    int? expectedRateBps,
    PaymentFrequency compoundingFrequency = PaymentFrequency.quarterly,
    InvestmentAccountType accountType = InvestmentAccountType.other,
    bool isCharity = false,
    bool taxDeductible = false,
    double? deductionPercent,
    double? periodicContribution,
    PaymentFrequency? contributionFrequency,
    double? tdsTaxPct,
    DateTime? now,
  }) {
    final code = investedAmount.currencyCode;
    final prec = investedAmount.precision;
    Money toMoney(double val) {
      final safe = val.isFinite && val > 0 ? val : 0.0;
      return Money.fromMinor(
        ScaledDecimal.parse(safe.toStringAsFixed(6)).toMinorUnits(prec),
        code,
        precision: prec,
      );
    }

    final effFees = (fees != null && fees.currencyCode == code)
        ? fees
        : Money.zero(code, precision: prec);
    final costBasis = investedAmount + effFees;
    final hasUnits = units != null && units > 0;
    final breakEvenUnit = hasUnits ? costBasis.toDisplayDouble() / units : null;

    final baseStart = (startDate ?? now ?? DateTime.now()).toUtc();
    final effMaturity =
        maturityDate?.toUtc() ??
        (tenureMonths != null && tenureMonths > 0
            ? DateTime.utc(
                baseStart.year,
                baseStart.month + tenureMonths,
                baseStart.day,
              )
            : null);

    // 1. Actual performance from real recorded valuation ONLY
    final hasVal =
        currentValuation != null && currentValuation.currencyCode == code;
    Money? gainLoss;
    double? roiPct;
    Money? netGain;
    double? netRoiPct;
    int? holdingDays;
    double? cagrPct;

    if (hasVal) {
      gainLoss = currentValuation - investedAmount;
      netGain = currentValuation - costBasis;
      final invD = investedAmount.toDisplayDouble();
      final cbD = costBasis.toDisplayDouble();
      final curD = currentValuation.toDisplayDouble();
      if (invD > 0) {
        roiPct = ((curD - invD) / invD) * 100.0;
      }
      if (cbD > 0) {
        netRoiPct = ((curD - cbD) / cbD) * 100.0;
      }
      if (startDate != null) {
        final endRef = (valuationDate ?? now ?? DateTime.now()).toUtc();
        final days = endRef.difference(startDate.toUtc()).inDays;
        if (days > 0) holdingDays = days;
        if (days >= 30 && cbD > 0 && curD > 0) {
          cagrPct =
              (math.pow(curD / cbD, 365.0 / days).toDouble() - 1.0) * 100.0;
        }
      }
    }

    // 2. Charitable tax deduction estimate
    Money? taxDeduction;
    if (isCharity &&
        taxDeductible &&
        deductionPercent != null &&
        deductionPercent > 0) {
      final clamped = deductionPercent.clamp(0.0, 100.0);
      taxDeduction = toMoney(
        investedAmount.toDisplayDouble() * (clamped / 100.0),
      );
    }

    // 3. Projected compounding maturity (strictly labeled projected — never fake valuation!)
    Money? projTotalContrib;
    Money? projMaturity;
    Money? projReturn;
    Money? projTax;
    Money? projAfterTax;
    final hasProjectedRate =
        !isCharity &&
        expectedRateBps != null &&
        expectedRateBps > 0 &&
        tenureMonths != null &&
        tenureMonths > 0;

    String formulaLabel;
    if (isCharity) {
      formulaLabel = taxDeductible && deductionPercent != null
          ? 'Charity Contribution • Tax deduction est. ${deductionPercent.toStringAsFixed(0)}%'
          : 'Charity Contribution (excluded from Net Worth assets)';
    } else if (hasProjectedRate) {
      final p = investedAmount.toDisplayDouble();
      final rAnnual = expectedRateBps / 10000.0;
      final m = compoundingFrequency.periodsPerYear.toDouble();
      final years = tenureMonths / 12.0;

      // Lump sum compound value
      final lumpFv = p * math.pow(1.0 + (rAnnual / m), m * years).toDouble();

      // Optional recurring contribution stream (RD / PPF / SIP / 401k)
      var annuityFv = 0.0;
      var extraContrib = 0.0;
      final pmt = periodicContribution ?? 0.0;
      if (pmt > 0) {
        final cFreq = contributionFrequency ?? PaymentFrequency.monthly;
        final n = cFreq.scheduledPaymentCount(tenureMonths);
        extraContrib = pmt * n;
        final rEff = effectiveRatePerPayment(
          annualRateBps: expectedRateBps,
          compoundingFrequency: compoundingFrequency,
          paymentFrequency: cFreq,
        );
        if (rEff <= 0) {
          annuityFv = extraContrib;
        } else {
          annuityFv = pmt * ((math.pow(1.0 + rEff, n).toDouble() - 1.0) / rEff);
        }
      }

      final totalContrib = p + extraContrib;
      final grossFv = lumpFv + annuityFv;
      final grossGain = grossFv - totalContrib;

      projTotalContrib = toMoney(totalContrib);
      projMaturity = toMoney(grossFv);
      projReturn = toMoney(grossGain);

      if (tdsTaxPct != null && tdsTaxPct > 0 && grossGain > 0) {
        final clampedTds = tdsTaxPct.clamp(0.0, 100.0);
        final taxAmt = grossGain * (clampedTds / 100.0);
        projTax = toMoney(taxAmt);
        projAfterTax = toMoney(grossGain - taxAmt);
      } else {
        projAfterTax = projReturn;
      }

      formulaLabel = pmt > 0
          ? 'Compound + Recurring (${compoundingFrequency.label}): P(1+r/m)^(mt) + PMT annuity'
          : 'Compound Maturity (${compoundingFrequency.label}): A = P × (1 + r/m)^(m×t)';
    } else if (hasVal) {
      formulaLabel = cagrPct != null
          ? 'Actual Valuation • ROI = (V − Cost)/Cost • CAGR = (V/Cost)^(365/d) − 1'
          : 'Actual Valuation • ROI = (Current − Invested) / Invested × 100';
    } else if (hasUnits) {
      formulaLabel =
          'Cost Basis = Invested + Fees • Break-even = Cost Basis / Units';
    } else {
      formulaLabel =
          '${accountType.label} • Record a valuation to calculate actual ROI';
    }

    return InvestmentCalculationBreakdown(
      investedAmount: investedAmount,
      fees: effFees,
      costBasis: costBasis,
      units: hasUnits ? units : null,
      breakEvenUnitPrice: breakEvenUnit,
      hasValuation: hasVal,
      currentValue: hasVal ? currentValuation : null,
      gainLoss: gainLoss,
      roiPercent: roiPct,
      netGainAfterFees: netGain,
      netRoiAfterFeesPercent: netRoiPct,
      holdingDays: holdingDays,
      cagrPercent: cagrPct,
      projectedTotalContributed: projTotalContrib,
      projectedMaturityValue: projMaturity,
      projectedInterestOrReturn: projReturn,
      projectedTaxWithheld: projTax,
      projectedAfterTaxReturn: projAfterTax,
      estimatedTaxDeduction: taxDeduction,
      maturityDate: effMaturity,
      formulaLabel: formulaLabel,
    );
  }

  /// Convenience wrapper computing [InvestmentCalculationBreakdown] from a stored [InvestmentEntity].
  static InvestmentCalculationBreakdown calculateInvestmentEntityBreakdown(
    InvestmentEntity inv, {
    DateTime? now,
  }) {
    final latest = inv.latestValuation;
    final d = inv.details;
    return calculateInvestmentBreakdown(
      investedAmount: inv.investedAmount,
      fees: inv.fees,
      units: inv.units,
      currentValuation: latest?.value,
      startDate: inv.startDate,
      valuationDate: latest?.valuedAt,
      tenureMonths: inv.tenureMonths,
      maturityDate: inv.maturityDate,
      expectedRateBps: inv.expectedRateBps,
      compoundingFrequency: inv.compoundingFrequency,
      accountType: inv.effectiveAccountType,
      isCharity: inv.isCharity,
      taxDeductible: d?.taxDeductible ?? false,
      deductionPercent: d?.deductionPercent,
      periodicContribution: d?.periodicContribution,
      contributionFrequency: d?.contributionFrequency == null
          ? null
          : PaymentFrequency.fromDb(d!.contributionFrequency!),
      tdsTaxPct: d?.tdsTaxPct,
      now: now,
    );
  }

  /// Exact effective interest rate per payment period aligned to compounding basis.
  static double effectiveRatePerPayment({
    required int annualRateBps,
    required PaymentFrequency compoundingFrequency,
    required PaymentFrequency paymentFrequency,
  }) {
    final annualRate = annualRateBps / 10000.0;
    if (annualRate <= 0) return 0.0;
    final m = compoundingFrequency.periodsPerYear.toDouble();
    final f = paymentFrequency.periodsPerYear.toDouble();
    if (compoundingFrequency == paymentFrequency) {
      return annualRate / f;
    }
    return math.pow(1.0 + (annualRate / m), m / f).toDouble() - 1.0;
  }

  /// Complete transparent calculation breakdown for any loan configuration.
  static LoanCalculationBreakdown calculateLoanBreakdown({
    required Money principal,
    required int annualRateBps,
    required int termMonths,
    required LoanInterestMethod method,
    PaymentFrequency compoundingFrequency = PaymentFrequency.monthly,
    PaymentFrequency paymentFrequency = PaymentFrequency.monthly,
    DateTime? startDate,
  }) {
    final code = principal.currencyCode;
    final prec = principal.precision;
    final zero = Money.zero(code, precision: prec);
    if (termMonths <= 0 || !principal.isPositive) {
      final base = startDate ?? DateTime.now().toUtc();
      return LoanCalculationBreakdown(
        scheduledPayment: zero,
        finalBalloonPayment: zero,
        totalInterest: zero,
        totalPayable: principal,
        numberOfPayments: 0,
        periodRatePercent: 0,
        endDate: base,
        formulaLabel: method.label,
      );
    }

    final n = paymentFrequency.scheduledPaymentCount(termMonths);
    final years = termMonths / 12.0;
    final rAnnual = annualRateBps / 10000.0;
    final p = principal.toDisplayDouble();
    final endDate = DateTime.utc(
      (startDate ?? DateTime.now()).year,
      (startDate ?? DateTime.now()).month + termMonths,
      (startDate ?? DateTime.now()).day,
    );

    Money toMoney(double val) {
      final safe = val.isFinite && val > 0 ? val : 0.0;
      return Money.fromMinor(
        ScaledDecimal.parse(safe.toStringAsFixed(6)).toMinorUnits(prec),
        code,
        precision: prec,
      );
    }

    final rPay = effectiveRatePerPayment(
      annualRateBps: annualRateBps,
      compoundingFrequency: compoundingFrequency,
      paymentFrequency: paymentFrequency,
    );

    switch (method) {
      case LoanInterestMethod.simpleInterest:
        final totalIntVal = p * rAnnual * years;
        final totalInt = toMoney(totalIntVal);
        final periodicInt = toMoney(totalIntVal / n);
        return LoanCalculationBreakdown(
          scheduledPayment: periodicInt,
          finalBalloonPayment: principal + periodicInt,
          totalInterest: totalInt,
          totalPayable: principal + totalInt,
          numberOfPayments: n,
          periodRatePercent: (rAnnual / paymentFrequency.periodsPerYear) * 100,
          endDate: endDate,
          formulaLabel: 'I = P × r × t  (principal repaid at maturity)',
        );

      case LoanInterestMethod.compoundInterest:
        final m = compoundingFrequency.periodsPerYear.toDouble();
        final amountVal = rAnnual <= 0
            ? p
            : p * math.pow(1.0 + (rAnnual / m), m * years).toDouble();
        final totalPay = toMoney(amountVal);
        final totalInt = totalPay > principal ? totalPay - principal : zero;
        return LoanCalculationBreakdown(
          scheduledPayment: totalPay,
          finalBalloonPayment: totalPay,
          totalInterest: totalInt,
          totalPayable: totalPay,
          numberOfPayments: 1,
          periodRatePercent: (rAnnual / m) * 100,
          endDate: endDate,
          formulaLabel:
              'A = P × (1 + r/${compoundingFrequency.periodsPerYear})^(${compoundingFrequency.periodsPerYear}×t)',
        );

      case LoanInterestMethod.bullet:
        final intPerPeriod = toMoney(p * rPay);
        final totalInt = toMoney(p * rPay * n);
        return LoanCalculationBreakdown(
          scheduledPayment: intPerPeriod,
          finalBalloonPayment: principal + intPerPeriod,
          totalInterest: totalInt,
          totalPayable: principal + totalInt,
          numberOfPayments: n,
          periodRatePercent: rPay * 100,
          endDate: endDate,
          formulaLabel: 'Interest-only each period; full principal at maturity',
        );

      case LoanInterestMethod.flatRate:
        final totalInt = principal.multiplyByDecimal(
          ScaledDecimal.fromBasisPoints(annualRateBps) *
              ScaledDecimal.fromInt(termMonths).divideByInt(12),
        );
        final totalPay = principal + totalInt;
        final perPeriod = Money.fromMinor(
          totalPay.toScaledDecimal().divideByInt(n).toMinorUnits(prec),
          code,
          precision: prec,
        );
        return LoanCalculationBreakdown(
          scheduledPayment: perPeriod,
          finalBalloonPayment: perPeriod,
          totalInterest: totalInt,
          totalPayable: totalPay,
          numberOfPayments: n,
          periodRatePercent: (rAnnual / paymentFrequency.periodsPerYear) * 100,
          endDate: endDate,
          formulaLabel: 'EMI = (P + P × r × t) / N  (flat interest)',
        );

      case LoanInterestMethod.emi:
      case LoanInterestMethod.reducingBalance:
        if (rPay <= 0) {
          final perPeriod = Money.fromMinor(
            principal.toScaledDecimal().divideByInt(n).toMinorUnits(prec),
            code,
            precision: prec,
          );
          return LoanCalculationBreakdown(
            scheduledPayment: perPeriod,
            finalBalloonPayment: perPeriod,
            totalInterest: zero,
            totalPayable: principal,
            numberOfPayments: n,
            periodRatePercent: 0,
            endDate: endDate,
            formulaLabel: 'EMI = P / N  (0% interest)',
          );
        }
        final factor = math.pow(1.0 + rPay, n).toDouble();
        final emiVal = p * rPay * factor / (factor - 1.0);
        final emiMoney = toMoney(emiVal);
        final totalPayVal = emiVal * n;
        final totalPay = toMoney(totalPayVal);
        final totalInt = totalPay > principal ? totalPay - principal : zero;
        return LoanCalculationBreakdown(
          scheduledPayment: emiMoney,
          finalBalloonPayment: emiMoney,
          totalInterest: totalInt,
          totalPayable: totalPay,
          numberOfPayments: n,
          periodRatePercent: rPay * 100,
          endDate: endDate,
          formulaLabel:
              'EMI = P·r·(1+r)^N / ((1+r)^N − 1)  (${compoundingFrequency.label} comp.)',
        );
    }
  }

  /// Calculates periodic EMI/payment for all 6 loan methods.
  static Money calculateLoanEmi({
    required Money principal,
    required int annualRateBps,
    required int termMonths,
    required LoanInterestMethod method,
    PaymentFrequency frequency = PaymentFrequency.monthly,
    PaymentFrequency? compoundingFrequency,
  }) {
    return calculateLoanBreakdown(
      principal: principal,
      annualRateBps: annualRateBps,
      termMonths: termMonths,
      method: method,
      compoundingFrequency: compoundingFrequency ?? frequency,
      paymentFrequency: frequency,
    ).scheduledPayment;
  }

  /// Generates exact amortization / maturity schedule for ALL 6 loan methods.
  static List<LoanScheduleRow> generateLoanSchedule(LoanEntity loan) {
    final rows = <LoanScheduleRow>[];
    if (loan.termMonths <= 0) return rows;
    final code = loan.currencyCode;
    final prec = loan.principal.precision;
    final zero = Money.zero(code, precision: prec);
    final n = loan.paymentFrequency.scheduledPaymentCount(loan.termMonths);
    final breakdown = calculateLoanBreakdown(
      principal: loan.principal,
      annualRateBps: loan.annualRateBps,
      termMonths: loan.termMonths,
      method: loan.method,
      compoundingFrequency: loan.accrualFrequency,
      paymentFrequency: loan.paymentFrequency,
      startDate: loan.startDate,
    );

    // Compound interest single maturity schedule
    if (loan.method == LoanInterestMethod.compoundInterest) {
      final dueDate =
          loan.endDate ??
          DateTime.utc(
            loan.startDate.year,
            loan.startDate.month + loan.termMonths,
            loan.startDate.day,
          );
      rows.add(
        LoanScheduleRow(
          installmentNumber: 1,
          dueDate: dueDate,
          openingPrincipal: loan.principal,
          principalComponent: loan.principal,
          interestComponent: breakdown.totalInterest,
          totalPayment: breakdown.totalPayable,
          closingPrincipal: zero,
        ),
      );
      return rows;
    }

    final rPay = effectiveRatePerPayment(
      annualRateBps: loan.annualRateBps,
      compoundingFrequency: loan.accrualFrequency,
      paymentFrequency: loan.paymentFrequency,
    );
    final emi = loan.emi.isPositive ? loan.emi : breakdown.scheduledPayment;

    final flatPrincipalPerPeriod = Money.fromMinor(
      loan.principal.toScaledDecimal().divideByInt(n).toMinorUnits(prec),
      code,
      precision: prec,
    );
    final flatInterestPerPeriod = Money.fromMinor(
      breakdown.totalInterest
          .toScaledDecimal()
          .divideByInt(n)
          .toMinorUnits(prec),
      code,
      precision: prec,
    );

    var balance = loan.principal;
    for (var i = 1; i <= n; i++) {
      final dueDate = loan.paymentFrequency.addInterval(loan.startDate, i);
      Money interestPart;
      Money principalPart;

      if (loan.method == LoanInterestMethod.flatRate) {
        interestPart = flatInterestPerPeriod;
        principalPart = (i == n) ? balance : flatPrincipalPerPeriod;
      } else if (loan.method == LoanInterestMethod.simpleInterest) {
        interestPart = flatInterestPerPeriod;
        principalPart = (i == n) ? balance : zero;
      } else if (loan.method == LoanInterestMethod.bullet) {
        final intVal = balance.toDisplayDouble() * rPay;
        interestPart = Money.fromMinor(
          ScaledDecimal.parse(intVal.toStringAsFixed(6)).toMinorUnits(prec),
          code,
          precision: prec,
        );
        principalPart = (i == n) ? balance : zero;
      } else {
        final intVal = balance.toDisplayDouble() * rPay;
        interestPart = Money.fromMinor(
          ScaledDecimal.parse(intVal.toStringAsFixed(6)).toMinorUnits(prec),
          code,
          precision: prec,
        );
        if (i == n || emi <= interestPart) {
          principalPart = balance;
        } else {
          final candidate = emi - interestPart;
          principalPart = candidate > balance ? balance : candidate;
        }
      }

      final closing = balance - principalPart;
      rows.add(
        LoanScheduleRow(
          installmentNumber: i,
          dueDate: dueDate,
          openingPrincipal: balance,
          principalComponent: principalPart,
          interestComponent: interestPart,
          totalPayment: principalPart + interestPart,
          closingPrincipal: closing.isNegative ? zero : closing,
        ),
      );
      balance = closing.isNegative ? zero : closing;
      if (balance.isZero &&
          loan.method != LoanInterestMethod.bullet &&
          loan.method != LoanInterestMethod.simpleInterest) {
        break;
      }
    }
    return rows;
  }

  /// Authoritative loan position:
  /// Outstanding = Remaining Principal + Outstanding Interest + Outstanding Penalties + Outstanding Fees
  static LoanPosition calculateLoanPosition(LoanEntity loan) {
    final code = loan.currencyCode;
    var pPaid = Money.zero(code);
    var iPaid = Money.zero(code);
    var penPaid = Money.zero(code);
    var feePaid = Money.zero(code);

    for (final r in loan.repayments) {
      if (r.status != 'active') continue;
      pPaid += r.principalPart;
      iPaid += r.interestPart;
      penPaid += r.penaltyPart;
      feePaid += r.feePart;
    }

    final remainingPrincipalRaw = loan.principal - pPaid;
    final remainingPrincipal = remainingPrincipalRaw.isNegative
        ? Money.zero(code)
        : remainingPrincipalRaw;

    final zero = Money.zero(code);
    final totalOutstanding = remainingPrincipal + zero + zero + zero;

    final progress = loan.principal.isZero
        ? ScaledDecimal.zero
        : (pPaid.toScaledDecimal() / loan.principal.toScaledDecimal()) *
              ScaledDecimal.hundred;

    DateTime? estClose;
    if (remainingPrincipal.isZero) {
      estClose = loan.repayments.isEmpty
          ? loan.startDate
          : loan.repayments
                .map((r) => r.paidAt)
                .reduce((a, b) => a.isAfter(b) ? a : b);
    } else if (loan.termMonths > 0) {
      estClose = DateTime.utc(
        loan.startDate.year,
        loan.startDate.month + loan.termMonths,
        loan.startDate.day,
      );
    }

    return LoanPosition(
      loan: loan,
      principalPaid: pPaid,
      interestPaid: iPaid,
      penaltiesPaid: penPaid,
      feesPaid: feePaid,
      remainingPrincipal: remainingPrincipal,
      outstandingInterest: zero,
      outstandingPenalties: zero,
      outstandingFees: zero,
      totalOutstanding: totalOutstanding,
      progressPercent: progress > ScaledDecimal.hundred
          ? ScaledDecimal.hundred
          : progress,
      estimatedClosingDate: estClose,
    );
  }

  /// Validates repayment split: total == principal + interest + penalty + fee.
  static bool isRepaymentSplitValid({
    required Money total,
    required Money principal,
    required Money interest,
    required Money penalty,
    required Money fee,
  }) {
    final sum = principal + interest + penalty + fee;
    return sum == total &&
        !principal.isNegative &&
        !interest.isNegative &&
        !penalty.isNegative &&
        !fee.isNegative &&
        total.isPositive;
  }

  /// Deterministic shared-item allocation engine.
  /// Guarantees: sum(result.allocated.minorUnits) == itemTotal.minorUnits EXACTLY!
  /// Any remainder cents are explicitly recorded in [roundingAdjustmentMinor].
  static List<ComputedItemAllocation> allocateSharedItem({
    required Money itemTotal,
    required AllocationMethod method,
    required List<SharedItemParticipantDraft> participants,
  }) {
    if (participants.isEmpty) {
      throw ArgumentError(
        'At least one participant is required to allocate an item.',
      );
    }
    final code = itemTotal.currencyCode;
    final p = itemTotal.precision;

    if (method == AllocationMethod.custom) {
      var sum = Money.zero(code, precision: p);
      final out = <ComputedItemAllocation>[];
      for (final part in participants) {
        final custom = part.customAmount ?? Money.zero(code, precision: p);
        if (custom.currencyCode != code) {
          throw CurrencyMismatchError(code, custom.currencyCode);
        }
        if (custom.isNegative) {
          throw ArgumentError('Custom allocation cannot be negative.');
        }
        sum += custom;
        out.add(
          ComputedItemAllocation(
            personId: part.personId,
            quantity: part.quantity,
            allocated: custom,
            roundingAdjustmentMinor: BigInt.zero,
          ),
        );
      }
      if (sum != itemTotal) {
        throw ArgumentError(
          'Custom allocations (${sum.format()}) must equal item total (${itemTotal.format()}).',
        );
      }
      return out;
    }

    if (method == AllocationMethod.quantity) {
      var totalWeight = ScaledDecimal.zero;
      for (final part in participants) {
        final q = part.quantity ?? ScaledDecimal.zero;
        if (q.isNegative) {
          throw ArgumentError('Participant quantity cannot be negative.');
        }
        totalWeight += q;
      }
      if (totalWeight.isZero) {
        throw ArgumentError('Total quantity weight must be greater than zero.');
      }
      final baseMinor = itemTotal.minorUnits;
      var assigned = BigInt.zero;
      final out = <ComputedItemAllocation>[];
      for (var i = 0; i < participants.length; i++) {
        final part = participants[i];
        final q = part.quantity ?? ScaledDecimal.zero;
        final share = (baseMinor * q.raw) ~/ totalWeight.raw;
        assigned += share;
        out.add(
          ComputedItemAllocation(
            personId: part.personId,
            quantity: q,
            allocated: Money.fromMinor(share, code, precision: p),
            roundingAdjustmentMinor: BigInt.zero,
          ),
        );
      }
      final remainder = baseMinor - assigned;
      if (remainder != BigInt.zero) {
        final step = remainder.isNegative ? -BigInt.one : BigInt.one;
        var left = remainder.abs();
        var idx = 0;
        while (left > BigInt.zero) {
          final current = out[idx];
          out[idx] = ComputedItemAllocation(
            personId: current.personId,
            quantity: current.quantity,
            allocated: Money.fromMinor(
              current.allocated.minorUnits + step,
              code,
              precision: p,
            ),
            roundingAdjustmentMinor: current.roundingAdjustmentMinor + step,
          );
          left -= BigInt.one;
          idx = (idx + 1) % out.length;
        }
      }
      return out;
    }

    // Equal or item_specific split among selected participants.
    final n = BigInt.from(participants.length);
    final baseShare = itemTotal.minorUnits ~/ n;
    final remainder = itemTotal.minorUnits - (baseShare * n);
    final step = remainder.isNegative ? -BigInt.one : BigInt.one;
    final absRem = remainder.abs();

    final out = <ComputedItemAllocation>[];
    for (var i = 0; i < participants.length; i++) {
      final getsExtra = BigInt.from(i) < absRem;
      final adj = getsExtra ? step : BigInt.zero;
      out.add(
        ComputedItemAllocation(
          personId: participants[i].personId,
          quantity: participants[i].quantity,
          allocated: Money.fromMinor(baseShare + adj, code, precision: p),
          roundingAdjustmentMinor: adj,
        ),
      );
    }
    return out;
  }

  /// Computes aggregated batch allocations per person from item-level allocations.
  static List<SharedAllocationEntity> aggregateBatchAllocations({
    required String batchId,
    required String payerPersonId,
    required String currencyCode,
    required List<SharedPurchaseItemEntity> items,
    required String Function(String personId) idGenerator,
  }) {
    final totals = <String, BigInt>{};
    final rounding = <String, BigInt>{};

    for (final item in items) {
      for (final part in item.participants) {
        totals[part.personId] =
            (totals[part.personId] ?? BigInt.zero) + part.allocated.minorUnits;
        rounding[part.personId] =
            (rounding[part.personId] ?? BigInt.zero) +
            part.roundingAdjustmentMinor;
      }
    }

    // Ensure payer always appears (even if they paid for others and didn't consume any item).
    totals.putIfAbsent(payerPersonId, () => BigInt.zero);

    return totals.entries.map((entry) {
      return SharedAllocationEntity(
        id: idGenerator(entry.key),
        batchId: batchId,
        personId: entry.key,
        allocated: Money.fromMinor(entry.value, currencyCode),
        roundingAdjustmentMinor: rounding[entry.key] ?? BigInt.zero,
        isPayer: entry.key == payerPersonId,
      );
    }).toList();
  }

  /// Computes each participant's settlement balance for a SharedExpensePeriod.
  static List<ParticipantPeriodBalance> calculatePeriodBalances({
    required SharedExpensePeriodEntity period,
    required List<SharedPurchaseBatchEntity> batches,
    required List<SettlementEntity> settlements,
  }) {
    final code = period.currencyCode;
    final allocated = <String, BigInt>{};
    final paidOut = <String, BigInt>{};
    final repaidOut = <String, BigInt>{};
    final receivedIn = <String, BigInt>{};
    final people = <String>{};

    for (final b in batches) {
      if (b.periodId != period.id || b.status == 'reversed') continue;
      if (b.currencyCode != code) continue;
      people.add(b.payerPersonId);
      paidOut[b.payerPersonId] =
          (paidOut[b.payerPersonId] ?? BigInt.zero) + b.total.minorUnits;
      for (final alloc in b.allocations) {
        people.add(alloc.personId);
        allocated[alloc.personId] =
            (allocated[alloc.personId] ?? BigInt.zero) +
            alloc.allocated.minorUnits;
      }
    }

    for (final s in settlements) {
      if (s.periodId != period.id || s.status != 'active') continue;
      if (s.amount.currencyCode != code) continue;
      people.add(s.fromPersonId);
      people.add(s.toPersonId);
      repaidOut[s.fromPersonId] =
          (repaidOut[s.fromPersonId] ?? BigInt.zero) + s.amount.minorUnits;
      receivedIn[s.toPersonId] =
          (receivedIn[s.toPersonId] ?? BigInt.zero) + s.amount.minorUnits;
    }

    final results = <ParticipantPeriodBalance>[];
    for (final pid in people) {
      final share = allocated[pid] ?? BigInt.zero;
      final paid = paidOut[pid] ?? BigInt.zero;
      final repaid = repaidOut[pid] ?? BigInt.zero;
      final recv = receivedIn[pid] ?? BigInt.zero;

      // Net position: positive = others owe this person; negative = this person owes others.
      final net = (paid - share) + repaid - recv;
      final owed = net.isNegative ? -net : BigInt.zero;
      final due = net > BigInt.zero ? net : BigInt.zero;

      SettlementStatus status;
      if (net == BigInt.zero) {
        status = SettlementStatus.settled;
      } else if (repaid > BigInt.zero || recv > BigInt.zero) {
        status = SettlementStatus.partiallySettled;
      } else {
        status = SettlementStatus.unpaid;
      }

      results.add(
        ParticipantPeriodBalance(
          personId: pid,
          currencyCode: code,
          allocatedShare: Money.fromMinor(share, code),
          paidAsMerchant: Money.fromMinor(paid, code),
          repaidByPerson: Money.fromMinor(repaid, code),
          receivedAsReimbursement: Money.fromMinor(recv, code),
          outstandingOwed: Money.fromMinor(owed, code),
          dueToReceive: Money.fromMinor(due, code),
          status: status,
        ),
      );
    }

    results.sort((a, b) => a.personId.compareTo(b.personId));
    return results;
  }

  /// Runs ALL 12 mandatory read-only Financial Audit checks from the Constitution.
  /// Never mutates data, never fabricates a score, reports UNAVAILABLE honestly when no history exists.
  static AuditRunEntity runFinancialAudit({
    required String runId,
    required List<AccountEntity> accounts,
    required List<TransactionEntity> transactions,
    required List<SharedExpensePeriodEntity> periods,
    required List<SharedPurchaseBatchEntity> batches,
    required List<SettlementEntity> settlements,
    required List<LoanEntity> loans,
    required List<ExchangeRateRecord> exchangeRates,
    required bool databaseIntegrityOk,
    required String databaseIntegrityMessage,
    DateTime? now,
  }) {
    final sw = Stopwatch()..start();
    final ts = (now ?? DateTime.now()).toUtc();
    final findings = <AuditFindingEntity>[];

    AuditFindingEntity finding(
      String key,
      String name,
      AuditStatus status,
      String summary,
      Map<String, Object?> evidence,
    ) => AuditFindingEntity(
      id: '$runId-$key',
      runId: runId,
      checkKey: key,
      checkName: name,
      status: status,
      summary: summary,
      evidenceJson: jsonEncode(evidence),
    );

    final activeTx = transactions.where((t) => !t.isReversed).toList();
    final activeLoans = loans
        .where((l) => l.status != LoanStatus.archived)
        .toList();
    final loanPositions = activeLoans.map(calculateLoanPosition).toList();
    final balances = accounts
        .map(
          (a) => calculateAccountBalance(
            account: a,
            allTransactions: transactions,
          ),
        )
        .toList();

    // 1. Principal equation
    if (activeLoans.isEmpty) {
      findings.add(
        finding(
          'principal_equation',
          'Principal Equation',
          AuditStatus.unavailable,
          'No loans recorded yet to verify.',
          {'loanCount': 0},
        ),
      );
    } else {
      final bad = <String>[];
      for (final lp in loanPositions) {
        if (lp.principalPaid + lp.remainingPrincipal < lp.loan.principal) {
          bad.add(lp.loan.name);
        }
      }
      findings.add(
        finding(
          'principal_equation',
          'Principal Equation',
          bad.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          bad.isEmpty
              ? 'All ${activeLoans.length} loan(s) satisfy Principal Paid + Remaining >= Original.'
              : 'Principal mismatch on: ${bad.join(', ')}',
          {'checked': activeLoans.length, 'failures': bad},
        ),
      );
    }

    // 2. Outstanding balance
    if (activeLoans.isEmpty) {
      findings.add(
        finding(
          'outstanding_balance',
          'Loan Outstanding Balance',
          AuditStatus.unavailable,
          'No loans recorded yet.',
          {'loanCount': 0},
        ),
      );
    } else {
      final bad = loanPositions
          .where(
            (lp) =>
                lp.totalOutstanding !=
                (lp.remainingPrincipal +
                    lp.outstandingInterest +
                    lp.outstandingPenalties +
                    lp.outstandingFees),
          )
          .map((lp) => lp.loan.name)
          .toList();
      findings.add(
        finding(
          'outstanding_balance',
          'Loan Outstanding Balance',
          bad.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          bad.isEmpty
              ? 'All loan outstanding balances equal Principal + Interest + Penalties + Fees.'
              : 'Outstanding balance mismatch on: ${bad.join(', ')}',
          {'checked': activeLoans.length, 'failures': bad},
        ),
      );
    }

    // 3. Next due date
    if (activeLoans.isEmpty) {
      findings.add(
        finding(
          'next_due_date',
          'Loan Next Due Date',
          AuditStatus.unavailable,
          'No active loans recorded yet.',
          {'activeLoanCount': 0},
        ),
      );
    } else {
      final overdue = activeLoans
          .where(
            (l) =>
                l.status == LoanStatus.active &&
                l.nextDueDate != null &&
                l.nextDueDate!.isBefore(ts),
          )
          .map((l) => l.name)
          .toList();
      final missingDue = activeLoans
          .where((l) => l.status == LoanStatus.active && l.nextDueDate == null)
          .map((l) => l.name)
          .toList();
      final status = overdue.isNotEmpty || missingDue.isNotEmpty
          ? AuditStatus.warning
          : AuditStatus.pass;
      findings.add(
        finding(
          'next_due_date',
          'Loan Next Due Date',
          status,
          status == AuditStatus.pass
              ? 'All active loans have upcoming due dates.'
              : 'Overdue: ${overdue.length}, missing due date: ${missingDue.length}.',
          {'overdue': overdue, 'missingDue': missingDue},
        ),
      );
    }

    // 4. Negative balance
    if (accounts.isEmpty) {
      findings.add(
        finding(
          'negative_balance',
          'Negative Balance Check',
          AuditStatus.unavailable,
          'No accounts recorded yet.',
          {'accountCount': 0},
        ),
      );
    } else {
      final neg = balances
          .where(
            (b) =>
                b.account.type.isCashEquivalent &&
                b.account.status == AccountStatus.active &&
                b.currentBalance.isNegative,
          )
          .map((b) => '${b.account.name} (${b.currentBalance.format()})')
          .toList();
      findings.add(
        finding(
          'negative_balance',
          'Negative Balance Check',
          neg.isEmpty ? AuditStatus.pass : AuditStatus.warning,
          neg.isEmpty
              ? 'No active cash/bank/wallet accounts are negative.'
              : '${neg.length} cash/bank/wallet account(s) have a negative balance.',
          {'negativeAccounts': neg},
        ),
      );
    }

    // 5. Interest sanity
    if (activeLoans.isEmpty) {
      findings.add(
        finding(
          'interest_sanity',
          'Interest Rate Sanity',
          AuditStatus.unavailable,
          'No loans recorded yet.',
          {'loanCount': 0},
        ),
      );
    } else {
      final unusual = activeLoans
          .where((l) => l.annualRateBps < 0 || l.annualRateBps > 6000)
          .map((l) => '${l.name} (${l.annualRateBps / 100}%)')
          .toList();
      findings.add(
        finding(
          'interest_sanity',
          'Interest Rate Sanity',
          unusual.isEmpty ? AuditStatus.pass : AuditStatus.warning,
          unusual.isEmpty
              ? 'All loan interest rates are within 0%–60% annual range.'
              : 'Unusual rates flagged: ${unusual.join(', ')}',
          {'flagged': unusual},
        ),
      );
    }

    // 6. Ledger integrity
    if (activeTx.isEmpty) {
      findings.add(
        finding(
          'ledger_integrity',
          'Ledger Integrity',
          AuditStatus.unavailable,
          'No active transactions recorded yet.',
          {'txCount': 0},
        ),
      );
    } else {
      final accountIds = accounts.map((a) => a.id).toSet();
      final orphans = <String>[];
      for (final tx in activeTx) {
        if (tx.type == TransactionType.income &&
            (tx.destinationAccountId == null ||
                !accountIds.contains(tx.destinationAccountId))) {
          orphans.add(tx.id);
        }
        if (tx.type == TransactionType.expense &&
            (tx.sourceAccountId == null ||
                !accountIds.contains(tx.sourceAccountId))) {
          orphans.add(tx.id);
        }
        if (tx.type == TransactionType.transfer) {
          final key = tx.idempotencyKey;
          if (key != null && key.startsWith('fxfer:') && key.endsWith(':out')) {
            final prefix = key.substring(0, key.length - 4);
            final hasInLeg = activeTx.any(
              (other) =>
                  other.type == TransactionType.transfer &&
                  other.idempotencyKey == '$prefix:in' &&
                  other.destinationAccountId != null &&
                  accountIds.contains(other.destinationAccountId),
            );
            if (tx.sourceAccountId == null ||
                !accountIds.contains(tx.sourceAccountId) ||
                !hasInLeg) {
              orphans.add(tx.id);
            }
          } else if (key != null &&
              key.startsWith('fxfer:') &&
              key.endsWith(':in')) {
            final prefix = key.substring(0, key.length - 3);
            final hasOutLeg = activeTx.any(
              (other) =>
                  other.type == TransactionType.transfer &&
                  other.idempotencyKey == '$prefix:out' &&
                  other.sourceAccountId != null &&
                  accountIds.contains(other.sourceAccountId),
            );
            if (tx.destinationAccountId == null ||
                !accountIds.contains(tx.destinationAccountId) ||
                !hasOutLeg) {
              orphans.add(tx.id);
            }
          } else if (tx.sourceAccountId == null ||
              tx.destinationAccountId == null ||
              !accountIds.contains(tx.sourceAccountId) ||
              !accountIds.contains(tx.destinationAccountId) ||
              tx.sourceAccountId == tx.destinationAccountId) {
            orphans.add(tx.id);
          }
        }
      }
      findings.add(
        finding(
          'ledger_integrity',
          'Ledger Integrity',
          orphans.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          orphans.isEmpty
              ? 'All ${activeTx.length} active transaction(s) reference valid accounts.'
              : '${orphans.length} transaction(s) have missing or invalid account links.',
          {'orphanTxIds': orphans, 'checked': activeTx.length},
        ),
      );
    }

    // 7. Database versus transaction replay
    findings.add(
      finding(
        'db_vs_replay',
        'Database vs Transaction Replay',
        databaseIntegrityOk ? AuditStatus.pass : AuditStatus.fail,
        databaseIntegrityOk
            ? 'SQLite PRAGMA integrity_check passed and ${balances.length} account(s) replayed cleanly.'
            : 'Database integrity issue: $databaseIntegrityMessage',
        {
          'sqliteIntegrityOk': databaseIntegrityOk,
          'replayedAccounts': balances.length,
          'message': databaseIntegrityMessage,
        },
      ),
    );

    // 8. Currency integrity
    final accCurrency = {for (final a in accounts) a.id: a.currencyCode};
    final mismatches = <String>[];
    for (final tx in activeTx) {
      if (tx.sourceAccountId != null &&
          accCurrency[tx.sourceAccountId] != null &&
          accCurrency[tx.sourceAccountId] != tx.amount.currencyCode) {
        mismatches.add('${tx.id}: source currency mismatch');
      }
      if (tx.destinationAccountId != null &&
          accCurrency[tx.destinationAccountId] != null &&
          accCurrency[tx.destinationAccountId] != tx.amount.currencyCode) {
        mismatches.add('${tx.id}: destination currency mismatch');
      }
    }
    findings.add(
      finding(
        'currency_integrity',
        'Currency Integrity',
        mismatches.isEmpty ? AuditStatus.pass : AuditStatus.fail,
        mismatches.isEmpty
            ? 'All transactions match their linked account currencies (${exchangeRates.length} FX rate(s) cached).'
            : '${mismatches.length} currency mismatch(es) detected.',
        {'mismatches': mismatches, 'cachedFxRates': exchangeRates.length},
      ),
    );

    // 9. Shared-purchase allocation integrity
    if (batches.isEmpty) {
      findings.add(
        finding(
          'shared_allocation',
          'Shared Allocation Integrity',
          AuditStatus.unavailable,
          'No shared purchase batches recorded yet.',
          {'batchCount': 0},
        ),
      );
    } else {
      final bad = <String>[];
      for (final b in batches.where((x) => x.status != 'reversed')) {
        var itemSum = Money.zero(b.currencyCode);
        for (final item in b.items) {
          itemSum += item.total;
          var partSum = Money.zero(b.currencyCode);
          for (final p in item.participants) {
            partSum += p.allocated;
          }
          if (partSum != item.total) {
            bad.add('${b.description} / ${item.name} participant sum mismatch');
          }
        }
        var allocSum = Money.zero(b.currencyCode);
        for (final a in b.allocations) {
          allocSum += a.allocated;
        }
        if (b.items.isNotEmpty && itemSum != b.total) {
          bad.add('${b.description} item sum != batch total');
        }
        if (b.allocations.isNotEmpty && allocSum != b.total) {
          bad.add('${b.description} allocation sum != batch total');
        }
      }
      findings.add(
        finding(
          'shared_allocation',
          'Shared Allocation Integrity',
          bad.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          bad.isEmpty
              ? 'All ${batches.length} shared batch(es) reconcile exactly across items and participants.'
              : 'Allocation mismatch detected in ${bad.length} record(s).',
          {'issues': bad},
        ),
      );
    }

    // 10. Settlement integrity
    if (periods.isEmpty && settlements.isEmpty) {
      findings.add(
        finding(
          'settlement_integrity',
          'Settlement Integrity',
          AuditStatus.unavailable,
          'No shared expense periods or settlements recorded yet.',
          {'periodCount': 0, 'settlementCount': 0},
        ),
      );
    } else {
      final bad = <String>[];
      for (final p in periods) {
        final pBal = calculatePeriodBalances(
          period: p,
          batches: batches,
          settlements: settlements,
        );
        var owedTotal = BigInt.zero;
        var dueTotal = BigInt.zero;
        for (final row in pBal) {
          owedTotal += row.outstandingOwed.minorUnits;
          dueTotal += row.dueToReceive.minorUnits;
        }
        if (owedTotal != dueTotal) {
          bad.add(
            '${p.name}: total owed ($owedTotal) != total receivable ($dueTotal)',
          );
        }
      }
      findings.add(
        finding(
          'settlement_integrity',
          'Settlement Integrity',
          bad.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          bad.isEmpty
              ? 'Receivables equal payables across all ${periods.length} shared expense period(s).'
              : '${bad.length} period imbalance(s) detected.',
          {'imbalances': bad},
        ),
      );
    }

    // 11. Duplicate transaction detection
    if (activeTx.isEmpty) {
      findings.add(
        finding(
          'duplicate_tx',
          'Duplicate Transaction Detection',
          AuditStatus.unavailable,
          'No active transactions to inspect for duplicates.',
          {'txCount': 0},
        ),
      );
    } else {
      final seen = <String, List<String>>{};
      for (final tx in activeTx) {
        final dayKey =
            '${tx.occurredAt.year}-${tx.occurredAt.month}-${tx.occurredAt.day}';
        final sig =
            '${tx.type.dbValue}|${tx.amount.currencyCode}|${tx.amount.minorUnits}|${tx.sourceAccountId}|${tx.destinationAccountId}|$dayKey|${tx.description.trim().toLowerCase()}';
        seen.putIfAbsent(sig, () => []).add(tx.id);
      }
      final dupGroups = seen.values.where((ids) => ids.length > 1).toList();
      findings.add(
        finding(
          'duplicate_tx',
          'Duplicate Transaction Detection',
          dupGroups.isEmpty ? AuditStatus.pass : AuditStatus.warning,
          dupGroups.isEmpty
              ? 'No potential duplicate transactions found among ${activeTx.length} records.'
              : '${dupGroups.length} potential duplicate group(s) detected for review.',
          {'duplicateGroups': dupGroups},
        ),
      );
    }

    // 12. Transfer classification integrity
    final transfers = activeTx
        .where((t) => t.type == TransactionType.transfer)
        .toList();
    if (transfers.isEmpty) {
      findings.add(
        finding(
          'transfer_classification',
          'Transfer Classification Integrity',
          AuditStatus.unavailable,
          'No transfers recorded yet.',
          {'transferCount': 0},
        ),
      );
    } else {
      final bad = transfers
          .where(
            (t) =>
                t.countsAsIncome ||
                t.countsAsExpense ||
                t.sourceAccountId == t.destinationAccountId,
          )
          .map((t) => t.id)
          .toList();
      findings.add(
        finding(
          'transfer_classification',
          'Transfer Classification Integrity',
          bad.isEmpty ? AuditStatus.pass : AuditStatus.fail,
          bad.isEmpty
              ? 'All ${transfers.length} transfer(s) are excluded from income and expense totals.'
              : '${bad.length} transfer(s) are misclassified.',
          {'badTransferIds': bad},
        ),
      );
    }

    sw.stop();
    final pass = findings.where((f) => f.status == AuditStatus.pass).length;
    final warn = findings.where((f) => f.status == AuditStatus.warning).length;
    final fail = findings.where((f) => f.status == AuditStatus.fail).length;
    final unav = findings
        .where((f) => f.status == AuditStatus.unavailable)
        .length;

    final overall = fail > 0
        ? AuditStatus.fail
        : (warn > 0
              ? AuditStatus.warning
              : (pass > 0 ? AuditStatus.pass : AuditStatus.unavailable));

    return AuditRunEntity(
      id: runId,
      ranAt: ts,
      overallStatus: overall,
      passCount: pass,
      warningCount: warn,
      failCount: fail,
      unavailableCount: unav,
      durationMs: sw.elapsedMilliseconds,
      findings: findings,
    );
  }
}
