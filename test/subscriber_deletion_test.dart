import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_distribution_app/utils/database.dart';
import 'package:expense_distribution_app/services/subscriber_deletion_service.dart';
import 'package:expense_distribution_app/pages/member_payments/data/payment_database_service.dart';
import 'package:expense_distribution_app/pages/end_month_page/finalize_month_data.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Subscriber Deletion & Schema v5 Migration Tests', () {
    late Database db;
    late DatabaseManager dbManager;
    late SubscriberDeletionService deletionService;

    Future<void> createV4LikeSchema(Database targetDb,
        {bool includeClosureMemberFk = true}) async {
      await targetDb.execute('''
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
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE members (
          member_id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT,
          rank TEXT,
          contribution REAL,
          total_due REAL DEFAULT 0,
          carried_over REAL DEFAULT 0,
          date TEXT
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE meals (
          meal_id INTEGER PRIMARY KEY AUTOINCREMENT,
          meal_type TEXT,
          date TEXT,
          total_cost REAL,
          misc_total REAL DEFAULT 0
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE meal_items (
          meal_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
          meal_id INTEGER,
          item_name TEXT,
          quantity_used REAL,
          price_at_time REAL,
          FOREIGN KEY (meal_id) REFERENCES meals(meal_id) ON DELETE CASCADE
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE meal_records (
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

      await targetDb.execute('''
        CREATE TABLE drink_records (
          drink_record_id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT,
          drink_name TEXT,
          member_id INTEGER,
          quantity INTEGER,
          total_cost REAL,
          FOREIGN KEY (member_id) REFERENCES members(member_id)
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE miscellaneous_expenses (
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

      await targetDb.execute('''
        CREATE TABLE miscellaneous_contributions (
          misc_contribution_id INTEGER PRIMARY KEY AUTOINCREMENT,
          member_id INTEGER,
          misc_amount REAL,
          meal_count INTEGER DEFAULT 0,
          distribution_date TEXT,
          FOREIGN KEY (member_id) REFERENCES members(member_id)
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE archive_keys (
          archive_key_id INTEGER PRIMARY KEY AUTOINCREMENT,
          archive_name TEXT,
          start_date TEXT,
          end_date TEXT,
          archived_at TEXT
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE monthly_closures (
          closure_id INTEGER PRIMARY KEY AUTOINCREMENT,
          closure_date TEXT,
          year INTEGER,
          month INTEGER,
          archive_key_id INTEGER,
          FOREIGN KEY (archive_key_id) REFERENCES archive_keys(archive_key_id)
        )
      ''');

      final fkClause = includeClosureMemberFk
          ? 'FOREIGN KEY (closure_id) REFERENCES monthly_closures(closure_id), FOREIGN KEY (member_id) REFERENCES members(member_id)'
          : 'FOREIGN KEY (closure_id) REFERENCES monthly_closures(closure_id)';

      await targetDb.execute('''
        CREATE TABLE closure_summary (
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
          $fkClause
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE member_payments (
          payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
          member_id INTEGER,
          amount REAL,
          payment_type TEXT,
          notes TEXT,
          payment_date TEXT,
          FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE CASCADE
        )
      ''');

      await targetDb.execute('''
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
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE closure_summary_archive (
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
          PRIMARY KEY (summary_id, archive_key_id)
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE expenses_archive (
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
          PRIMARY KEY (expense_id, archive_key_id)
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE monthly_totals_archive (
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
          recorded_at TEXT DEFAULT CURRENT_TIMESTAMP
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE app_settings (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');

      await targetDb.execute('''
        CREATE TABLE sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          updated_at TEXT NOT NULL
        )
      ''');
      await targetDb.rawInsert(
        "INSERT INTO sync_metadata (id, updated_at) VALUES (1, '2026-01-01 00:00:00')",
      );
    }

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await createV4LikeSchema(db, includeClosureMemberFk: true);
      dbManager = DatabaseManager();
      dbManager.setDatabaseForTesting(db);
      await dbManager.ensureSchemaVersion5(db);
      await db.execute('PRAGMA foreign_keys = ON;');
      deletionService = SubscriberDeletionService(dbManager);
    });

    tearDown(() async {
      dbManager.setDatabaseForTesting(null);
      await db.close();
    });

    test(
        'ensureSchemaVersion5 drops closure_summary FK to members while keeping historical rows',
        () async {
      final fkList = await db.rawQuery('PRAGMA foreign_key_list(closure_summary)');
      expect(fkList.any((r) => r['table'] == 'members'), isFalse);
      expect(fkList.any((r) => r['table'] == 'monthly_closures'), isTrue);
    });

    test(
        'Deletes inactive member (contribution 93) with closure_summary history and deducts from total contributions & balance',
        () async {
      await db.insert('members', {
        'member_id': 41,
        'name': 'مصطفى فتحي',
        'rank': 'ملازم',
        'contribution': 93.0,
        'total_due': 0.0,
        'carried_over': 0.0,
        'date': '2026-03-01',
      });
      await db.insert('members', {
        'member_id': 42,
        'name': 'أحمد علي',
        'rank': 'نقيب',
        'contribution': 400.0,
        'total_due': 0.0,
        'carried_over': 0.0,
        'date': '2026-03-01',
      });

      // Historical closure from previous month
      await db.insert('archive_keys', {
        'archive_key_id': 1,
        'archive_name': 'Month_2026-02-01_to_2026-02-28',
        'start_date': '2026-02-01',
        'end_date': '2026-02-28',
        'archived_at': '2026-02-28 23:59:59',
      });
      await db.insert('monthly_closures', {
        'closure_id': 1,
        'closure_date': '2026-02-28',
        'year': 2026,
        'month': 2,
        'archive_key_id': 1,
      });
      await db.insert('members_archive', {
        'member_id': 41,
        'name': 'مصطفى فتحي',
        'rank': 'ملازم',
        'contribution': 400.0,
        'total_due': 0.0,
        'carried_over': 0.0,
        'archive_key_id': 1,
      });
      await db.insert('closure_summary', {
        'summary_id': 1,
        'closure_id': 1,
        'member_id': 41,
        'total_meals': 250.0,
        'total_drinks': 57.0,
        'total_miscellaneous': 0.0,
        'total_consumption': 307.0,
        'carried_over': 0.0,
        'total_consumption_with_carried': 307.0,
        'total_contribution': 400.0,
        'remaining_cash': 93.0,
      });

      final paymentService = PaymentDatabaseService(dbManager);
      final balanceBefore = await paymentService.fetchFinancialBalance();
      expect(balanceBefore.totalContributions, 493.0);
      expect(balanceBefore.availableCash, 493.0);

      // Delete member 41
      final result = await deletionService.deleteMembers([41]);

      expect(result.deletedMembers.length, 1);
      expect(result.blockedMembers, isEmpty);
      expect(result.totalDeductedContribution, 93.0);

      // Verify member 41 is gone and total contributions dropped by 93
      final balanceAfter = await paymentService.fetchFinancialBalance();
      expect(balanceAfter.totalContributions, 400.0);
      expect(balanceAfter.availableCash, 400.0);
      expect(balanceAfter.isBalanced, isTrue);

      // Verify past closure report still renders member 41's archived name and numbers
      final pastReport = await FinalizeMonthData.fetchReportData(dbManager, 1);
      expect(pastReport, isNotNull);
      final summaryData = pastReport!['summaryData'] as List<Map<String, dynamic>>;
      expect(summaryData.length, 1);
      expect(summaryData.first['name'], 'مصطفى فتحي');
      expect((summaryData.first['total_contribution'] as num).toDouble(), 400.0);
    });

    test(
        'Allows deletion when carried_over == 0 even if member_payments row exists (cascade)',
        () async {
      await db.insert('members', {
        'member_id': 10,
        'name': 'محمود صلاح',
        'rank': 'رائد',
        'contribution': 400.0,
        'total_due': 0.0,
        'carried_over': 0.0,
      });
      await db.insert('member_payments', {
        'payment_id': 1,
        'member_id': 10,
        'amount': 120.0,
        'payment_type': 'full',
        'notes': 'سداد كلي',
        'payment_date': '2026-03-10 10:00:00',
      });

      final result = await deletionService.deleteMembers([10]);
      expect(result.deletedMembers.length, 1);
      expect(result.blockedMembers, isEmpty);

      final paymentsLeft = await db.query('member_payments');
      expect(paymentsLeft, isEmpty);
    });

    test(
        'Blocks deletion for members with active transactions or carried_over > 0',
        () async {
      await db.insert('members', {
        'member_id': 1,
        'name': 'عضو وجبات',
        'rank': 'نقيب',
        'contribution': 400.0,
        'carried_over': 0.0,
      });
      await db.insert('meals', {
        'meal_id': 100,
        'meal_type': 'غداء',
        'date': '2026-03-05',
        'total_cost': 50.0,
      });
      await db.insert('meal_records', {
        'meal_record_id': 1,
        'meal_type': 'غداء',
        'date': '2026-03-05',
        'member_id': 1,
        'final_cost': 50.0,
        'meal_id': 100,
      });

      await db.insert('members', {
        'member_id': 2,
        'name': 'عضو مشروبات ومرحل',
        'rank': 'ملازم',
        'contribution': 200.0,
        'carried_over': 75.0,
      });
      await db.insert('drink_records', {
        'drink_record_id': 1,
        'date': '2026-03-05',
        'drink_name': 'شاي',
        'member_id': 2,
        'quantity': 2,
        'total_cost': 10.0,
      });

      await db.insert('members', {
        'member_id': 3,
        'name': 'عضو نثريات',
        'rank': 'ملازم',
        'contribution': 300.0,
        'carried_over': 0.0,
      });
      await db.insert('miscellaneous_contributions', {
        'misc_contribution_id': 1,
        'member_id': 3,
        'misc_amount': 25.0,
        'meal_count': 1,
        'distribution_date': '2026-03-05',
      });

      final result = await deletionService.deleteMembers([1, 2, 3]);
      expect(result.deletedMembers, isEmpty);
      expect(result.blockedMembers.length, 3);
      expect(result.blockedMembers[0].reasons, contains('وجبات مسجلة (1)'));
      expect(result.blockedMembers[1].reasons,
          containsAll(['مشروبات مسجلة (1)', 'مبلغ مرحّل غير مسدد (75 ج.م)']));
      expect(result.blockedMembers[2].reasons, contains('توزيع نثريات (1)'));

      final remainingMembers = await db.query('members');
      expect(remainingMembers.length, 3);
    });

    test(
        'Mixed multi-select deletes eligible members and keeps blocked ones with accurate deducted contribution',
        () async {
      await db.insert('members', {
        'member_id': 1,
        'name': 'قابل للحذف 1',
        'rank': 'ملازم',
        'contribution': 93.0,
        'carried_over': 0.0,
      });
      await db.insert('members', {
        'member_id': 2,
        'name': 'ممنوع بالمرحل',
        'rank': 'نقيب',
        'contribution': 400.0,
        'carried_over': 50.0,
      });
      await db.insert('members', {
        'member_id': 3,
        'name': 'قابل للحذف 2',
        'rank': 'رائد',
        'contribution': 107.0,
        'carried_over': 0.0,
      });

      final result = await deletionService.deleteMembers([1, 2, 3]);
      expect(result.deletedIds, equals({1, 3}));
      expect(result.blockedMembers.map((b) => b.memberId), equals([2]));
      expect(result.totalDeductedContribution, 200.0);

      final remaining = await db.query('members');
      expect(remaining.length, 1);
      expect(remaining.first['member_id'], 2);
    });
  });
}
