import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';

class AccountsPage extends ConsumerStatefulWidget {
  const AccountsPage({super.key});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  bool _showArchived = false;
  AccountType? _typeFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final searchOpen = ref.watch(accountsSearchOpenProvider);

    ref.listen<int>(accountsAddTriggerProvider, (prev, next) {
      final snap = ref.read(financialSnapshotProvider).value;
      if (snap != null && mounted) {
        _openAccountForm(context, snap);
      }
    });

    return snapAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: CompactErrorState(
            message: '$e',
            onRetry: () =>
                ref.read(financialSnapshotProvider.notifier).refresh(),
          ),
        ),
      ),
      data: (snap) {
        final balances = ref.watch(accountBalancesProvider);
        final sharedMap = ref.watch(sharedBalancesByPeriodProvider);
        final reporting = ref.watch(reportingCurrencyProvider);
        final dateFmt = ref.watch(dateFormatProvider);
        final personById = {for (final p in snap.people) p.id: p};

        final filtered = balances.where((b) {
          if (!_showArchived && b.account.status == AccountStatus.archived) {
            return false;
          }
          if (_typeFilter != null && b.account.type != _typeFilter) {
            return false;
          }
          if (_search.isNotEmpty &&
              !b.account.name.toLowerCase().contains(_search.toLowerCase()) &&
              !(b.account.institution ?? '').toLowerCase().contains(
                _search.toLowerCase(),
              )) {
            return false;
          }
          return true;
        }).toList();

        // Shared Expenses & Settlements compact summary
        final openPeriods = snap.periods
            .where((p) => p.status == SharedPeriodStatus.open)
            .length;
        final selfPerson = snap.people.where((p) => p.isSelf).firstOrNull;
        var totalSharedPeriodSpend = BigInt.zero;
        var totalReceivable = BigInt.zero;
        var totalPayable = BigInt.zero;
        var totalUnsettled = BigInt.zero;
        final mixedSharedCurrencies = <String>{};

        for (final p in snap.periods) {
          if (p.currencyCode != reporting) {
            mixedSharedCurrencies.add(p.currencyCode);
            continue;
          }
          final pBatches = snap.batches.where(
            (b) => b.periodId == p.id && b.status != 'reversed',
          );
          for (final b in pBatches) {
            totalSharedPeriodSpend += b.total.minorUnits;
          }
          final rows = sharedMap[p.id] ?? const [];
          for (final r in rows) {
            totalUnsettled += r.outstandingOwed.minorUnits;
            if (selfPerson != null && r.personId == selfPerson.id) {
              totalReceivable += r.dueToReceive.minorUnits;
              totalPayable += r.outstandingOwed.minorUnits;
            }
          }
        }

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(financialSnapshotProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
            children: [
              // Smoothly expandable Search panel controlled by universal app bar
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: searchOpen
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextField(
                          controller: _searchCtrl,
                          decoration: InputDecoration(
                            hintText: 'Search accounts or institution...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: _search.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _search = '');
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (v) => setState(() => _search = v.trim()),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              // Account type compact filter strip + Archived toggle
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: FilterChip(
                        label: const Text('Archived'),
                        selected: _showArchived,
                        onSelected: (v) => setState(() => _showArchived = v),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: ChoiceChip(
                        label: const Text('All types'),
                        selected: _typeFilter == null,
                        onSelected: (_) => setState(() => _typeFilter = null),
                      ),
                    ),
                    for (final t in AccountType.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: ChoiceChip(
                          label: Text(t.label),
                          selected: _typeFilter == t,
                          onSelected: (_) => setState(() => _typeFilter = t),
                        ),
                      ),
                  ],
                ),
              ),
              CompactSectionHeader(
                title: 'Money Locations & Accounts (${filtered.length})',
                subtitle: 'Cash, bank, wallet, credit, personal, business, investment & loan accounts',
              ),
              if (filtered.isEmpty)
                CompactEmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'No accounts yet',
                  message: 'Add your first cash wallet, bank account, digital wallet or credit card to track real balances.',
                  actionLabel: 'Add Account',
                  onAction: () => _openAccountForm(context, snap),
                )
              else
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final ab = filtered[i];
                      final acc = ab.account;
                      final owners = acc.ownerPersonIds
                          .map((id) => personById[id]?.name ?? 'Owner')
                          .join(', ');
                      final isLiab = acc.type.isLiability;
                      final displayColor = isLiab
                          ? (ab.currentBalance.isPositive
                                ? tokens.expense
                                : tokens.income)
                          : (ab.currentBalance.isNegative
                                ? tokens.danger
                                : tokens.textPrimary);
                      return ListTile(
                        dense: true,
                        leading: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: tokens.primary.withValues(
                              alpha: tokens.isDark ? 0.3 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _iconForAccountType(acc.type),
                            size: 17,
                            color: tokens.primary,
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                acc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            CurrencyBadge(code: acc.currencyCode),
                            if (acc.currencyCode != reporting) ...[
                              const SizedBox(width: 4),
                              StatusBadge(
                                label: 'Separate',
                                color: tokens.transfer,
                                icon: Icons.public_rounded,
                              ),
                            ],
                            if (acc.status == AccountStatus.archived) ...[
                              const SizedBox(width: 4),
                              StatusBadge(
                                label: 'Archived',
                                color: tokens.textSecondary,
                                icon: Icons.archive_outlined,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          [
                            acc.type.label,
                            if (acc.institution != null) acc.institution!,
                            if (owners.isNotEmpty) owners,
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              ab.currentBalance.format(),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: displayColor,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              isLiab
                                  ? (acc.type == AccountType.creditCard
                                        ? 'Owed'
                                        : 'Liability')
                                  : 'Balance',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => context.push('/accounts/${acc.id}'),
                      );
                    },
                  ),
                ),

              // ===============================================================
              // SHARED EXPENSES & SETTLEMENTS (dedicated section inside Accounts)
              // ===============================================================
              const SizedBox(height: 8),
              CompactSectionHeader(
                title: 'Shared Expenses & Settlements',
                subtitle: 'Group purchases among flatmates, friends or family',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          _openCreatePeriodDialog(context, snap, reporting),
                      icon: const Icon(Icons.date_range, size: 14),
                      label: const Text(
                        'New Cycle',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.push('/forms/shared-purchase'),
                      icon: const Icon(Icons.add_shopping_cart, size: 14),
                      label: const Text(
                        'Split',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Shared Total',
                      value: Money.fromMinor(
                        totalSharedPeriodSpend,
                        reporting,
                      ).format(),
                      subValue: '$openPeriods open period(s)',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'They owe you',
                      value: Money.fromMinor(
                        totalReceivable,
                        reporting,
                      ).format(),
                      valueColor: tokens.income,
                      subValue: selfPerson == null
                          ? 'Set "You" in People'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SummaryMetricTile(
                      label: 'Unsettled',
                      value: Money.fromMinor(
                        totalUnsettled,
                        reporting,
                      ).format(),
                      valueColor: totalUnsettled > BigInt.zero
                          ? tokens.warning
                          : tokens.income,
                      subValue: totalPayable > BigInt.zero
                          ? 'You owe ${Money.fromMinor(totalPayable, reporting).format()}'
                          : null,
                    ),
                  ),
                ],
              ),
              if (mixedSharedCurrencies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Note: Periods in ${mixedSharedCurrencies.join(', ')} are listed below in their native currency (not mixed into $reporting totals).',
                    style: TextStyle(fontSize: 10, color: tokens.warning),
                  ),
                ),
              const SizedBox(height: 6),
              if (snap.periods.isEmpty)
                CompactEmptyState(
                  icon: Icons.diversity_3_outlined,
                  title: 'No shared expense cycles yet',
                  message: 'Create a weekly or monthly cycle, then record item-by-item shared purchases through the central + button.',
                  actionLabel: 'Create Shared Period',
                  onAction: () =>
                      _openCreatePeriodDialog(context, snap, reporting),
                )
              else
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: snap.periods.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final p = snap.periods[i];
                      final pBatches = snap.batches
                          .where(
                            (b) => b.periodId == p.id && b.status != 'reversed',
                          )
                          .toList();
                      var sum = Money.zero(p.currencyCode);
                      for (final b in pBatches) {
                        sum += b.total;
                      }
                      final balRows = sharedMap[p.id] ?? const [];
                      var unsettled = Money.zero(p.currencyCode);
                      for (final r in balRows) {
                        unsettled += r.outstandingOwed;
                      }
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          p.status == SharedPeriodStatus.open
                              ? Icons.timelapse
                              : Icons.lock_outline,
                          size: 19,
                          color: p.status == SharedPeriodStatus.open
                              ? tokens.primary
                              : tokens.textSecondary,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            CurrencyBadge(code: p.currencyCode),
                            const SizedBox(width: 4),
                            StatusBadge(
                              label: p.status == SharedPeriodStatus.open
                                  ? 'Open'
                                  : 'Closed',
                              color: p.status == SharedPeriodStatus.open
                                  ? tokens.income
                                  : tokens.textSecondary,
                              icon: p.status == SharedPeriodStatus.open
                                  ? Icons.lock_open
                                  : Icons.lock_outline,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${DateFormat(dateFmt).format(p.startDate.toLocal())} – ${DateFormat(dateFmt).format(p.endDate.toLocal())} • ${pBatches.length} batch(es)',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              sum.format(),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              unsettled.isPositive
                                  ? '${unsettled.format()} open'
                                  : 'All settled',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: unsettled.isPositive
                                    ? tokens.warning
                                    : tokens.income,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => context.push('/shared/periods/${p.id}'),
                      );
                    },
                  ),
                ),

              // Quick shortcuts to People & Households
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/people'),
                      icon: const Icon(Icons.people_outline, size: 16),
                      label: Text('People (${snap.people.length})'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/households'),
                      icon: const Icon(Icons.home_work_outlined, size: 16),
                      label: Text('Households (${snap.households.length})'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _iconForAccountType(AccountType type) => switch (type) {
    AccountType.cash => Icons.payments_outlined,
    AccountType.bank => Icons.account_balance_outlined,
    AccountType.digitalWallet => Icons.phone_android_outlined,
    AccountType.creditCard => Icons.credit_card_outlined,
    AccountType.personal => Icons.person_outline,
    AccountType.professional => Icons.business_center_outlined,
    AccountType.investmentPlatform => Icons.show_chart_rounded,
    AccountType.loan => Icons.request_quote_outlined,
    AccountType.other => Icons.account_balance_wallet_outlined,
  };

  Future<void> _openAccountForm(BuildContext context, dynamic snap) async {
    final nameCtrl = TextEditingController();
    final instCtrl = TextEditingController();
    final openingCtrl = TextEditingController(text: '0');
    final limitCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var type = AccountType.bank;
    var currency = ref.read(reportingCurrencyProvider);
    final selectedOwners = <String>{
      for (final p in snap.people)
        if (p.isSelf == true) p.id as String,
    };
    String? householdId;
    String? error;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
                const Text(
                  'Add Account',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<AccountType>(
                        initialValue: type,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Account type',
                        ),
                        items: AccountType.values
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(
                                  t.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setModalState(() => type = v ?? type),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: currency,
                        decoration: const InputDecoration(
                          labelText: 'Currency',
                        ),
                        items: (snap.currencies as List<CurrencySpec>)
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.code,
                                child: Text(c.code),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setModalState(() => currency = v ?? currency),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Bank / platform / institution (optional)',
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
                if ((snap.people as List).isNotEmpty) ...[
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
                      for (final p in snap.people as List<PersonEntity>)
                        FilterChip(
                          label: Text(p.name),
                          selected: selectedOwners.contains(p.id),
                          onSelected: (sel) => setModalState(() {
                            if (sel) {
                              selectedOwners.add(p.id);
                            } else {
                              selectedOwners.remove(p.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                if ((snap.households as List).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: householdId,
                    decoration: const InputDecoration(
                      labelText: 'Household link (optional — does NOT grant ownership)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('None (personal)'),
                      ),
                      for (final h in snap.households as List<HouseholdEntity>)
                        DropdownMenuItem(value: h.id, child: Text(h.name)),
                    ],
                    onChanged: (v) => setModalState(() => householdId = v),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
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
                              currency,
                            );
                            if (opening == null) {
                              setModalState(
                                () => error = 'Enter a valid opening amount',
                              );
                              return;
                            }
                            final limit = limitCtrl.text.trim().isEmpty
                                ? null
                                : Money.tryParse(limitCtrl.text, currency);
                            setModalState(() {
                              saving = true;
                              error = null;
                            });
                            final res = await ref
                                .read(smartMoneyRepositoryProvider)
                                .saveAccount(
                                  name: nameCtrl.text,
                                  type: type,
                                  institution: instCtrl.text,
                                  currencyCode: currency,
                                  openingBalance: opening,
                                  creditLimit: limit,
                                  householdId: householdId,
                                  ownerPersonIds: selectedOwners.toList(),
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
                              onFailure: (f) => setModalState(() {
                                saving = false;
                                error = f.message;
                              }),
                            );
                          },
                    child: Text(saving ? 'Saving...' : 'Create Account'),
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

  Future<void> _openCreatePeriodDialog(
    BuildContext context,
    dynamic snap,
    String defaultCurrency,
  ) async {
    final now = DateTime.now();
    final nameCtrl = TextEditingController(
      text: DateFormat('MMMM yyyy').format(now),
    );
    var currency = defaultCurrency;
    var start = DateTime(now.year, now.month, 1);
    var end = DateTime(now.year, now.month + 1, 0);
    String? householdId;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'New Shared Expense Period',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Period name *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: currency,
                  decoration: const InputDecoration(labelText: 'Currency'),
                  items: (snap.currencies as List<CurrencySpec>)
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.code,
                          child: Text(c.code),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => currency = v ?? currency),
                ),
                if ((snap.households as List).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: householdId,
                    decoration: const InputDecoration(
                      labelText: 'Household (optional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('No specific household'),
                      ),
                      for (final h in snap.households as List<HouseholdEntity>)
                        DropdownMenuItem(value: h.id, child: Text(h.name)),
                    ],
                    onChanged: (v) => setState(() => householdId = v),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: start,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setState(() => start = picked);
                        },
                        child: Text(
                          'From ${DateFormat('dd MMM').format(start)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: end,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setState(() => end = picked);
                        },
                        child: Text(
                          'To ${DateFormat('dd MMM').format(end)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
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
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .saveSharedPeriod(
                      name: nameCtrl.text,
                      householdId: householdId,
                      currencyCode: currency,
                      startDate: start,
                      endDate: end,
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
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }
}
