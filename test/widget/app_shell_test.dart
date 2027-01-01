import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_money/app/app.dart';
import 'package:smart_money/app/providers.dart';
import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/database/sqlite_smart_money_repository.dart';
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

  testWidgets(
    'App shell shows fixed 7-slot nav, Home converter, and all 8 FAB actions',
    (tester) async {
      tester.view.physicalSize = const Size(412 * 2, 915 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLoggerProvider.overrideWithValue(logger),
            appDatabaseProvider.overrideWithValue(db),
            smartMoneyRepositoryProvider.overrideWithValue(repo),
            securityServiceProvider.overrideWithValue(
              _UnlockedTestSecurity(logger),
            ),
            onboardingPromptEnabledProvider.overrideWithValue(false),
            financialSnapshotProvider.overrideWith(
              () => _PreloadedSnapshotNotifier(snapshot),
            ),
          ],
          child: const SmartMoneyApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Smart Money'), findsOneWidget);
      expect(find.text('All records'), findsNothing);
      expect(find.text('Currency Converter'), findsOneWidget);
      expect(find.text('Investments'), findsNothing);

      expect(find.text('Home'), findsWidgets);
      expect(find.text('Accounts'), findsWidgets);
      expect(find.text('Wealth'), findsWidgets);
      expect(find.text('Analysis'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);

      // Tap central FAB -> all 8 required actions appear
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Add Expense'), findsOneWidget);
      expect(find.text('Add Income'), findsOneWidget);
      expect(find.text('Transfer Between Accounts'), findsOneWidget);
      expect(find.text('Add Purchase / Items'), findsOneWidget);
      expect(find.text('Add Shared Purchase'), findsOneWidget);
      expect(find.text('Add Investment'), findsOneWidget);
      expect(find.text('Add Loan'), findsOneWidget);
      expect(find.text('Record Loan Repayment'), findsOneWidget);

      // Dismiss sheet and visit every primary tab
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accounts').last);
      await tester.pumpAndSettle();
      expect(find.text('Shared Expenses & Settlements'), findsOneWidget);

      await tester.tap(find.text('Wealth').last);
      await tester.pumpAndSettle();
      expect(find.text('Holdings & Charity'), findsOneWidget);

      await tester.tap(find.text('Analysis').last);
      await tester.pumpAndSettle();
      expect(find.text('Cash Flow & KPI Snapshot'), findsOneWidget);

      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('Theme & Appearance'), findsOneWidget);
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pumpAndSettle();
      expect(find.text('Pure Violet'), findsOneWidget);
      expect(find.text('Botanical Citrus'), findsOneWidget);

      await tester.tap(find.text('Preferences'));
      await tester.pumpAndSettle();
      expect(find.text('Date Format'), findsOneWidget);
      expect(find.text('Privacy & About Smart Money'), findsOneWidget);
    },
  );

  testWidgets(
    'Narrow 320px screen with 1.3x text scale renders bottom nav with zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: ProviderScope(
            overrides: [
              appLoggerProvider.overrideWithValue(logger),
              appDatabaseProvider.overrideWithValue(db),
              smartMoneyRepositoryProvider.overrideWithValue(repo),
              securityServiceProvider.overrideWithValue(
                _UnlockedTestSecurity(logger),
              ),
              onboardingPromptEnabledProvider.overrideWithValue(false),
              financialSnapshotProvider.overrideWith(
                () => _PreloadedSnapshotNotifier(snapshot),
              ),
            ],
            child: const SmartMoneyApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Smart Money'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    },
  );
}

class _PreloadedSnapshotNotifier extends SnapshotNotifier {
  _PreloadedSnapshotNotifier(this._initial);
  final FinancialSnapshot _initial;

  @override
  Future<FinancialSnapshot> build() async => _initial;
}

class _UnlockedTestSecurity extends SecurityService {
  _UnlockedTestSecurity(AppLogger logger) : super(logger: logger);

  @override
  Future<bool> isLockEnabled() async => false;

  @override
  Future<bool> isBiometricEnabled() async => false;

  @override
  Future<bool> canUseBiometrics() async => false;
}
