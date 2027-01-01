import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/change_history_sheet.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';

class SettlementDetailPage extends ConsumerWidget {
  const SettlementDetailPage({super.key, required this.settlementId});
  final String settlementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Settlement Details',
          actions: [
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
                entityType: 'settlement',
                entityId: settlementId,
                title: 'Settlement',
              ),
            ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final s = snap.settlements
                .where((x) => x.id == settlementId)
                .firstOrNull;
            if (s == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.handshake_outlined,
                  title: 'Settlement not found',
                  message: 'Return to Accounts to view shared cycles.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/accounts'),
                ),
              );
            }
            final personById = {for (final p in snap.people) p.id: p.name};
            final period = snap.periods
                .where((p) => p.id == s.periodId)
                .firstOrNull;
            final accById = {for (final a in snap.accounts) a.id: a.name};
            final reversed = s.status == 'reversed';

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  useSelectedGradient: true,
                  child: Column(
                    children: [
                      Text(
                        '${personById[s.fromPersonId] ?? 'Payer'} → ${personById[s.toPersonId] ?? 'Recipient'}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.amount.format(),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: reversed
                              ? tokens.textSecondary
                              : tokens.transfer,
                          decoration: reversed
                              ? TextDecoration.lineThrough
                              : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          StatusBadge(
                            label: reversed ? 'Reversed' : 'Receivable cleared',
                            color: reversed ? tokens.danger : tokens.transfer,
                            icon: reversed
                                ? Icons.undo
                                : Icons.handshake_outlined,
                          ),
                          CurrencyBadge(code: s.amount.currencyCode),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                CompactPanel(
                  child: Column(
                    children: [
                      _Row(
                        'Date',
                        DateFormat(dateFmt).format(s.settledAt.toLocal()),
                      ),
                      if (period != null) _Row('Shared period', period.name),
                      if (s.destinationAccountId != null)
                        _Row(
                          'Deposited to',
                          accById[s.destinationAccountId] ?? 'Account',
                        ),
                      _Row(
                        'Accounting impact',
                        'Clears receivable (NOT new income)',
                      ),
                      if (s.notes != null) _Row('Notes', s.notes!),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/shared/periods/${s.periodId}'),
                      icon: const Icon(Icons.date_range, size: 15),
                      label: const Text('Open Period'),
                    ),
                    if (s.linkedTransactionId != null)
                      OutlinedButton.icon(
                        onPressed: () => context.push(
                          '/transactions/${s.linkedTransactionId}',
                        ),
                        icon: const Icon(Icons.receipt_long, size: 15),
                        label: const Text('Linked Account Entry'),
                      ),
                  ],
                ),
                if (!reversed) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.danger,
                    ),
                    onPressed: () async {
                      final reason = await showReasonDialog(
                        context,
                        title: 'Reverse Settlement?',
                        description: 'This restores the participant’s unpaid balance and reverses any linked account entry.',
                      );
                      if (reason == null) return;
                      final res = await ref
                          .read(smartMoneyRepositoryProvider)
                          .reverseSettlement(id: s.id, reason: reason);
                      if (!context.mounted) return;
                      res.fold(
                        onSuccess: (_) => ref
                            .read(financialSnapshotProvider.notifier)
                            .refresh(),
                        onFailure: (f) => ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(f.message))),
                      );
                    },
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text('Reverse Settlement (keeps audit trail)'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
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
