import 'dart:io';

import 'package:drift/native.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

enum DatabaseStatus {
  ready,
  migrationFailed,
  downgradeDetected,
}

class DatabaseInitResult {
  final DatabaseStatus status;
  final AppDatabase? database;
  final String dbFilePath;
  final String? backupFilePath;
  final int? existingDbVersion;
  final int targetSchemaVersion;
  final String? errorMessage;

  const DatabaseInitResult({
    required this.status,
    required this.dbFilePath,
    required this.targetSchemaVersion,
    this.database,
    this.backupFilePath,
    this.existingDbVersion,
    this.errorMessage,
  });

  bool get isReady => status == DatabaseStatus.ready && database != null;
}

class DatabaseManager {
  static const String dbFileName = 'habits.sqlite';

  static String backupFileNameForVersion(int version) =>
      'habits.backup-v$version.sqlite';

  /// Reads PRAGMA user_version from an existing SQLite file without modifying it.
  static int readRawUserVersion(String filePath) {
    final file = File(filePath);
    if (!file.existsSync() || file.lengthSync() == 0) {
      return 0;
    }
    final rawDb = raw_sqlite.sqlite3.open(filePath);
    try {
      final result = rawDb.select('PRAGMA user_version;');
      if (result.isEmpty) return 0;
      return (result.first.values.first as int?) ?? 0;
    } finally {
      rawDb.dispose();
    }
  }

  /// Initializes the database safely at [directoryPath] (or the app's documents directory):
  /// 1. Checks if existing DB schemaVersion > targetSchemaVersion (downgrade guard).
  /// 2. If upgrading (0 < existingVersion < targetSchemaVersion), copies `habits.sqlite`
  ///    to `habits.backup-v{N}.sqlite` BEFORE running any migration.
  /// 3. If migration fails, preserves the backup AND restores the intact original DB file,
  ///    returning `DatabaseStatus.migrationFailed` so the UI displays the Recovery Screen.
  static Future<DatabaseInitResult> initialize({
    String? directoryPath,
    int targetSchemaVersion = 1,
    bool forceMigrationFailure = false,
  }) async {
    final dirPath =
        directoryPath ?? (await getApplicationDocumentsDirectory()).path;
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }

    final dbFilePath = p.join(dirPath, dbFileName);
    final dbFile = File(dbFilePath);
    final existingVersion = readRawUserVersion(dbFilePath);

    // 1. Downgrade protection: never wipe or overwrite a newer database!
    if (existingVersion > targetSchemaVersion) {
      return DatabaseInitResult(
        status: DatabaseStatus.downgradeDetected,
        dbFilePath: dbFilePath,
        existingDbVersion: existingVersion,
        targetSchemaVersion: targetSchemaVersion,
        errorMessage:
            'Your data was saved by a newer database version (v$existingVersion), '
            'while this app uses schema v$targetSchemaVersion. '
            'To keep your data safe, please install the newer version of Habit Chats.',
      );
    }

    // 2. Pre-migration backup: copy habits.sqlite -> habits.backup-v{N}.sqlite before migration!
    String? backupPath;
    if (existingVersion > 0 && existingVersion < targetSchemaVersion) {
      backupPath = p.join(
        dirPath,
        backupFileNameForVersion(existingVersion),
      );
      await dbFile.copy(backupPath);
    }

    // 3. Open Drift database and verify migration/initialization
    AppDatabase? db;
    try {
      db = AppDatabase(
        NativeDatabase(dbFile),
        targetSchemaVersion: targetSchemaVersion,
        forceMigrationFailure: forceMigrationFailure,
      );
      // Trigger opening & any pending onCreate / onUpgrade migration immediately
      await db.getTopLevelHabits();

      return DatabaseInitResult(
        status: DatabaseStatus.ready,
        database: db,
        dbFilePath: dbFilePath,
        backupFilePath: backupPath,
        existingDbVersion:
            existingVersion == 0 ? targetSchemaVersion : existingVersion,
        targetSchemaVersion: targetSchemaVersion,
      );
    } catch (e) {
      try {
        await db?.close();
      } catch (_) {}

      // Ensure original database file is restored intact from pre-migration backup
      if (backupPath != null && File(backupPath).existsSync()) {
        await File(backupPath).copy(dbFilePath);
      }

      return DatabaseInitResult(
        status: DatabaseStatus.migrationFailed,
        dbFilePath: dbFilePath,
        backupFilePath: backupPath,
        existingDbVersion: existingVersion,
        targetSchemaVersion: targetSchemaVersion,
        errorMessage: e.toString(),
      );
    }
  }
}
