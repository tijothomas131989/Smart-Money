import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_money/app/providers.dart';
import 'package:smart_money/app/routing/app_router.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
import 'package:smart_money/core/design_system/theme/smart_money_theme.dart';
import 'package:smart_money/core/finance/repository_contract.dart';
import 'package:smart_money/core/logging/app_logger.dart';
import 'package:smart_money/core/security/security_service.dart';

import '../helpers/test_db.dart';

void main() {
  late AppLogger logger;
  late AppDatabase db;
  late SqliteSmartMoneyRepository repo;
  late FinancialSnapshot snapshot;

  setUpAll(() async {
    logger = AppLogger();
    db = await openTestDatabase(logger: logger);
    repo = SqliteSmartMoneyRepository(appDb: db, logger: logger);
    snapshot = (await repo.loadSnapshot()).valueOrNull!;
  });

  tearDownAll(() async {
    await db.close();
  });

  Future<GoRouter> pumpRoutedApp(WidgetTester tester) async {
    final router = createSmartMoneyRouter();
    tester.view.physicalSize = const Size(412 * 2, 915 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLoggerProvider.overrideWithValue(logger),
          appDatabaseProvider.overrideWithValue(db),
          smartMoneyRepositoryProvider.overrideWithValue(repo),
          securityServiceProvider.overrideWithValue(_TestSecurity(logger)),
          onboardingPromptEnabledProvider.overrideWithValue(false),
          financialSnapshotProvider.overrideWith(
            () => _PreloadedSnapshotNotifier(snapshot),
          ),
        ],
        child: MaterialApp.router(
          theme: SmartMoneyThemeEngine.buildTheme(
            SmartMoneyThemeFamily.emeraldForest,
            Brightness.light,
          ),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
    'all secondary destinations render cleanly and unknown route shows recovery',
    (tester) async {
      final router = await pumpRoutedApp(tester);

      final routeChecks = <(String route, String expectedTitle)>[
        ('/people', 'People'),
        ('/households', 'Households'),
        ('/categories', 'Categories'),
        ('/reports', 'Reports & Statements'),
        ('/notifications', 'Notifications & Alerts'),
        ('/converter', 'Currency Rates & Converter'),
        ('/does-not-exist-404', 'Route unavailable'),
      ];

      for (final (route, expected) in routeChecks) {
        router.go(route);
        await tester.pumpAndSettle();
        expect(
          find.text(expected),
          findsOneWidget,
          reason: 'Route $route missing "$expected"',
        );
      }

      // Recovery button navigates cleanly back to Home
      await tester.tap(find.text('Return Home'));
      await tester.pumpAndSettle();
      expect(find.text('Smart Money'), findsOneWidget);
    },
  );
}

class _PreloadedSnapshotNotifier extends SnapshotNotifier {
  _PreloadedSnapshotNotifier(this._initial);
  final FinancialSnapshot _initial;

  @override
  Future<FinancialSnapshot> build() async => _initial;
}

class _TestSecurity extends SecurityService {
  _TestSecurity(AppLogger logger) : super(logger: logger);

  @override
  Future<bool> isLockEnabled() async => false;

  @override
  Future<bool> isBiometricEnabled() async => false;

  @override
  Future<bool> canUseBiometrics() async => false;
}
