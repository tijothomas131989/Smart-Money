import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';

class WealthPage extends ConsumerStatefulWidget {
  const WealthPage({super.key});

  @override
  ConsumerState<WealthPage> createState() => _WealthPageState();
}

class _WealthPageState extends ConsumerState<WealthPage> {
  int _tab = 0; // 0 = Investments, 1 = Loans

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final reporting = ref.watch(reportingCurrencyProvider);

    return snapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: CompactErrorState(message: '$e')),
      data: (snap) {
        final invPerfs = ref.watch(investmentPerformancesProvider);
        final loanPositions = ref.watch(loanPositionsProvider);

        var totalInvested = BigInt.zero;
        var totalCurrentVal = BigInt.zero;
        for (final p in invPerfs.where(
          (x) =>
              x.investment.currencyCode == reporting && !x.investment.isCharity,
        )) {
          totalInvested += p.invested.minorUnits;
          totalCurrentVal += (p.currentValue ?? p.invested).minorUnits;
        }
        var totalLoanOutstanding = BigInt.zero;
        for (final lp in loanPositions.where(
          (x) =>
              x.loan.status == LoanStatus.active &&
              x.loan.currencyCode == reporting,
        )) {
          totalLoanOutstanding += lp.totalOutstanding.minorUnits;
        }

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Investments ($reporting)',
                      value: Money.fromMinor(
                        totalCurrentVal,
                        reporting,
                      ).format(),
                      subValue:
                          'Invested ${Money.fromMinor(totalInvested, reporting).format()}',
                      valueColor: tokens.income,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Loan Liability ($reporting)',
                      value: Money.fromMinor(
                        totalLoanOutstanding,
                        reporting,
                      ).format(),
                      subValue:
                          '${loanPositions.where((l) => l.loan.status == LoanStatus.active).length} active loan(s)',
                      valueColor: tokens.expense,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.show_chart, size: 15),
                    label: Text('Investments (${invPerfs.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.account_balance, size: 15),
                    label: Text('Loans (${loanPositions.length})'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
              const SizedBox(height: 8),
              if (_tab == 0) ...[
                CompactSectionHeader(
                  title: 'Holdings & Charity',
                  subtitle: 'Valuations are separate from available cash',
                  trailing: FilledButton.icon(
                    onPressed: () => context.push('/forms/investment'),
                    icon: const Icon(Icons.add, size: 15),
                    label: const Text('Add'),
                  ),
                ),
                if (invPerfs.isEmpty)
                  CompactEmptyState(
                    icon: Icons.show_chart_rounded,
                    title: 'No investments recorded',
                    message: 'Track profitable ventures, shares, crypto/Bitcoin, other holdings and charity contributions.',
                    actionLabel: 'Add Investment',
                    onAction: () => context.push('/forms/investment'),
                  )
                else
                  for (final group in InvestmentGroup.values) ...[
                    Builder(
                      builder: (ctx) {
                        final groupItems = invPerfs
                            .where((p) => p.investment.groupType == group)
                            .toList();
                        if (groupItems.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(2, 6, 2, 3),
                              child: Text(
                                group.label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                            CompactPanel(
                              padding: EdgeInsets.zero,
                              child: ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: groupItems.length,
                                separatorBuilder: (_, _) => const Divider(),
                                itemBuilder: (ctx, i) {
                                  final p = groupItems[i];
                                  final inv = p.investment;
                                  final roi = p.roiPercent;
                                  final roiColor = roi == null
                                      ? tokens.textSecondary
                                      : (roi.isNegative
                                            ? tokens.expense
                                            : tokens.income);
                                  return ListTile(
                                    dense: true,
                                    title: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            inv.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        CurrencyBadge(code: inv.currencyCode),
                                        if (p.isStale) ...[
                                          const SizedBox(width: 4),
                                          StatusBadge(
                                            label: 'Stale',
                                            color: tokens.warning,
                                            icon: Icons.history,
                                          ),
                                        ],
                                      ],
                                    ),
                                    subtitle: Text(
                                      [
                                        inv.institution ??
                                            inv.effectiveAccountType.label,
                                        'Invested ${p.invested.format()}',
                                        if (p.valuationSource != null)
                                          p.valuationSource!.label
                                        else
                                          'No valuation yet',
                                      ].join(' • '),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: tokens.textSecondary,
                                      ),
                                    ),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          (p.currentValue ?? p.invested)
                                              .format(),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (roi != null)
                                          Text(
                                            '${roi.isNegative ? '' : '+'}${roi.toFixed(1)}% ROI',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: roiColor,
                                            ),
                                          ),
                                      ],
                                    ),
                                    onTap: () => context.push(
                                      '/wealth/investments/${inv.id}',
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
              ] else ...[
                CompactSectionHeader(
                  title: 'Loans & Liabilities',
                  subtitle: 'Reducing balance, flat rate & bullet schedules',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: loanPositions.isEmpty
                            ? null
                            : () => context.push('/forms/loan-repayment'),
                        icon: const Icon(Icons.payments_outlined, size: 14),
                        label: const Text('Repay'),
                      ),
                      const SizedBox(width: 5),
                      FilledButton.icon(
                        onPressed: () => context.push('/forms/loan'),
                        icon: const Icon(Icons.add, size: 15),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                ),
                if (loanPositions.isEmpty)
                  CompactEmptyState(
                    icon: Icons.account_balance_outlined,
                    title: 'No loans recorded',
                    message: 'Track personal, business, car, house or gold loans with exact principal/interest/fee splits.',
                    actionLabel: 'Add Loan',
                    onAction: () => context.push('/forms/loan'),
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: loanPositions.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final lp = loanPositions[i];
                        final l = lp.loan;
                        return ListTile(
                          dense: true,
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              CurrencyBadge(code: l.currencyCode),
                              const SizedBox(width: 4),
                              StatusBadge(
                                label: l.status.label,
                                color: l.status == LoanStatus.closed
                                    ? tokens.income
                                    : tokens.warning,
                                icon: l.status == LoanStatus.closed
                                    ? Icons.check_circle_outline
                                    : Icons.schedule,
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${l.loanType.label} • ${(l.annualRateBps / 100).toStringAsFixed(2)}% • ${l.method.label}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              LinearProgressIndicator(
                                value:
                                    (lp.progressPercent.toDisplayDouble() / 100)
                                        .clamp(0.0, 1.0),
                                minHeight: 4,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                lp.totalOutstanding.format(),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.expense,
                                ),
                              ),
                              Text(
                                'EMI ${l.emi.format()}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          onTap: () => context.push('/wealth/loans/${l.id}'),
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
