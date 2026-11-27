import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Transfer Stock to Miscellaneous (Damaged/Spoiled Goods) Tests', () {
    late Database db;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);

      // Create expenses table matching production schema
      await db.execute('''
        CREATE TABLE expenses (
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
        );
      ''');
    });

    tearDown(() async {
      await db.close();
    });

    test('Transfers stock quantity to miscellaneous correctly updating remaining and consumption', () async {
      // 1. Insert initial stock item (e.g. 10 kg tomatoes @ 25 EGP)
      await db.insert('expenses', {
        'item_name': 'طماطم',
        'unit': 'كجم',
        'quantity': 10.0,
        'price': 25.0,
        'total_price': 250.0,
        'consumption': 0.0,
        'remaining': 10.0,
        'is_miscellaneous': 0,
        'is_drink': 0,
        'date': '2026-03-01',
      });

      // 2. Perform transfer of 2.5 kg to miscellaneous (e.g. damaged in storage)
      const double qtyToTransfer = 2.5;
      const String itemName = 'طماطم';
      const double unitPrice = 25.0;
      const double transferCost = qtyToTransfer * unitPrice; // 62.5 EGP
      const String currentDate = '2026-03-05';

      await db.transaction((txn) async {
        // A. Update original stock item
        await txn.rawUpdate('''
          UPDATE expenses 
          SET remaining = remaining - ?, 
              consumption = consumption + ? 
          WHERE item_name = ? AND is_miscellaneous = 0
        ''', [qtyToTransfer, qtyToTransfer, itemName]);

        // B. Upsert into miscellaneous
        const miscItemName = '$itemName (نثريات/تالف)';
        final existingMisc = await txn.rawQuery(
          'SELECT expense_id, quantity, consumption, total_price FROM expenses WHERE item_name = ? AND is_miscellaneous = 1',
          [miscItemName],
        );

        if (existingMisc.isNotEmpty) {
          final oldQty = (existingMisc.first['quantity'] as num).toDouble();
          final oldConsumption = (existingMisc.first['consumption'] as num).toDouble();
          final oldTotalPrice = (existingMisc.first['total_price'] as num).toDouble();

          await txn.rawUpdate('''
            UPDATE expenses 
            SET quantity = ?, 
                consumption = ?, 
                remaining = 0.0,
                price = ?,
                total_price = ?,
                date = ? 
            WHERE item_name = ? AND is_miscellaneous = 1
          ''', [
            oldQty + qtyToTransfer,
            oldConsumption + qtyToTransfer,
            unitPrice,
            oldTotalPrice + transferCost,
            currentDate,
            miscItemName,
          ]);
        } else {
          await txn.rawInsert('''
            INSERT INTO expenses (item_name, unit, quantity, price, total_price, consumption, remaining, is_miscellaneous, is_drink, date)
            VALUES (?, ?, ?, ?, ?, ?, 0.0, 1, 0, ?)
          ''', [miscItemName, 'كجم', qtyToTransfer, unitPrice, transferCost, qtyToTransfer, currentDate]);
        }
      });

      // 3. Verify original item
      final stockItem = await db.query(
        'expenses',
        where: 'item_name = ? AND is_miscellaneous = 0',
        whereArgs: [itemName],
      );
      expect(stockItem.isNotEmpty, isTrue);
      expect((stockItem.first['remaining'] as num).toDouble(), equals(7.5));
      expect((stockItem.first['consumption'] as num).toDouble(), equals(2.5));
      expect((stockItem.first['quantity'] as num).toDouble(), equals(10.0));

      // 4. Verify miscellaneous item
      final miscItem = await db.query(
        'expenses',
        where: 'item_name = ? AND is_miscellaneous = 1',
        whereArgs: ['طماطم (نثريات/تالف)'],
      );
      expect(miscItem.isNotEmpty, isTrue);
      expect((miscItem.first['quantity'] as num).toDouble(), equals(2.5));
      expect((miscItem.first['consumption'] as num).toDouble(), equals(2.5));
      expect((miscItem.first['remaining'] as num).toDouble(), equals(0.0));
      expect((miscItem.first['total_price'] as num).toDouble(), equals(62.5));
      expect(miscItem.first['is_miscellaneous'], equals(1));

      // 5. Verify query for month end miscellaneous distribution
      final miscExpenses = await db.rawQuery(
        'SELECT expense_id, total_price FROM expenses WHERE is_miscellaneous = 1',
      );
      final totalMiscValue = miscExpenses.fold<double>(
        0.0,
        (sum, item) => sum + (item['total_price'] as num).toDouble(),
      );
      expect(totalMiscValue, equals(62.5));
    });

    test('Second transfer to the same item accumulates quantity and total_price properly', () async {
      // Insert initial stock
      await db.insert('expenses', {
        'item_name': 'خيار',
        'unit': 'كجم',
        'quantity': 20.0,
        'price': 10.0,
        'total_price': 200.0,
        'consumption': 0.0,
        'remaining': 20.0,
        'is_miscellaneous': 0,
        'is_drink': 0,
        'date': '2026-03-01',
      });

      Future<void> transferQty(double qty) async {
        const itemName = 'خيار';
        const unitPrice = 10.0;
        final transferCost = qty * unitPrice;
        const currentDate = '2026-03-05';

        await db.transaction((txn) async {
          await txn.rawUpdate('''
            UPDATE expenses 
            SET remaining = remaining - ?, 
                consumption = consumption + ? 
            WHERE item_name = ? AND is_miscellaneous = 0
          ''', [qty, qty, itemName]);

          const miscItemName = '$itemName (نثريات/تالف)';
          final existingMisc = await txn.rawQuery(
            'SELECT expense_id, quantity, consumption, total_price FROM expenses WHERE item_name = ? AND is_miscellaneous = 1',
            [miscItemName],
          );

          if (existingMisc.isNotEmpty) {
            final oldQty = (existingMisc.first['quantity'] as num).toDouble();
            final oldConsumption = (existingMisc.first['consumption'] as num).toDouble();
            final oldTotalPrice = (existingMisc.first['total_price'] as num).toDouble();

            await txn.rawUpdate('''
              UPDATE expenses 
              SET quantity = ?, 
                  consumption = ?, 
                  remaining = 0.0,
                  price = ?,
                  total_price = ?,
                  date = ? 
              WHERE item_name = ? AND is_miscellaneous = 1
            ''', [
              oldQty + qty,
              oldConsumption + qty,
              unitPrice,
              oldTotalPrice + transferCost,
              currentDate,
              miscItemName,
            ]);
          } else {
            await txn.rawInsert('''
              INSERT INTO expenses (item_name, unit, quantity, price, total_price, consumption, remaining, is_miscellaneous, is_drink, date)
              VALUES (?, ?, ?, ?, ?, ?, 0.0, 1, 0, ?)
            ''', [miscItemName, 'كجم', qty, unitPrice, transferCost, qty, currentDate]);
          }
        });
      }

      // First transfer: 2 kg
      await transferQty(2.0);
      // Second transfer: 3 kg
      await transferQty(3.0);

      final stock = await db.query('expenses', where: 'item_name = ? AND is_miscellaneous = 0', whereArgs: ['خيار']);
      expect((stock.first['remaining'] as num).toDouble(), equals(15.0));
      expect((stock.first['consumption'] as num).toDouble(), equals(5.0));

      final misc = await db.query('expenses', where: 'item_name = ? AND is_miscellaneous = 1', whereArgs: ['خيار (نثريات/تالف)']);
      expect((misc.first['quantity'] as num).toDouble(), equals(5.0));
      expect((misc.first['consumption'] as num).toDouble(), equals(5.0));
      expect((misc.first['total_price'] as num).toDouble(), equals(50.0));
    });
  });
}
