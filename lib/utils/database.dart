import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:intl/intl.dart';
import 'logger.dart';

class DatabaseManager {
  static final DatabaseManager _instance = DatabaseManager._internal();
  factory DatabaseManager() => _instance;
  DatabaseManager._internal();

  Database? _database;
  String? _userId;

  Database? get database => _database;

  @visibleForTesting
  void setDatabaseForTesting(Database? db) => _database = db;

  String? get userId => _userId;

  String get _dbFileName =>
      _userId != null ? 'expenses_$_userId.db' : 'expenses.db';

  /// ربط قاعدة البيانات المحلية بحساب المستخدم الحالي.
  Future<void> setUserId(String? userId) async {
    if (_userId == userId) return;
    await closeConnection();
    _userId = userId;
  }

  Future<String> databasePath() async {
    if (kIsWeb) {
      return _dbFileName;
    }
    return join(await getDatabasesPath(), _dbFileName);
  }

  double asDouble(dynamic v, [double fallback = 0.0]) {
    if (v == null) return fallback;
    if (v is num) return v.toDouble();
    if (v is String) {
      final p = double.tryParse(v);
      if (p != null) return p;
    }
    return fallback;
  }

  int asInt(dynamic v, [int fallback = 0]) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) {
      final p = int.tryParse(v);
      if (p != null) return p;
    }
    return fallback;
  }

  Future<void> initializeDatabase() async {
    try {
      final path = await databasePath();
      _database = await openDatabase(
        path,
        version: 5,
        onCreate: (db, version) async {
          await _createTables(db);
          await _ensureSyncMetadata(db);
          await _installSyncRevisionTriggers(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createTables(db);
            await _runMigrations(db);
          }
          if (oldVersion < 3) {
            await _ensureSyncMetadata(db);
            await _installSyncRevisionTriggers(db);
          }
          if (oldVersion < 4) {
            await _upgradeToVersion4(db);
            await _installSyncRevisionTriggers(db);
          }
          if (oldVersion < 5) {
            await _upgradeToVersion5(db);
            await _installSyncRevisionTriggers(db);
          }
        },
      );
      await ensureSchemaVersion4(_database!);
      await ensureSchemaVersion5(_database!);
      await _database!.execute('PRAGMA foreign_keys = ON;');
    } catch (e) {
      AppLogger.logError('Failed to initialize database: $e');
    }
  }

  Future<void> closeConnection() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }

  Future<Uint8List> exportDatabaseBytes() async {
    final path = await databasePath();
    return await databaseFactory.readDatabaseBytes(path);
  }

  Future<void> importDatabaseBytes(Uint8List bytes) async {
    final path = await databasePath();
    await closeConnection();
    await databaseFactory.writeDatabaseBytes(path, bytes);
    await initializeDatabase();
  }

  Future<void> reopenConnection() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = await openDatabase(
      await databasePath(),
      version: 5,
      onCreate: (db, version) async {
        await _createTables(db);
        await _ensureSyncMetadata(db);
        await _installSyncRevisionTriggers(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createTables(db);
          await _runMigrations(db);
        }
        if (oldVersion < 3) {
          await _ensureSyncMetadata(db);
          await _installSyncRevisionTriggers(db);
        }
        if (oldVersion < 4) {
          await _upgradeToVersion4(db);
          await _installSyncRevisionTriggers(db);
        }
        if (oldVersion < 5) {
          await _upgradeToVersion5(db);
          await _installSyncRevisionTriggers(db);
        }
      },
    );
    await ensureSchemaVersion4(_database!);
    await ensureSchemaVersion5(_database!);
    await _database!.execute('PRAGMA foreign_keys = ON;');
  }

  Future<void> initializeNewDatabase() async {
    await closeConnection();
    final path = await databasePath();
    bool deletedCleanly = false;
    try {
      await deleteDatabase(path);
      deletedCleanly = true;
    } catch (e) {
      AppLogger.logWarning(
          'deleteDatabase failed ($e); falling back to clearing tables');
    }

    _database = await openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await _createTables(db);
        await _ensureSyncMetadata(db);
        await _installSyncRevisionTriggers(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createTables(db);
          await _runMigrations(db);
        }
        if (oldVersion < 3) {
          await _ensureSyncMetadata(db);
          await _installSyncRevisionTriggers(db);
        }
        if (oldVersion < 4) {
          await _upgradeToVersion4(db);
          await _installSyncRevisionTriggers(db);
        }
        if (oldVersion < 5) {
          await _upgradeToVersion5(db);
          await _installSyncRevisionTriggers(db);
        }
      },
    );

    if (!deletedCleanly) {
      await _clearAllTablesAndReset(_database!);
    }

    await ensureSchemaVersion4(_database!);
    await ensureSchemaVersion5(_database!);
    await _database!.execute('PRAGMA foreign_keys = ON;');
  }

  Future<void> _clearAllTablesAndReset(Database db) async {
    await db.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      final tables = await txn.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      );
      for (final row in tables) {
        final name = row['name'] as String?;
        if (name != null) {
          await txn.delete(name);
        }
      }
      try {
        await txn.delete('sqlite_sequence');
      } catch (_) {}
      await txn.execute('PRAGMA foreign_keys = ON');
    });
    await _ensureSyncMetadata(db);
    await _installSyncRevisionTriggers(db);
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        expense_id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT,
        unit TEXT,
        quantity REAL,
        price REAL,
        total_price REAL,
        consumption REAL DEFAULT 0,
        remaining REAL DEFAULT 0,
        is_miscellaneous INTEGER DEFAULT 0,
        is_drink INTEGER DEFAULT 0,
        date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS members (
        member_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        rank TEXT,
        contribution REAL,
        total_due REAL DEFAULT 0,
        carried_over REAL DEFAULT 0,
        date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meals (
        meal_id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_type TEXT,
        date TEXT,
        total_cost REAL,
        misc_total REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_items (
        meal_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER,
        item_name TEXT,
        quantity_used REAL,
        price_at_time REAL,
        FOREIGN KEY (meal_id) REFERENCES meals(meal_id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_records (
        meal_record_id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_type TEXT,
        date TEXT,
        member_id INTEGER,
        final_cost REAL,
        meal_id INTEGER,
        is_legacy INTEGER DEFAULT 1,
        FOREIGN KEY (member_id) REFERENCES members(member_id),
        FOREIGN KEY (meal_id) REFERENCES meals(meal_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS drink_records (
        drink_record_id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        drink_name TEXT,
        member_id INTEGER,
        quantity INTEGER,
        total_cost REAL,
        FOREIGN KEY (member_id) REFERENCES members(member_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS miscellaneous_expenses (
        misc_expense_id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        amount REAL,
        meal_type TEXT,
        meal_record_id INTEGER,
        member_id INTEGER,
        FOREIGN KEY (meal_record_id) REFERENCES meal_records(meal_record_id) ON DELETE CASCADE,
        FOREIGN KEY (member_id) REFERENCES members(member_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS miscellaneous_contributions (
        misc_contribution_id INTEGER PRIMARY KEY AUTOINCREMENT,
        member_id INTEGER,
        misc_amount REAL,
        meal_count INTEGER DEFAULT 0,
        distribution_date TEXT,
        FOREIGN KEY (member_id) REFERENCES members(member_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS archive_keys (
        archive_key_id INTEGER PRIMARY KEY AUTOINCREMENT,
        archive_name TEXT,
        start_date TEXT,
        end_date TEXT,
        archived_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS monthly_closures (
        closure_id INTEGER PRIMARY KEY AUTOINCREMENT,
        closure_date TEXT,
        year INTEGER,
        month INTEGER,
        archive_key_id INTEGER,
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS closure_summary (
        summary_id INTEGER PRIMARY KEY AUTOINCREMENT,
        closure_id INTEGER,
        member_id INTEGER,
        total_meals REAL,
        total_drinks REAL,
        total_miscellaneous REAL,
        total_consumption REAL,
        carried_over REAL DEFAULT 0,
        total_consumption_with_carried REAL DEFAULT 0,
        total_contribution REAL,
        remaining_cash REAL,
        FOREIGN KEY (closure_id) REFERENCES monthly_closures(closure_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS member_payments (
        payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
        member_id INTEGER,
        amount REAL,
        payment_type TEXT,
        notes TEXT,
        payment_date TEXT,
        FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_invoices (
        invoice_id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL,
        invoice_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        total_amount REAL DEFAULT 0,
        items_count INTEGER DEFAULT 0,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_invoice_items (
        invoice_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        expense_id INTEGER,
        item_name TEXT NOT NULL,
        unit TEXT,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        total_price REAL NOT NULL,
        is_miscellaneous INTEGER DEFAULT 0,
        is_drink INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (invoice_id) REFERENCES purchase_invoices(invoice_id) ON DELETE CASCADE
      )
    ''');

    await _createArchiveTables(db);
  }

  Future<void> _ensureSyncMetadata(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_metadata (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        updated_at TEXT NOT NULL,
        last_synced_remote_at TEXT
      )
    ''');
    final cols = await db.rawQuery('PRAGMA table_info(sync_metadata)');
    final colNames = cols.map((c) => c['name'] as String).toSet();
    if (!colNames.contains('last_synced_remote_at')) {
      await db.execute(
          'ALTER TABLE sync_metadata ADD COLUMN last_synced_remote_at TEXT');
    }
    await db.rawInsert(
      "INSERT OR IGNORE INTO sync_metadata (id, updated_at) VALUES (1, datetime('now'))",
    );
  }

  Future<void> _installSyncRevisionTriggers(Database db) async {
    const tables = [
      'expenses',
      'members',
      'meals',
      'meal_items',
      'meal_records',
      'drink_records',
      'miscellaneous_expenses',
      'miscellaneous_contributions',
      'archive_keys',
      'monthly_closures',
      'closure_summary',
      'closure_summary_archive',
      'expenses_archive',
      'members_archive',
      'meal_records_archive',
      'drink_records_archive',
      'miscellaneous_expenses_archive',
      'miscellaneous_contributions_archive',
      'monthly_totals_archive',
      'meals_archive',
      'meal_items_archive',
      'member_payments',
      'app_settings',
      'purchase_invoices',
      'purchase_invoice_items',
      'purchase_invoices_archive',
      'purchase_invoice_items_archive',
    ];
    for (final table in tables) {
      final triggerName = 'sync_bump_$table';
      await db.execute('DROP TRIGGER IF EXISTS $triggerName');
      await db.execute('''
        CREATE TRIGGER $triggerName
        AFTER INSERT ON $table
        BEGIN
          UPDATE sync_metadata SET updated_at = datetime('now') WHERE id = 1;
        END
      ''');
      await db.execute('DROP TRIGGER IF EXISTS ${triggerName}_upd');
      await db.execute('''
        CREATE TRIGGER ${triggerName}_upd
        AFTER UPDATE ON $table
        BEGIN
          UPDATE sync_metadata SET updated_at = datetime('now') WHERE id = 1;
        END
      ''');
      await db.execute('DROP TRIGGER IF EXISTS ${triggerName}_del');
      await db.execute('''
        CREATE TRIGGER ${triggerName}_del
        AFTER DELETE ON $table
        BEGIN
          UPDATE sync_metadata SET updated_at = datetime('now') WHERE id = 1;
        END
      ''');
    }
  }

  DateTime? _parseSqliteTimestamp(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final hasTimezone = trimmed.endsWith('Z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(trimmed);
    final normalized = hasTimezone
        ? trimmed
        : '${trimmed.replaceFirst(' ', 'T')}Z';
    return DateTime.tryParse(normalized)?.toLocal();
  }

  Future<DateTime?> getLocalRevisionTime() async {
    if (_database == null || !_database!.isOpen) await initializeDatabase();
    final row = await _database!.rawQuery(
      'SELECT updated_at FROM sync_metadata WHERE id = 1 LIMIT 1',
    );
    if (row.isEmpty) return null;
    return _parseSqliteTimestamp(row.first['updated_at'] as String?);
  }

  Future<DateTime?> getLastSyncedRemoteTime() async {
    if (_database == null || !_database!.isOpen) await initializeDatabase();
    await _ensureSyncMetadata(_database!);
    final row = await _database!.rawQuery(
      'SELECT last_synced_remote_at FROM sync_metadata WHERE id = 1 LIMIT 1',
    );
    if (row.isEmpty) return null;
    return _parseSqliteTimestamp(row.first['last_synced_remote_at'] as String?);
  }

  Future<void> setSyncTimestamps({
    DateTime? remoteTime,
    DateTime? localTime,
  }) async {
    if (_database == null || !_database!.isOpen) await initializeDatabase();
    await _ensureSyncMetadata(_database!);
    final localIso = (localTime ?? DateTime.now()).toUtc().toIso8601String();
    final remoteIso = remoteTime?.toUtc().toIso8601String();
    await _database!.rawUpdate(
      'UPDATE sync_metadata SET updated_at = ?, last_synced_remote_at = COALESCE(?, last_synced_remote_at) WHERE id = 1',
      [localIso, remoteIso],
    );
  }

  Future<bool> hasLocalData() async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      if (_database == null) return false;
      const tables = [
        'expenses',
        'members',
        'meals',
        'drink_records',
        'purchase_invoices',
        'monthly_closures',
        'expenses_archive',
      ];
      for (final table in tables) {
        final row =
            await _database!.rawQuery('SELECT COUNT(*) as cnt FROM $table');
        final cnt = (row.first['cnt'] as int?) ?? 0;
        if (cnt > 0) return true;
      }
      return false;
    } catch (e) {
      AppLogger.logError('Error checking hasLocalData: $e');
      return false;
    }
  }

  Future<void> touchLocalRevision() async {
    if (_database == null || !_database!.isOpen) await initializeDatabase();
    await _database!.rawUpdate(
      "UPDATE sync_metadata SET updated_at = datetime('now') WHERE id = 1",
    );
  }

  Future<void> _createArchiveTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS closure_summary_archive (
        summary_id INTEGER,
        closure_id INTEGER,
        member_id INTEGER,
        total_meals REAL,
        total_drinks REAL,
        total_miscellaneous REAL,
        total_consumption REAL,
        carried_over REAL DEFAULT 0,
        total_consumption_with_carried REAL DEFAULT 0,
        total_contribution REAL,
        remaining_cash REAL,
        archive_key_id INTEGER,
        PRIMARY KEY (summary_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses_archive (
        expense_id INTEGER,
        item_name TEXT,
        unit TEXT,
        quantity REAL,
        price REAL,
        total_price REAL,
        consumption REAL DEFAULT 0,
        remaining REAL DEFAULT 0,
        is_miscellaneous INTEGER DEFAULT 0,
        is_drink INTEGER DEFAULT 0,
        date TEXT,
        archive_key_id INTEGER,
        PRIMARY KEY (expense_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS members_archive (
        member_id INTEGER,
        name TEXT,
        rank TEXT,
        contribution REAL,
        total_due REAL,
        carried_over REAL DEFAULT 0,
        date TEXT,
        archive_key_id INTEGER,
        PRIMARY KEY (member_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_records_archive (
        meal_record_id INTEGER,
        meal_type TEXT,
        date TEXT,
        member_id INTEGER,
        final_cost REAL,
        archive_key_id INTEGER,
        meal_id INTEGER,
        is_legacy INTEGER DEFAULT 1,
        PRIMARY KEY (meal_record_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS drink_records_archive (
        drink_record_id INTEGER,
        date TEXT,
        drink_name TEXT,
        member_id INTEGER,
        quantity INTEGER,
        total_cost REAL,
        archive_key_id INTEGER,
        PRIMARY KEY (drink_record_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS miscellaneous_expenses_archive (
        misc_expense_id INTEGER,
        date TEXT,
        amount REAL,
        meal_type TEXT,
        meal_record_id INTEGER,
        archive_key_id INTEGER,
        PRIMARY KEY (misc_expense_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS miscellaneous_contributions_archive (
        misc_contribution_id INTEGER,
        member_id INTEGER,
        misc_amount REAL,
        meal_count INTEGER,
        distribution_date TEXT,
        archive_key_id INTEGER,
        PRIMARY KEY (misc_contribution_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meals_archive (
        meal_id INTEGER,
        meal_type TEXT,
        date TEXT,
        total_cost REAL,
        misc_total REAL DEFAULT 0,
        archive_key_id INTEGER,
        PRIMARY KEY (meal_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_items_archive (
        meal_item_id INTEGER,
        meal_id INTEGER,
        item_name TEXT,
        quantity_used REAL,
        price_at_time REAL,
        archive_key_id INTEGER,
        PRIMARY KEY (meal_item_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS monthly_totals_archive (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        archive_key_id INTEGER,
        total_meals INTEGER,
        total_drinks INTEGER,
        total_misc REAL,
        total_consumption REAL,
        total_carried_over REAL DEFAULT 0,
        total_contributions REAL,
        total_collected_payments REAL DEFAULT 0,
        opening_cash REAL DEFAULT 0,
        remaining_items REAL,
        remaining_cash REAL,
        recorded_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_invoices_archive (
        invoice_id INTEGER,
        invoice_number TEXT NOT NULL,
        invoice_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        total_amount REAL DEFAULT 0,
        items_count INTEGER DEFAULT 0,
        notes TEXT,
        archive_key_id INTEGER,
        PRIMARY KEY (invoice_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_invoice_items_archive (
        invoice_item_id INTEGER,
        invoice_id INTEGER NOT NULL,
        expense_id INTEGER,
        item_name TEXT NOT NULL,
        unit TEXT,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        total_price REAL NOT NULL,
        is_miscellaneous INTEGER DEFAULT 0,
        is_drink INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        archive_key_id INTEGER,
        PRIMARY KEY (invoice_item_id, archive_key_id),
        FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
      )
    ''');
  }

  Future<void> _runMigrations(Database db) async {
    try {
      // Check and add columns for miscellaneous_expenses
      var columns =
          await db.rawQuery('PRAGMA table_info(miscellaneous_expenses)');
      var columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('meal_record_id')) {
        await db.execute(
            'ALTER TABLE miscellaneous_expenses ADD COLUMN meal_record_id INTEGER');
      }
      if (!columnNames.contains('member_id')) {
        await db.execute(
            'ALTER TABLE miscellaneous_expenses ADD COLUMN member_id INTEGER REFERENCES members(member_id)');
      }

      // Check and add columns for miscellaneous_contributions
      columns =
          await db.rawQuery('PRAGMA table_info(miscellaneous_contributions)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('meal_count')) {
        await db.execute(
            'ALTER TABLE miscellaneous_contributions ADD COLUMN meal_count INTEGER DEFAULT 0');
      }
      if (!columnNames.contains('distribution_date')) {
        await db.execute(
            'ALTER TABLE miscellaneous_contributions ADD COLUMN distribution_date TEXT');
      }

      // Check and add missing columns for expenses
      columns = await db.rawQuery('PRAGMA table_info(expenses)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('unit')) {
        await db.execute('ALTER TABLE expenses ADD COLUMN unit TEXT');
        AppLogger.logInfo('Added unit column to expenses table');
      }
      if (!columnNames.contains('remaining')) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN remaining REAL DEFAULT 0');
        AppLogger.logInfo('Added remaining column to expenses table');
      }
      if (!columnNames.contains('consumption')) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN consumption REAL DEFAULT 0');
        AppLogger.logInfo('Added consumption column to expenses table');
      }
      if (!columnNames.contains('is_miscellaneous')) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN is_miscellaneous INTEGER DEFAULT 0');
        AppLogger.logInfo('Added is_miscellaneous column to expenses table');
      }
      if (!columnNames.contains('is_drink')) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN is_drink INTEGER DEFAULT 0');
        AppLogger.logInfo('Added is_drink column to expenses table');
      }
      if (!columnNames.contains('total_price')) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN total_price REAL DEFAULT 0');
        AppLogger.logInfo('Added total_price column to expenses table');
      }

      // Check and add missing columns for expenses_archive
      columns = await db.rawQuery('PRAGMA table_info(expenses_archive)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('unit')) {
        await db.execute('ALTER TABLE expenses_archive ADD COLUMN unit TEXT');
        AppLogger.logInfo('Added unit column to expenses_archive table');
      }
      if (!columnNames.contains('remaining')) {
        await db.execute(
            'ALTER TABLE expenses_archive ADD COLUMN remaining REAL DEFAULT 0');
        AppLogger.logInfo('Added remaining column to expenses_archive table');
      }
      if (!columnNames.contains('consumption')) {
        await db.execute(
            'ALTER TABLE expenses_archive ADD COLUMN consumption REAL DEFAULT 0');
        AppLogger.logInfo('Added consumption column to expenses_archive table');
      }
      if (!columnNames.contains('is_miscellaneous')) {
        await db.execute(
            'ALTER TABLE expenses_archive ADD COLUMN is_miscellaneous INTEGER DEFAULT 0');
        AppLogger.logInfo(
            'Added is_miscellaneous column to expenses_archive table');
      }
      if (!columnNames.contains('is_drink')) {
        await db.execute(
            'ALTER TABLE expenses_archive ADD COLUMN is_drink INTEGER DEFAULT 0');
        AppLogger.logInfo('Added is_drink column to expenses_archive table');
      }
      if (!columnNames.contains('total_price')) {
        await db.execute(
            'ALTER TABLE expenses_archive ADD COLUMN total_price REAL DEFAULT 0');
        AppLogger.logInfo('Added total_price column to expenses_archive table');
      }

      // Migration for decimal quantities - check if quantity column is still INTEGER
      columns = await db.rawQuery('PRAGMA table_info(expenses)');
      var expenseColumns = columns
          .map((col) =>
              {'name': col['name'] as String, 'type': col['type'] as String})
          .toList();

      var quantityColumn = expenseColumns
          .firstWhere((col) => col['name'] == 'quantity', orElse: () => {});
      if (quantityColumn.isNotEmpty && quantityColumn['type'] == 'INTEGER') {
        AppLogger.logInfo('Migrating quantity columns from INTEGER to REAL');

        // Create temporary table with new schema
        await db.execute('''
          CREATE TABLE expenses_temp (
            expense_id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_name TEXT,
            unit TEXT,
            quantity REAL,
            price REAL,
            total_price REAL,
            consumption REAL DEFAULT 0,
            remaining REAL DEFAULT 0,
            is_miscellaneous INTEGER DEFAULT 0,
            is_drink INTEGER DEFAULT 0,
            date TEXT
          )
        ''');

        // Copy data from old table to new table
        await db.execute('''
          INSERT INTO expenses_temp 
          SELECT expense_id, item_name, unit, CAST(quantity AS REAL), price, total_price, 
                 CAST(consumption AS REAL), CAST(remaining AS REAL), 
                 is_miscellaneous, is_drink, date 
          FROM expenses
        ''');

        // Drop old table
        await db.execute('DROP TABLE expenses');

        // Rename temporary table
        await db.execute('ALTER TABLE expenses_temp RENAME TO expenses');

        AppLogger.logInfo(
            'Successfully migrated expenses table to use REAL quantities');
      }

      // Check and add meal_id and is_legacy columns to meal_records
      columns = await db.rawQuery('PRAGMA table_info(meal_records)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('meal_id')) {
        await db.execute(
            'ALTER TABLE meal_records ADD COLUMN meal_id INTEGER REFERENCES meals(meal_id)');
        AppLogger.logInfo('Added meal_id column to meal_records table');
      }
      if (!columnNames.contains('is_legacy')) {
        await db.execute(
            'ALTER TABLE meal_records ADD COLUMN is_legacy INTEGER DEFAULT 1');
        AppLogger.logInfo('Added is_legacy column to meal_records table');
      }

      // Check and add meal_id column to meal_records_archive
      columns = await db.rawQuery('PRAGMA table_info(meal_records_archive)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('meal_id')) {
        await db.execute(
            'ALTER TABLE meal_records_archive ADD COLUMN meal_id INTEGER');
        AppLogger.logInfo('Added meal_id column to meal_records_archive table');
      }
      if (!columnNames.contains('is_legacy')) {
        await db.execute(
            'ALTER TABLE meal_records_archive ADD COLUMN is_legacy INTEGER DEFAULT 1');
        AppLogger.logInfo(
            'Added is_legacy column to meal_records_archive table');
      }

      // Create retroactive meal_ids for existing meal_records
      final existingMealRecords = await db.rawQuery('''
        SELECT meal_record_id, meal_type, date FROM meal_records WHERE meal_id IS NULL
      ''');

      if (existingMealRecords.isNotEmpty) {
        AppLogger.logInfo(
            'Creating retroactive meal_ids for ${existingMealRecords.length} meal records');

        // Group meal_records by date and meal_type
        final Map<String, List<int>> mealGroups = {};
        for (final record in existingMealRecords) {
          final key = '${record['date']}_${record['meal_type']}';
          final mealRecordId = record['meal_record_id'] as int;
          if (!mealGroups.containsKey(key)) {
            mealGroups[key] = [];
          }
          mealGroups[key]!.add(mealRecordId);
        }

        // Create meals and update meal_records
        for (final entry in mealGroups.entries) {
          final parts = entry.key.split('_');
          final date = parts[0];
          final mealType = parts[1];
          final mealRecordIds = entry.value;

          // Calculate total cost for this meal group
          final totalCostResult = await db.rawQuery('''
            SELECT SUM(final_cost) as total_cost FROM meal_records 
            WHERE meal_record_id IN (${mealRecordIds.join(',')})
          ''');

          final totalCost = asDouble(totalCostResult.first['total_cost'], 0.0);

          // Insert into meals table
          final mealId = await db.rawInsert('''
            INSERT INTO meals (meal_type, date, total_cost) VALUES (?, ?, ?)
          ''', [mealType, date, totalCost]);

          // Update meal_records with meal_id and set is_legacy=0
          await db.rawUpdate('''
            UPDATE meal_records SET meal_id = ?, is_legacy = 0 
            WHERE meal_record_id IN (${mealRecordIds.join(',')})
          ''', [mealId]);
        }

        // For any remaining meal_records without meal_id, set is_legacy=1
        await db.rawUpdate('''
          UPDATE meal_records SET is_legacy = 1 WHERE meal_id IS NULL
        ''');

        AppLogger.logInfo('Successfully created retroactive meal_ids');
      }

      // Check and add year and month columns to monthly_closures
      columns = await db.rawQuery('PRAGMA table_info(monthly_closures)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('year')) {
        await db
            .execute('ALTER TABLE monthly_closures ADD COLUMN year INTEGER');
        AppLogger.logInfo('Added year column to monthly_closures table');
      }
      if (!columnNames.contains('month')) {
        await db
            .execute('ALTER TABLE monthly_closures ADD COLUMN month INTEGER');
        AppLogger.logInfo('Added month column to monthly_closures table');
      }

      // Populate year and month columns from closure_date for existing records
      final existingClosures = await db.rawQuery('''
        SELECT closure_id, closure_date FROM monthly_closures WHERE year IS NULL OR month IS NULL
      ''');

      if (existingClosures.isNotEmpty) {
        AppLogger.logInfo(
            'Populating year and month columns for ${existingClosures.length} monthly closures');

        for (final closure in existingClosures) {
          final closureId = closure['closure_id'] as int;
          final closureDate = closure['closure_date'] as String?;

          if (closureDate != null && closureDate.isNotEmpty) {
            try {
              final date = DateTime.parse(closureDate);
              await db.rawUpdate(
                'UPDATE monthly_closures SET year = ?, month = ? WHERE closure_id = ?',
                [date.year, date.month, closureId],
              );
            } catch (e) {
              AppLogger.logError('Error parsing closure date $closureDate: $e');
            }
          }
        }

        AppLogger.logInfo(
            'Successfully populated year and month columns for monthly closures');
      }
    } catch (e) {
      AppLogger.logError('Error during migrations: $e');
    }
  }

  Future<void> ensureSchemaVersion4([DatabaseExecutor? executor]) async {
    final db = executor ?? _database;
    if (db == null) return;
    try {
      await _createArchiveTables(db);

      var columns = await db.rawQuery('PRAGMA table_info(members)');
      var columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('carried_over')) {
        await db.execute(
            'ALTER TABLE members ADD COLUMN carried_over REAL DEFAULT 0');
        AppLogger.logInfo('Added carried_over column to members table');
      }

      columns = await db.rawQuery('PRAGMA table_info(members_archive)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('carried_over')) {
        await db.execute(
            'ALTER TABLE members_archive ADD COLUMN carried_over REAL DEFAULT 0');
        AppLogger.logInfo('Added carried_over column to members_archive table');
      }

      columns = await db.rawQuery('PRAGMA table_info(closure_summary)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('carried_over')) {
        await db.execute(
            'ALTER TABLE closure_summary ADD COLUMN carried_over REAL DEFAULT 0');
      }
      if (!columnNames.contains('total_consumption_with_carried')) {
        await db.execute(
            'ALTER TABLE closure_summary ADD COLUMN total_consumption_with_carried REAL DEFAULT 0');
      }

      columns = await db.rawQuery('PRAGMA table_info(closure_summary_archive)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('carried_over')) {
        await db.execute(
            'ALTER TABLE closure_summary_archive ADD COLUMN carried_over REAL DEFAULT 0');
      }
      if (!columnNames.contains('total_consumption_with_carried')) {
        await db.execute(
            'ALTER TABLE closure_summary_archive ADD COLUMN total_consumption_with_carried REAL DEFAULT 0');
      }

      columns = await db.rawQuery('PRAGMA table_info(monthly_totals_archive)');
      columnNames = columns.map((col) => col['name'] as String).toList();
      if (!columnNames.contains('total_carried_over')) {
        await db.execute(
            'ALTER TABLE monthly_totals_archive ADD COLUMN total_carried_over REAL DEFAULT 0');
        AppLogger.logInfo(
            'Added total_carried_over column to monthly_totals_archive table');
      }
      if (!columnNames.contains('total_collected_payments')) {
        await db.execute(
            'ALTER TABLE monthly_totals_archive ADD COLUMN total_collected_payments REAL DEFAULT 0');
        AppLogger.logInfo(
            'Added total_collected_payments column to monthly_totals_archive table');
      }
      if (!columnNames.contains('opening_cash')) {
        await db.execute(
            'ALTER TABLE monthly_totals_archive ADD COLUMN opening_cash REAL DEFAULT 0');
        AppLogger.logInfo(
            'Added opening_cash column to monthly_totals_archive table');
      }

      await db.execute('''
        CREATE TABLE IF NOT EXISTS member_payments (
          payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
          member_id INTEGER,
          amount REAL,
          payment_type TEXT,
          notes TEXT,
          payment_date TEXT,
          FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE CASCADE
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_settings (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');

      // Create indexes for high performance queries
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_meal_records_member ON meal_records(member_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_drink_records_member ON drink_records(member_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_misc_contrib_member ON miscellaneous_contributions(member_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_member_payments_member ON member_payments(member_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_expenses_misc ON expenses(is_miscellaneous)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_meals_archive_key ON meals_archive(archive_key_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_meal_items_archive_key ON meal_items_archive(archive_key_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_meal_items_archive_meal ON meal_items_archive(meal_id)');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS purchase_invoices (
          invoice_id INTEGER PRIMARY KEY AUTOINCREMENT,
          invoice_number TEXT NOT NULL,
          invoice_date TEXT NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          total_amount REAL DEFAULT 0,
          items_count INTEGER DEFAULT 0,
          notes TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS purchase_invoice_items (
          invoice_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
          invoice_id INTEGER NOT NULL,
          expense_id INTEGER,
          item_name TEXT NOT NULL,
          unit TEXT,
          quantity REAL NOT NULL,
          unit_price REAL NOT NULL,
          total_price REAL NOT NULL,
          is_miscellaneous INTEGER DEFAULT 0,
          is_drink INTEGER DEFAULT 0,
          created_at TEXT NOT NULL,
          FOREIGN KEY (invoice_id) REFERENCES purchase_invoices(invoice_id) ON DELETE CASCADE
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS purchase_invoices_archive (
          invoice_id INTEGER,
          invoice_number TEXT NOT NULL,
          invoice_date TEXT NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          total_amount REAL DEFAULT 0,
          items_count INTEGER DEFAULT 0,
          notes TEXT,
          archive_key_id INTEGER,
          PRIMARY KEY (invoice_id, archive_key_id),
          FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS purchase_invoice_items_archive (
          invoice_item_id INTEGER,
          invoice_id INTEGER NOT NULL,
          expense_id INTEGER,
          item_name TEXT NOT NULL,
          unit TEXT,
          quantity REAL NOT NULL,
          unit_price REAL NOT NULL,
          total_price REAL NOT NULL,
          is_miscellaneous INTEGER DEFAULT 0,
          is_drink INTEGER DEFAULT 0,
          created_at TEXT NOT NULL,
          archive_key_id INTEGER,
          PRIMARY KEY (invoice_item_id, archive_key_id),
          FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
        )
      ''');

      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice ON purchase_invoice_items(invoice_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_invoice_items_archive_invoice ON purchase_invoice_items_archive(invoice_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_invoices_archive_key ON purchase_invoices_archive(archive_key_id)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_invoice_items_archive_key ON purchase_invoice_items_archive(archive_key_id)');

      await _migrateLegacyExpensesToInvoices(db);
    } catch (e) {
      AppLogger.logError('Error in ensureSchemaVersion4: $e');
    }
  }

  Future<void> _upgradeToVersion4(Database db) async {
    await ensureSchemaVersion4(db);
    AppLogger.logInfo('Successfully upgraded database to version 4');
  }

  /// ترقية الإصدار 5: فك قيد Foreign Key في closure_summary عن members مع بقاء السجلات التاريخية.
  Future<void> ensureSchemaVersion5([DatabaseExecutor? executor]) async {
    final db = executor ?? _database;
    if (db == null) return;
    try {
      await _ensureSyncMetadata(db);
      final fkList =
          await db.rawQuery('PRAGMA foreign_key_list(closure_summary)');
      final hasMembersFk = fkList.any((row) => row['table'] == 'members');
      if (!hasMembersFk) return;

      await db.execute('''
        CREATE TABLE closure_summary_new (
          summary_id INTEGER PRIMARY KEY AUTOINCREMENT,
          closure_id INTEGER,
          member_id INTEGER,
          total_meals REAL,
          total_drinks REAL,
          total_miscellaneous REAL,
          total_consumption REAL,
          carried_over REAL DEFAULT 0,
          total_consumption_with_carried REAL DEFAULT 0,
          total_contribution REAL,
          remaining_cash REAL,
          FOREIGN KEY (closure_id) REFERENCES monthly_closures(closure_id)
        )
      ''');

      await db.execute('''
        INSERT INTO closure_summary_new (
          summary_id, closure_id, member_id, total_meals, total_drinks,
          total_miscellaneous, total_consumption, carried_over,
          total_consumption_with_carried, total_contribution, remaining_cash
        )
        SELECT
          summary_id, closure_id, member_id, total_meals, total_drinks,
          total_miscellaneous, total_consumption,
          COALESCE(carried_over, 0),
          COALESCE(total_consumption_with_carried, 0),
          total_contribution, remaining_cash
        FROM closure_summary
      ''');

      await db.execute('DROP TABLE closure_summary');
      await db.execute(
          'ALTER TABLE closure_summary_new RENAME TO closure_summary');

      if (db is Database) {
        await _installSyncRevisionTriggers(db);
      }
      AppLogger.logInfo(
          'Successfully migrated closure_summary to drop members FK');
    } catch (e) {
      AppLogger.logError('Error in ensureSchemaVersion5: $e');
    }
  }

  Future<void> _upgradeToVersion5(Database db) async {
    await ensureSchemaVersion5(db);
    AppLogger.logInfo('Successfully upgraded database to version 5');
  }

  Future<void> executeQuery(String query, [List<dynamic>? params]) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      await _database!.execute(query, params);
    } catch (e) {
      AppLogger.logError('Error executing query: $e');
    }
  }

  Future<List<Map<String, dynamic>>> fetchAll(String query,
      [List<dynamic>? params]) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      return await _database!.rawQuery(query, params);
    } catch (e) {
      AppLogger.logError('Error fetching data: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> fetchOne(String query,
      [List<dynamic>? params]) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      final result = await _database!.rawQuery(query, params);
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      AppLogger.logError('Error fetching single record: $e');
      return null;
    }
  }

  Future<void> transaction(Function(DatabaseExecutor) transactionBlock) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      await _database!.transaction((txn) async {
        await transactionBlock(txn);
      });
    } catch (e) {
      AppLogger.logError('Error during transaction: $e');
      rethrow;
    }
  }

  Future<void> close() async {
    await _database?.close();
  }

  Future<String?> getFirstTransactionDate(DatabaseExecutor db) async {
    try {
      final queries = [
        "SELECT MIN(date) FROM meal_records",
        "SELECT MIN(date) FROM drink_records",
        "SELECT MIN(date) FROM expenses",
      ];

      final dates = <String>[];
      for (final q in queries) {
        final result = await db.rawQuery(q);
        final date = result.first.values.first as String?;
        if (date != null) {
          dates.add(date);
        }
      }

      final minDate = dates.isNotEmpty
          ? dates.reduce((a, b) => a.compareTo(b) < 0 ? a : b)
          : null;
      AppLogger.logInfo("First transaction date: $minDate");
      return minDate;
    } catch (e) {
      AppLogger.logError("Error getting first transaction date: $e");
      return null;
    }
  }

  Future<String> getMonthlyClosureStartDate(DatabaseExecutor db) async {
    try {
      final prev = await db.rawQuery(
        "SELECT MAX(end_date) as max_end_date FROM archive_keys WHERE end_date IS NOT NULL",
      );
      final prevEndDateStr =
          (prev.isNotEmpty && prev.first['max_end_date'] != null)
              ? prev.first['max_end_date'] as String
              : null;

      final dates = <String>[];
      final queries = [
        "SELECT MIN(date) as min_date FROM meal_records",
        "SELECT MIN(date) as min_date FROM drink_records",
        "SELECT MIN(distribution_date) as min_date FROM miscellaneous_contributions",
      ];
      for (final q in queries) {
        final res = await db.rawQuery(q);
        if (res.isNotEmpty && res.first['min_date'] != null) {
          final d = res.first['min_date'] as String;
          if (d.isNotEmpty) dates.add(d);
        }
      }

      if (dates.isNotEmpty) {
        final earliestActive =
            dates.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
        if (prevEndDateStr != null && prevEndDateStr.isNotEmpty) {
          if (earliestActive.compareTo(prevEndDateStr) > 0) {
            return earliestActive;
          }
        } else {
          return earliestActive;
        }
      }

      if (prevEndDateStr != null && prevEndDateStr.isNotEmpty) {
        try {
          final prevDt = DateTime.parse(prevEndDateStr);
          final nextDay = prevDt.add(const Duration(days: 1));
          return DateFormat('yyyy-MM-dd').format(nextDay);
        } catch (_) {}
      }

      final now = DateTime.now();
      return DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1));
    } catch (e) {
      AppLogger.logError("Error calculating monthly closure start date: $e");
      final now = DateTime.now();
      return DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1));
    }
  }

  Future<int?> createMonthlyArchiveKey(
      DatabaseExecutor db, String closureDate) async {
    try {
      final startDate = await getMonthlyClosureStartDate(db);
      final nowDt = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
      final archiveName = "Month_${startDate}_to_$closureDate";

      final keyId = await db.rawInsert(
        "INSERT INTO archive_keys (archive_name, start_date, end_date, archived_at) VALUES (?, ?, ?, ?)",
        [archiveName, startDate, closureDate, nowDt],
      );
      AppLogger.logInfo(
          "Created new monthly archive key: $keyId ($startDate to $closureDate)");
      return keyId;
    } catch (e) {
      AppLogger.logError("Error creating monthly archive key: $e");
      return null;
    }
  }

  Future<int?> getOrCreateArchiveKey(
      DatabaseExecutor db, String firstDate) async {
    try {
      final existing = await db.rawQuery(
        "SELECT archive_key_id FROM archive_keys WHERE end_date IS NULL",
      );

      final nowDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final nowDt = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());

      if (existing.isNotEmpty) {
        final keyId = existing.first['archive_key_id'] as int;
        return keyId;
      } else {
        final archiveName = "Dist_${firstDate}_to_$nowDate";
        final keyId = await db.rawInsert(
          "INSERT INTO archive_keys (archive_name, start_date, end_date, archived_at) VALUES (?, ?, ?, ?)",
          [archiveName, firstDate, nowDate, nowDt],
        );
        AppLogger.logInfo("Created new archive key: $keyId");
        return keyId;
      }
    } catch (e) {
      AppLogger.logError("Error creating archive key: $e");
      return null;
    }
  }

  Future<int?> getMealIdForRecord(int mealRecordId) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      final result = await _database!.rawQuery(
        'SELECT meal_id FROM meal_records WHERE meal_record_id = ?',
        [mealRecordId],
      );
      return result.isNotEmpty ? result.first['meal_id'] as int? : null;
    } catch (e) {
      AppLogger.logError('Error getting meal_id for record $mealRecordId: $e');
      return null;
    }
  }

  Future<bool> reverseMealEffects(int mealId) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();

      await _database!.transaction((txn) async {
        // Get all meal items for this meal
        final mealItems = await txn.rawQuery(
          'SELECT item_name, quantity_used FROM meal_items WHERE meal_id = ?',
          [mealId],
        );

        // Reverse consumption in expenses
        for (final item in mealItems) {
          final itemName = item['item_name'] as String;
          final quantityUsed = asDouble(item['quantity_used']);

          await txn.rawUpdate(
            'UPDATE expenses SET consumption = consumption - ?, remaining = remaining + ? WHERE item_name = ?',
            [quantityUsed, quantityUsed, itemName],
          );
        }

        // Get all meal records for this meal
        final mealRecords = await txn.rawQuery(
          'SELECT member_id, final_cost FROM meal_records WHERE meal_id = ?',
          [mealId],
        );

        // Reverse member dues
        for (final record in mealRecords) {
          final memberId = asInt(record['member_id']);
          final finalCost = asDouble(record['final_cost']);

          await txn.rawUpdate(
            'UPDATE members SET total_due = total_due - ? WHERE member_id = ?',
            [finalCost, memberId],
          );
        }

        // Delete miscellaneous expenses linked to this meal's records
        await txn.rawDelete(
          'DELETE FROM miscellaneous_expenses WHERE meal_record_id IN (SELECT meal_record_id FROM meal_records WHERE meal_id = ?)',
          [mealId],
        );

        // Delete meal records
        await txn.rawDelete(
          'DELETE FROM meal_records WHERE meal_id = ?',
          [mealId],
        );

        // Delete meal items
        await txn.rawDelete(
          'DELETE FROM meal_items WHERE meal_id = ?',
          [mealId],
        );

        // Delete the meal itself
        await txn.rawDelete(
          'DELETE FROM meals WHERE meal_id = ?',
          [mealId],
        );
      });

      AppLogger.logInfo(
          'Successfully reversed meal effects for meal_id: $mealId');
      return true;
    } catch (e) {
      AppLogger.logError(
          'Error reversing meal effects for meal_id $mealId: $e');
      return false;
    }
  }

  Future<String> getAppSetting(String key, [String defaultValue = '']) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      final res = await _database!.rawQuery(
        'SELECT value FROM app_settings WHERE key = ?',
        [key],
      );
      if (res.isNotEmpty && res.first['value'] != null) {
        return res.first['value'] as String;
      }
    } catch (e) {
      AppLogger.logError('Error getting app setting $key: $e');
    }
    return defaultValue;
  }

  Future<void> setAppSetting(String key, String value) async {
    try {
      if (_database == null || !_database!.isOpen) await initializeDatabase();
      await _database!.rawInsert(
        'INSERT OR REPLACE INTO app_settings (key, value) VALUES (?, ?)',
        [key, value],
      );
    } catch (e) {
      AppLogger.logError('Error setting app setting $key: $e');
    }
  }

  Future<Map<String, bool>?> getTableColumnSettings(String tableKey) async {
    try {
      final jsonStr = await getAppSetting('table_cols_$tableKey');
      if (jsonStr.isNotEmpty) {
        final decoded = json.decode(jsonStr);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v == true));
        }
      }
    } catch (e) {
      AppLogger.logError(
          'Error getting table column settings for $tableKey: $e');
    }
    return null;
  }

  Future<void> saveTableColumnSettings(
      String tableKey, Map<String, bool> settings) async {
    try {
      final jsonStr = json.encode(settings);
      await setAppSetting('table_cols_$tableKey', jsonStr);
    } catch (e) {
      AppLogger.logError(
          'Error saving table column settings for $tableKey: $e');
    }
  }

  Future<void> _migrateLegacyExpensesToInvoices(DatabaseExecutor db) async {
    try {
      final invCountRow =
          await db.rawQuery('SELECT COUNT(*) as count FROM purchase_invoices');
      final invCount = (invCountRow.first['count'] as int?) ?? 0;
      if (invCount > 0) return; // Already migrated or has invoices

      final expenses = await db.rawQuery(
          'SELECT * FROM expenses ORDER BY date ASC, expense_id ASC');
      if (expenses.isEmpty) return;

      // Group expenses by date
      final Map<String, List<Map<String, dynamic>>> byDate = {};
      for (final exp in expenses) {
        final d = (exp['date'] as String?)?.trim();
        final dateKey = (d != null && d.isNotEmpty)
            ? d
            : DateFormat('yyyy-MM-dd').format(DateTime.now());
        byDate.putIfAbsent(dateKey, () => []).add(exp);
      }

      int seq = 1;
      for (final entry in byDate.entries) {
        final dateStr = entry.key;
        final items = entry.value;
        final totalAmount = items.fold<double>(
            0.0, (sum, it) => sum + asDouble(it['total_price']));
        final itemsCount = items.length;
        final invNum = 'فاتورة ${dateStr.replaceAll('-', '/')} - #$seq';
        seq++;

        final invoiceId = await db.rawInsert('''
          INSERT INTO purchase_invoices (invoice_number, invoice_date, created_at, updated_at, total_amount, items_count, notes)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        ''', [
          invNum,
          dateStr,
          '$dateStr 00:00:00',
          '$dateStr 00:00:00',
          totalAmount,
          itemsCount,
          'فاتورة مجمعة من الرصيد السابق'
        ]);

        for (final it in items) {
          await db.rawInsert('''
            INSERT INTO purchase_invoice_items (invoice_id, expense_id, item_name, unit, quantity, unit_price, total_price, is_miscellaneous, is_drink, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''', [
            invoiceId,
            it['expense_id'],
            it['item_name'],
            it['unit'],
            asDouble(it['quantity']),
            asDouble(it['price']),
            asDouble(it['total_price']),
            it['is_miscellaneous'] ?? 0,
            it['is_drink'] ?? 0,
            '$dateStr 00:00:00',
          ]);
        }
      }
      AppLogger.logInfo(
          'Migrated legacy expenses to ${byDate.length} invoices successfully.');
    } catch (e) {
      AppLogger.logError('Error migrating legacy expenses to invoices: $e');
    }
  }

  Future<int> getInvoiceGroupingWindowMinutes() async {
    final str = await getAppSetting('invoice_grouping_window_minutes');
    final val = int.tryParse(str);
    return (val != null && val > 0) ? val : 30;
  }

  Future<void> setInvoiceGroupingWindowMinutes(int minutes) async {
    await setAppSetting('invoice_grouping_window_minutes', minutes.toString());
  }

  Future<String> generateNextInvoiceNumber(String dateStr,
      [DatabaseExecutor? executor]) async {
    final db = executor ?? _database;
    if (db == null) return 'فاتورة ${dateStr.replaceAll('-', '/')} - #1';
    final countResult =
        await db.rawQuery('SELECT COUNT(*) as cnt FROM purchase_invoices');
    final nextSeq = (countResult.first['cnt'] as int? ?? 0) + 1;
    return 'فاتورة ${dateStr.replaceAll('-', '/')} - #$nextSeq';
  }

  Future<void> recordPurchaseTransaction({
    int? expenseId,
    required String itemName,
    required String? unit,
    required double quantity,
    required double unitPrice,
    required double totalPrice,
    required bool isMiscellaneous,
    required bool isDrink,
    String? explicitDate,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? _database;
    if (db == null) return;

    final now = DateTime.now();
    final nowIso = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);
    final dateStr = explicitDate ?? DateFormat('yyyy-MM-dd').format(now);

    final windowMinutes = await getInvoiceGroupingWindowMinutes();

    // Check last active invoice
    final recentInvoices = await db.rawQuery('''
      SELECT * FROM purchase_invoices ORDER BY invoice_id DESC LIMIT 1
    ''');

    int targetInvoiceId = 0;
    bool createNew = true;

    if (recentInvoices.isNotEmpty) {
      final lastInv = recentInvoices.first;
      final updatedAtRaw = lastInv['updated_at'] as String?;
      if (updatedAtRaw != null) {
        final updatedAt = DateTime.tryParse(updatedAtRaw);
        if (updatedAt != null &&
            now.difference(updatedAt).inMinutes < windowMinutes) {
          targetInvoiceId = lastInv['invoice_id'] as int;
          createNew = false;
        }
      }
    }

    if (createNew) {
      final invNumber = await generateNextInvoiceNumber(dateStr, db);
      targetInvoiceId = await db.rawInsert('''
        INSERT INTO purchase_invoices (invoice_number, invoice_date, created_at, updated_at, total_amount, items_count, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?)
      ''', [invNumber, dateStr, nowIso, nowIso, totalPrice, 1, '']);
    } else {
      await db.rawUpdate('''
        UPDATE purchase_invoices
        SET total_amount = total_amount + ?, items_count = items_count + 1, updated_at = ?
        WHERE invoice_id = ?
      ''', [totalPrice, nowIso, targetInvoiceId]);
    }

    await db.rawInsert('''
      INSERT INTO purchase_invoice_items (
        invoice_id, expense_id, item_name, unit, quantity, unit_price, total_price, is_miscellaneous, is_drink, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''', [
      targetInvoiceId,
      expenseId,
      itemName,
      unit,
      quantity,
      unitPrice,
      totalPrice,
      isMiscellaneous ? 1 : 0,
      isDrink ? 1 : 0,
      nowIso,
    ]);
  }

  Future<void> recalculateInvoiceTotals(int invoiceId,
      [DatabaseExecutor? executor]) async {
    final db = executor ?? _database;
    if (db == null) return;
    final row = await db.rawQuery('''
      SELECT COUNT(*) as count, COALESCE(SUM(total_price), 0) as total
      FROM purchase_invoice_items WHERE invoice_id = ?
    ''', [invoiceId]);

    final count = (row.first['count'] as int?) ?? 0;
    final total = asDouble(row.first['total']);

    if (count <= 0) {
      await db.rawDelete(
          'DELETE FROM purchase_invoices WHERE invoice_id = ?', [invoiceId]);
    } else {
      await db.rawUpdate('''
        UPDATE purchase_invoices
        SET items_count = ?, total_amount = ?, updated_at = ?
        WHERE invoice_id = ?
      ''', [
        count,
        total,
        DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
        invoiceId
      ]);
    }
  }

  Future<void> moveInvoiceItem({
    required int invoiceItemId,
    required int targetInvoiceId,
  }) async {
    final db = _database;
    if (db == null) return;
    await db.transaction((txn) async {
      final itemRows = await txn.rawQuery(
        'SELECT invoice_id FROM purchase_invoice_items WHERE invoice_item_id = ?',
        [invoiceItemId],
      );
      if (itemRows.isEmpty) return;
      final sourceInvoiceId = itemRows.first['invoice_id'] as int;
      if (sourceInvoiceId == targetInvoiceId) return;

      await txn.rawUpdate(
        'UPDATE purchase_invoice_items SET invoice_id = ? WHERE invoice_item_id = ?',
        [targetInvoiceId, invoiceItemId],
      );

      await recalculateInvoiceTotals(sourceInvoiceId, txn);
      await recalculateInvoiceTotals(targetInvoiceId, txn);
    });
  }

  Future<int?> createInvoiceFromItem({
    required int invoiceItemId,
  }) async {
    final db = _database;
    if (db == null) return null;
    int? newInvoiceId;
    await db.transaction((txn) async {
      final itemRows = await txn.rawQuery(
        'SELECT * FROM purchase_invoice_items WHERE invoice_item_id = ?',
        [invoiceItemId],
      );
      if (itemRows.isEmpty) return;
      final item = itemRows.first;
      final sourceInvoiceId = item['invoice_id'] as int;

      final now = DateTime.now();
      final nowIso = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);
      final dateStr = DateFormat('yyyy-MM-dd').format(now);
      final invNumber = await generateNextInvoiceNumber(dateStr, txn);

      newInvoiceId = await txn.rawInsert('''
        INSERT INTO purchase_invoices (invoice_number, invoice_date, created_at, updated_at, total_amount, items_count, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?)
      ''', [invNumber, dateStr, nowIso, nowIso, 0, 0, 'تم إنشاؤها عبر نقل صنف']);

      await txn.rawUpdate(
        'UPDATE purchase_invoice_items SET invoice_id = ? WHERE invoice_item_id = ?',
        [newInvoiceId, invoiceItemId],
      );

      await recalculateInvoiceTotals(sourceInvoiceId, txn);
      await recalculateInvoiceTotals(newInvoiceId!, txn);
    });
    return newInvoiceId;
  }

  /// Re-numbers all active invoices sequentially (#1, #2, ...) ordered by invoice_id ASC.
  Future<void> resequenceInvoiceNumbers([DatabaseExecutor? executor]) async {
    final db = executor ?? _database;
    if (db == null) return;
    final rows = await db.rawQuery(
      'SELECT invoice_id, invoice_date FROM purchase_invoices ORDER BY invoice_id ASC',
    );
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      final id = row['invoice_id'] as int;
      final dateStr = (row['invoice_date']?.toString() ?? '').replaceAll('-', '/');
      final newNumber = 'فاتورة $dateStr - #${i + 1}';
      await db.rawUpdate(
        'UPDATE purchase_invoices SET invoice_number = ? WHERE invoice_id = ?',
        [newNumber, id],
      );
    }
  }

  /// Merges multiple active invoices into [targetInvoiceId] (or a new invoice if null),
  /// preserves all items and notes, deletes empty source invoices, and resequences numbers.
  Future<int?> mergeInvoices({
    required List<int> sourceInvoiceIds,
    int? targetInvoiceId,
    String? mergedNotes,
  }) async {
    final db = _database;
    if (db == null) return null;
    final uniqueIds = sourceInvoiceIds.toSet().toList()..sort();
    if (uniqueIds.length < 2) return null;

    int? effectiveTargetId;
    await db.transaction((txn) async {
      final placeholders = List.filled(uniqueIds.length, '?').join(',');
      final existing = await txn.rawQuery(
        'SELECT invoice_id, invoice_date, notes FROM purchase_invoices WHERE invoice_id IN ($placeholders) ORDER BY invoice_id ASC',
        uniqueIds,
      );
      if (existing.length < 2) return;

      final now = DateTime.now();
      final nowIso = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);
      final dateStr = DateFormat('yyyy-MM-dd').format(now);

      if (targetInvoiceId != null && uniqueIds.contains(targetInvoiceId)) {
        effectiveTargetId = targetInvoiceId;
      } else {
        final tempNumber = await generateNextInvoiceNumber(dateStr, txn);
        effectiveTargetId = await txn.rawInsert('''
          INSERT INTO purchase_invoices (invoice_number, invoice_date, created_at, updated_at, total_amount, items_count, notes)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        ''', [tempNumber, dateStr, nowIso, nowIso, 0, 0, '']);
      }

      final collectedNotes = <String>[];
      for (final row in existing) {
        final n = (row['notes']?.toString() ?? '').trim();
        if (n.isNotEmpty && !collectedNotes.contains(n)) {
          collectedNotes.add(n);
        }
      }
      final finalNotes = (mergedNotes != null && mergedNotes.trim().isNotEmpty)
          ? mergedNotes.trim()
          : collectedNotes.join(' | ');

      final otherIds =
          uniqueIds.where((id) => id != effectiveTargetId).toList();
      if (otherIds.isNotEmpty) {
        final otherPlaceholders = List.filled(otherIds.length, '?').join(',');
        await txn.rawUpdate(
          'UPDATE purchase_invoice_items SET invoice_id = ? WHERE invoice_id IN ($otherPlaceholders)',
          [effectiveTargetId, ...otherIds],
        );
        await txn.rawDelete(
          'DELETE FROM purchase_invoices WHERE invoice_id IN ($otherPlaceholders)',
          otherIds,
        );
      }

      if (finalNotes.isNotEmpty) {
        await txn.rawUpdate(
          'UPDATE purchase_invoices SET notes = ? WHERE invoice_id = ?',
          [finalNotes, effectiveTargetId],
        );
      }

      await recalculateInvoiceTotals(effectiveTargetId!, txn);
      await resequenceInvoiceNumbers(txn);
    });

    if (effectiveTargetId != null) {
      await touchLocalRevision();
    }
    return effectiveTargetId;
  }
  Future<List<Map<String, dynamic>>> fetchInvoices(
      {bool isArchived = false, int? archiveKeyId}) async {
    final db = _database;
    if (db == null) return [];
    if (isArchived) {
      if (archiveKeyId == null) {
        return await db.rawQuery(
            'SELECT * FROM purchase_invoices_archive ORDER BY invoice_id DESC');
      }
      return await db.rawQuery(
        'SELECT * FROM purchase_invoices_archive WHERE archive_key_id = ? ORDER BY invoice_id DESC',
        [archiveKeyId],
      );
    }
    return await db.rawQuery(
        'SELECT * FROM purchase_invoices ORDER BY invoice_id DESC');
  }

  Future<List<Map<String, dynamic>>> fetchInvoiceItems(int invoiceId,
      {bool isArchived = false, int? archiveKeyId}) async {
    final db = _database;
    if (db == null) return [];
    if (isArchived) {
      if (archiveKeyId == null) {
        return await db.rawQuery(
          'SELECT * FROM purchase_invoice_items_archive WHERE invoice_id = ? ORDER BY invoice_item_id ASC',
          [invoiceId],
        );
      }
      return await db.rawQuery(
        'SELECT * FROM purchase_invoice_items_archive WHERE invoice_id = ? AND archive_key_id = ? ORDER BY invoice_item_id ASC',
        [invoiceId, archiveKeyId],
      );
    }
    return await db.rawQuery(
      'SELECT * FROM purchase_invoice_items WHERE invoice_id = ? ORDER BY invoice_item_id ASC',
      [invoiceId],
    );
  }
}
