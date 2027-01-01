import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/finance/scaled_decimal.dart';

enum ReportType {
  transactionHistory(
    'Transaction History',
    'All scoped income, expense & transfer entries',
  ),
  categoryReport('Category Report', 'Income and spending grouped by category'),
  productIntelligence(
    'Product Purchase Intelligence',
    'Itemised purchase totals, quantity & average price',
  ),
  sharedExpense(
    'Shared Expense & Settlement',
    'Cycles, participant shares & open balances',
  ),
  investmentReport(
    'Investment Report',
    'Invested principal, valuation, gain/loss & ROI',
  ),
  loanReport('Loan Report', 'Principal, interest, repayments & outstanding'),
  completeStatement(
    'Complete Financial Statement',
    'Balance sheet, cash flow, investments, loans & shared balances',
  ),
  individualProfile(
    'Individual Financial Profile',
    'Person-scoped accounts, cash flow, loans & shared ledger',
  ),
  householdProfile(
    'Household Financial Profile',
    'Household membership history, accounts & shared cycles',
  ),
  auditReport(
    'Financial Audit Report',
    'Latest 12-check read-only audit findings',
  ),
  customReport(
    'Custom Date Range Report',
    'Filtered cash flow summary & ledger extract',
  );

  const ReportType(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  DateTimeRange _range = DateTimeRange(
    start: DateTime(DateTime.now().year, DateTime.now().month, 1),
    end: DateTime.now(),
  );
  bool _generating = false;

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);
    final dateFmt = ref.watch(dateFormatProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Reports & Statements'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  useSelectedGradient: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scope: ${scope.label} • Base: $reporting',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            Text(
                              '${DateFormat(dateFmt).format(_range.start)} – ${DateFormat(dateFmt).format(_range.end)}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2035),
                            initialDateRange: _range,
                          );
                          if (picked != null) setState(() => _range = picked);
                        },
                        icon: const Icon(Icons.date_range, size: 15),
                        label: const Text('Period'),
                      ),
                    ],
                  ),
                ),
                const CompactSectionHeader(
                  title: 'Available Reports (11)',
                  subtitle: 'Generated live from SQLite using the single FinancialEngine',
                ),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: ReportType.values.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final rt = ReportType.values[i];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 20,
                          color: tokens.primary,
                        ),
                        title: Text(
                          rt.title,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          rt.subtitle,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                        trailing: _generating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Preview & Print PDF',
                                    icon: const Icon(
                                      Icons.visibility_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _exportReport(
                                      context,
                                      rt,
                                      snap,
                                      reporting,
                                      scope,
                                      shareOnly: false,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Export CSV',
                                    icon: const Icon(
                                      Icons.table_view_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _exportCsvReport(
                                      context,
                                      rt,
                                      snap,
                                      reporting,
                                      scope,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Share PDF',
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _exportReport(
                                      context,
                                      rt,
                                      snap,
                                      reporting,
                                      scope,
                                      shareOnly: true,
                                    ),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _exportCsvReport(
    BuildContext context,
    ReportType type,
    FinancialSnapshot snap,
    String reporting,
    AppScope scope,
  ) async {
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    final buf = StringBuffer();
    final start = DateTime.utc(
      _range.start.year,
      _range.start.month,
      _range.start.day,
    );
    final end = DateTime.utc(
      _range.end.year,
      _range.end.month,
      _range.end.day,
      23,
      59,
      59,
    );
    final scopedTx = snap.transactions.where((t) {
      if (t.occurredAt.isBefore(start) || t.occurredAt.isAfter(end)) {
        return false;
      }
      if (scope.type == ScopeType.person && scope.id != null) {
        return t.personId == scope.id;
      }
      if (scope.type == ScopeType.household && scope.id != null) {
        return t.householdId == scope.id;
      }
      return true;
    }).toList();
    final personById = {for (final p in snap.people) p.id: p.name};
    final catById = {for (final c in snap.categories) c.id: c.name};

    switch (type) {
      case ReportType.sharedExpense:
        buf.writeln('Period,Currency,Person,Share,Paid,Owes,Due,Status');
        for (final p in snap.periods) {
          final rows = FinancialEngine.calculatePeriodBalances(
            period: p,
            batches: snap.batches,
            settlements: snap.settlements,
          );
          for (final r in rows) {
            buf.writeln(
              [
                esc(p.name),
                p.currencyCode,
                esc(personById[r.personId] ?? 'Person'),
                r.allocatedShare.toPlainString(),
                r.paidAsMerchant.toPlainString(),
                r.outstandingOwed.toPlainString(),
                r.dueToReceive.toPlainString(),
                r.status.label,
              ].join(','),
            );
          }
        }
        break;
      case ReportType.investmentReport:
        buf.writeln('Name,Group,Currency,Invested,CurrentValue,ROI%,Source');
        for (final inv in snap.investments) {
          final perf = FinancialEngine.calculateInvestmentPerformance(inv);
          buf.writeln(
            [
              esc(inv.name),
              esc(inv.groupType.label),
              inv.currencyCode,
              perf.invested.toPlainString(),
              perf.currentValue?.toPlainString() ?? '',
              perf.roiPercent?.toFixed(2) ?? '',
              esc(perf.valuationSource?.label ?? 'None'),
            ].join(','),
          );
        }
        break;
      case ReportType.loanReport:
        buf.writeln(
          'Loan,Type,Currency,Principal,PrincipalPaid,InterestPaid,Outstanding,Status',
        );
        for (final l in snap.loans) {
          final lp = FinancialEngine.calculateLoanPosition(l);
          buf.writeln(
            [
              esc(l.name),
              esc(l.loanType.label),
              l.currencyCode,
              l.principal.toPlainString(),
              lp.principalPaid.toPlainString(),
              lp.interestPaid.toPlainString(),
              lp.totalOutstanding.toPlainString(),
              l.status.label,
            ].join(','),
          );
        }
        break;
      case ReportType.categoryReport:
        buf.writeln('Category,Total,Currency');
        final map = <String, BigInt>{};
        for (final tx in scopedTx.where(
          (t) => t.countsAsExpense && t.amount.currencyCode == reporting,
        )) {
          final k = catById[tx.categoryId] ?? 'Uncategorized';
          map[k] = (map[k] ?? BigInt.zero) + tx.amount.minorUnits;
        }
        for (final e in map.entries) {
          buf.writeln(
            [
              esc(e.key),
              Money.fromMinor(e.value, reporting).toPlainString(),
              reporting,
            ].join(','),
          );
        }
        break;
      default:
        buf.writeln('Date,Type,Amount,Currency,Category,Description,Reversed');
        for (final tx in scopedTx) {
          buf.writeln(
            [
              tx.occurredAt.toIso8601String(),
              tx.type.dbValue,
              tx.amount.toPlainString(),
              tx.amount.currencyCode,
              esc(catById[tx.categoryId] ?? ''),
              esc(tx.description),
              tx.isReversed ? 'yes' : 'no',
            ].join(','),
          );
        }
    }

    await SharePlus.instance.share(
      ShareParams(
        text: buf.toString(),
        subject: 'Smart Money — ${type.title} (CSV)',
      ),
    );
  }

  Future<void> _exportReport(
    BuildContext context,
    ReportType type,
    FinancialSnapshot snap,
    String reporting,
    AppScope scope, {
    required bool shareOnly,
  }) async {
    setState(() => _generating = true);
    try {
      final bytes = await _buildPdfBytes(type, snap, reporting, scope);
      final fileName =
          'smart_money_${type.name}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf';
      if (shareOnly) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                mimeType: 'application/pdf',
                name: fileName,
              ),
            ],
            subject: 'Smart Money — ${type.title}',
          ),
        );
      } else {
        await Printing.layoutPdf(name: fileName, onLayout: (_) async => bytes);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Report export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  pw.Widget _pdfTable(List<String> headers, List<List<String>> rows) {
    if (rows.isEmpty) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Text(
          'No matching records for this section.',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      );
    }
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      headerStyle: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
    );
  }

  pw.Widget _sectionHeading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 10.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.blueGrey900,
      ),
    ),
  );

  Future<Uint8List> _buildPdfBytes(
    ReportType type,
    FinancialSnapshot snap,
    String reporting,
    AppScope scope,
  ) async {
    final doc = pw.Document();
    final reportId = const Uuid().v4().substring(0, 8).toUpperCase();
    final now = DateTime.now();
    final dateFmt = ref.read(dateFormatProvider);
    final start = DateTime.utc(
      _range.start.year,
      _range.start.month,
      _range.start.day,
    );
    final end = DateTime.utc(
      _range.end.year,
      _range.end.month,
      _range.end.day,
      23,
      59,
      59,
    );

    // Strictly honor the active viewing scope!
    final scopedAccounts = snap.accounts.where((a) {
      if (scope.type == ScopeType.person && scope.id != null) {
        return a.ownerPersonIds.contains(scope.id);
      }
      if (scope.type == ScopeType.household && scope.id != null) {
        return a.householdId == scope.id;
      }
      return true;
    }).toList();
    final scopedTx = snap.transactions.where((t) {
      if (t.occurredAt.isBefore(start) || t.occurredAt.isAfter(end)) {
        return false;
      }
      if (scope.type == ScopeType.person && scope.id != null) {
        return t.personId == scope.id;
      }
      if (scope.type == ScopeType.household && scope.id != null) {
        return t.householdId == scope.id;
      }
      return true;
    }).toList();
    final scopedInvestments = snap.investments.where((i) {
      if (scope.type == ScopeType.person && scope.id != null) {
        return i.personId == scope.id;
      }
      if (scope.type == ScopeType.household && scope.id != null) {
        return i.householdId == scope.id;
      }
      return true;
    }).toList();
    final scopedLoans = snap.loans.where((l) {
      if (scope.type == ScopeType.person && scope.id != null) {
        return l.personId == scope.id;
      }
      if (scope.type == ScopeType.household && scope.id != null) {
        return l.householdId == scope.id;
      }
      return true;
    }).toList();

    final catById = {for (final c in snap.categories) c.id: c.name};
    final personById = {for (final p in snap.people) p.id: p.name};
    final cf = FinancialEngine.calculateCashFlow(
      currencyCode: reporting,
      transactions: scopedTx,
    );
    final balances = scopedAccounts
        .map(
          (a) => FinancialEngine.calculateAccountBalance(
            account: a,
            allTransactions: snap.transactions,
          ),
        )
        .toList();
    final loanPos = scopedLoans
        .map(FinancialEngine.calculateLoanPosition)
        .toList();
    final nw = FinancialEngine.calculateNetWorth(
      reportingCurrency: reporting,
      accountBalances: balances,
      investments: scopedInvestments,
      loanPositions: loanPos,
      sharedBalancesForScope: const [],
      rates: snap.exchangeRates,
    );

    final sections = <pw.Widget>[];

    switch (type) {
      case ReportType.categoryReport:
        final expMap = <String, BigInt>{};
        final incMap = <String, BigInt>{};
        for (final tx in scopedTx.where(
          (t) => t.amount.currencyCode == reporting,
        )) {
          final k = catById[tx.categoryId] ?? 'Uncategorized';
          if (tx.countsAsExpense) {
            expMap[k] = (expMap[k] ?? BigInt.zero) + tx.amount.minorUnits;
          } else if (tx.countsAsIncome) {
            incMap[k] = (incMap[k] ?? BigInt.zero) + tx.amount.minorUnits;
          }
        }
        sections.add(_sectionHeading('Expense Categories ($reporting)'));
        sections.add(
          _pdfTable(
            ['Category', 'Total ($reporting)'],
            [
              for (final e in expMap.entries)
                [
                  e.key,
                  Money.fromMinor(e.value, reporting).format(showSymbol: false),
                ],
            ],
          ),
        );
        sections.add(_sectionHeading('Income Categories ($reporting)'));
        sections.add(
          _pdfTable(
            ['Category', 'Total ($reporting)'],
            [
              for (final e in incMap.entries)
                [
                  e.key,
                  Money.fromMinor(e.value, reporting).format(showSymbol: false),
                ],
            ],
          ),
        );
        break;

      case ReportType.productIntelligence:
        final map = <String, ({int count, ScaledDecimal qty, BigInt total})>{};
        for (final tx in scopedTx.where(
          (t) => !t.isReversed && t.amount.currencyCode == reporting,
        )) {
          for (final it in tx.items) {
            final prev =
                map[it.name] ??
                (count: 0, qty: ScaledDecimal.zero, total: BigInt.zero);
            map[it.name] = (
              count: prev.count + 1,
              qty: prev.qty + it.quantity,
              total: prev.total + it.total.minorUnits,
            );
          }
        }
        sections.add(
          _sectionHeading('Product Purchase Intelligence ($reporting)'),
        );
        sections.add(
          _pdfTable(
            [
              'Product',
              'Purchases',
              'Total Qty',
              'Avg Unit Price',
              'Total Spend',
            ],
            [
              for (final e in map.entries)
                [
                  e.key,
                  '${e.value.count}',
                  e.value.qty.toCompactString(),
                  e.value.qty.isZero
                      ? '-'
                      : Money.fromMinor(
                          (Money.fromMinor(
                                    e.value.total,
                                    reporting,
                                  ).toScaledDecimal() /
                                  e.value.qty)
                              .toMinorUnits(
                                CurrencyCatalog.precisionOf(reporting),
                              ),
                          reporting,
                        ).format(showSymbol: false),
                  Money.fromMinor(
                    e.value.total,
                    reporting,
                  ).format(showSymbol: false),
                ],
            ],
          ),
        );
        break;

      case ReportType.sharedExpense:
        final rows = <List<String>>[];
        for (final p in snap.periods) {
          final pBals = FinancialEngine.calculatePeriodBalances(
            period: p,
            batches: snap.batches,
            settlements: snap.settlements,
          );
          for (final r in pBals) {
            rows.add([
              p.name,
              p.currencyCode,
              personById[r.personId] ?? 'Person',
              r.allocatedShare.format(showSymbol: false),
              r.paidAsMerchant.format(showSymbol: false),
              r.outstandingOwed.format(showSymbol: false),
              r.dueToReceive.format(showSymbol: false),
              r.status.label,
            ]);
          }
        }
        sections.add(_sectionHeading('Shared Expense Cycles & Settlements'));
        sections.add(
          _pdfTable([
            'Period',
            'Curr',
            'Person',
            'Share',
            'Paid',
            'Owes',
            'Due',
            'Status',
          ], rows),
        );
        break;

      case ReportType.investmentReport:
        sections.add(_sectionHeading('Investment Holdings & ROI'));
        sections.add(
          _pdfTable(
            [
              'Investment',
              'Group',
              'Curr',
              'Invested',
              'Current',
              'ROI',
              'Source',
            ],
            [
              for (final inv in scopedInvestments)
                () {
                  final perf = FinancialEngine.calculateInvestmentPerformance(
                    inv,
                  );
                  return [
                    inv.name,
                    inv.groupType.label,
                    inv.currencyCode,
                    perf.invested.format(showSymbol: false),
                    perf.currentValue?.format(showSymbol: false) ?? 'N/A',
                    perf.roiPercent == null
                        ? 'N/A'
                        : '${perf.roiPercent!.toFixed(2)}%',
                    perf.valuationSource?.label ?? 'None',
                  ];
                }(),
            ],
          ),
        );
        break;

      case ReportType.loanReport:
        sections.add(_sectionHeading('Loans & Liabilities'));
        sections.add(
          _pdfTable(
            [
              'Loan',
              'Type',
              'Curr',
              'Principal',
              'Paid',
              'Interest Paid',
              'Outstanding',
            ],
            [
              for (final lp in loanPos)
                [
                  lp.loan.name,
                  lp.loan.loanType.label,
                  lp.loan.currencyCode,
                  lp.loan.principal.format(showSymbol: false),
                  lp.principalPaid.format(showSymbol: false),
                  lp.interestPaid.format(showSymbol: false),
                  lp.totalOutstanding.format(showSymbol: false),
                ],
            ],
          ),
        );
        break;

      case ReportType.completeStatement:
        sections.add(_sectionHeading('1. Balance Sheet Summary ($reporting)'));
        sections.add(
          _pdfTable(
            ['Component', 'Amount ($reporting)'],
            [
              ['Cash & Bank Assets', nw.cashAssets.format(showSymbol: false)],
              [
                'Investment Valuations',
                nw.investmentAssets.format(showSymbol: false),
              ],
              [
                'Credit Card Liabilities',
                nw.creditLiabilities.format(showSymbol: false),
              ],
              [
                'Loan Liabilities',
                nw.loanLiabilities.format(showSymbol: false),
              ],
              ['Net Worth', nw.netWorth.format(showSymbol: false)],
            ],
          ),
        );
        sections.add(_sectionHeading('2. Account Balances'));
        sections.add(
          _pdfTable(
            ['Account', 'Type', 'Curr', 'Balance'],
            [
              for (final b in balances)
                [
                  b.account.name,
                  b.account.type.label,
                  b.account.currencyCode,
                  b.currentBalance.format(showSymbol: false),
                ],
            ],
          ),
        );
        sections.add(_sectionHeading('3. Investment Summary'));
        sections.add(
          _pdfTable(
            ['Name', 'Group', 'Invested', 'Current'],
            [
              for (final inv in scopedInvestments)
                [
                  inv.name,
                  inv.groupType.label,
                  inv.investedAmount.format(showSymbol: false),
                  inv.latestValuation?.value.format(showSymbol: false) ?? 'N/A',
                ],
            ],
          ),
        );
        sections.add(_sectionHeading('4. Loan Summary'));
        sections.add(
          _pdfTable(
            ['Loan', 'Type', 'Principal', 'Outstanding'],
            [
              for (final lp in loanPos)
                [
                  lp.loan.name,
                  lp.loan.loanType.label,
                  lp.loan.principal.format(showSymbol: false),
                  lp.totalOutstanding.format(showSymbol: false),
                ],
            ],
          ),
        );
        sections.add(
          _sectionHeading('5. Period Transactions (${scopedTx.length})'),
        );
        sections.add(
          _pdfTable(
            ['Date', 'Type', 'Description', 'Amount'],
            [
              for (final tx in scopedTx.take(100))
                [
                  DateFormat(dateFmt).format(tx.occurredAt.toLocal()),
                  tx.type.dbValue.toUpperCase(),
                  tx.description,
                  '${tx.amount.currencyCode} ${tx.amount.toPlainString()}',
                ],
            ],
          ),
        );
        break;

      case ReportType.individualProfile:
        sections.add(_sectionHeading('Individual Profiles & Owned Accounts'));
        sections.add(
          _pdfTable(
            [
              'Person',
              'Status',
              'Owned Accts',
              'Income ($reporting)',
              'Expense ($reporting)',
            ],
            [
              for (final p in snap.people)
                () {
                  final pCf = FinancialEngine.calculateCashFlow(
                    currencyCode: reporting,
                    transactions: snap.transactions
                        .where(
                          (t) =>
                              t.personId == p.id &&
                              !t.occurredAt.isBefore(start) &&
                              !t.occurredAt.isAfter(end),
                        )
                        .toList(),
                  );
                  final owned = snap.accounts
                      .where((a) => a.ownerPersonIds.contains(p.id))
                      .length;
                  return [
                    p.name,
                    p.isActive ? 'Active' : 'Inactive',
                    '$owned',
                    pCf.income.format(showSymbol: false),
                    pCf.expense.format(showSymbol: false),
                  ];
                }(),
            ],
          ),
        );
        break;

      case ReportType.householdProfile:
        sections.add(_sectionHeading('Household Groups & Membership History'));
        sections.add(
          _pdfTable(
            [
              'Household',
              'Active Members',
              'Past Members',
              'Linked Accts',
              'Shared Cycles',
            ],
            [
              for (final h in snap.households)
                [
                  h.name,
                  '${snap.memberships.where((m) => m.householdId == h.id && m.isActive).length}',
                  '${snap.memberships.where((m) => m.householdId == h.id && !m.isActive).length}',
                  '${snap.accounts.where((a) => a.householdId == h.id).length}',
                  '${snap.periods.where((p) => p.householdId == h.id).length}',
                ],
            ],
          ),
        );
        break;

      case ReportType.auditReport:
        final auditRes = await ref
            .read(smartMoneyRepositoryProvider)
            .getAuditHistory(limit: 1);
        final latest = auditRes.valueOrNull?.firstOrNull;
        sections.add(_sectionHeading('Latest 12-Check Financial Audit'));
        sections.add(
          _pdfTable(
            ['Check', 'Status', 'Summary'],
            [
              if (latest != null)
                for (final f in latest.findings)
                  [f.checkName, f.status.dbValue, f.summary],
            ],
          ),
        );
        break;

      case ReportType.transactionHistory:
      case ReportType.customReport:
        sections.add(
          _sectionHeading('Ledger Extract (${scopedTx.length} records)'),
        );
        sections.add(
          _pdfTable(
            ['Date', 'Type', 'Description', 'Category', 'Amount'],
            [
              for (final tx in scopedTx.take(250))
                [
                  DateFormat(dateFmt).format(tx.occurredAt.toLocal()),
                  tx.type.dbValue.toUpperCase(),
                  tx.description,
                  catById[tx.categoryId] ?? '-',
                  '${tx.amount.currencyCode} ${tx.amount.toPlainString()}',
                ],
            ],
          ),
        );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Smart Money — ${type.title}',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Report ID: $reportId | Generated: ${DateFormat('dd MMM yyyy HH:mm').format(now)}',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Text(
                reporting,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            'Scope: ${scope.label} | Period: ${DateFormat(dateFmt).format(_range.start)} to ${DateFormat(dateFmt).format(_range.end)}',
            style: const pw.TextStyle(fontSize: 9.5),
          ),
          pw.Divider(),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            color: PdfColors.grey100,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Income ($reporting): ${cf.income.format(showSymbol: false)}',
                  style: const pw.TextStyle(fontSize: 9.5),
                ),
                pw.Text(
                  'Expense ($reporting): ${cf.expense.format(showSymbol: false)}',
                  style: const pw.TextStyle(fontSize: 9.5),
                ),
                pw.Text(
                  'Net Worth ($reporting): ${nw.netWorth.format(showSymbol: false)}',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ...sections,
          pw.SizedBox(height: 14),
          pw.Text(
            'Disclaimer: Generated locally from user-entered Smart Money records. This is not an independent external financial audit.'
            '${nw.missingRateCurrencies.isNotEmpty ? ' Currencies excluded due to unavailable FX rates: ${nw.missingRateCurrencies.join(', ')}.' : ''}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    return doc.save();
  }
}
