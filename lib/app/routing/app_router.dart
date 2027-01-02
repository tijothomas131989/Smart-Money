import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/components/compact_components.dart';
import '../../core/finance/domain_models.dart';
import '../../features/accounts/presentation/account_detail_page.dart';
import '../../features/accounts/presentation/accounts_page.dart';
import '../../features/analysis/presentation/analysis_page.dart';
import '../../features/audit/presentation/audit_page.dart';
import '../../features/backup/presentation/backup_page.dart';
import '../../features/categories/presentation/categories_page.dart';
import '../../features/currency/presentation/currency_converter_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/households/presentation/households_page.dart';
import '../../features/people/presentation/people_page.dart';
import '../../features/reports/presentation/reports_page.dart';
import '../../features/settings/presentation/diagnostics_page.dart';
import '../../features/settings/presentation/notifications_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/shared_expenses/presentation/settlement_detail_page.dart';
import '../../features/shared_expenses/presentation/settlement_form_page.dart';
import '../../features/shared_expenses/presentation/shared_batch_detail_page.dart';
import '../../features/shared_expenses/presentation/shared_period_detail_page.dart';
import '../../features/shared_expenses/presentation/shared_purchase_form_page.dart';
import '../../features/transactions/presentation/transaction_detail_page.dart';
import '../../features/transactions/presentation/transaction_form_page.dart';
import '../../features/transactions/presentation/transactions_page.dart';
import '../../features/wealth/presentation/investment_detail_page.dart';
import '../../features/wealth/presentation/investment_form_page.dart';
import '../../features/wealth/presentation/loan_detail_page.dart';
import '../../features/wealth/presentation/loan_form_page.dart';
import '../../features/wealth/presentation/loan_repayment_form_page.dart';
import '../../features/wealth/presentation/wealth_page.dart';
import '../shell/smart_money_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRouter createSmartMoneyRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    errorBuilder: (context, state) => GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Page Not Found'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CompactEmptyState(
              icon: Icons.explore_off_outlined,
              title: 'Route unavailable',
              message: 'Could not open "${state.uri}".',
              actionLabel: 'Return Home',
              onAction: () => context.go('/home'),
            ),
          ),
        ),
      ),
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            SmartMoneyShell(navigationShell: navigationShell),
        branches: [
          // Slot 1: Home
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomePage()),
            ],
          ),
          // Slot 2: Transactions
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (_, _) => const TransactionsPage(),
              ),
            ],
          ),
          // Slot 3: Accounts (includes Shared Expenses & Settlements)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/accounts',
                builder: (_, _) => const AccountsPage(),
              ),
            ],
          ),
          // (Slot 4 in bottom bar is the Central FAB action — NOT a route!)
          // Slot 5: Wealth (Investments & Loans)
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/wealth', builder: (_, _) => const WealthPage()),
            ],
          ),
          // Slot 6: Analysis (10 analytical sections)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/analysis',
                builder: (_, _) => const AnalysisPage(),
              ),
            ],
          ),
          // Slot 7: Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),

      // Secondary destinations
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/people',
        builder: (_, _) => const PeoplePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/households',
        builder: (_, _) => const HouseholdsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/categories',
        builder: (_, _) => const CategoriesPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/accounts/:id',
        builder: (_, state) =>
            AccountDetailPage(accountId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/transactions/:id',
        builder: (_, state) =>
            TransactionDetailPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/shared/periods/:id',
        builder: (_, state) =>
            SharedPeriodDetailPage(periodId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/shared/batches/:id',
        builder: (_, state) =>
            SharedBatchDetailPage(batchId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/shared/settlements/:id',
        builder: (_, state) =>
            SettlementDetailPage(settlementId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/wealth/investments/:id',
        builder: (_, state) =>
            InvestmentDetailPage(investmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/wealth/loans/:id',
        builder: (_, state) =>
            LoanDetailPage(loanId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/converter',
        builder: (_, _) => const CurrencyConverterPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports',
        builder: (_, _) => const ReportsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/audit',
        builder: (_, _) => const AuditPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/notifications',
        builder: (_, _) => const NotificationsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/backup',
        builder: (_, _) => const BackupPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/diagnostics',
        builder: (_, _) => const DiagnosticsPage(),
      ),

      // Central FAB real Add/Create form routes
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/transaction',
        builder: (_, state) {
          final typeStr = state.uri.queryParameters['type'];
          final withItems = state.uri.queryParameters['items'] == 'true';
          final accountId = state.uri.queryParameters['accountId'];
          final loanId = state.uri.queryParameters['loanId'];
          final type = TransactionType.fromDb(typeStr ?? 'expense');
          return TransactionFormPage(
            initialType: type,
            includeItems: withItems,
            initialAccountId: accountId,
            initialLoanId: loanId,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/shared-purchase',
        builder: (_, state) => SharedPurchaseFormPage(
          initialPeriodId: state.uri.queryParameters['periodId'],
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/settlement',
        builder: (_, state) => SettlementFormPage(
          initialPeriodId: state.uri.queryParameters['periodId'],
          initialFromPersonId: state.uri.queryParameters['from'],
          initialToPersonId: state.uri.queryParameters['to'],
          initialAmount: state.uri.queryParameters['amount'],
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/investment',
        builder: (_, state) =>
            InvestmentFormPage(editId: state.uri.queryParameters['editId']),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/loan',
        builder: (_, _) => const LoanFormPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forms/loan-repayment',
        builder: (_, state) => LoanRepaymentFormPage(
          initialLoanId: state.uri.queryParameters['loanId'],
        ),
      ),
    ],
  );
}
