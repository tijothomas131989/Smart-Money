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
                            _editInvestmentDialog(context, ref, inv),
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
            final roiColor = perf.roiPercent == null
                ? tokens.textSecondary
                : (perf.roiPercent!.isNegative
                      ? tokens.expense
                      : tokens.income);

            return ListView(
              padding: const EdgeInsets.all(10),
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
                        inv.groupType.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                      if (inv.notes != null)
                        Text(
                          inv.notes!,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Invested',
                              value: perf.invested.format(),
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
                              label: 'ROI',
                              value: perf.roiPercent == null
                                  ? '—'
                                  : '${perf.roiPercent!.isNegative ? '' : '+'}${perf.roiPercent!.toFixed(2)}%',
                              valueColor: roiColor,
                              subValue: perf.gainLoss?.format(showSign: true),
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
                            '${v.source.label} • ${DateFormat(dateFmt).format(v.valuedAt.toLocal())}${v.notes != null ? ' • ${v.notes}' : ''}',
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

  Future<void> _editInvestmentDialog(
    BuildContext context,
    WidgetRef ref,
    InvestmentEntity inv,
  ) async {
    final nameCtrl = TextEditingController(text: inv.name);
    final investedCtrl = TextEditingController(
      text: inv.investedAmount.toPlainString(),
    );
    final notesCtrl = TextEditingController(text: inv.notes ?? '');
    var group = inv.groupType;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Edit Investment',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Name *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<InvestmentGroup>(
                  initialValue: group,
                  decoration: const InputDecoration(labelText: 'Grouping'),
                  items: InvestmentGroup.values
                      .map(
                        (g) => DropdownMenuItem(value: g, child: Text(g.label)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => group = v ?? group),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: investedCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Invested principal (${inv.currencyCode}) *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final m = Money.tryParse(investedCtrl.text, inv.currencyCode);
                if (m == null || m.isNegative) {
                  setState(() => error = 'Enter a valid invested amount.');
                  return;
                }
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .saveInvestment(
                      id: inv.id,
                      name: nameCtrl.text,
                      groupType: group,
                      accountId: inv.accountId,
                      personId: inv.personId,
                      householdId: inv.householdId,
                      currencyCode: inv.currencyCode,
                      investedAmount: m,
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
    nameCtrl.dispose();
    investedCtrl.dispose();
    notesCtrl.dispose();
  }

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
