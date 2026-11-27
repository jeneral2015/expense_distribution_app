import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_distribution_app/services/sync_service.dart';
import 'package:expense_distribution_app/utils/database.dart';

class _FakeFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSyncService extends SyncService {
  _TestSyncService() : super(firestore: _FakeFirestore());

  DateTime? mockedRemoteTime;
  bool mockedHasRemote = true;

  @override
  Future<DateTime?> getRemoteUpdatedAt(String userId) async => mockedRemoteTime;

  @override
  Future<bool> hasRemoteData(String userId) async => mockedHasRemote;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Cloud Sync Notification Timestamp & Status Tests', () {
    late Database db;
    late DatabaseManager dbManager;
    late _TestSyncService syncService;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE expenses (expense_id INTEGER PRIMARY KEY AUTOINCREMENT, item_name TEXT)
      ''');
      await db.execute('''
        CREATE TABLE members (member_id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)
      ''');
      await db.execute('''
        CREATE TABLE meals (meal_id INTEGER PRIMARY KEY AUTOINCREMENT, meal_type TEXT)
      ''');
      await db.execute('''
        CREATE TABLE drink_records (drink_record_id INTEGER PRIMARY KEY AUTOINCREMENT, drink_name TEXT)
      ''');
      await db.execute('''
        CREATE TABLE purchase_invoices (invoice_id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_number TEXT)
      ''');
      await db.execute('''
        CREATE TABLE monthly_closures (closure_id INTEGER PRIMARY KEY AUTOINCREMENT, closure_date TEXT)
      ''');
      await db.execute('''
        CREATE TABLE expenses_archive (expense_id INTEGER, archive_key_id INTEGER)
      ''');
      await db.execute('''
        CREATE TABLE closure_summary (summary_id INTEGER PRIMARY KEY AUTOINCREMENT, closure_id INTEGER, member_id INTEGER)
      ''');
      // Legacy sync_metadata without last_synced_remote_at
      await db.execute('''
        CREATE TABLE sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          updated_at TEXT NOT NULL
        )
      ''');
      await db.rawInsert(
        "INSERT INTO sync_metadata (id, updated_at) VALUES (1, '2026-11-27 19:50:00')",
      );

      await db.insert('members', {'name': 'مشترك تجريبي'});

      dbManager = DatabaseManager();
      dbManager.setDatabaseForTesting(db);
      await dbManager.ensureSchemaVersion5(db);
      syncService = _TestSyncService();
    });

    tearDown(() async {
      dbManager.setDatabaseForTesting(null);
      await db.close();
    });

    test(
        'getLocalRevisionTime parses SQLite datetime("now") UTC string as UTC converted to local',
        () async {
      final parsed = await dbManager.getLocalRevisionTime();
      final expected = DateTime.utc(2026, 11, 27, 19, 50, 0).toLocal();
      expect(parsed, equals(expected));
    });

    test(
        'checkCloudSyncStatus returns isCloudNewer=false immediately after syncing even with device clock skew',
        () async {
      final remoteServerTime = DateTime.utc(2026, 11, 27, 20, 0, 0).toLocal();
      syncService.mockedRemoteTime = remoteServerTime;

      // Device local clock was 10 minutes behind server when synced
      final skewedLocalTime =
          remoteServerTime.subtract(const Duration(minutes: 10));
      await dbManager.setSyncTimestamps(
        remoteTime: remoteServerTime,
        localTime: skewedLocalTime,
      );

      final status = await syncService.checkCloudSyncStatus('user1', dbManager);
      expect(status.isCloudNewer, isFalse);
    });

    test(
        'checkCloudSyncStatus returns isCloudNewer=true only when another device updates remoteTime beyond last_synced_remote_at and localTime',
        () async {
      final initialSyncTime = DateTime.utc(2026, 11, 27, 19, 50, 0).toLocal();
      await dbManager.setSyncTimestamps(
        remoteTime: initialSyncTime,
        localTime: initialSyncTime,
      );

      // Another device uploads 5 minutes later
      syncService.mockedRemoteTime =
          initialSyncTime.add(const Duration(minutes: 5));

      final status = await syncService.checkCloudSyncStatus('user1', dbManager);
      expect(status.isCloudNewer, isTrue);
    });

    test(
        'checkCloudSyncStatus returns isCloudNewer=false when local database was edited more recently than remoteTime',
        () async {
      final oldRemoteTime = DateTime.utc(2026, 11, 27, 18, 0, 0).toLocal();
      final newerLocalTime = DateTime.utc(2026, 11, 27, 19, 50, 0).toLocal();
      syncService.mockedRemoteTime = oldRemoteTime;

      await dbManager.setSyncTimestamps(
        remoteTime: oldRemoteTime.subtract(const Duration(minutes: 10)),
        localTime: newerLocalTime,
      );

      final status = await syncService.checkCloudSyncStatus('user1', dbManager);
      expect(status.isCloudNewer, isFalse);
    });
  });
}
