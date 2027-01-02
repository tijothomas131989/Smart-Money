import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/change_history_sheet.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';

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
        appBar: SmartMoneySecondaryAppBar(
          title: 'Account Details',
          actions: [
            if (snapAsync.value != null)
              Builder(
                builder: (ctx) {
                  final acc = snapAsync.value!.accounts
                      .where((a) => a.id == accountId)
                      .firstOrNull;
                  if (acc == null) return const SizedBox.shrink();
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
                          entityType: 'account',
                          entityId: acc.id,
                          title: acc.name,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit account',
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => _openEditAccountSheet(
                          context,
                          ref,
                          snapAsync.value!,
                          acc,
                        ),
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
                      if (acc.notes != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          acc.notes!,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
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
                if (acc.currencyCode != ref.watch(reportingCurrencyProvider))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.transfer.withValues(
                          alpha: tokens.isDark ? 0.16 : 0.08,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tokens.transfer.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.public_rounded,
                            size: 15,
                            color: tokens.transfer,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Managed separately in ${acc.currencyCode} — excluded from your main ${ref.watch(reportingCurrencyProvider)} Transactions feed.',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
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
                        final String? fxLabel =
                            tx.type == TransactionType.transfer &&
                                (tx.sourceAccountId == null ||
                                    tx.destinationAccountId == null)
                            ? (tx.sourceAccountId == acc.id
                                  ? 'FX Transfer Out'
                                  : 'FX Transfer In')
                            : null;
                        return TransactionListRow(
                          tx: tx,
                          accountLabel: fxLabel,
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

  Future<void> _openEditAccountSheet(
    BuildContext context,
    WidgetRef ref,
    FinancialSnapshot snap,
    AccountEntity acc,
  ) async {
    final nameCtrl = TextEditingController(text: acc.name);
    final instCtrl = TextEditingController(text: acc.institution ?? '');
    final openingCtrl = TextEditingController(
      text: acc.openingBalance.toPlainString(),
    );
    final limitCtrl = TextEditingController(
      text: acc.creditLimit?.toPlainString() ?? '',
    );
    final notesCtrl = TextEditingController(text: acc.notes ?? '');
    var type = acc.type;
    String? householdId = acc.householdId;
    final owners = {...acc.ownerPersonIds};
    String? error;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            MediaQuery.viewInsetsOf(ctx).bottom + 14,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Edit Account (${acc.currencyCode})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Account name *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<AccountType>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Account type'),
                  items: AccountType.values
                      .map(
                        (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Institution / platform (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: openingCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: type == AccountType.creditCard
                              ? 'Opening debt owed'
                              : 'Opening balance',
                        ),
                      ),
                    ),
                    if (type == AccountType.creditCard) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: limitCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Credit limit',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (snap.people.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Owner(s)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final p in snap.people)
                        FilterChip(
                          label: Text(p.name),
                          selected: owners.contains(p.id),
                          onSelected: (sel) => setState(() {
                            if (sel) {
                              owners.add(p.id);
                            } else {
                              owners.remove(p.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                if (snap.households.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: householdId,
                    decoration: const InputDecoration(
                      labelText: 'Household link (optional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('None (personal)'),
                      ),
                      for (final h in snap.households)
                        DropdownMenuItem(value: h.id, child: Text(h.name)),
                    ],
                    onChanged: (v) => setState(() => householdId = v),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final opening = Money.tryParse(
                              openingCtrl.text,
                              acc.currencyCode,
                            );
                            if (opening == null) {
                              setState(
                                () => error = 'Enter a valid opening amount.',
                              );
                              return;
                            }
                            final limit = limitCtrl.text.trim().isEmpty
                                ? null
                                : Money.tryParse(
                                    limitCtrl.text,
                                    acc.currencyCode,
                                  );
                            setState(() {
                              saving = true;
                              error = null;
                            });
                            final res = await ref
                                .read(smartMoneyRepositoryProvider)
                                .saveAccount(
                                  id: acc.id,
                                  name: nameCtrl.text,
                                  type: type,
                                  institution: instCtrl.text,
                                  currencyCode: acc.currencyCode,
                                  openingBalance: opening,
                                  creditLimit: limit,
                                  householdId: householdId,
                                  ownerPersonIds: owners.toList(),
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
                              onFailure: (f) => setState(() {
                                saving = false;
                                error = f.message;
                              }),
                            );
                          },
                    child: Text(saving ? 'Saving...' : 'Save Changes'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    instCtrl.dispose();
    openingCtrl.dispose();
    limitCtrl.dispose();
    notesCtrl.dispose();
  }
}
