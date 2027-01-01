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
import '../../../core/finance/repository_contract.dart';

class TransactionDetailPage extends ConsumerWidget {
  const TransactionDetailPage({super.key, required this.transactionId});
  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Transaction Details',
          actions: [
            if (snapAsync.value != null)
              Builder(
                builder: (ctx) {
                  final tx = snapAsync.value!.transactions
                      .where((t) => t.id == transactionId)
                      .firstOrNull;
                  if (tx == null) return const SizedBox.shrink();
                  final isEditable =
                      !tx.isReversed &&
                      tx.linkedBatchId == null &&
                      tx.linkedSettlementId == null &&
                      tx.linkedLoanRepaymentId == null;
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
                          entityType: 'transaction',
                          entityId: tx.id,
                          title: tx.description,
                        ),
                      ),
                      if (isEditable)
                        IconButton(
                          tooltip: 'Edit transaction',
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                          onPressed: () => _openEditSheet(
                            context,
                            ref,
                            snapAsync.value!,
                            tx,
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
                        DateFormat('$dateFmt, hh:mm a')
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
                if (tx.linkedSettlementId != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => context.push(
                      '/shared/settlements/${tx.linkedSettlementId}',
                    ),
                    icon: const Icon(Icons.handshake_outlined, size: 16),
                    label: const Text('Open Settlement Details'),
                  ),
                ],
                if (!tx.isReversed) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.danger,
                    ),
                    onPressed: () async {
                      final reason = await showReasonDialog(
                        context,
                        title: 'Reverse Transaction?',
                        description: 'Smart Money preserves financial history. Reversing excludes this record from balances and records your reason in the audit log.',
                      );
                      if (reason == null) return;
                      final res = await ref
                          .read(smartMoneyRepositoryProvider)
                          .reverseTransaction(id: tx.id, reason: reason);
                      if (!context.mounted) return;
                      res.fold(
                        onSuccess: (_) async {
                          await ref
                              .read(financialSnapshotProvider.notifier)
                              .refresh();
                        },
                        onFailure: (f) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(f.message)));
                        },
                      );
                    },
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

  Future<void> _openEditSheet(
    BuildContext context,
    WidgetRef ref,
    FinancialSnapshot snap,
    TransactionEntity tx,
  ) async {
    final amountCtrl = TextEditingController(text: tx.amount.toPlainString());
    final descCtrl = TextEditingController(text: tx.description);
    final notesCtrl = TextEditingController(text: tx.notes ?? '');
    var date = tx.occurredAt.toLocal();
    String? catId = tx.categoryId;
    String? srcId = tx.sourceAccountId;
    String? dstId = tx.destinationAccountId;
    String? error;
    var saving = false;

    final cats = snap.categories
        .where(
          (c) =>
              !c.isArchived &&
              ((tx.type == TransactionType.income &&
                      c.kind == CategoryKind.income) ||
                  (tx.type == TransactionType.expense &&
                      c.kind == CategoryKind.expense)),
        )
        .toList();
    final sameCurrAccounts = snap.accounts
        .where((a) => a.currencyCode == tx.amount.currencyCode)
        .toList();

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
                  'Edit ${tx.type.label} (${tx.amount.currencyCode})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Amount (${tx.amount.currencyCode}) *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description *'),
                ),
                const SizedBox(height: 8),
                if (tx.type != TransactionType.income)
                  DropdownButtonFormField<String?>(
                    initialValue: srcId,
                    decoration: const InputDecoration(
                      labelText: 'Source account',
                    ),
                    items: sameCurrAccounts
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text(a.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => srcId = v),
                  ),
                if (tx.type == TransactionType.transfer)
                  const SizedBox(height: 8),
                if (tx.type != TransactionType.expense)
                  DropdownButtonFormField<String?>(
                    initialValue: dstId,
                    decoration: const InputDecoration(
                      labelText: 'Destination account',
                    ),
                    items: sameCurrAccounts
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text(a.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => dstId = v),
                  ),
                if (tx.type != TransactionType.transfer) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: catId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Uncategorized'),
                      ),
                      for (final c in cats)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setState(() => catId = v),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setState(() => date = picked);
                  },
                  icon: const Icon(Icons.calendar_today, size: 14),
                  label: Text(DateFormat('dd MMM yyyy').format(date)),
                ),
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
                            final m = Money.tryParse(
                              amountCtrl.text,
                              tx.amount.currencyCode,
                            );
                            if (m == null || !m.isPositive) {
                              setState(
                                () => error = 'Enter a positive amount.',
                              );
                              return;
                            }
                            setState(() {
                              saving = true;
                              error = null;
                            });
                            final res = await ref
                                .read(smartMoneyRepositoryProvider)
                                .updateTransaction(
                                  id: tx.id,
                                  amount: m,
                                  occurredAt: date,
                                  categoryId: catId,
                                  sourceAccountId: srcId,
                                  destinationAccountId: dstId,
                                  personId: tx.personId,
                                  householdId: tx.householdId,
                                  description: descCtrl.text,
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
    amountCtrl.dispose();
    descCtrl.dispose();
    notesCtrl.dispose();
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
