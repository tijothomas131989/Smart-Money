import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/currency/exchange_rate_service.dart';
import '../core/database/app_database.dart';
import '../core/design_system/theme/smart_money_theme.dart';
import '../core/finance/domain_models.dart';
import '../core/finance/financial_engine.dart';
import '../core/finance/repository_contract.dart';
import '../core/logging/app_logger.dart';
import '../core/security/security_service.dart';

// ---------------------------------------------------------------------------
// Core singletons (overridden in bootstrap/main.dart and tests)
// ---------------------------------------------------------------------------

final appLoggerProvider = Provider<AppLogger>((ref) {
  return AppLogger();
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
    'appDatabaseProvider must be overridden at bootstrap.',
  );
});

final smartMoneyRepositoryProvider = Provider<SmartMoneyRepository>((ref) {
  throw UnimplementedError(
    'smartMoneyRepositoryProvider must be overridden at bootstrap.',
  );
});

final securityServiceProvider = Provider<SecurityService>((ref) {
  return SecurityService(logger: ref.read(appLoggerProvider));
});

final exchangeRateServiceProvider = Provider<ExchangeRateService>((ref) {
  final service = ExchangeRateService(
    repository: ref.read(smartMoneyRepositoryProvider),
    logger: ref.read(appLoggerProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

// ---------------------------------------------------------------------------
// Authoritative persistent FinancialSnapshot notifier
// ---------------------------------------------------------------------------

class SnapshotNotifier extends AsyncNotifier<FinancialSnapshot> {
  @override
  Future<FinancialSnapshot> build() async {
    final repo = ref.read(smartMoneyRepositoryProvider);
    final res = await repo.loadSnapshot();
    return res.fold(onSuccess: (s) => s, onFailure: (f) => throw f);
  }

  Future<void> refresh() async {
    final repo = ref.read(smartMoneyRepositoryProvider);
    final res = await repo.loadSnapshot();
    res.fold(
      onSuccess: (s) => state = AsyncData(s),
      onFailure: (f) => state = AsyncError(f, StackTrace.current),
    );
  }
}

final financialSnapshotProvider =
    AsyncNotifierProvider<SnapshotNotifier, FinancialSnapshot>(
      SnapshotNotifier.new,
    );

// ---------------------------------------------------------------------------
// Persistent Theme & App Scope state (one source of truth)
// ---------------------------------------------------------------------------

class ThemePreference {
  const ThemePreference({required this.family, required this.themeMode});

  final SmartMoneyThemeFamily family;
  final ThemeMode themeMode;

  ThemePreference copyWith({
    SmartMoneyThemeFamily? family,
    ThemeMode? themeMode,
  }) => ThemePreference(
    family: family ?? this.family,
    themeMode: themeMode ?? this.themeMode,
  );
}

class ThemePreferenceNotifier extends Notifier<ThemePreference> {
  @override
  ThemePreference build() {
    final snap = ref.read(financialSnapshotProvider).value;
    final prefs = snap?.preferences ?? const {};
    final family = SmartMoneyThemeFamily.fromId(prefs['theme_family']);
    final modeStr = prefs['theme_mode'] ?? 'light';
    final mode = switch (modeStr) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    return ThemePreference(family: family, themeMode: mode);
  }

  Future<void> setFamily(SmartMoneyThemeFamily family) async {
    state = state.copyWith(family: family);
    await ref
        .read(smartMoneyRepositoryProvider)
        .setPreference('theme_family', family.id);
  }

  Future<void> setMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final val = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await ref
        .read(smartMoneyRepositoryProvider)
        .setPreference('theme_mode', val);
  }
}

final themePreferenceProvider =
    NotifierProvider<ThemePreferenceNotifier, ThemePreference>(
      ThemePreferenceNotifier.new,
    );

enum ScopeType { all, person, household }

class AppScope {
  const AppScope({required this.type, this.id, this.label = 'All records'});

  final ScopeType type;
  final String? id;
  final String label;

  static const all = AppScope(type: ScopeType.all, label: 'All records');
}

class AppScopeNotifier extends Notifier<AppScope> {
  @override
  AppScope build() => AppScope.all;

  void setScope(AppScope scope) => state = scope;
}

final appScopeProvider = NotifierProvider<AppScopeNotifier, AppScope>(
  AppScopeNotifier.new,
);

class ReportingCurrencyNotifier extends Notifier<String> {
  @override
  String build() {
    final snap = ref.read(financialSnapshotProvider).value;
    return snap?.preferences['reporting_currency'] ?? 'INR';
  }

  Future<void> setCurrency(String code) async {
    final upper = code.trim().toUpperCase();
    state = upper;
    await ref
        .read(smartMoneyRepositoryProvider)
        .setPreference('reporting_currency', upper);
  }
}

final reportingCurrencyProvider =
    NotifierProvider<ReportingCurrencyNotifier, String>(
      ReportingCurrencyNotifier.new,
    );

class DateFormatNotifier extends Notifier<String> {
  static const List<String> supportedPatterns = [
    'dd MMM yyyy',
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
  ];

  @override
  String build() {
    final snap = ref.read(financialSnapshotProvider).value;
    final stored = snap?.preferences['date_format'];
    if (stored != null && supportedPatterns.contains(stored)) {
      return stored;
    }
    return supportedPatterns.first;
  }

  Future<void> setPattern(String pattern) async {
    if (!supportedPatterns.contains(pattern)) return;
    state = pattern;
    await ref
        .read(smartMoneyRepositoryProvider)
        .setPreference('date_format', pattern);
  }
}

final dateFormatProvider = NotifierProvider<DateFormatNotifier, String>(
  DateFormatNotifier.new,
);

// ---------------------------------------------------------------------------
// Derived selectors (strictly computed via FinancialEngine)
// ---------------------------------------------------------------------------

final filteredAccountsProvider = Provider<List<AccountEntity>>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  final scope = ref.watch(appScopeProvider);
  if (snap == null) return const [];
  return snap.accounts.where((a) {
    if (scope.type == ScopeType.person && scope.id != null) {
      return a.ownerPersonIds.contains(scope.id);
    }
    if (scope.type == ScopeType.household && scope.id != null) {
      return a.householdId == scope.id;
    }
    return true;
  }).toList();
});

final filteredTransactionsProvider = Provider<List<TransactionEntity>>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  final scope = ref.watch(appScopeProvider);
  if (snap == null) return const [];
  return snap.transactions.where((t) {
    if (scope.type == ScopeType.person && scope.id != null) {
      return t.personId == scope.id;
    }
    if (scope.type == ScopeType.household && scope.id != null) {
      return t.householdId == scope.id;
    }
    return true;
  }).toList();
});

