import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../utils/database.dart';
import '../utils/logger.dart';

/// مزامنة كاملة للجداول مع Firestore دون تغيير منطق الصفحات.
class CloudSyncStatus {
  final bool isCloudNewer;
  final bool isLocalEmpty;
  final DateTime? remoteTime;
  final DateTime? localTime;

  const CloudSyncStatus({
    required this.isCloudNewer,
    this.isLocalEmpty = false,
    this.remoteTime,
    this.localTime,
  });
}

class SyncService extends ChangeNotifier {
  SyncService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const syncTables = [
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

  /// إشعار المستمعين بإعادة فحص حالة المزامنة (مثلاً بعد مسح أو استيراد قاعدة البيانات).
  void notifySyncChanged() => notifyListeners();

  DocumentReference<Map<String, dynamic>> _metaRef(String userId) =>
      _firestore.collection('users').doc(userId).collection('meta').doc('sync');

  DocumentReference<Map<String, dynamic>> _tableRef(
          String userId, String table) =>
      _firestore.collection('users').doc(userId).collection('tables').doc(table);

  Future<DateTime?> getRemoteUpdatedAt(String userId) async {
    final snap = await _metaRef(userId).get();
    if (!snap.exists) return null;
    final ts = snap.data()?['updatedAt'];
    if (ts is Timestamp) return ts.toDate();
    return null;
  }

  Future<CloudSyncStatus> checkCloudSyncStatus(
      String userId, DatabaseManager db) async {
    try {
      final remoteTime = await getRemoteUpdatedAt(userId);
      final hasRemote = remoteTime != null || await hasRemoteData(userId);
      if (!hasRemote) {
        return const CloudSyncStatus(isCloudNewer: false);
      }

      final hasLocal = await db.hasLocalData();
      if (!hasLocal) {
        // لا توجد بيانات محلية وتوجد بيانات في السحابة -> إظهار التنبيه فوراً
        return CloudSyncStatus(
          isCloudNewer: true,
          isLocalEmpty: true,
          remoteTime: remoteTime,
          localTime: null,
        );
      }

      final localTime = await db.getLocalRevisionTime();
      final lastSyncedRemoteAt = await db.getLastSyncedRemoteTime();

      if (remoteTime == null) {
        return const CloudSyncStatus(isCloudNewer: false);
      }

      final bool remoteChangedSinceLastSync = lastSyncedRemoteAt == null ||
          remoteTime.difference(lastSyncedRemoteAt).inSeconds > 5;

      if (!remoteChangedSinceLastSync) {
        return CloudSyncStatus(
          isCloudNewer: false,
          isLocalEmpty: false,
          remoteTime: remoteTime,
          localTime: localTime,
        );
      }

      if (localTime == null) {
        return CloudSyncStatus(
          isCloudNewer: true,
          isLocalEmpty: false,
          remoteTime: remoteTime,
          localTime: null,
        );
      }

      // Check if remote is newer by more than 60 seconds
      final diff = remoteTime.difference(localTime);
      final isNewer = diff.inSeconds > 60;

      return CloudSyncStatus(
        isCloudNewer: isNewer,
        isLocalEmpty: false,
        remoteTime: remoteTime,
        localTime: localTime,
      );
    } catch (e) {
      AppLogger.logError('Error checking cloud sync status: $e');
      return const CloudSyncStatus(isCloudNewer: false);
    }
  }

  Future<bool> hasRemoteData(String userId) async {
    final meta = await _metaRef(userId).get();
    if (meta.exists && meta.data()?['hasData'] == true) return true;
    for (final table in syncTables) {
      final doc = await _tableRef(userId, table).get();
      final rows = doc.data()?['rows'];
      if (rows is List && rows.isNotEmpty) return true;
    }
    return false;
  }

  Future<void> uploadLocal(String userId, DatabaseManager db) async {
    if (db.database == null) await db.initializeDatabase();
    final database = db.database!;
    final batch = _firestore.batch();
    final payload = <String, List<Map<String, dynamic>>>{};

    for (final table in syncTables) {
      final rows = await database.rawQuery('SELECT * FROM $table');
      payload[table] = rows.map((r) => _serializeRow(r)).toList();
      batch.set(_tableRef(userId, table), {
        'rows': payload[table],
        'rowCount': payload[table]!.length,
      });
    }

    batch.set(_metaRef(userId), {
      'updatedAt': FieldValue.serverTimestamp(),
      'hasData': true,
      'tableCount': syncTables.length,
    });

    await batch.commit();
    final remoteTime = await getRemoteUpdatedAt(userId);
    await db.setSyncTimestamps(
      remoteTime: remoteTime,
      localTime: remoteTime ?? DateTime.now(),
    );
    notifyListeners();
    AppLogger.logInfo('Uploaded local database to Firestore for $userId');
  }

  Future<void> downloadToLocal(String userId, DatabaseManager db) async {
    if (db.database == null) await db.initializeDatabase();
    final database = db.database!;
    final remoteTime = await getRemoteUpdatedAt(userId);

    await database.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      for (final table in syncTables.reversed) {
        await txn.delete(table);
      }
      for (final table in syncTables) {
        final snap = await _tableRef(userId, table).get();
        final rows = snap.data()?['rows'];
        if (rows is! List) continue;
        for (final raw in rows) {
          if (raw is! Map) continue;
          final row = Map<String, dynamic>.from(raw);
          await txn.insert(table, row);
        }
      }
      await txn.execute('PRAGMA foreign_keys = ON');
    });

    await db.setSyncTimestamps(
      remoteTime: remoteTime,
      localTime: remoteTime ?? DateTime.now(),
    );
    notifyListeners();
    AppLogger.logInfo('Downloaded Firestore data into local DB for $userId');
  }

  Map<String, dynamic> _serializeRow(Map<String, dynamic> row) {
    final out = <String, dynamic>{};
    row.forEach((key, value) {
      if (value is num || value is String || value == null) {
        out[key] = value;
      } else {
        out[key] = value.toString();
      }
    });
    return out;
  }
}
