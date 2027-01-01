import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/financial_engine.dart';

class LoanDetailPage extends ConsumerWidget {
  const LoanDetailPage({super.key, required this.loanId});
  final String loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Loan Details'),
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
                      FilledButton.icon(
                        onPressed: () => context.push(
                          '/forms/loan-repayment?loanId=${loan.id}',
                        ),
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Record Repayment'),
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
                        return ListTile(
                          dense: true,
                          title: Text(
                            r.total.format(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            'P: ${r.principalPart.format()} • I: ${r.interestPart.format()} • Pen: ${r.penaltyPart.format()} • Fee: ${r.feePart.format()} • ${DateFormat('dd MMM yyyy').format(r.paidAt.toLocal())}',
                            style: const TextStyle(fontSize: 10),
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
}
