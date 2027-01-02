import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/change_history_sheet.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';

class InvestmentDetailPage extends ConsumerWidget {
  const InvestmentDetailPage({super.key, required this.investmentId});
  final String investmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);
    final df = DateFormat(dateFmt);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Investment Details',
          actions: [
            if (snapAsync.value != null)
              Builder(
                builder: (ctx) {
                  final inv = snapAsync.value!.investments
                      .where((i) => i.id == investmentId)
                      .firstOrNull;
                  if (inv == null) return const SizedBox.shrink();
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Change history',
                        icon: const Icon(
                          Icons.history_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => showChangeHistorySheet(
                          context,
                          ref,
                          entityType: 'investment',
                          entityId: inv.id,
                          title: inv.name,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit investment',
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () =>
                            context.push('/forms/investment?editId=${inv.id}'),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final inv = snap.investments
                .where((i) => i.id == investmentId)
                .firstOrNull;
            if (inv == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.show_chart,
                  title: 'Investment not found',
                  message: 'Return to Wealth to view holdings.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/wealth'),
                ),
              );
            }
            final perf = FinancialEngine.calculateInvestmentPerformance(inv);
            final bd = FinancialEngine.calculateInvestmentEntityBreakdown(inv);
            final roiColor = perf.roiPercent == null
                ? tokens.textSecondary
                : (perf.roiPercent!.isNegative
                      ? tokens.expense
                      : tokens.income);

            final ownerName = inv.personId == null
                ? null
                : snap.people
                      .where((p) => p.id == inv.personId)
                      .firstOrNull
                      ?.name;
            final houseName = inv.householdId == null
                ? null
                : snap.households
                      .where((h) => h.id == inv.householdId)
                      .firstOrNull
                      ?.name;

            final metaRows = <(String, String)>[
              ('Account Type', inv.effectiveAccountType.label),
              ('Category', inv.groupType.label),
              if (inv.institution != null) ('Provider', inv.institution!),
              if (inv.accountNumber != null)
                ('Account / Ref #', inv.accountNumber!),
              if (inv.countryName != null) ('Country', inv.countryName!),
              ('Risk Level', inv.riskLevel.label),
              if (ownerName != null) ('Owner', ownerName),
              if (houseName != null) ('Family / Household', houseName),
              if (inv.startDate != null)
                ('Start Date', df.format(inv.startDate!.toLocal())),
              if (inv.tenureMonths != null && inv.tenureMonths! > 0)
                ('Tenure / Lock-in', '${inv.tenureMonths} months'),
              if (inv.maturityDate != null)
                ('Maturity Date', df.format(inv.maturityDate!.toLocal())),
              if (inv.expectedRateBps != null && inv.expectedRateBps! > 0)
                (
                  'Expected Rate (Projected)',
                  '${(inv.expectedRateBps! / 100.0).toStringAsFixed(2)}% p.a. (${inv.compoundingFrequency.label})',
                ),
              if (!inv.isCharity)
                ('Payout Frequency', inv.payoutFrequency.label),
              if (inv.fees != null && inv.fees!.isPositive)
                ('Fees / Charges', inv.fees!.format()),
              if (inv.units != null && inv.units! > 0)
                (
                  'Units / Quantity',
                  '${inv.units!.toStringAsFixed(inv.units! == inv.units!.roundToDouble() ? 0 : 4)}${inv.details?.unitLabel != null ? ' ${inv.details!.unitLabel}' : ''}',
                ),
              if (bd.breakEvenUnitPrice != null)
                (
                  'Break-even / Avg Price',
                  '${CurrencyCatalog.symbolOf(inv.currencyCode)}${bd.breakEvenUnitPrice!.toStringAsFixed(4)}',
                ),
            ];

            final detailRows = inv.details?.detailRows() ?? const [];

            return ListView(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
              children: [
                CompactPanel(
                  useSelectedGradient: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              inv.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          CurrencyBadge(code: inv.currencyCode),
                          if (inv.status != 'active') ...[
                            const SizedBox(width: 5),
                            StatusBadge(
                              label: 'Archived',
                              color: tokens.textSecondary,
                              icon: Icons.archive_outlined,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '${inv.effectiveAccountType.label} • ${inv.groupType.label}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                      if (inv.institution != null)
                        Text(
                          inv.institution!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: tokens.primary,
                          ),
                        ),
                      if (inv.notes != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            inv.notes!,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SummaryMetricTile(
                              label: inv.isCharity ? 'Donated' : 'Invested',
                              value: perf.invested.format(),
                              subValue: bd.fees.isPositive
                                  ? 'Cost ${bd.costBasis.format()}'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Current Value',
                              value:
                                  perf.currentValue?.format() ?? 'Not valued',
                              subValue: perf.valuationSource?.label,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: bd.cagrPercent != null
                                  ? 'ROI / CAGR'
                                  : 'ROI',
                              value: perf.roiPercent == null
                                  ? '—'
                                  : '${perf.roiPercent!.isNegative ? '' : '+'}${perf.roiPercent!.toFixed(2)}%',
                              valueColor: roiColor,
                              subValue: bd.cagrPercent != null
                                  ? 'CAGR ${bd.cagrPercent! >= 0 ? '+' : ''}${bd.cagrPercent!.toStringAsFixed(2)}%'
                                  : perf.gainLoss?.format(showSign: true),
                            ),
                          ),
                        ],
                      ),
                      if (perf.isStale)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: StatusBadge(
                            label: 'Valuation is >30 days old (stale)',
                            color: tokens.warning,
                            icon: Icons.history,
                          ),
                        ),
                      if (inv.isCharity)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: StatusBadge(
                            label: bd.estimatedTaxDeduction != null
                                ? 'Excluded from Net Worth • Est. tax deduction ${bd.estimatedTaxDeduction!.format()}'
                                : 'Excluded from Net Worth assets',
                            color: tokens.primary,
                            icon: Icons.volunteer_activism_outlined,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilledButton.icon(
                            onPressed: () =>
                                _addValuationDialog(context, ref, inv),
                            icon: const Icon(Icons.update, size: 16),
                            label: const Text('Record Valuation'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/forms/investment?editId=${inv.id}',
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit Details'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final next = inv.status == 'active'
                                  ? 'archived'
                                  : 'active';
                              final ok = await showConfirmDialog(
                                context,
                                title: next == 'archived'
                                    ? 'Archive ${inv.name}?'
                                    : 'Reactivate ${inv.name}?',
                                message: 'Valuation history stays preserved in reports.',
                                confirmLabel: next == 'archived'
                                    ? 'Archive'
                                    : 'Reactivate',
                              );
                              if (ok) {
                                await ref
                                    .read(smartMoneyRepositoryProvider)
                                    .setInvestmentStatus(inv.id, next);
                                await ref
                                    .read(financialSnapshotProvider.notifier)
                                    .refresh();
                              }
                            },
                            icon: Icon(
                              inv.status == 'active'
                                  ? Icons.archive_outlined
                                  : Icons.unarchive_outlined,
                              size: 15,
                            ),
                            label: Text(
                              inv.status == 'active' ? 'Archive' : 'Reactivate',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Projected Maturity / Return (strictly labeled projected)
                if (bd.projectedMaturityValue != null) ...[
                  CompactSectionHeader(
                    title: 'Projected Estimate (Not Market Value)',
                    trailing: StatusBadge(
                      label: 'PROJECTED',
                      color: tokens.warning,
                      icon: Icons.auto_graph,
                    ),
                  ),
                  CompactPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _kvRow(
                          'Projected Total Contributed',
                          bd.projectedTotalContributed!.format(),
                          tokens,
                        ),
                        _kvRow(
                          'Projected Maturity Value',
                          bd.projectedMaturityValue!.format(),
                          tokens,
                          valueColor: tokens.income,
                        ),
                        _kvRow(
                          'Projected Return / Interest',
                          bd.projectedInterestOrReturn!.format(showSign: true),
                          tokens,
                          valueColor: tokens.income,
                        ),
                        if (bd.projectedTaxWithheld != null) ...[
                          _kvRow(
                            'Est. TDS / Tax Withheld',
                            '-${bd.projectedTaxWithheld!.format()}',
                            tokens,
                            valueColor: tokens.expense,
                          ),
                          _kvRow(
                            'Projected After-Tax Return',
                            bd.projectedAfterTaxReturn!.format(showSign: true),
                            tokens,
                            valueColor: tokens.income,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          bd.formulaLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Account & Terms Metadata
                const CompactSectionHeader(title: 'Account & Holding Terms'),
                CompactPanel(
                  child: Column(
                    children: [
                      for (final r in metaRows) _kvRow(r.$1, r.$2, tokens),
                    ],
                  ),
                ),

                // Account-Type Specific Details
                if (detailRows.isNotEmpty) ...[
                  CompactSectionHeader(
                    title: '${inv.effectiveAccountType.label} Specifics',
                  ),
                  CompactPanel(
                    child: Column(
                      children: [
                        for (final r in detailRows) _kvRow(r.$1, r.$2, tokens),
                      ],
                    ),
                  ),
                ],

                // Valuation History
                CompactSectionHeader(
                  title: 'Valuation History (${inv.valuations.length})',
                ),
                if (inv.valuations.isEmpty)
                  const CompactEmptyState(
                    icon: Icons.history,
                    title: 'No valuations recorded',
                    message: 'Add a manual, imported, or verified valuation to track gain/loss and ROI.',
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: inv.valuations.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final v = inv.valuations[i];
                        return ListTile(
                          dense: true,
                          title: Text(
                            v.value.format(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '${v.source.label} • ${df.format(v.valuedAt.toLocal())}${v.notes != null ? ' • ${v.notes}' : ''}',
                            style: const TextStyle(fontSize: 10.5),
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

  Widget _kvRow(
    String label,
    String value,
    SmartMoneyTokens tokens, {
    Color? valueColor,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2.5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor ?? tokens.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _addValuationDialog(
    BuildContext context,
    WidgetRef ref,
    InvestmentEntity inv,
  ) async {
    final valCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var source = ValuationSource.manual;
    var date = DateTime.now();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Add Valuation',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: valCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Value (${inv.currencyCode}) *',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<ValuationSource>(
                initialValue: source,
                decoration: const InputDecoration(
                  labelText: 'Valuation source',
                ),
                items: ValuationSource.values
                    .map(
                      (s) => DropdownMenuItem(value: s, child: Text(s.label)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => source = v ?? source),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final p = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2035),
                  );
                  if (p != null) setState(() => date = p);
                },
                icon: const Icon(Icons.calendar_today, size: 14),
                label: Text(DateFormat('dd MMM yyyy').format(date)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final m = Money.tryParse(valCtrl.text, inv.currencyCode);
                if (m == null || m.isNegative) {
                  setState(() => error = 'Enter a valid amount');
                  return;
                }
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .addInvestmentValuation(
                      investmentId: inv.id,
                      value: m,
                      valuedAt: date,
                      source: source,
                      notes: notesCtrl.text,
                    );
                if (!ctx.mounted) return;
                res.fold(
                  onSuccess: (_) async {
                    await ref
                        .read(financialSnapshotProvider.notifier)
                        .refresh();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  onFailure: (f) => setState(() => error = f.message),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    valCtrl.dispose();
    notesCtrl.dispose();
  }
}
