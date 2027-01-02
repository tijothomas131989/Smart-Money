import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/reporting/application/report_generator.dart';
import '../../../core/reporting/application/report_id_generator.dart';
import '../../../core/reporting/design/report_fonts.dart';
import '../../../core/reporting/domain/report_catalog.dart';
import '../../../core/reporting/domain/report_models.dart';
import '../../../core/reporting/pdf/report_pdf_engine.dart';
import 'report_config_sheet.dart';
import 'report_preview_page.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  bool _generating = false;
  String? _generatingTitle;

  IconData _iconFor(ReportType type) => switch (type) {
    ReportType.completeStatement => Icons.dashboard_rounded,
    ReportType.savingsCashFlow => Icons.savings_outlined,
    ReportType.income => Icons.trending_up_rounded,
    ReportType.expense => Icons.shopping_basket_outlined,
    ReportType.transactionHistory => Icons.receipt_long_rounded,
    ReportType.categoryAnalysis => Icons.donut_large_rounded,
    ReportType.account => Icons.account_balance_rounded,
    ReportType.individualProfile => Icons.person_outline_rounded,
    ReportType.household => Icons.home_outlined,
    ReportType.sharedExpenses => Icons.diversity_3_rounded,
    ReportType.settlements => Icons.handshake_outlined,
    ReportType.investment => Icons.show_chart_rounded,
    ReportType.loan => Icons.request_quote_outlined,
    ReportType.productIntelligence => Icons.manage_search_rounded,
    ReportType.financialAudit => Icons.verified_user_outlined,
    ReportType.currencyFx => Icons.currency_exchange_rounded,
    ReportType.customStatement => Icons.tune_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return DefaultTabController(
      length: 2,
      child: GradientScaffoldBody(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const SmartMoneySecondaryAppBar(
            title: 'Reports & Statements',
          ),
          body: snapAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: CompactErrorState(message: '$e')),
            data: (snap) {
              final history = ReportHistoryRecord.decodeList(
                snap.preferences['report_history_json'],
              );
              return Stack(
                children: [
                  Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                        decoration: BoxDecoration(
                          color: tokens.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tokens.border, width: 0.8),
                        ),
                        child: TabBar(
                          indicatorSize: TabBarIndicatorSize.tab,
                          labelColor: tokens.primary,
                          unselectedLabelColor: tokens.textSecondary,
                          labelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          tabs: [
                            Tab(
                              text: 'Catalogue (${ReportCatalog.all.length})',
                            ),
                            Tab(text: 'History (${history.length})'),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildCatalogueTab(context, snap, tokens),
                            _buildHistoryTab(context, snap, history, tokens),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_generating)
                    Container(
                      color: Colors.black38,
                      alignment: Alignment.center,
                      child: CompactPanel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                'Generating ${_generatingTitle ?? 'report'}...',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogueTab(
    BuildContext context,
    FinancialSnapshot snap,
    SmartMoneyTokens tokens,
  ) {
    final reporting = ref.watch(reportingCurrencyProvider);
    final scope = ref.watch(appScopeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 22),
      children: [
        CompactPanel(
          useSelectedGradient: true,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: tokens.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Smart Money PDF Engine v2 • Scope: ${scope.label} • Base: $reporting\nReal SQLite data • Embedded Unicode fonts • Unique vector artwork',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: tokens.textSecondary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final category in ReportCategory.values) ...[
          CompactSectionHeader(title: category.label),
          CompactPanel(
            padding: EdgeInsets.zero,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ReportCatalog.byCategory(category).length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final def = ReportCatalog.byCategory(category)[i];
                final accent = Color(def.accentHex);
                return ListTile(
                  dense: true,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(
                        alpha: tokens.isDark ? 0.25 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Icon(_iconFor(def.type), size: 18, color: accent),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          def.type.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (def.defaultOrientation ==
                          ReportOrientation.landscape) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Landscape',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    def.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.2,
                      color: tokens.textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                  onTap: _generating
                      ? null
                      : () => _configureAndGenerate(context, def, snap),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    FinancialSnapshot snap,
    List<ReportHistoryRecord> history,
    SmartMoneyTokens tokens,
  ) {
    if (history.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CompactEmptyState(
            icon: Icons.history_rounded,
            title: 'No generated reports yet',
            message: 'Generate any report from the Catalogue tab to save its metadata and Report ID here.',
          ),
        ),
      );
    }
    final dtFmt = DateFormat('dd MMM yyyy, HH:mm');
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Generated Report Log (${history.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: () async {
                await ref
                    .read(smartMoneyRepositoryProvider)
                    .setPreference('report_history_json', '[]');
                await ref.read(financialSnapshotProvider.notifier).refresh();
              },
              icon: const Icon(Icons.delete_outline, size: 15),
              label: const Text('Clear Log'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: history.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (ctx, i) {
              final r = history[i];
              final def = ReportCatalog.byType(r.reportType);
              return ListTile(
                dense: true,
                leading: Icon(
                  _iconFor(r.reportType),
                  color: Color(def.accentHex),
                  size: 20,
                ),
                title: Text(
                  '${r.title} (${r.reportId})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${r.periodLabel} • ${r.reportingCurrency} • ${r.scopeSummary}\n${dtFmt.format(r.generatedAt.toLocal())} • ${(r.byteSize / 1024).toStringAsFixed(1)} KB',
                  style: TextStyle(fontSize: 10, color: tokens.textSecondary),
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Regenerate',
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  onPressed: _generating
                      ? null
                      : () => _configureAndGenerate(context, def, snap),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _configureAndGenerate(
    BuildContext context,
    ReportDefinition def,
    FinancialSnapshot snap,
  ) async {
    final request = await showReportConfigSheet(
      context,
      ref: ref,
      definition: def,
      snapshot: snap,
    );
    if (request == null || !mounted) return;

    setState(() {
      _generating = true;
      _generatingTitle = def.type.title;
    });

    try {
      String appVersion = '1.0.0';
      try {
        final info = await PackageInfo.fromPlatform();
        appVersion = '${info.version}+${info.buildNumber}';
      } catch (_) {}

      final nextSeq = ReportIdGenerator.nextSequence(snap.preferences);
      final dataset = ReportGenerator.generate(
        request: request,
        snapshot: snap,
        appVersion: appVersion,
        reportSequence: nextSeq,
      );

      final assets = await ReportAssetsBundle.load();
      final pdfBytes = await ReportPdfEngine.buildPdfBytes(
        dataset: dataset,
        assets: assets,
      );
      final dateStamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final safeTitle = def.type.title.replaceAll(
        RegExp(r'[^A-Za-z0-9]+'),
        '_',
      );
      final fileName = 'SmartMoney_${safeTitle}_$dateStamp.pdf';

      // Persist sequence & real generation history metadata
      final repo = ref.read(smartMoneyRepositoryProvider);
      await repo.setPreference('report_sequence', '$nextSeq');
      final prevHistory = ReportHistoryRecord.decodeList(
        snap.preferences['report_history_json'],
      );
      final record = ReportHistoryRecord(
        reportId: dataset.metadata.reportId,
        reportType: def.type,
        title: def.type.title,
        generatedAt: dataset.metadata.generatedAt,
        periodLabel: dataset.metadata.periodLabel,
        reportingCurrency: dataset.metadata.reportingCurrency,
        scopeSummary: dataset.metadata.scopeSummary,
        status: dataset.status.name,
        fileName: fileName,
        byteSize: pdfBytes.length,
      );
      await repo.setPreference(
        'report_history_json',
        ReportHistoryRecord.encodeList([record, ...prevHistory]),
      );
      await ref.read(financialSnapshotProvider.notifier).refresh();

      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportPreviewPage(
            dataset: dataset,
            pdfBytes: pdfBytes,
            fileName: fileName,
            onRegenerate: () {
              Navigator.of(context).pop();
              _configureAndGenerate(context, def, snap);
            },
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Report generation failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
          _generatingTitle = null;
        });
      }
    }
  }
}