final accountBalancesProvider = Provider<List<AccountBalanceResult>>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  final accounts = ref.watch(filteredAccountsProvider);
  if (snap == null) return const [];
  return accounts
      .map(
        (a) => FinancialEngine.calculateAccountBalance(
          account: a,
          allTransactions: snap.transactions,
        ),
      )
      .toList();
});

final loanPositionsProvider = Provider<List<LoanPosition>>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  final scope = ref.watch(appScopeProvider);
  if (snap == null) return const [];
  return snap.loans
      .where((l) {
        if (scope.type == ScopeType.person && scope.id != null) {
          return l.personId == scope.id;
        }
        if (scope.type == ScopeType.household && scope.id != null) {
          return l.householdId == scope.id;
        }
        return true;
      })
      .map(FinancialEngine.calculateLoanPosition)
      .toList();
});

final investmentPerformancesProvider = Provider<List<InvestmentPerformance>>((
  ref,
) {
  final snap = ref.watch(financialSnapshotProvider).value;
  final scope = ref.watch(appScopeProvider);
  if (snap == null) return const [];
  return snap.investments
      .where((i) {
        if (scope.type == ScopeType.person && scope.id != null) {
          return i.personId == scope.id;
        }
        if (scope.type == ScopeType.household && scope.id != null) {
          return i.householdId == scope.id;
        }
        return true;
      })
      .map(FinancialEngine.calculateInvestmentPerformance)
      .toList();
});

final sharedBalancesByPeriodProvider =
    Provider<Map<String, List<ParticipantPeriodBalance>>>((ref) {
      final snap = ref.watch(financialSnapshotProvider).value;
      if (snap == null) return const {};
      return {
        for (final p in snap.periods)
          p.id: FinancialEngine.calculatePeriodBalances(
            period: p,
            batches: snap.batches,
            settlements: snap.settlements,
          ),
      };
    });

