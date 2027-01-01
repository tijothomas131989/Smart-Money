import 'package:smart_money/core/database/app_database.dart';
import 'package:smart_money/core/logging/app_logger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens an isolated SQLite database via `sqflite_common_ffi` for automated tests
/// without bundling `libsqlite3.so` inside production Android builds.
Future<AppDatabase> openTestDatabase({
  String? filePath,
  AppLogger? logger,
}) async {
  sqfliteFfiInit();
  return AppDatabase.openWithFactory(
    factory: databaseFactoryFfi,
    filePath: filePath,
    logger: logger,
  );
}
