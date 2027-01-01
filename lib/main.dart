import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/database/app_database.dart';
import 'core/database/sqlite_smart_money_repository.dart';
import 'core/design_system/components/compact_components.dart';
import 'core/logging/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final logger = AppLogger();

  FlutterError.onError = (details) {
    logger.error('flutter', details.exceptionAsString());
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.critical('platform', 'Unhandled async error', cause: error);
    return true;
  };

  try {
    final db = await AppDatabase.openPersistent(logger: logger);
    final repo = SqliteSmartMoneyRepository(appDb: db, logger: logger);

    runApp(
      ProviderScope(
        overrides: [
          appLoggerProvider.overrideWithValue(logger),
          appDatabaseProvider.overrideWithValue(db),
          smartMoneyRepositoryProvider.overrideWithValue(repo),
        ],
        child: const SmartMoneyApp(),
      ),
    );
  } catch (e) {
    logger.critical('bootstrap', 'Database startup failed', cause: e);
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: CompactErrorState(
                message:
                    'Smart Money could not open its local database safely: $e',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
