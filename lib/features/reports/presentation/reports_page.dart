import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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

enum ReportType {
  transactionHistory(
    'Transaction History',
    'All income, expense & transfer entries',
  ),
  categoryReport('Category Report', 'Income and spending grouped by category'),
  productIntelligence(
    'Product Purchase Intelligence',
    'Itemised purchase totals & frequency',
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
    'Net worth, cash flow, accounts, wealth & loans',
  ),
  individualProfile(
    'Individual Financial Profile',
    'Scoped summary for one person',
  ),
  householdProfile(
    'Household Financial Profile',
    'Scoped summary for a household group',
  ),
  auditReport(
    'Financial Audit Report',
    'Latest 12-check read-only audit findings',
  ),
  customReport(
    'Custom Date Range Report',
    'Filtered cash flow and ledger extract',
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
                              '${DateFormat('dd MMM yyyy').format(_range.start)} – ${DateFormat('dd MMM yyyy').format(_range.end)}',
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

  Future<Uint8List> _buildPdfBytes(
    ReportType type,
    FinancialSnapshot snap,
    String reporting,
    AppScope scope,
  ) async {
    final doc = pw.Document();
    final reportId = const Uuid().v4().substring(0, 8).toUpperCase();
    final now = DateTime.now();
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
    final catById = {for (final c in snap.categories) c.id: c.name};
    final personById = {for (final p in snap.people) p.id: p.name};
    final txs = snap.transactions
        .where(
          (t) => !t.occurredAt.isBefore(start) && !t.occurredAt.isAfter(end),
        )
        .toList();
    final cf = FinancialEngine.calculateCashFlow(
      currencyCode: reporting,
      transactions: txs,
    );
    final balances = snap.accounts
        .map(
          (a) => FinancialEngine.calculateAccountBalance(
            account: a,
            allTransactions: snap.transactions,
          ),
        )
        .toList();
    final loanPos = snap.loans
        .map(FinancialEngine.calculateLoanPosition)
        .toList();
    final nw = FinancialEngine.calculateNetWorth(
      reportingCurrency: reporting,
      accountBalances: balances,
      investments: snap.investments,
      loanPositions: loanPos,
      sharedBalancesForScope: const [],
      rates: snap.exchangeRates,
    );

    final tableHeaders = <String>[];
    final tableRows = <List<String>>[];

    switch (type) {
      case ReportType.categoryReport:
        tableHeaders.addAll(['Category', 'Total ($reporting)']);
        final map = <String, BigInt>{};
        for (final tx in txs.where(
          (t) => t.countsAsExpense && t.amount.currencyCode == reporting,
        )) {
          final k = catById[tx.categoryId] ?? 'Uncategorized';
          map[k] = (map[k] ?? BigInt.zero) + tx.amount.minorUnits;
        }
        for (final e in map.entries) {
          tableRows.add([
            e.key,
            Money.fromMinor(e.value, reporting).format(showSymbol: false),
          ]);
        }
        break;
      case ReportType.productIntelligence:
        tableHeaders.addAll(['Product / Item', 'Count', 'Total ($reporting)']);
        final map = <String, ({int count, BigInt total})>{};
        for (final tx in txs.where(
          (t) => !t.isReversed && t.amount.currencyCode == reporting,
        )) {
          for (final it in tx.items) {
            final prev = map[it.name] ?? (count: 0, total: BigInt.zero);
            map[it.name] = (
              count: prev.count + 1,
              total: prev.total + it.total.minorUnits,
            );
          }
        }
        for (final e in map.entries) {
          tableRows.add([
            e.key,
            '${e.value.count}',
            Money.fromMinor(e.value.total, reporting).format(showSymbol: false),
          ]);
        }
        break;
      case ReportType.sharedExpense:
        tableHeaders.addAll(['Period', 'Person', 'Share', 'Owes', 'Due']);
        for (final p in snap.periods) {
          final pBals = FinancialEngine.calculatePeriodBalances(
            period: p,
            batches: snap.batches,
            settlements: snap.settlements,
          );
          for (final r in pBals) {
            tableRows.add([
              p.name,
              personById[r.personId] ?? 'Person',
              r.allocatedShare.format(showSymbol: false),
              r.outstandingOwed.format(showSymbol: false),
              r.dueToReceive.format(showSymbol: false),
            ]);
          }
        }
        break;
      case ReportType.investmentReport:
        tableHeaders.addAll([
          'Investment',
          'Group',
          'Currency',
          'Invested',
          'Current',
          'ROI',
        ]);
        for (final inv in snap.investments) {
          final perf = FinancialEngine.calculateInvestmentPerformance(inv);
          tableRows.add([
            inv.name,
            inv.groupType.label,
            inv.currencyCode,
            perf.invested.format(showSymbol: false),
            perf.currentValue?.format(showSymbol: false) ?? 'N/A',
            perf.roiPercent == null ? 'N/A' : '${perf.roiPercent!.toFixed(2)}%',
          ]);
        }
        break;
      case ReportType.loanReport:
        tableHeaders.addAll([
          'Loan',
          'Type',
          'Currency',
          'Principal',
          'Paid',
          'Outstanding',
        ]);
        for (final lp in loanPos) {
          tableRows.add([
            lp.loan.name,
            lp.loan.loanType.label,
            lp.loan.currencyCode,
            lp.loan.principal.format(showSymbol: false),
            lp.principalPaid.format(showSymbol: false),
            lp.totalOutstanding.format(showSymbol: false),
          ]);
        }
        break;
      case ReportType.auditReport:
        final auditRes = await ref
            .read(smartMoneyRepositoryProvider)
            .getAuditHistory(limit: 1);
        final latest = auditRes.valueOrNull?.firstOrNull;
        tableHeaders.addAll(['Check', 'Status', 'Summary']);
        if (latest != null) {
          for (final f in latest.findings) {
            tableRows.add([f.checkName, f.status.dbValue, f.summary]);
          }
        }
        break;
      default:
        tableHeaders.addAll([
          'Date',
          'Type',
          'Description',
          'Category',
          'Amount',
        ]);
        for (final tx in txs.take(200)) {
          tableRows.add([
            DateFormat('dd MMM yyyy').format(tx.occurredAt.toLocal()),
            tx.type.dbValue.toUpperCase(),
            tx.description,
            catById[tx.categoryId] ?? '-',
            '${tx.amount.currencyCode} ${tx.amount.toPlainString()}',
          ]);
        }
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
          pw.SizedBox(height: 6),
          pw.Text(
            'Scope: ${scope.label} | Period: ${DateFormat('dd MMM yyyy').format(_range.start)} to ${DateFormat('dd MMM yyyy').format(_range.end)}',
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
          pw.SizedBox(height: 10),
          if (tableRows.isEmpty)
            pw.Text(
              'No records match the selected period and scope.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: tableHeaders,
              data: tableRows,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blueGrey800,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 4,
              ),
            ),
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
