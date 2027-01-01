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
import '../../../core/finance/money.dart';

class SharedPeriodDetailPage extends ConsumerWidget {
  const SharedPeriodDetailPage({super.key, required this.periodId});
  final String periodId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Shared Expense Period',
          actions: [
            if (snapAsync.value != null)
              Builder(
                builder: (ctx) {
                  final p = snapAsync.value!.periods
                      .where((x) => x.id == periodId)
                      .firstOrNull;
                  if (p == null) return const SizedBox.shrink();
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
                          entityType: 'shared_period',
                          entityId: p.id,
                          title: p.name,
                        ),
                      ),
                      if (p.status == SharedPeriodStatus.open)
                        IconButton(
                          tooltip: 'Edit period',
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                          onPressed: () => _editPeriodDialog(context, ref, p),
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
            final period = snap.periods
                .where((p) => p.id == periodId)
                .firstOrNull;
            if (period == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.diversity_3_outlined,
                  title: 'Period not found',
                  message: 'Return to Accounts to view active cycles.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/accounts'),
                ),
              );
            }
            final personById = {for (final p in snap.people) p.id: p.name};
            final batches = snap.batches
                .where((b) => b.periodId == period.id)
                .toList();
            final settlements = snap.settlements
                .where((s) => s.periodId == period.id)
                .toList();
            final balances =
                ref.watch(sharedBalancesByPeriodProvider)[period.id] ??
                const [];
            final mainCreditor = balances
                .where((r) => r.dueToReceive.isPositive)
                .firstOrNull;

            var totalSpent = Money.zero(period.currencyCode);
            for (final b in batches.where((x) => x.status != 'reversed')) {
              totalSpent += b.total;
            }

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
                              period.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          CurrencyBadge(code: period.currencyCode),
                          const SizedBox(width: 5),
                          StatusBadge(
                            label: period.status.label,
                            color: period.status == SharedPeriodStatus.open
                                ? tokens.income
                                : tokens.textSecondary,
                            icon: period.status == SharedPeriodStatus.open
                                ? Icons.lock_open
                                : Icons.lock_outline,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${DateFormat(dateFmt).format(period.startDate.toLocal())} – ${DateFormat(dateFmt).format(period.endDate.toLocal())} • Period total: ${totalSpent.format()}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (period.status == SharedPeriodStatus.open)
                            FilledButton.icon(
                              onPressed: () => context.push(
                                '/forms/shared-purchase?periodId=${period.id}',
                              ),
                              icon: const Icon(
                                Icons.add_shopping_cart,
                                size: 15,
                              ),
                              label: const Text('Add Purchase'),
                            ),
                          FilledButton.tonalIcon(
                            onPressed: () => context.push(
                              '/forms/settlement?periodId=${period.id}',
                            ),
                            icon: const Icon(
                              Icons.handshake_outlined,
                              size: 15,
                            ),
                            label: const Text('Record Settlement'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final next =
                                  period.status == SharedPeriodStatus.open
                                  ? SharedPeriodStatus.closed
                                  : SharedPeriodStatus.open;
                              final ok = await showConfirmDialog(
                                context,
                                title: next == SharedPeriodStatus.closed
                                    ? 'Close period?'
                                    : 'Reopen period?',
                                message: next == SharedPeriodStatus.closed
                                    ? 'Closing freezes new purchases in this cycle while keeping full history and allowing settlements.'
                                    : 'Reopening allows new purchase batches in this cycle.',
                                confirmLabel: next == SharedPeriodStatus.closed
                                    ? 'Close'
                                    : 'Reopen',
                              );
                              if (ok) {
                                await ref
                                    .read(smartMoneyRepositoryProvider)
                                    .setSharedPeriodStatus(period.id, next);
                                await ref
                                    .read(financialSnapshotProvider.notifier)
                                    .refresh();
                              }
                            },
                            icon: Icon(
                              period.status == SharedPeriodStatus.open
                                  ? Icons.lock_outline
                                  : Icons.lock_open,
                              size: 15,
                            ),
                            label: Text(
                              period.status == SharedPeriodStatus.open
                                  ? 'Close Cycle'
                                  : 'Reopen',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                CompactSectionHeader(
                  title: 'Participant Balances (${balances.length})',
                  subtitle: 'Reconciled across all purchases and repayments',
                ),
                if (balances.isEmpty)
                  const CompactEmptyState(
                    icon: Icons.people_outline,
                    title: 'No shared activity yet',
                    message: 'Add a shared purchase batch to calculate each person’s share.',
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: balances.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final row = balances[i];
                        final name = personById[row.personId] ?? 'Person';
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  StatusBadge.fromSettlement(ctx, row.status),
                                  if (row.outstandingOwed.isPositive &&
                                      mainCreditor != null &&
                                      mainCreditor.personId !=
                                          row.personId) ...[
                                    const SizedBox(width: 6),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: () {
                                        final amt = row.outstandingOwed
                                            .toPlainString();
                                        context.push(
                                          '/forms/settlement?periodId=${period.id}&from=${row.personId}&to=${mainCreditor.personId}&amount=$amt',
                                        );
                                      },
                                      child: const Text(
                                        'Settle',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    'Share: ${row.allocatedShare.format()}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    'Paid: ${row.paidAsMerchant.format()}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                  if (row.repaidByPerson.isPositive)
                                    Text(
                                      'Repaid: ${row.repaidByPerson.format()}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: tokens.transfer,
                                      ),
                                    ),
                                  if (row.outstandingOwed.isPositive)
                                    Text(
                                      'Owes: ${row.outstandingOwed.format()}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.expense,
                                      ),
                                    ),
                                  if (row.dueToReceive.isPositive)
                                    Text(
                                      'Due to receive: ${row.dueToReceive.format()}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.income,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                CompactSectionHeader(
                  title: 'Purchase Batches (${batches.length})',
                ),
                if (batches.isEmpty)
                  Text(
                    'No purchases recorded in this period yet.',
                    style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: batches.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final b = batches[i];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.shopping_bag_outlined,
                            size: 19,
                          ),
                          title: Text(
                            b.description,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              decoration: b.status == 'reversed'
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            'Paid by ${personById[b.payerPersonId] ?? '?'} • ${b.items.length} item(s) • ${DateFormat(dateFmt).format(b.occurredAt.toLocal())}',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          trailing: Text(
                            b.total.format(),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => context.push('/shared/batches/${b.id}'),
                        );
                      },
                    ),
                  ),

                CompactSectionHeader(
                  title: 'Settlements (${settlements.length})',
                ),
                if (settlements.isEmpty)
                  Text(
                    'No repayments recorded yet.',
                    style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: settlements.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final s = settlements[i];
                        final reversed = s.status == 'reversed';
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.handshake_outlined,
                            size: 19,
                            color: reversed
                                ? tokens.textSecondary
                                : tokens.transfer,
                          ),
                          title: Text(
                            '${personById[s.fromPersonId] ?? '?'} → ${personById[s.toPersonId] ?? '?'}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              decoration: reversed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            '${DateFormat(dateFmt).format(s.settledAt.toLocal())}${reversed ? ' • Reversed' : ''}${s.notes != null ? ' • ${s.notes}' : ''}',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          trailing: Text(
                            s.amount.format(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: reversed
                                  ? tokens.textSecondary
                                  : tokens.transfer,
                            ),
                          ),
                          onTap: () =>
                              context.push('/shared/settlements/${s.id}'),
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

  Future<void> _editPeriodDialog(
    BuildContext context,
    WidgetRef ref,
    SharedExpensePeriodEntity period,
  ) async {
    final nameCtrl = TextEditingController(text: period.name);
    final notesCtrl = TextEditingController(text: period.notes ?? '');
    var start = period.startDate.toLocal();
    var end = period.endDate.toLocal();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Edit Shared Period',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Period name *',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: ctx,
                          initialDate: start,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) setState(() => start = p);
                      },
                      child: Text(
                        'From ${DateFormat('dd MMM').format(start)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: ctx,
                          initialDate: end,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) setState(() => end = p);
                      },
                      child: Text(
                        'To ${DateFormat('dd MMM').format(end)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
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
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .saveSharedPeriod(
                      id: period.id,
                      name: nameCtrl.text,
                      householdId: period.householdId,
                      currencyCode: period.currencyCode,
                      startDate: start,
                      endDate: end,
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
    notesCtrl.dispose();
  }
}
