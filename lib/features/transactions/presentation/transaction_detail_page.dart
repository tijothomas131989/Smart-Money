import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class TransactionDetailPage extends ConsumerWidget {
  const TransactionDetailPage({super.key, required this.transactionId});
  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Transaction Details'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final tx = snap.transactions
                .where((t) => t.id == transactionId)
                .firstOrNull;
            if (tx == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Transaction not found',
                  message: 'This record may not exist.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/transactions'),
                ),
              );
            }
            final accById = {for (final a in snap.accounts) a.id: a.name};
            final catById = {for (final c in snap.categories) c.id: c.name};
            final personById = {for (final p in snap.people) p.id: p.name};
            final hhById = {for (final h in snap.households) h.id: h.name};

            final color = switch (tx.type) {
              TransactionType.income =>
                tx.linkedSettlementId != null ? tokens.transfer : tokens.income,
              TransactionType.expense => tokens.expense,
              TransactionType.transfer => tokens.transfer,
            };

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  useSelectedGradient: true,
                  child: Column(
                    children: [
                      Text(
                        tx.description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tx.amount.format(
                          showSign: tx.type != TransactionType.transfer,
                        ),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: tx.isReversed ? tokens.textSecondary : color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          decoration: tx.isReversed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        alignment: WrapAlignment.center,
                        children: [
                          StatusBadge(
                            label: tx.type.label,
                            color: color,
                            icon: Icons.receipt_outlined,
                          ),
                          CurrencyBadge(code: tx.amount.currencyCode),
                          if (tx.linkedSettlementId != null)
                            StatusBadge(
                              label: 'Settlement (not income)',
                              color: tokens.transfer,
                              icon: Icons.handshake_outlined,
                            ),
                          if (tx.linkedBatchId != null)
                            StatusBadge(
                              label: 'Shared batch',
                              color: tokens.secondary,
                              icon: Icons.diversity_3,
                            ),
                          if (tx.isReversed)
                            StatusBadge(
                              label: 'Reversed',
                              color: tokens.danger,
                              icon: Icons.undo,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                CompactPanel(
                  child: Column(
                    children: [
                      _DetailRow(
                        'Date & time',
                        DateFormat('dd MMM yyyy, hh:mm a')
                            .format(tx.occurredAt.toLocal()),
                      ),
                      if (tx.categoryId != null)
                        _DetailRow(
                          'Category',
                          catById[tx.categoryId] ?? tx.categoryId!,
                        ),
                      if (tx.sourceAccountId != null)
                        _DetailRow(
                          'Source account',
                          accById[tx.sourceAccountId] ?? tx.sourceAccountId!,
                        ),
                      if (tx.destinationAccountId != null)
                        _DetailRow(
                          'Destination account',
                          accById[tx.destinationAccountId] ??
                              tx.destinationAccountId!,
                        ),
                      if (tx.personId != null)
                        _DetailRow(
                          'Person',
                          personById[tx.personId] ?? tx.personId!,
                        ),
                      if (tx.householdId != null)
                        _DetailRow(
                          'Household',
                          hhById[tx.householdId] ?? tx.householdId!,
                        ),
                      if (tx.notes != null) _DetailRow('Notes', tx.notes!),
                      if (tx.reversalReason != null)
                        _DetailRow('Reversal reason', tx.reversalReason!),
                    ],
                  ),
                ),
                if (tx.items.isNotEmpty) ...[
                  CompactSectionHeader(
                    title: 'Linked Purchase Items (${tx.items.length})',
                  ),
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: tx.items.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final it = tx.items[i];
                        return ListTile(
                          dense: true,
                          title: Text(
                            it.name,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${it.quantity.toCompactString()} ${it.unit} × ${it.unitPrice.format()}',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          trailing: Text(
                            it.total.format(),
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
                if (tx.linkedBatchId != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/shared/batches/${tx.linkedBatchId}'),
                    icon: const Icon(Icons.diversity_3, size: 16),
                    label: const Text('Open Shared Purchase Breakdown'),
                  ),
                ],
                if (!tx.isReversed) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.danger,
                    ),
                    onPressed: () => _reverseDialog(context, ref, tx),
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text(
                      'Reverse Transaction (keeps audit trail)',
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _reverseDialog(
    BuildContext context,
    WidgetRef ref,
    TransactionEntity tx,
  ) async {
    final reasonCtrl = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Reverse Transaction?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Smart Money preserves financial history. Reversing excludes this record from balances and records your reason in the audit log.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: 'Reason for reversal *',
                  errorText: error,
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
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .reverseTransaction(id: tx.id, reason: reasonCtrl.text);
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
              child: const Text('Reverse'),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
