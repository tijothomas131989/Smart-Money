import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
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

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Shared Expense Period'),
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
                        '${DateFormat('dd MMM yyyy').format(period.startDate.toLocal())} – ${DateFormat('dd MMM yyyy').format(period.endDate.toLocal())} • Period total: ${totalSpent.format()}',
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
                            'Paid by ${personById[b.payerPersonId] ?? '?'} • ${b.items.length} item(s) • ${DateFormat('dd MMM').format(b.occurredAt.toLocal())}',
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
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.handshake_outlined,
                            size: 19,
                            color: tokens.transfer,
                          ),
                          title: Text(
                            '${personById[s.fromPersonId] ?? '?'} → ${personById[s.toPersonId] ?? '?'}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${DateFormat('dd MMM yyyy').format(s.settledAt.toLocal())}${s.notes != null ? ' • ${s.notes}' : ''}',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          trailing: Text(
                            s.amount.format(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.transfer,
                            ),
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
}
