import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class AuditPage extends ConsumerStatefulWidget {
  const AuditPage({super.key});

  @override
  ConsumerState<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<AuditPage> {
  bool _running = false;
  AuditRunEntity? _latest;
  List<AuditRunEntity> _history = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final res = await ref.read(smartMoneyRepositoryProvider).getAuditHistory();
    if (!mounted) return;
    res.fold(
      onSuccess: (runs) => setState(() {
        _history = runs;
        _latest = runs.firstOrNull;
      }),
      onFailure: (f) => setState(() => _error = f.message),
    );
  }

  Future<void> _runAudit() async {
    setState(() {
      _running = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .runAndPersistAudit();
    if (!mounted) return;
    res.fold(
      onSuccess: (run) async {
        await _loadHistory();
        if (mounted) {
          setState(() {
            _latest = run;
            _running = false;
          });
        }
      },
      onFailure: (f) => setState(() {
        _running = false;
        _error = f.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final dateFmt = ref.watch(dateFormatProvider);
    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Financial Audit',
          actions: [
            IconButton(
              tooltip: 'Run audit now',
              icon: Icon(
                _running ? Icons.hourglass_top : Icons.play_arrow_rounded,
                color: Colors.white,
              ),
              onPressed: _running ? null : _runAudit,
            ),
          ],
        ),
        body: ListView(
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
                          '12-Check Read-Only Integrity Audit',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      if (_latest != null)
                        StatusBadge.fromAudit(context, _latest!.overallStatus),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _latest == null
                        ? 'No audit has been run yet. Missing data is reported honestly as UNVERIFIED.'
                        : 'Last run ${DateFormat('$dateFmt, HH:mm').format(_latest!.ranAt.toLocal())} (${_latest!.durationMs}ms)',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_latest != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Pass',
                            value: '${_latest!.passCount}',
                            valueColor: tokens.income,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Warn',
                            value: '${_latest!.warningCount}',
                            valueColor: tokens.warning,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Fail',
                            value: '${_latest!.failCount}',
                            valueColor: tokens.danger,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SummaryMetricTile(
                            label: 'Unverified',
                            value: '${_latest!.unavailableCount}',
                            valueColor: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _running ? null : _runAudit,
                      icon: Icon(
                        _running
                            ? Icons.hourglass_top
                            : Icons.verified_outlined,
                        size: 17,
                      ),
                      label: Text(
                        _running
                            ? 'Running 12 checks...'
                            : 'Run Financial Audit Now',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              CompactErrorState(message: _error!),
            ],
            if (_latest != null) ...[
              const CompactSectionHeader(title: 'Current Run Findings (12)'),
              CompactPanel(
                padding: EdgeInsets.zero,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _latest!.findings.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final f = _latest!.findings[i];
                    return ExpansionTile(
                      dense: true,
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              f.checkName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          StatusBadge.fromAudit(ctx, f.status),
                        ],
                      ),
                      subtitle: Text(
                        f.summary,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Evidence: ${f.evidenceJson}',
                              style: TextStyle(
                                fontSize: 10,
                                color: tokens.textSecondary,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
            if (_history.length > 1) ...[
              CompactSectionHeader(
                title: 'Previous Runs (${_history.length - 1})',
              ),
              CompactPanel(
                padding: EdgeInsets.zero,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _history.length - 1,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final r = _history[i + 1];
                    return ListTile(
                      dense: true,
                      title: Text(
                        DateFormat('$dateFmt, HH:mm').format(r.ranAt.toLocal()),
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(
                        'Pass ${r.passCount} • Warn ${r.warningCount} • Fail ${r.failCount} • Unverified ${r.unavailableCount}',
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: StatusBadge.fromAudit(ctx, r.overallStatus),
                      onTap: () => setState(() => _latest = r),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