final netWorthSummaryProvider = Provider<NetWorthSummary?>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  if (snap == null) return null;
  final reporting = ref.watch(reportingCurrencyProvider);
  final scope = ref.watch(appScopeProvider);
  final balances = ref.watch(accountBalancesProvider);
  final loanPositions = ref.watch(loanPositionsProvider);
  final investments = ref
      .watch(investmentPerformancesProvider)
      .map((p) => p.investment)
      .toList();
  final sharedByPeriod = ref.watch(sharedBalancesByPeriodProvider);

  final scopedShared = <ParticipantPeriodBalance>[];
  final selfPerson = snap.people.where((p) => p.isSelf).firstOrNull;
  final targetPersonId = scope.type == ScopeType.person
      ? scope.id
      : selfPerson?.id;
  if (targetPersonId != null) {
    for (final list in sharedByPeriod.values) {
      for (final row in list) {
        if (row.personId == targetPersonId) scopedShared.add(row);
      }
    }
  }

  return FinancialEngine.calculateNetWorth(
    reportingCurrency: reporting,
    accountBalances: balances,
    investments: investments,
    loanPositions: loanPositions,
    sharedBalancesForScope: scopedShared,
    rates: snap.exchangeRates,
  );
});

/// Real derived notifications strictly from persisted DB records.
class AppNotificationItem {
  const AppNotificationItem({
    required this.title,
    required this.subtitle,
    required this.severity,
    required this.route,
  });

  final String title;
  final String subtitle;
  final AuditStatus severity;
  final String route;
}

final derivedNotificationsProvider = Provider<List<AppNotificationItem>>((ref) {
  final snap = ref.watch(financialSnapshotProvider).value;
  if (snap == null) return const [];
  final now = DateTime.now().toUtc();
  final items = <AppNotificationItem>[];

  // Upcoming / overdue loans (within 7 days)
  for (final l in snap.loans.where((x) => x.status == LoanStatus.active)) {
    if (l.nextDueDate != null) {
      final days = l.nextDueDate!.difference(now).inDays;
      if (days < 0) {
        items.add(
          AppNotificationItem(
            title: 'Overdue loan payment: ${l.name}',
            subtitle: 'Due ${-days} day(s) ago • EMI ${l.emi.format()}',
            severity: AuditStatus.fail,
            route: '/wealth/loans/${l.id}',
          ),
        );
      } else if (days <= 7) {
        items.add(
          AppNotificationItem(
            title: 'Upcoming loan payment: ${l.name}',
            subtitle: 'Due in $days day(s) • EMI ${l.emi.format()}',
            severity: AuditStatus.warning,
            route: '/wealth/loans/${l.id}',
          ),
        );
      }
    }
  }

  // Unsettled shared expense periods
  final sharedMap = ref.watch(sharedBalancesByPeriodProvider);
  for (final p in snap.periods) {
    final rows = sharedMap[p.id] ?? const [];
    final unsettled = rows.where((r) => r.outstandingOwed.isPositive).length;
    if (unsettled > 0) {
      items.add(
        AppNotificationItem(
          title: 'Unsettled shared period: ${p.name}',
          subtitle:
              '$unsettled participant(s) have remaining balances (${p.currencyCode})',
          severity: AuditStatus.warning,
          route: '/shared/periods/${p.id}',
        ),
      );
    }
  }

  // Stale investment valuations (>30 days)
  for (final inv in snap.investments.where((x) => x.status == 'active')) {
    final latest = inv.latestValuation;
    if (latest != null && latest.isStaleAt(now)) {
      items.add(
        AppNotificationItem(
          title: 'Stale valuation: ${inv.name}',
          subtitle:
              'Last updated ${now.difference(latest.valuedAt).inDays} days ago.',
          severity: AuditStatus.warning,
          route: '/wealth/investments/${inv.id}',
        ),
      );
    }
  }

  // Negative active cash/bank balances
  for (final b in ref.watch(accountBalancesProvider)) {
    if (b.account.type.isCashEquivalent &&
        b.account.status == AccountStatus.active &&
        b.currentBalance.isNegative) {
      items.add(
        AppNotificationItem(
          title: 'Negative balance: ${b.account.name}',
          subtitle: 'Current balance ${b.currentBalance.format()}',
          severity: AuditStatus.warning,
          route: '/accounts/${b.account.id}',
        ),
      );
    }
  }

  // Stale FX cache
  if (snap.exchangeRates.isNotEmpty) {
    final newest = snap.exchangeRates
        .map((r) => r.fetchedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    if (now.difference(newest).inDays >= 7) {
      items.add(
        AppNotificationItem(
          title: 'Exchange rates are stale',
          subtitle:
              'Last updated ${now.difference(newest).inDays} days ago. Refresh when online.',
          severity: AuditStatus.warning,
          route: '/converter',
        ),
      );
    }
  }

  return items;
});
