import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/reporting/domain/report_catalog.dart';
import '../../../core/reporting/domain/report_models.dart';

/// Opens a tailored real-data configuration sheet for any [ReportDefinition].
Future<ReportRequest?> showReportConfigSheet(
  BuildContext context, {
  required WidgetRef ref,
  required ReportDefinition definition,
  required FinancialSnapshot snapshot,
}) async {
  final tokens = SmartMoneyTokens.of(context);
  final defaultCurrency = ref.read(reportingCurrencyProvider);
  final dateFmt = ref.read(dateFormatProvider);
  final profile = ref.read(userProfileProvider);
  final countryName = profile.currentResidenceCountry.trim().isEmpty
      ? null
      : profile.currentResidenceCountry.trim();
  final now = DateTime.now();

  var startDate = DateTime(now.year, now.month, 1);
  var endDate = DateTime(now.year, now.month, now.day);
  var currency = defaultCurrency;
  String? personId = ref.read(appScopeProvider).type == ScopeType.person
      ? ref.read(appScopeProvider).id
      : null;
  String? householdId = ref.read(appScopeProvider).type == ScopeType.household
      ? ref.read(appScopeProvider).id
      : null;
  String? accountId;
  String? categoryId;
  String? txTypeFilter;
  var includeCharts = true;
  var includeReversed = false;
  var orientation = definition.defaultOrientation;
  var detailLevel = ReportDetailLevel.standard;
  final enabledSections = <String>{
    for (final s in ReportCatalog.customSectionOptions) s.$1,
  };
  final productCtrl = TextEditingController();
  String? error;

  final result = await showModalBottomSheet<ReportRequest>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        void applyPreset(String preset) {
          final today = DateTime(now.year, now.month, now.day);
          setModalState(() {
            error = null;
            switch (preset) {
              case 'this_month':
                startDate = DateTime(now.year, now.month, 1);
                endDate = today;
                break;
              case 'last_month':
                startDate = DateTime(now.year, now.month - 1, 1);
                endDate = DateTime(now.year, now.month, 0);
                break;
              case '30d':
                startDate = today.subtract(const Duration(days: 29));
                endDate = today;
                break;
              case 'year':
                startDate = DateTime(now.year, 1, 1);
                endDate = today;
                break;
              case 'all':
                startDate = DateTime(2015, 1, 1);
                endDate = today;
                break;
            }
          });
        }

        final fmt = DateFormat(dateFmt);
        final periodLabel = '${fmt.format(startDate)} – ${fmt.format(endDate)}';

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              4,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 14,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Color(definition.accentHex),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              definition.type.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                              ),
                            ),
                            Text(
                              definition.category.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (definition.supportsPeriod) ...[
                    const Text(
                      'Reporting Period',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final (k, lbl) in const [
                          ('this_month', 'This Month'),
                          ('last_month', 'Last Month'),
                          ('30d', 'Last 30d'),
                          ('year', 'This Year'),
                          ('all', 'All Time'),
                        ])
                          ActionChip(
                            label: Text(
                              lbl,
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            onPressed: () => applyPreset(k),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: ctx,
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2035),
                          initialDateRange: DateTimeRange(
                            start: startDate,
                            end: endDate,
                          ),
                        );
                        if (picked != null) {
                          setModalState(() {
                            startDate = picked.start;
                            endDate = picked.end;
                            error = null;
                          });
                        }
                      },
                      icon: const Icon(Icons.date_range_rounded, size: 15),
                      label: Text(periodLabel),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsCurrency) ...[
                    DropdownButtonFormField<String>(
                      initialValue: currency,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Reporting currency',
                      ),
                      items: CurrencyCatalog.defaultCurrencies
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.code,
                              child: Text(
                                '${c.code} — ${c.name} (${c.symbol})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setModalState(() => currency = v ?? currency),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsPerson &&
                      snapshot.people.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: snapshot.people.any((p) => p.id == personId)
                          ? personId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Person scope',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All people'),
                        ),
                        for (final p in snapshot.people)
                          DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ],
                      onChanged: (v) => setModalState(() => personId = v),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsHousehold &&
                      snapshot.households.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue:
                          snapshot.households.any((h) => h.id == householdId)
                          ? householdId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Household scope',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All households'),
                        ),
                        for (final h in snapshot.households)
                          DropdownMenuItem(value: h.id, child: Text(h.name)),
                      ],
                      onChanged: (v) => setModalState(() => householdId = v),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsAccount &&
                      snapshot.accounts.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: accountId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Account filter',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All accounts'),
                        ),
                        for (final a in snapshot.accounts)
                          DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.name} (${a.currencyCode})'),
                          ),
                      ],
                      onChanged: (v) => setModalState(() => accountId = v),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsCategory &&
                      snapshot.categories.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: categoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category filter',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All categories'),
                        ),
                        for (final c in snapshot.categories)
                          DropdownMenuItem(value: c.id, child: Text(c.name)),
                      ],
                      onChanged: (v) => setModalState(() => categoryId = v),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsTransactionType) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: txTypeFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Transaction type',
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All types')),
                        DropdownMenuItem(
                          value: 'income',
                          child: Text('Income'),
                        ),
                        DropdownMenuItem(
                          value: 'expense',
                          child: Text('Expense'),
                        ),
                        DropdownMenuItem(
                          value: 'transfer',
                          child: Text('Transfer'),
                        ),
                      ],
                      onChanged: (v) => setModalState(() => txTypeFilter = v),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsProduct) ...[
                    TextField(
                      controller: productCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Product keyword filter (optional)',
                        hintText: 'e.g. Juice, Milk, Coffee',
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (definition.supportsCustomSections) ...[
                    const Text(
                      'Include Sections',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final (k, lbl)
                            in ReportCatalog.customSectionOptions)
                          FilterChip(
                            label: Text(
                              lbl,
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            selected: enabledSections.contains(k),
                            onSelected: (sel) => setModalState(() {
                              if (sel) {
                                enabledSections.add(k);
                              } else {
                                enabledSections.remove(k);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<ReportDetailLevel>(
                      initialValue: detailLevel,
                      decoration: const InputDecoration(
                        labelText: 'Transaction detail level',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: ReportDetailLevel.summary,
                          child: Text('Summary (no ledger)'),
                        ),
                        DropdownMenuItem(
                          value: ReportDetailLevel.standard,
                          child: Text('Standard (up to 40 rows)'),
                        ),
                        DropdownMenuItem(
                          value: ReportDetailLevel.detailed,
                          child: Text('Detailed (all rows)'),
                        ),
                      ],
                      onChanged: (v) => setModalState(
                        () => detailLevel = v ?? ReportDetailLevel.standard,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  Row(
                    children: [
                      const Text(
                        'Orientation:',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Portrait'),
                        selected: orientation == ReportOrientation.portrait,
                        onSelected: (_) => setModalState(
                          () => orientation = ReportOrientation.portrait,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('Landscape'),
                        selected: orientation == ReportOrientation.landscape,
                        onSelected: (_) => setModalState(
                          () => orientation = ReportOrientation.landscape,
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Include vector charts',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: includeCharts,
                    onChanged: (v) => setModalState(() => includeCharts = v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Include reversed records',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: includeReversed,
                    onChanged: (v) => setModalState(() => includeReversed = v),
                  ),

                  if (error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      error!,
                      style: TextStyle(fontSize: 11.5, color: tokens.expense),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        if (definition.supportsPeriod &&
                            endDate.isBefore(startDate)) {
                          setModalState(
                            () => error =
                                'End date cannot be earlier than start date.',
                          );
                          return;
                        }
                        if (definition.supportsCustomSections &&
                            enabledSections.isEmpty) {
                          setModalState(
                            () => error = 'Select at least one section.',
                          );
                          return;
                        }
                        final period = ReportPeriod(
                          start: startDate,
                          end: endDate,
                          label: periodLabel,
                        );
                        Navigator.pop(
                          ctx,
                          ReportRequest(
                            type: definition.type,
                            period: period,
                            reportingCurrency: currency,
                            countryName: countryName,
                            dateFormatPattern: dateFmt,
                            timezoneLabel: now.timeZoneName,
                            orientation: orientation,
                            filter: ReportFilter(
                              personId: personId,
                              householdId: householdId,
                              accountId: accountId,
                              categoryId: categoryId,
                              productKeyword: productCtrl.text.trim().isEmpty
                                  ? null
                                  : productCtrl.text.trim(),
                              transactionTypeFilter: txTypeFilter,
                              includeReversed: includeReversed,
                              enabledSections: definition.supportsCustomSections
                                  ? Set<String>.from(enabledSections)
                                  : const {},
                              includeCharts: includeCharts,
                              detailLevel: detailLevel,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Generate & Preview PDF'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  productCtrl.dispose();
  return result;
}
