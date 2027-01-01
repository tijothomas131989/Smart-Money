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
import '../../../core/finance/scaled_decimal.dart';

class LoanDetailPage extends ConsumerWidget {
  const LoanDetailPage({super.key, required this.loanId});
  final String loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Loan Details',
          actions: [
            if (snapAsync.value != null)
              Builder(
                builder: (ctx) {
                  final loan = snapAsync.value!.loans
                      .where((l) => l.id == loanId)
                      .firstOrNull;
                  if (loan == null) return const SizedBox.shrink();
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
                          entityType: 'loan',
                          entityId: loan.id,
                          title: loan.name,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit loan',
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => _editLoanDialog(context, ref, loan),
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
            final loan = snap.loans.where((l) => l.id == loanId).firstOrNull;
            if (loan == null) {
              return Center(
                child: CompactEmptyState(
                  icon: Icons.account_balance_outlined,
                  title: 'Loan not found',
                  message: 'Return to Wealth to view loans.',
                  actionLabel: 'Back',
                  onAction: () => context.go('/wealth'),
                ),
              );
            }
            final pos = FinancialEngine.calculateLoanPosition(loan);
            final schedule = FinancialEngine.generateLoanSchedule(loan);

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
                              loan.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          CurrencyBadge(code: loan.currencyCode),
                          const SizedBox(width: 5),
                          StatusBadge(
                            label: loan.status.label,
                            color: loan.status == LoanStatus.closed
                                ? tokens.income
                                : tokens.warning,
                            icon: loan.status == LoanStatus.closed
                                ? Icons.check_circle_outline
                                : Icons.schedule,
                          ),
                        ],
                      ),
                      Text(
                        '${loan.loanType.label}${loan.institution != null ? ' • ${loan.institution}' : ''} • ${(loan.annualRateBps / 100).toStringAsFixed(2)}% • ${loan.method.label}',
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Outstanding',
                              value: pos.totalOutstanding.format(),
                              valueColor: tokens.expense,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Principal Paid',
                              value: pos.principalPaid.format(),
                              valueColor: tokens.income,
                              subValue: '${pos.progressPercent.toFixed(1)}%',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SummaryMetricTile(
                              label: 'Installment',
                              value: loan.emi.format(),
                              subValue: loan.nextDueDate == null
                                  ? 'Closed'
                                  : 'Due ${DateFormat('dd MMM').format(loan.nextDueDate!.toLocal())}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (pos.progressPercent.toDisplayDouble() / 100)
                            .clamp(0.0, 1.0),
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: [
                          Text(
                            'Interest paid: ${pos.interestPaid.format()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                          Text(
                            'Penalties: ${pos.penaltiesPaid.format()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                          Text(
                            'Fees: ${pos.feesPaid.format()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (loan.status == LoanStatus.active)
                            FilledButton.icon(
                              onPressed: () => context.push(
                                '/forms/loan-repayment?loanId=${loan.id}',
                              ),
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 16,
                              ),
                              label: const Text('Record Repayment'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final next = loan.status == LoanStatus.archived
                                  ? LoanStatus.active
                                  : LoanStatus.archived;
                              final ok = await showConfirmDialog(
                                context,
                                title: next == LoanStatus.archived
                                    ? 'Archive ${loan.name}?'
                                    : 'Reactivate ${loan.name}?',
                                message: 'Repayment history and schedules stay preserved.',
                                confirmLabel: next == LoanStatus.archived
                                    ? 'Archive'
                                    : 'Reactivate',
                              );
                              if (ok) {
                                await ref
                                    .read(smartMoneyRepositoryProvider)
                                    .setLoanStatus(loan.id, next);
                                await ref
                                    .read(financialSnapshotProvider.notifier)
                                    .refresh();
                              }
                            },
                            icon: Icon(
                              loan.status == LoanStatus.archived
                                  ? Icons.unarchive_outlined
                                  : Icons.archive_outlined,
                              size: 15,
                            ),
                            label: Text(
                              loan.status == LoanStatus.archived
                                  ? 'Reactivate'
                                  : 'Archive',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CompactSectionHeader(
                  title: 'Repayment History (${loan.repayments.length})',
                ),
                if (loan.repayments.isEmpty)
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
                      itemCount: loan.repayments.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final r = loan.repayments[i];
                        final reversed = r.status == 'reversed';
                        return ListTile(
                          dense: true,
                          title: Text(
                            r.total.format(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              decoration: reversed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            'P: ${r.principalPart.format()} • I: ${r.interestPart.format()} • Pen: ${r.penaltyPart.format()} • Fee: ${r.feePart.format()} • ${DateFormat(dateFmt).format(r.paidAt.toLocal())}${reversed ? ' • Reversed' : ''}',
                            style: const TextStyle(fontSize: 10),
                          ),
                          trailing: reversed
                              ? null
                              : IconButton(
                                  tooltip: 'Reverse repayment',
                                  icon: Icon(
                                    Icons.undo_rounded,
                                    size: 17,
                                    color: tokens.danger,
                                  ),
                                  onPressed: () async {
                                    final reason = await showReasonDialog(
                                      context,
                                      title: 'Reverse Loan Repayment?',
                                      description: 'Reversing excludes this payment from loan progress and reopens the loan if principal remains.',
                                    );
                                    if (reason == null) return;
                                    final res = await ref
                                        .read(smartMoneyRepositoryProvider)
                                        .reverseLoanRepayment(
                                          id: r.id,
                                          reason: reason,
                                        );
                                    if (!context.mounted) return;
                                    res.fold(
                                      onSuccess: (_) => ref
                                          .read(
                                            financialSnapshotProvider.notifier,
                                          )
                                          .refresh(),
                                      onFailure: (f) =>
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(content: Text(f.message)),
                                          ),
                                    );
                                  },
                                ),
                        );
                      },
                    ),
                  ),
                CompactSectionHeader(
                  title: 'Projected Schedule (${schedule.length} installments)',
                  subtitle: 'Estimate based on ${loan.method.label} terms',
                ),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: schedule.length > 24 ? 24 : schedule.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final s = schedule[i];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 12,
                          child: Text(
                            '${s.installmentNumber}',
                            style: const TextStyle(fontSize: 9.5),
                          ),
                        ),
                        title: Text(
                          '${DateFormat('MMM yyyy').format(s.dueDate)} • Total ${s.totalPayment.format()}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'P: ${s.principalComponent.format()} • I: ${s.interestComponent.format()}',
                          style: const TextStyle(fontSize: 10),
                        ),
                        trailing: Text(
                          s.closingPrincipal.format(),
                          style: TextStyle(
                            fontSize: 11,
                            color: tokens.textSecondary,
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

  Future<void> _editLoanDialog(
    BuildContext context,
    WidgetRef ref,
    LoanEntity loan,
  ) async {
    final nameCtrl = TextEditingController(text: loan.name);
    final instCtrl = TextEditingController(text: loan.institution ?? '');
    final rateCtrl = TextEditingController(
      text: (loan.annualRateBps / 100).toStringAsFixed(2),
    );
    final termCtrl = TextEditingController(text: '${loan.termMonths}');
    final notesCtrl = TextEditingController(text: loan.notes ?? '');
    var type = loan.loanType;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Edit Loan Terms',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Loan name *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<LoanType>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Loan type'),
                  items: LoanType.values
                      .map(
                        (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instCtrl,
                  decoration: const InputDecoration(labelText: 'Lender'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Rate % p.a.',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: termCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Term (months)',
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final rate =
                    ScaledDecimal.tryParse(rateCtrl.text) ?? ScaledDecimal.zero;
                final term = int.tryParse(termCtrl.text) ?? 0;
                if (term <= 0) {
                  setState(() => error = 'Term must be >= 1 month.');
                  return;
                }
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .saveLoan(
                      id: loan.id,
                      name: nameCtrl.text,
                      loanType: type,
                      institution: instCtrl.text,
                      accountId: loan.accountId,
                      personId: loan.personId,
                      householdId: loan.householdId,
                      currencyCode: loan.currencyCode,
                      principal: loan.principal,
                      annualRateBps: (rate.toDisplayDouble() * 100).round(),
                      method: loan.method,
                      accrualFrequency: loan.accrualFrequency,
                      paymentFrequency: loan.paymentFrequency,
                      termMonths: term,
                      startDate: loan.startDate,
                      nextDueDate: loan.nextDueDate,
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
    instCtrl.dispose();
    rateCtrl.dispose();
    termCtrl.dispose();
    notesCtrl.dispose();
  }
}
