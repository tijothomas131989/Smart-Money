import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';

class AccountDetailPage extends ConsumerWidget {
  const AccountDetailPage({super.key, required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Account Details'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final acc = snap.accounts
                .where((a) => a.id == accountId)
                .firstOrNull;
            if (acc == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Account not found',
                  message: 'This account may have been removed.',
                  actionLabel: 'Back to Accounts',
                  onAction: () => context.go('/accounts'),
                ),
              );
            }

            final balance = FinancialEngine.calculateAccountBalance(
              account: acc,
              allTransactions: snap.transactions,
            );
            final ledger = snap.transactions
                .where(
                  (t) =>
                      t.sourceAccountId == acc.id ||
                      t.destinationAccountId == acc.id,
                )
                .toList();
            final catById = {for (final c in snap.categories) c.id: c.name};
            final personById = {for (final p in snap.people) p.id: p.name};
            final owners = acc.ownerPersonIds
                .map((id) => personById[id] ?? id)
                .join(', ');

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
                              acc.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          CurrencyBadge(code: acc.currencyCode),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          acc.type.label,
                          if (acc.institution != null) acc.institution!,
                          if (owners.isNotEmpty) 'Owner: $owners',
                          acc.status.label,
                        ].join(' • '),
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SummaryMetricTile(
                              label: acc.type.isLiability
                                  ? 'Current Liability'
                                  : 'Current Balance',
                              value: balance.currentBalance.format(),
                              valueColor: acc.type.isLiability
                                  ? tokens.expense
                                  : tokens.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Opening',
                              value: balance.openingBalance.format(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Inflows',
                              value: balance.totalInflows.format(),
                              valueColor: tokens.income,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Outflows',
                              value: balance.totalOutflows.format(),
                              valueColor: tokens.expense,
                            ),
                          ),
                          if (balance.availableCredit != null) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: SummaryMetricTile(
                                label: 'Avail. Credit',
                                value: balance.availableCredit!.format(),
                                valueColor: tokens.income,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.push(
                              '/forms/transaction?type=expense&accountId=${acc.id}',
                            ),
                            icon: const Icon(Icons.remove, size: 15),
                            label: const Text('Expense'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => context.push(
                              '/forms/transaction?type=income&accountId=${acc.id}',
                            ),
                            icon: const Icon(Icons.add, size: 15),
                            label: const Text('Income'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/forms/transaction?type=transfer&accountId=${acc.id}',
                            ),
                            icon: const Icon(Icons.swap_horiz, size: 15),
                            label: const Text('Transfer'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final nextStatus =
                                  acc.status == AccountStatus.active
                                  ? AccountStatus.archived
                                  : AccountStatus.active;
                              final ok = await showConfirmDialog(
                                context,
                                title:
                                    '${nextStatus == AccountStatus.archived ? 'Archive' : 'Reactivate'} ${acc.name}?',
                                message: nextStatus == AccountStatus.archived
                                    ? 'Historical transactions and reports remain preserved.'
                                    : 'The account will appear in active lists again.',
                                confirmLabel:
                                    nextStatus == AccountStatus.archived
                                    ? 'Archive'
                                    : 'Reactivate',
                              );
                              if (ok) {
                                await ref
                                    .read(smartMoneyRepositoryProvider)
                                    .setAccountStatus(acc.id, nextStatus);
                                await ref
                                    .read(financialSnapshotProvider.notifier)
                                    .refresh();
                              }
                            },
                            icon: Icon(
                              acc.status == AccountStatus.active
                                  ? Icons.archive_outlined
                                  : Icons.unarchive_outlined,
                              size: 15,
                            ),
                            label: Text(
                              acc.status == AccountStatus.active
                                  ? 'Archive'
                                  : 'Reactivate',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CompactSectionHeader(
                  title: 'Account Ledger (${ledger.length})',
                  subtitle:
                      'Replayed live from opening balance + posted records',
                ),
                if (ledger.isEmpty)
                  const CompactEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No ledger entries yet',
                    message: 'Record income, an expense or transfer using the buttons above.',
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: ledger.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final tx = ledger[i];
                        return TransactionListRow(
                          tx: tx,
                          categoryLabel: catById[tx.categoryId],
                          onTap: () => context.push('/transactions/${tx.id}'),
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
