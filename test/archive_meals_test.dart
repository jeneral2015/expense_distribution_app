import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Archive Query & Meal Items Deduplication Tests', () {
    late Database db;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);

      // Create necessary archive schema
      await db.execute('''
        CREATE TABLE archive_keys (
          archive_key_id INTEGER PRIMARY KEY AUTOINCREMENT,
          archive_name TEXT,
          start_date TEXT,
          end_date TEXT,
          archived_at TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE members_archive (
          member_id INTEGER,
          name TEXT,
          rank TEXT,
          contribution REAL,
          total_due REAL,
          carried_over REAL DEFAULT 0,
          date TEXT,
          archive_key_id INTEGER,
          PRIMARY KEY (member_id, archive_key_id)
        );
      ''');

      await db.execute('''
        CREATE TABLE meal_records_archive (
          meal_record_id INTEGER,
          meal_type TEXT,
          date TEXT,
          member_id INTEGER,
          final_cost REAL,
          archive_key_id INTEGER,
          meal_id INTEGER,
          is_legacy INTEGER DEFAULT 0,
          PRIMARY KEY (meal_record_id, archive_key_id)
        );
      ''');

      await db.execute('''
        CREATE TABLE drink_records_archive (
          drink_record_id INTEGER,
          date TEXT,
          drink_name TEXT,
          member_id INTEGER,
          quantity INTEGER,
          total_cost REAL,
          archive_key_id INTEGER,
          PRIMARY KEY (drink_record_id, archive_key_id)
        );
      ''');

      await db.execute('''
        CREATE TABLE miscellaneous_contributions_archive (
          misc_contribution_id INTEGER,
          member_id INTEGER,
          misc_amount REAL,
          meal_count INTEGER,
          distribution_date TEXT,
          archive_key_id INTEGER,
          PRIMARY KEY (misc_contribution_id, archive_key_id)
        );
      ''');

      await db.execute('''
        CREATE TABLE meals_archive (
          meal_id INTEGER,
          meal_type TEXT,
          date TEXT,
          total_cost REAL,
          misc_total REAL DEFAULT 0,
          archive_key_id INTEGER,
          PRIMARY KEY (meal_id, archive_key_id)
        );
      ''');

      await db.execute('''
        CREATE TABLE meal_items_archive (
          meal_item_id INTEGER,
          meal_id INTEGER,
          item_name TEXT,
          quantity_used REAL,
          price_at_time REAL,
          archive_key_id INTEGER,
          PRIMARY KEY (meal_item_id, archive_key_id)
        );
      ''');
    });

    tearDown(() async {
      await db.close();
    });

    test('Member consumption query returns NO duplicate records when member exists across multiple archive periods', () async {
      // Setup 2 archive periods
      await db.insert('archive_keys', {
        'archive_key_id': 1,
        'archive_name': 'شهر 1',
        'start_date': '2026-01-01',
        'end_date': '2026-01-31',
        'archived_at': '2026-01-31 23:59:59',
      });
      await db.insert('archive_keys', {
        'archive_key_id': 2,
        'archive_name': 'شهر 2',
        'start_date': '2026-02-01',
        'end_date': '2026-02-28',
        'archived_at': '2026-02-28 23:59:59',
      });

      // Member 101 is archived in BOTH period 1 and period 2
      await db.insert('members_archive', {
        'member_id': 101,
        'name': 'أحمد محمد',
        'rank': 'مقدم',
        'contribution': 1000.0,
        'total_due': 0.0,
        'archive_key_id': 1,
      });
      await db.insert('members_archive', {
        'member_id': 101,
        'name': 'أحمد محمد',
        'rank': 'مقدم',
        'contribution': 1000.0,
        'total_due': 0.0,
        'archive_key_id': 2,
      });

      // Member has exactly 1 meal in period 2
      await db.insert('meal_records_archive', {
        'meal_record_id': 1,
        'meal_type': 'غداء',
        'date': '2026-02-05',
        'member_id': 101,
        'final_cost': 45.0,
        'archive_key_id': 2,
        'meal_id': 10,
      });

      // Member has exactly 1 drink in period 2
      await db.insert('drink_records_archive', {
        'drink_record_id': 1,
        'date': '2026-02-05',
        'drink_name': 'شاي',
        'member_id': 101,
        'quantity': 1,
        'total_cost': 5.0,
        'archive_key_id': 2,
      });

      // Member has exactly 1 misc contribution in period 2
      await db.insert('miscellaneous_contributions_archive', {
        'misc_contribution_id': 1,
        'member_id': 101,
        'misc_amount': 20.0,
        'meal_count': 1,
        'distribution_date': '2026-02-28',
        'archive_key_id': 2,
      });

      // Execute fixed query matching m.archive_key_id = mr.archive_key_id
      const query = '''
        SELECT mr.meal_record_id as record_id, 'meal' as record_type,
               m.name, COALESCE(mr.meal_type, 'غير محدد') as item,
               COALESCE(mr.final_cost, 0) as cost, mr.date, mr.meal_id
        FROM meal_records_archive mr
        JOIN members_archive m ON (mr.member_id = m.member_id AND m.archive_key_id = mr.archive_key_id)
        WHERE mr.member_id = ? AND mr.archive_key_id = ?
        UNION ALL
        SELECT dr.drink_record_id as record_id, 'drink' as record_type,
               m.name, dr.drink_name as item,
               dr.total_cost as cost, dr.date, NULL as meal_id
        FROM drink_records_archive dr
        JOIN members_archive m ON (dr.member_id = m.member_id AND m.archive_key_id = dr.archive_key_id)
        WHERE dr.member_id = ? AND dr.archive_key_id = ?
        UNION ALL
        SELECT mc.misc_contribution_id as record_id, 'misc' as record_type,
               m.name, 'نثريات' as item,
               mc.misc_amount as cost, mc.distribution_date as date, NULL as meal_id
        FROM miscellaneous_contributions_archive mc
        JOIN members_archive m ON (mc.member_id = m.member_id AND m.archive_key_id = mc.archive_key_id)
        WHERE mc.member_id = ? AND mc.archive_key_id = ?
        ORDER BY date DESC
      ''';

      final results = await db.rawQuery(query, [
        101, 2,
        101, 2,
        101, 2,
      ]);

      // There are 3 distinct transactions: 1 meal, 1 drink, 1 misc.
      // Prior to our fix, it returned 6 rows (each row duplicated 2x).
      expect(results.length, equals(3), reason: 'Each event must appear exactly once without duplicate rows');

      final mealRows = results.where((r) => r['record_type'] == 'meal');
      final drinkRows = results.where((r) => r['record_type'] == 'drink');
      final miscRows = results.where((r) => r['record_type'] == 'misc');

      expect(mealRows.length, equals(1));
      expect(drinkRows.length, equals(1));
      expect(miscRows.length, equals(1));
      expect(mealRows.first['cost'], equals(45.0));
      expect(drinkRows.first['cost'], equals(5.0));
      expect(miscRows.first['cost'], equals(20.0));
    });

    test('meals_archive and meal_items_archive correctly store and retrieve meal ingredients', () async {
      const int archiveKeyId = 2;
      const int mealId = 10;

      // Insert meal into meals_archive
      await db.insert('meals_archive', {
        'meal_id': mealId,
        'meal_type': 'غداء',
        'date': '2026-02-05',
        'total_cost': 450.0,
        'misc_total': 15.0,
        'archive_key_id': archiveKeyId,
      });

      // Insert ingredients into meal_items_archive
      await db.insert('meal_items_archive', {
        'meal_item_id': 1,
        'meal_id': mealId,
        'item_name': 'لحم بقري',
        'quantity_used': 5.0,
        'price_at_time': 80.0,
        'archive_key_id': archiveKeyId,
      });
      await db.insert('meal_items_archive', {
        'meal_item_id': 2,
        'meal_id': mealId,
        'item_name': 'أرز بسمتي',
        'quantity_used': 2.0,
        'price_at_time': 25.0,
        'archive_key_id': archiveKeyId,
      });

      // Query archived meal
      final meal = await db.query(
        'meals_archive',
        where: 'meal_id = ? AND archive_key_id = ?',
        whereArgs: [mealId, archiveKeyId],
      );
      expect(meal.isNotEmpty, isTrue);
      expect(meal.first['total_cost'], equals(450.0));

      // Query archived meal items
      final items = await db.query(
        'meal_items_archive',
        where: 'meal_id = ? AND archive_key_id = ?',
        whereArgs: [mealId, archiveKeyId],
      );
      expect(items.length, equals(2));
      expect(items[0]['item_name'], equals('لحم بقري'));
      expect(items[1]['item_name'], equals('أرز بسمتي'));
    });
  });
}
