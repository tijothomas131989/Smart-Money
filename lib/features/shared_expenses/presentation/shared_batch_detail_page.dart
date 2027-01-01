import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';

class SharedBatchDetailPage extends ConsumerWidget {
  const SharedBatchDetailPage({super.key, required this.batchId});
  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(
          title: 'Shared Purchase Details',
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final batch = snap.batches
                .where((b) => b.id == batchId)
                .firstOrNull;
            if (batch == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Batch not found',
                  message: 'Return to Accounts to inspect shared cycles.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/accounts'),
                ),
              );
            }
            final personById = {for (final p in snap.people) p.id: p.name};
            final accById = {for (final a in snap.accounts) a.id: a.name};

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
                              batch.description,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            batch.total.format(),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: tokens.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Paid by ${personById[batch.payerPersonId] ?? '?'} via ${accById[batch.paymentAccountId] ?? 'Account'} • ${DateFormat('dd MMM yyyy').format(batch.occurredAt.toLocal())}',
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/transactions/${batch.linkedTransactionId}',
                            ),
                            icon: const Icon(Icons.receipt_long, size: 15),
                            label: const Text('Linked Payer Tx'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/shared/periods/${batch.periodId}',
                            ),
                            icon: const Icon(Icons.date_range, size: 15),
                            label: const Text('Open Period'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CompactSectionHeader(
                  title: 'Item & Participant Breakdown (${batch.items.length})',
                ),
                for (final item in batch.items)
                  CompactPanel(
                    margin: const EdgeInsets.only(bottom: 7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              item.total.format(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${item.quantity.toCompactString()} × ${item.unitPrice.format()} • ${item.allocationMethod.label}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                        const Divider(height: 10),
                        for (final part in item.participants)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    personById[part.personId] ?? 'Person',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                if (part.roundingAdjustmentMinor != BigInt.zero)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Text(
                                      '(rounding ${part.roundingAdjustmentMinor > BigInt.zero ? '+' : ''}${part.roundingAdjustmentMinor})',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: tokens.warning,
                                      ),
                                    ),
                                  ),
                                Text(
                                  part.allocated.format(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                CompactSectionHeader(title: 'Batch Allocation Totals'),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: batch.allocations.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final a = batch.allocations[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          '${personById[a.personId] ?? 'Person'}${a.isPayer ? ' (payer)' : ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: a.roundingAdjustmentMinor != BigInt.zero
                            ? Text(
                                'Includes ${a.roundingAdjustmentMinor} minor rounding adjustment',
                                style: const TextStyle(fontSize: 10),
                              )
                            : null,
                        trailing: Text(
                          a.allocated.format(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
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
