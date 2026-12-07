import 'package:expense_distribution_app/utils/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('DatabaseManager Invoice Merge & Resequencing Tests', () {
    late Database db;
    late DatabaseManager dbManager;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          updated_at TEXT NOT NULL,
          last_synced_remote_at TEXT
        );
      ''');
      await db.execute('''
        INSERT INTO sync_metadata (id, updated_at, last_synced_remote_at)
        VALUES (1, datetime('now'), NULL);
      ''');
      await db.execute('''
        CREATE TABLE purchase_invoices (
          invoice_id INTEGER PRIMARY KEY AUTOINCREMENT,
          invoice_number TEXT NOT NULL,
          invoice_date TEXT NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          total_amount REAL DEFAULT 0,
          items_count INTEGER DEFAULT 0,
          notes TEXT
        );
      ''');
      await db.execute('''
        CREATE TABLE purchase_invoice_items (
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
        );
      ''');

      dbManager = DatabaseManager();
      dbManager.setDatabaseForTesting(db);

      // Insert 4 sequential invoices (#1, #2, #3, #4)
      for (int i = 1; i <= 4; i++) {
        final invId = await db.rawInsert('''
          INSERT INTO purchase_invoices (invoice_number, invoice_date, created_at, updated_at, total_amount, items_count, notes)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        ''', [
          'فاتورة 2026/12/0$i - #$i',
          '2026-12-0$i',
          '2026-12-0$i 10:00:00',
          '2026-12-0$i 10:00:00',
          100.0 * i,
          1,
          i == 2 ? 'ملاحظة 2' : (i == 3 ? 'ملاحظة 3' : ''),
        ]);
        await db.rawInsert('''
          INSERT INTO purchase_invoice_items (invoice_id, expense_id, item_name, unit, quantity, unit_price, total_price, created_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''', [
          invId,
          i,
          'صنف $i',
          'كيلو',
          1.0,
          100.0 * i,
          100.0 * i,
          '2026-12-0$i 10:00:00',
        ]);
      }
    });

    tearDown(() async {
      dbManager.setDatabaseForTesting(null);
      await db.close();
    });

    test(
        'Merging invoices into an existing target transfers all items, merges notes, deletes source invoices, and resequences numbers',
        () async {
      // Merge invoice 2 and invoice 3 into invoice 2
      final targetId = await dbManager.mergeInvoices(
        sourceInvoiceIds: [2, 3],
        targetInvoiceId: 2,
      );

      expect(targetId, 2);

      final invoices = await dbManager.fetchInvoices();
      // 4 invoices -> merged 2 & 3 -> 3 remaining invoices (#1, #2, #3)
      expect(invoices.length, 3);

      // fetchInvoices returns DESC by invoice_id
      final inv4 = invoices.firstWhere((e) => e['invoice_id'] == 4);
      final inv2 = invoices.firstWhere((e) => e['invoice_id'] == 2);
      final inv1 = invoices.firstWhere((e) => e['invoice_id'] == 1);

      expect(inv1['invoice_number'], 'فاتورة 2026/12/01 - #1');
      expect(inv2['invoice_number'], 'فاتورة 2026/12/02 - #2');
      expect(inv4['invoice_number'], 'فاتورة 2026/12/04 - #3');

      expect(inv2['items_count'], 2);
      expect(inv2['total_amount'], 500.0); // 200 + 300
      expect(inv2['notes'], 'ملاحظة 2 | ملاحظة 3');

      final items = await dbManager.fetchInvoiceItems(2);
      expect(items.length, 2);
      expect(items.map((e) => e['item_name']).toList(), ['صنف 2', 'صنف 3']);
    });

    test(
        'Merging invoices into a new invoice creates a new invoice, deletes old ones, and resequences all remaining invoices',
        () async {
      final newId = await dbManager.mergeInvoices(
        sourceInvoiceIds: [1, 3],
        targetInvoiceId: null,
        mergedNotes: 'فاتورة مجمعة جديدة',
      );

      expect(newId, isNotNull);

      final invoices = await dbManager.fetchInvoices();
      expect(invoices.length, 3);

      // Ordered by invoice_id ASC: 2 (#1), 4 (#2), newId (#3)
      final ordered = List<Map<String, dynamic>>.from(invoices)
        ..sort((a, b) =>
            (a['invoice_id'] as int).compareTo(b['invoice_id'] as int));

      expect(ordered[0]['invoice_id'], 2);
      expect(ordered[0]['invoice_number'], endsWith('- #1'));
      expect(ordered[1]['invoice_id'], 4);
      expect(ordered[1]['invoice_number'], endsWith('- #2'));
      expect(ordered[2]['invoice_id'], newId);
      expect(ordered[2]['invoice_number'], endsWith('- #3'));
      expect(ordered[2]['items_count'], 2);
      expect(ordered[2]['total_amount'], 400.0); // 100 + 300
      expect(ordered[2]['notes'], 'فاتورة مجمعة جديدة');
    });
  });
}
