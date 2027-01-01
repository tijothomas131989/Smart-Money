import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../finance/domain_models.dart';
import '../finance/repository_contract.dart';
import '../logging/app_logger.dart';
import 'legacy_backup_codec.dart';

/// Automatic daily backup writer targeting:
/// `Documents/Smart Money/Backup/Smart_Money_Backup_-_dd_MMMM_yyyy_at_hh.mm_a.json`.
///
/// On Android 10–16, writes directly into public `Documents/Smart Money/Backup/`
/// via Scoped Storage `MediaStore.Files` (zero restricted storage permissions).
/// Gracefully falls back to app Documents dir on other platforms or older APIs.
class AutoBackupService {
  AutoBackupService({required this.repository, required this.logger});

  static const _channel = MethodChannel(
    'com.tijothomas.smart_money/documents_backup',
  );
  static const String appFolderName = 'Smart Money';
  static const String backupSubFolderName = 'Backup';
  static const String prefAutoEnabled = 'auto_daily_backup_enabled';
  static const String prefLastDate = 'auto_daily_backup_last_date';
  static const String prefLastPath = 'auto_daily_backup_last_path';

  final SmartMoneyRepository repository;
  final AppLogger logger;

  Future<bool> isEnabled() async {
    final prefs = (await repository.getPreferences()).valueOrNull ?? const {};
    return prefs[prefAutoEnabled] != 'false'; // Enabled by default
  }

  Future<void> setEnabled(bool enabled) =>
      repository.setPreference(prefAutoEnabled, enabled ? 'true' : 'false');

  /// Checks if today's automatic backup has already been written; if not (and
  /// real user data exists), writes it silently to `Documents/Smart Money/Backup/`.
  Future<String?> runIfDueToday(FinancialSnapshot snapshot) async {
    try {
      final enabled = snapshot.preferences[prefAutoEnabled] != 'false';
      if (!enabled) return null;

      final hasData =
          snapshot.transactions.isNotEmpty ||
          snapshot.loans.isNotEmpty ||
          snapshot.investments.isNotEmpty ||
          snapshot.accounts.isNotEmpty;
      if (!hasData) return null;

      final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (snapshot.preferences[prefLastDate] == todayKey) {
        return null;
      }
      return await runBackupNow(snapshot, recordAsDaily: true);
    } catch (e) {
      logger.error('auto_backup', 'Daily backup check failed', cause: e);
      return null;
    }
  }

  /// Writes the portable Smart Money JSON backup immediately into
  /// `Documents/Smart Money/Backup/` and logs the result in `backup_records`.
  Future<String?> runBackupNow(
    FinancialSnapshot snapshot, {
    bool recordAsDaily = false,
  }) async {
    final now = DateTime.now();
    final fileName = LegacyBackupCodec.buildBackupFileName(now);
    final jsonContent = LegacyBackupCodec.exportSnapshotToJson(snapshot);
    String savedLocation;

    if (Platform.isAndroid) {
      try {
        final uriOrPath = await _channel.invokeMethod<String>(
          'saveToDocuments',
          {
            'folder': '$appFolderName/$backupSubFolderName',
            'fileName': fileName,
            'content': jsonContent,
            'mimeType': 'application/json',
          },
        );
        if (uriOrPath != null && uriOrPath.isNotEmpty) {
          savedLocation = uriOrPath;
        } else {
          savedLocation = await _saveToFallbackDocuments(fileName, jsonContent);
        }
      } catch (e) {
        logger.info(
          'auto_backup',
          'MediaStore write unavailable, using app Documents fallback.',
        );
        savedLocation = await _saveToFallbackDocuments(fileName, jsonContent);
      }
    } else {
      savedLocation = await _saveToFallbackDocuments(fileName, jsonContent);
    }

    final todayKey = DateFormat('yyyy-MM-dd').format(now);
    if (recordAsDaily) {
      await repository.setPreference(prefLastDate, todayKey);
    }
    await repository.setPreference(prefLastPath, savedLocation);
    await repository.recordBackupEvent(
      BackupRecordEntity(
        id: const Uuid().v4(),
        operation: recordAsDaily ? 'auto_backup' : 'backup',
        fileName: fileName,
        schemaVersion: 1,
        checksumSha256: 'json-portable',
        encrypted: false,
        status: 'success',
        createdAt: now.toUtc(),
      ),
    );
    return savedLocation;
  }

  Future<String> _saveToFallbackDocuments(
    String fileName,
    String jsonContent,
  ) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(
      p.join(base.path, appFolderName, backupSubFolderName),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(jsonContent, flush: true);
    return file.path;
  }
}
