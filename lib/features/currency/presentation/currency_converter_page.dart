import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';

class CurrencyConverterPage extends ConsumerStatefulWidget {
  const CurrencyConverterPage({super.key});

  @override
  ConsumerState<CurrencyConverterPage> createState() =>
      _CurrencyConverterPageState();
}

class _CurrencyConverterPageState extends ConsumerState<CurrencyConverterPage> {
  final _amountCtrl = TextEditingController(text: '1000');
  String? _base;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch(String base) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref.read(exchangeRateServiceProvider).refreshRates(base);
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) setState(() => _loading = false);
      },
      onFailure: (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    _base ??= ref.watch(reportingCurrencyProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Currency Rates & Converter',
          actions: [
            IconButton(
              tooltip: 'Refresh live rates',
              icon: Icon(
                _loading ? Icons.hourglass_top : Icons.refresh_rounded,
                color: Colors.white,
              ),
              onPressed: _loading ? null : () => _fetch(_base!),
            ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final amt =
                Money.tryParse(_amountCtrl.text, _base!) ?? Money.zero(_base!);
            final now = DateTime.now().toUtc();
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  useSelectedGradient: true,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final amountField = TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Base amount ($_base)',
                        ),
                        onChanged: (_) => setState(() {}),
                      );
                      final baseField = DropdownButtonFormField<String>(
                        initialValue: _base,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Base'),
                        items: snap.currencies
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.code,
                                child: Text(
                                  c.code,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _base = v ?? _base),
                      );
                      final fetchButton = FilledButton.icon(
                        onPressed: _loading ? null : () => _fetch(_base!),
                        icon: const Icon(Icons.sync, size: 16),
                        label: Text(_loading ? '...' : 'Fetch'),
                      );

                      if (constraints.maxWidth < 460) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            amountField,
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(child: baseField),
                                const SizedBox(width: 8),
                                fetchButton,
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 2, child: amountField),
                          const SizedBox(width: 8),
                          Expanded(child: baseField),
                          const SizedBox(width: 8),
                          fetchButton,
                        ],
                      );
                    },
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  CompactErrorState(message: _error!),
                ],
                CompactSectionHeader(
                  title: 'ISO Currency Matrix (${snap.currencies.length})',
                  subtitle: 'Cached rates are never labelled live. Unavailable rates are never invented.',
                ),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: snap.currencies.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final c = snap.currencies[i];
                      final conv = FinancialEngine.tryConvert(
                        amount: amt,
                        targetCurrency: c.code,
                        rates: snap.exchangeRates,
                      );
                      final freshness = conv == null
                          ? RateFreshness.unavailable
                          : (c.code == _base
                                ? RateFreshness.live
                                : conv.rate.freshnessAt(now));
                      return ListTile(
                        dense: true,
                        leading: CurrencyBadge(code: c.code),
                        title: Text(
                          c.name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          conv == null
                              ? 'No cached rate available'
                              : '1 $_base = ${conv.rate.rate.toFixed(4)} ${c.code} • ${conv.rate.provider} • ${DateFormat('dd MMM HH:mm').format(conv.rate.fetchedAt.toLocal())}',
                          style: TextStyle(
                            fontSize: 10,
                            color: tokens.textSecondary,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              conv?.converted.format() ?? 'Unavailable',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: conv == null
                                    ? tokens.textSecondary
                                    : tokens.textPrimary,
                              ),
                            ),
                            StatusBadge.fromFreshness(ctx, freshness),
                          ],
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
