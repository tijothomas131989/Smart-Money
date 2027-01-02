import 'dart:math' as math;

import '../../finance/domain_models.dart';
import '../../finance/financial_engine.dart';
import '../../finance/intelligence_engine.dart';
import '../../finance/money.dart';
import '../domain/report_models.dart';
import 'report_builders_core.dart';
import 'report_insights_engine.dart';

/// Extended report builders (Reports 10–17): strictly reuse FinancialEngine & IntelligenceEngine.
class ReportBuildersExtended {
  ReportBuildersExtended._();

  // ---------------------------------------------------------------------------
  // REPORT 10: Product Purchase Intelligence
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildProductIntelligence(ReportContext c) {
    var groups = IntelligenceEngine.buildPurchaseIntelligence(
      transactions: c.periodTransactions,
      categoryNamesById: c.catById,
      currencyCode: c.reporting,
    );
    final kw = c.request.filter.productKeyword?.trim().toLowerCase() ?? '';
    if (kw.isNotEmpty) {
      groups = groups
          .where(
            (g) =>
                g.groupName.toLowerCase().contains(kw) ||
                g.entries.any((e) => e.rawName.toLowerCase().contains(kw)),
          )
          .toList();
    }

    final totalMinor = groups.fold<BigInt>(
      BigInt.zero,
      (s, g) => s + g.totalSpent.minorUnits,
    );
    final totalPurchases = groups.fold<int>(0, (s, g) => s + g.purchaseCount);
    final totalQty = groups.fold<double>(0, (s, g) => s + g.totalQuantity);
    final avgMinor = totalPurchases == 0
        ? BigInt.zero
        : totalMinor ~/ BigInt.from(totalPurchases);

    final detailedRows = <List<String>>[];
    for (final g in groups) {
      for (final e in g.entries) {
        detailedRows.add([
          c.fmtDate(e.occurredAt),
          g.groupName,
          e.rawName,
          e.categoryName,
          e.quantity.toStringAsFixed(e.quantity % 1 == 0 ? 0 : 2),
          e.amount.format(),
        ]);
      }
    }

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Total Product Spend (${c.reporting})',
          value: Money.fromMinor(totalMinor, c.reporting).format(),
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Product Families',
          value: '${groups.length}',
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Purchase Entries',
          value: '$totalPurchases',
          subtitle:
              'Qty: ${totalQty.toStringAsFixed(totalQty % 1 == 0 ? 0 : 1)}',
          tone: ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'Avg Purchase Price',
          value: totalPurchases == 0
              ? 'N/A'
              : Money.fromMinor(avgMinor, c.reporting).format(),
          isUnavailable: totalPurchases == 0,
          tone: ReportMetricTone.gold,
        ),
      ],
      sections: [
        ReportSection(
          key: 'pi_charts',
          title: 'Highest-Spend & Most Frequent Product Families',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.horizontalBar,
              title: 'Top Spend Families',
              primaryColorHex: 0xFF0284C7,
              points: [
                for (final g in groups.take(8))
                  ReportChartPoint(
                    label: g.groupName,
                    value: g.totalSpent.toDisplayDouble(),
                    displayValue: g.totalSpent.format(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.verticalBar,
              title: 'Purchase Frequency',
              primaryColorHex: 0xFF0F766E,
              points: [
                for (final g
                    in ([...groups]..sort(
                          (a, b) => b.purchaseCount.compareTo(a.purchaseCount),
                        ))
                        .take(8))
                  ReportChartPoint(
                    label: g.groupName,
                    value: g.purchaseCount.toDouble(),
                    displayValue: '${g.purchaseCount}x',
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              title: 'Compiled Cross-Category Product Groups',
              headers: const [
                'Family',
                'Categories Spanned',
                'Count',
                'Total Qty',
                'Avg Price',
                'Min - Max',
                'Total Spend',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              columnFlex: const [1.0, 1.3, 0.5, 0.65, 0.8, 1.0, 0.9],
              rows: [
                for (final g in groups.take(20))
                  [
                    g.groupName,
                    g.categoriesSpanned.join(', '),
                    '${g.purchaseCount}',
                    g.totalQuantity.toStringAsFixed(
                      g.totalQuantity % 1 == 0 ? 0 : 1,
                    ),
                    g.averagePrice.format(),
                    '${g.minPrice.format()} - ${g.maxPrice.format()}',
                    g.totalSpent.format(),
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'pi_register',
          title: 'Detailed Product Purchase Register (${detailedRows.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Compiled Group',
                'Item / Receipt Line',
                'Category',
                'Qty',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: detailedRows,
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Line items replace their parent receipt description when itemized so transactions and products are never double-counted.',
      ],
      csvHeaders: const ['Date', 'Group', 'Item', 'Category', 'Qty', 'Amount'],
      csvRows: detailedRows,
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 11: Individual Financial Profile
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildIndividualProfile(ReportContext c) {
    final pid = c.request.filter.personId;
    final personName = pid != null
        ? (c.personById[pid] ?? 'Selected Person')
        : 'All People';
    final cf = c.cashFlow;
    final nw = c.netWorth;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Profile',
          value: personName,
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Owned Accounts',
          value: '${c.accountBalances.length}',
          tone: ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'Income (${c.reporting})',
          value: cf.income.format(),
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Expenses (${c.reporting})',
          value: cf.expense.format(),
          tone: ReportMetricTone.negative,
        ),
        ReportMetric(
          label: 'Net Cash Flow',
          value: cf.netFlow.format(),
          tone: cf.netFlow.isNegative
              ? ReportMetricTone.negative
              : ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Net Worth (${c.reporting})',
          value: nw.netWorth.format(),
          tone: ReportMetricTone.gold,
        ),
      ],
      sections: [
        ReportSection(
          key: 'profile_accounts',
          title: 'Explicitly Owned Accounts',
          subtitle: 'Household memberships remain separate from personal account ownership.',
          tables: [
            ReportTableData(
              headers: const ['Account', 'Type', 'Currency', 'Current Balance'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final b in c.accountBalances)
                  [
                    b.account.name,
                    b.account.type.label,
                    b.account.currencyCode,
                    b.currentBalance.format(),
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'profile_wealth',
          title: 'Investments & Liabilities',
          tables: [
            ReportTableData(
              title: 'Personal Investments',
              headers: const ['Name', 'Group', 'Invested', 'Current', 'ROI'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final p in c.invPerformances)
                  [
                    p.investment.name,
                    p.investment.groupType.label,
                    p.invested.format(),
                    p.currentValue?.format() ?? 'N/A',
                    p.roiPercent == null
                        ? 'N/A'
                        : '${p.roiPercent!.toFixed(2)}%',
                  ],
              ],
            ),
            ReportTableData(
              title: 'Personal Loans',
              headers: const [
                'Loan',
                'Type',
                'Principal',
                'Outstanding',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.center,
              ],
              rows: [
                for (final lp in c.loanPositions)
                  [
                    lp.loan.name,
                    lp.loan.loanType.label,
                    lp.loan.principal.format(),
                    lp.totalOutstanding.format(),
                    lp.loan.status.label,
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'profile_tx',
          title:
              'Personal Transaction History (${c.periodTransactions.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Type',
                'Category',
                'Account',
                'Description',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: [
                for (final tx in c.periodTransactions)
                  [
                    c.fmtDate(tx.occurredAt),
                    tx.type.label,
                    c.catById[tx.categoryId] ?? 'Uncategorized',
                    c.accountLabel(tx),
                    tx.description,
                    tx.amount.format(),
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Only accounts with explicit ownerPersonIds linkage and transactions tagged to this person are included.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 12: Household Financial Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildHousehold(ReportContext c) {
    final hid = c.request.filter.householdId;
    final hName = hid != null
        ? (c.householdById[hid] ?? 'Household')
        : 'All Households';
    final members = c.snapshot.memberships
        .where((m) => hid == null || m.householdId == hid)
        .toList();

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Household',
          value: hName,
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Members (incl. history)',
          value: '${members.length}',
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Household Income',
          value: c.cashFlow.income.format(),
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Household Expenses',
          value: c.cashFlow.expense.format(),
          tone: ReportMetricTone.negative,
        ),
      ],
      sections: [
        ReportSection(
          key: 'hh_members',
          title: 'Household Members & Linked Accounts',
          tables: [
            ReportTableData(
              title: 'Membership History',
              headers: const ['Person', 'Role', 'Joined', 'Status'],
              rows: [
                for (final m in members)
                  [
                    c.personById[m.personId] ?? 'Member',
                    m.role,
                    c.fmtDate(m.joinedAt),
                    m.isActive ? 'Active' : 'Past',
                  ],
              ],
            ),
            ReportTableData(
              title: 'Household-Linked Accounts',
              headers: const ['Account', 'Type', 'Currency', 'Current Balance'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final b in c.accountBalances)
                  [
                    b.account.name,
                    b.account.type.label,
                    b.account.currencyCode,
                    b.currentBalance.format(),
                  ],
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'hh_tx',
          title:
              'Household Transaction Register (${c.periodTransactions.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Date',
                'Type',
                'Category',
                'Account',
                'Description',
                'Amount',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.left,
                ReportColumnAlign.right,
              ],
              isLongLedger: true,
              rows: [
                for (final tx in c.periodTransactions)
                  [
                    c.fmtDate(tx.occurredAt),
                    tx.type.label,
                    c.catById[tx.categoryId] ?? 'Uncategorized',
                    c.accountLabel(tx),
                    tx.description,
                    tx.amount.format(),
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Individually owned accounts without an explicit household link are excluded from household assets.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 13: Category Analysis Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildCategoryAnalysis(ReportContext c) {
    final typeFilter = c.request.filter.transactionTypeFilter;
    final txs = c.periodTransactions.where((t) {
      if (t.isReversed || t.amount.currencyCode != c.reporting) return false;
      if (typeFilter == 'income') return t.countsAsIncome;
      if (typeFilter == 'expense') return t.countsAsExpense;
      return t.countsAsIncome || t.countsAsExpense;
    }).toList();

    final groups =
        <String, ({BigInt total, int count, BigInt minM, BigInt maxM})>{};
    for (final tx in txs) {
      final k = c.catById[tx.categoryId] ?? 'Uncategorized';
      final prev = groups[k];
      final m = tx.amount.minorUnits;
      groups[k] = prev == null
          ? (total: m, count: 1, minM: m, maxM: m)
          : (
              total: prev.total + m,
              count: prev.count + 1,
              minM: m < prev.minM ? m : prev.minM,
              maxM: m > prev.maxM ? m : prev.maxM,
            );
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) => b.value.total.compareTo(a.value.total));
    final grandMinor = sorted.fold<BigInt>(
      BigInt.zero,
      (s, e) => s + e.value.total,
    );

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Categories Active',
          value: '${sorted.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Denominator Total (${c.reporting})',
          value: Money.fromMinor(grandMinor, c.reporting).format(),
          subtitle: typeFilter ?? 'Income + Expense',
          tone: ReportMetricTone.gold,
        ),
        ReportMetric(
          label: 'Top Category',
          value: sorted.isEmpty ? 'N/A' : sorted.first.key,
          subtitle: sorted.isEmpty
              ? null
              : Money.fromMinor(sorted.first.value.total, c.reporting).format(),
          isUnavailable: sorted.isEmpty,
          tone: ReportMetricTone.teal,
        ),
      ],
      sections: [
        ReportSection(
          key: 'cat_charts',
          title: 'Category Distribution & Ranking',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.donut,
              title: 'Share by Category',
              unitLabel: c.reporting,
              points: [
                for (final e in sorted)
                  ReportChartPoint(
                    label: e.key,
                    value: Money.fromMinor(
                      e.value.total,
                      c.reporting,
                    ).toDisplayDouble(),
                    displayValue: Money.fromMinor(
                      e.value.total,
                      c.reporting,
                    ).format(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.horizontalBar,
              title: 'Category Comparison',
              primaryColorHex: 0xFF7C3AED,
              points: [
                for (final e in sorted.take(8))
                  ReportChartPoint(
                    label: e.key,
                    value: Money.fromMinor(
                      e.value.total,
                      c.reporting,
                    ).toDisplayDouble(),
                    displayValue: Money.fromMinor(
                      e.value.total,
                      c.reporting,
                    ).format(),
                  ),
              ],
            ),
          ],
          tables: [
            ReportTableData(
              headers: const [
                'Category',
                'Count',
                'Average',
                'Lowest',
                'Highest',
                'Total',
                '% Share',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final e in sorted)
                  [
                    e.key,
                    '${e.value.count}',
                    Money.fromMinor(
                      e.value.total ~/ BigInt.from(e.value.count),
                      c.reporting,
                    ).format(),
                    Money.fromMinor(e.value.minM, c.reporting).format(),
                    Money.fromMinor(e.value.maxM, c.reporting).format(),
                    Money.fromMinor(e.value.total, c.reporting).format(),
                    grandMinor > BigInt.zero
                        ? '${((e.value.total.toDouble() / grandMinor.toDouble()) * 100).toStringAsFixed(1)}%'
                        : '0.0%',
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: [
        'Percentages use the reported Denominator Total (${Money.fromMinor(grandMinor, c.reporting).format()}) for ${typeFilter ?? 'combined active income & expense records'}.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 14: Financial Audit Report (12-check engine)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildFinancialAudit(ReportContext c) {
    final audit = FinancialEngine.runFinancialAudit(
      runId: 'REP-${c.now.millisecondsSinceEpoch}',
      accounts: c.snapshot.accounts,
      transactions: c.snapshot.transactions,
      periods: c.snapshot.periods,
      batches: c.snapshot.batches,
      settlements: c.snapshot.settlements,
      loans: c.snapshot.loans,
      exchangeRates: c.snapshot.exchangeRates,
      databaseIntegrityOk: true,
      databaseIntegrityMessage:
          'Application snapshot loaded and replayed via FinancialEngine.',
      now: c.now,
    );

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Overall Engine Status',
          value: audit.overallStatus.label.toUpperCase(),
          tone: switch (audit.overallStatus) {
            AuditStatus.pass => ReportMetricTone.positive,
            AuditStatus.warning => ReportMetricTone.warning,
            AuditStatus.fail => ReportMetricTone.negative,
            AuditStatus.unavailable => ReportMetricTone.neutral,
          },
        ),
        ReportMetric(
          label: 'PASS Checks',
          value: '${audit.passCount}',
          tone: ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'WARNING Checks',
          value: '${audit.warningCount}',
          tone: ReportMetricTone.warning,
        ),
        ReportMetric(
          label: 'FAIL Checks',
          value: '${audit.failCount}',
          tone: audit.failCount > 0
              ? ReportMetricTone.negative
              : ReportMetricTone.neutral,
        ),
        ReportMetric(
          label: 'UNAVAILABLE',
          value: '${audit.unavailableCount}',
          subtitle: 'No data to verify',
          tone: ReportMetricTone.info,
        ),
      ],
      sections: [
        ReportSection(
          key: 'audit_distribution',
          title: '12-Check Integrity Distribution',
          charts: [
            ReportChartData(
              kind: ReportChartKind.horizontalBar,
              title: 'Checks Executed by Result',
              points: [
                ReportChartPoint(
                  label: 'PASS',
                  value: audit.passCount.toDouble(),
                  colorHex: 0xFF15803D,
                  displayValue: '${audit.passCount}',
                ),
                ReportChartPoint(
                  label: 'WARNING',
                  value: audit.warningCount.toDouble(),
                  colorHex: 0xFFD97706,
                  displayValue: '${audit.warningCount}',
                ),
                ReportChartPoint(
                  label: 'FAIL',
                  value: audit.failCount.toDouble(),
                  colorHex: 0xFFDC2626,
                  displayValue: '${audit.failCount}',
                ),
                ReportChartPoint(
                  label: 'UNAVAILABLE',
                  value: audit.unavailableCount.toDouble(),
                  colorHex: 0xFF64748B,
                  displayValue: '${audit.unavailableCount}',
                ),
              ],
            ),
          ],
          notes: [
            'Records inspected: ${c.snapshot.accounts.length} accounts, ${c.snapshot.transactions.length} transactions, ${c.snapshot.loans.length} loans, ${c.snapshot.investments.length} investments, ${c.snapshot.batches.length} shared batches.',
            'Execution time: ${audit.durationMs} ms.',
          ],
        ),
        ReportSection(
          key: 'audit_findings',
          title: 'Detailed 12-Check Audit Register',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const ['Check', 'Status', 'Summary Finding'],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
              ],
              columnFlex: const [1.3, 0.65, 2.6],
              rows: [
                for (final f in audit.findings)
                  [f.checkName, f.status.label.toUpperCase(), f.summary],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'This is an application-generated automated integrity report, NOT an independent external financial audit or approval certificate.',
        'Checks with zero underlying records truthfully report UNAVAILABLE instead of fabricating PASS.',
      ],
      csvHeaders: const ['CheckKey', 'CheckName', 'Status', 'Summary'],
      csvRows: [
        for (final f in audit.findings)
          [f.checkKey, f.checkName, f.status.label, f.summary],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 15: Currency & Foreign Exchange Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildCurrencyFx(ReportContext c) {
    final rates = c.snapshot.exchangeRates;
    final currBalances = <String, BigInt>{};
    for (final b in c.accountBalances) {
      currBalances[b.account.currencyCode] =
          (currBalances[b.account.currencyCode] ?? BigInt.zero) +
          b.currentBalance.minorUnits;
    }
    final currInc = <String, BigInt>{};
    final currExp = <String, BigInt>{};
    for (final tx in c.periodTransactions.where((t) => !t.isReversed)) {
      if (tx.countsAsIncome) {
        currInc[tx.amount.currencyCode] =
            (currInc[tx.amount.currencyCode] ?? BigInt.zero) +
            tx.amount.minorUnits;
      } else if (tx.countsAsExpense) {
        currExp[tx.amount.currencyCode] =
            (currExp[tx.amount.currencyCode] ?? BigInt.zero) +
            tx.amount.minorUnits;
      }
    }
    final allCurrs = {
      ...currBalances.keys,
      ...currInc.keys,
      ...currExp.keys,
      c.reporting,
    }.toList()..sort();

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Reporting Currency',
          value: c.reporting,
          tone: ReportMetricTone.gold,
        ),
        ReportMetric(
          label: 'Currencies Active',
          value: '${allCurrs.length}',
          tone: ReportMetricTone.info,
        ),
        ReportMetric(
          label: 'Cached FX Pairs',
          value: '${rates.length}',
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Missing FX Rates',
          value: '${c.netWorth.missingRateCurrencies.length}',
          subtitle: c.netWorth.missingRateCurrencies.isEmpty
              ? 'All covered'
              : c.netWorth.missingRateCurrencies.join(', '),
          tone: c.netWorth.missingRateCurrencies.isEmpty
              ? ReportMetricTone.positive
              : ReportMetricTone.warning,
        ),
      ],
      sections: [
        ReportSection(
          key: 'fx_currency_summary',
          title: 'Native Currency-Wise Balances & Activity',
          tables: [
            ReportTableData(
              headers: [
                'Currency',
                'Account Balances',
                'Period Income',
                'Period Expenses',
                'Converted Balance (${c.reporting})',
              ],
              alignments: const [
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final code in allCurrs)
                  () {
                    final bal = Money.fromMinor(
                      currBalances[code] ?? BigInt.zero,
                      code,
                    );
                    final conv = FinancialEngine.tryConvert(
                      amount: bal,
                      targetCurrency: c.reporting,
                      rates: rates,
                    );
                    return [
                      code,
                      bal.format(),
                      Money.fromMinor(
                        currInc[code] ?? BigInt.zero,
                        code,
                      ).format(),
                      Money.fromMinor(
                        currExp[code] ?? BigInt.zero,
                        code,
                      ).format(),
                      code == c.reporting
                          ? bal.format()
                          : (conv?.converted.format() ?? 'Rate N/A'),
                    ];
                  }(),
              ],
            ),
          ],
        ),
        ReportSection(
          key: 'fx_rates_table',
          title: 'Stored Exchange Rates (${rates.length})',
          allowSplit: true,
          tables: [
            ReportTableData(
              headers: const [
                'Base',
                'Quote',
                'Rate',
                'Provider',
                'Source',
                'Timestamp',
                'Status',
              ],
              alignments: const [
                ReportColumnAlign.center,
                ReportColumnAlign.center,
                ReportColumnAlign.right,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
                ReportColumnAlign.left,
                ReportColumnAlign.center,
              ],
              isLongLedger: true,
              rows: [
                for (final r in rates)
                  [
                    r.baseCurrency,
                    r.quoteCurrency,
                    r.rate.toCompactString(),
                    r.provider,
                    r.sourceType,
                    c.fmtDate(r.fetchedAt),
                    r.freshnessAt(c.now).name.toUpperCase(),
                  ],
              ],
            ),
          ],
        ),
      ],
      verificationNotes: const [
        'Original transaction currencies and amounts are never rewritten by current exchange rates.',
        'Conversions use direct, inverse, or USD-pivot rates from cached provider records.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 16: Savings & Cash-Flow Report
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildSavingsCashFlow(ReportContext c) {
    final cf = c.cashFlow;
    final flowSeries = IntelligenceEngine.buildAdaptiveBuckets(
      transactions: c.periodTransactions,
      currencyCode: c.reporting,
      startDate: c.request.period.dayCount <= 3650
          ? c.request.period.start
          : null,
      endDate: c.request.period.dayCount <= 3650 ? c.request.period.end : null,
    );
    final buckets = flowSeries.buckets;
    final incM = cf.income.minorUnits;
    final expM = cf.expense.minorUnits;
    final netM = cf.netFlow.minorUnits;
    final savingsRate = incM > BigInt.zero
        ? (netM.toDouble() / incM.toDouble()) * 100
        : null;
    final expToInc = incM > BigInt.zero
        ? (expM.toDouble() / incM.toDouble()) * 100
        : null;
    final posBuckets = buckets.where((b) => b.netMinor >= BigInt.zero).length;
    final negBuckets = buckets.where((b) => b.netMinor < BigInt.zero).length;

    return CoreReportOutput(
      headlines: [
        ReportMetric(
          label: 'Net Savings (${c.reporting})',
          value: cf.netFlow.format(),
          tone: cf.netFlow.isNegative
              ? ReportMetricTone.negative
              : ReportMetricTone.positive,
        ),
        ReportMetric(
          label: 'Savings Rate',
          value: savingsRate == null
              ? 'N/A'
              : '${savingsRate.toStringAsFixed(1)}%',
          subtitle: '(Income - Expense) / Income',
          isUnavailable: savingsRate == null,
          tone: ReportMetricTone.teal,
        ),
        ReportMetric(
          label: 'Expense-to-Income',
          value: expToInc == null ? 'N/A' : '${expToInc.toStringAsFixed(1)}%',
          isUnavailable: expToInc == null,
          tone: ReportMetricTone.warning,
        ),
        ReportMetric(
          label: 'Positive / Negative (${flowSeries.avgLabel})',
          value: '$posBuckets / $negBuckets',
          tone: ReportMetricTone.info,
        ),
      ],
      sections: [
        ReportSection(
          key: 'savings_trend',
          title:
              '${flowSeries.granularityLabel} Cash-Flow & Cumulative Savings Trend',
          pairChartsInRow: true,
          charts: [
            ReportChartData(
              kind: ReportChartKind.groupedBar,
              title: 'Income vs Spending (${flowSeries.granularityLabel})',
              unitLabel: c.reporting,
              primarySeriesLabel: 'Income',
              secondarySeriesLabel: 'Expenses',
              points: [
                for (final b in buckets)
                  ReportChartPoint(
                    label: b.label,
                    value: Money.fromMinor(
                      b.incomeMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                    secondaryValue: Money.fromMinor(
                      b.expenseMinor,
                      c.reporting,
                    ).toDisplayDouble(),
                  ),
              ],
            ),
            ReportChartData(
              kind: ReportChartKind.lineTrend,
              title: 'Cumulative Net Cash Flow',
              unitLabel: c.reporting,
              primaryColorHex: 0xFF0F766E,
              points: () {
                var run = BigInt.zero;
                return [
                  for (final b in buckets)
                    () {
                      run += b.netMinor;
                      return ReportChartPoint(
                        label: b.label,
                        value: Money.fromMinor(
                          run,
                          c.reporting,
                        ).toDisplayDouble(),
                      );
                    }(),
                ];
              }(),
            ),
          ],
          tables: [
            ReportTableData(
              headers: const [
                'Period',
                'Income',
                'Expenses',
                'Net Savings',
                'Rate',
              ],
              alignments: const [
                ReportColumnAlign.left,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
                ReportColumnAlign.right,
              ],
              rows: [
                for (final b in buckets)
                  [
                    b.displayFullLabel,
                    Money.fromMinor(b.incomeMinor, c.reporting).format(),
                    Money.fromMinor(b.expenseMinor, c.reporting).format(),
                    Money.fromMinor(b.netMinor, c.reporting).format(),
                    b.incomeMinor > BigInt.zero
                        ? '${((b.netMinor.toDouble() / b.incomeMinor.toDouble()) * 100).toStringAsFixed(1)}%'
                        : 'N/A',
                  ],
              ],
            ),
          ],
          insights: ReportInsightsEngine.forCashFlow(
            cashFlow: cf,
            periodTransactions: c.periodTransactions,
            categoryNamesById: c.catById,
            currencyCode: c.reporting,
            periodLabel: c.request.period.label,
          ),
        ),
      ],
      verificationNotes: const [
        'Net Savings = Total Income - Total Expenses (internal transfers strictly excluded).',
        'Opening balance adjustments and cross-currency transfers are excluded from savings rate.',
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT 17: Custom Financial Statement (Configurable Builder)
  // ---------------------------------------------------------------------------
  static CoreReportOutput buildCustomStatement(ReportContext c) {
    final full = ReportBuildersCore.buildCompleteStatement(c);
    final filter = c.request.filter;
    final enabled = filter.enabledSections;

    final sectionMap = <String, ReportSection>{
      for (final s in full.sections) s.key: s,
    };
    final selected = <ReportSection>[];

    bool on(String k) => enabled.isEmpty || enabled.contains(k);
    if (on('summary_kpis') && sectionMap['balance_sheet'] != null) {
      selected.add(sectionMap['balance_sheet']!);
    }
    if (on('cash_flow') && sectionMap['cash_flow_charts'] != null) {
      selected.add(sectionMap['cash_flow_charts']!);
    }
    if (on('categories')) {
      selected.addAll(buildCategoryAnalysis(c).sections);
    }
    if (on('accounts') && sectionMap['accounts_liquidity'] != null) {
      selected.add(sectionMap['accounts_liquidity']!);
    }
    if (on('investments')) {
      selected.addAll(ReportBuildersCore.buildInvestment(c).sections.take(1));
    }
    if (on('loans')) {
      selected.addAll(ReportBuildersCore.buildLoan(c).sections.take(1));
    }
    if (on('shared') && sectionMap['shared_summary'] != null) {
      selected.add(sectionMap['shared_summary']!);
    }
    if (on('products') && sectionMap['product_overview'] != null) {
      selected.add(sectionMap['product_overview']!);
    }
    if (on('ledger') &&
        filter.detailLevel != ReportDetailLevel.summary &&
        sectionMap['ledger'] != null) {
      final ledgerSec = sectionMap['ledger']!;
      if (filter.detailLevel == ReportDetailLevel.standard &&
          ledgerSec.tables.isNotEmpty) {
        final t = ledgerSec.tables.first;
        selected.add(
          ReportSection(
            key: 'ledger_std',
            title: 'Transaction Ledger Extract (up to 40 rows)',
            allowSplit: true,
            tables: [
              ReportTableData(
                headers: t.headers,
                alignments: t.alignments,
                columnFlex: t.columnFlex,
                isLongLedger: true,
                rows: t.rows.take(math.min(40, t.rows.length)).toList(),
                footerNote: t.rows.length > 40
                    ? 'Showing 40 of ${t.rows.length} rows (switch Detail Level to Detailed for all rows).'
                    : null,
              ),
            ],
          ),
        );
      } else {
        selected.add(ledgerSec);
      }
    }
    if (on('audit')) {
      selected.addAll(buildFinancialAudit(c).sections.skip(1));
    }

    return CoreReportOutput(
      headlines: on('summary_kpis') ? full.headlines : const [],
      sections: selected,
      verificationNotes: [
        'Custom report assembled from ${selected.length} selected section(s) using real Smart Money data.',
        ...full.verificationNotes,
      ],
      csvHeaders: full.csvHeaders,
      csvRows: full.csvRows,
    );
  }
}
