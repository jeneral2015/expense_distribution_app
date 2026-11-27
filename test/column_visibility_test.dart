import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_distribution_app/utils/database.dart';
import 'package:expense_distribution_app/core/widgets/column_visibility_button.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Table Column Settings Persistence Tests', () {
    late Database db;
    late DatabaseManager dbManager;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE app_settings (
          key TEXT PRIMARY KEY,
          value TEXT
        );
      ''');
      dbManager = DatabaseManager();
      dbManager.setDatabaseForTesting(db);
    });

    tearDown(() async {
      dbManager.setDatabaseForTesting(null);
      await db.close();
    });

    test('Returns null when no settings are saved for tableKey', () async {
      final settings = await dbManager.getTableColumnSettings('test_table');
      expect(settings, isNull);
    });

    test('Saves and loads column visibility settings accurately', () async {
      final initialCols = {
        'member': true,
        'meal': false,
        'cost': true,
        'date': false,
      };

      await dbManager.saveTableColumnSettings('test_table', initialCols);

      final loaded = await dbManager.getTableColumnSettings('test_table');
      expect(loaded, isNotNull);
      expect(loaded!['member'], isTrue);
      expect(loaded['meal'], isFalse);
      expect(loaded['cost'], isTrue);
      expect(loaded['date'], isFalse);
    });

    test('Updates existing column settings with new values', () async {
      await dbManager.saveTableColumnSettings('test_table', {
        'col_a': true,
        'col_b': true,
      });

      var loaded = await dbManager.getTableColumnSettings('test_table');
      expect(loaded!['col_b'], isTrue);

      await dbManager.saveTableColumnSettings('test_table', {
        'col_a': true,
        'col_b': false,
      });

      loaded = await dbManager.getTableColumnSettings('test_table');
      expect(loaded!['col_b'], isFalse);
    });
  });

  group('ColumnVisibilityButton Widget Tests', () {
    testWidgets('Renders button and opens dialog on tap', (WidgetTester tester) async {
      final columns = {
        'name': 'الاسم',
        'cost': 'التكلفة',
        'date': 'التاريخ',
      };
      final visibleColumns = {
        'name': true,
        'cost': true,
        'date': false,
      };

      String? toggledKey;
      bool? toggledVal;
      bool selectAllCalled = false;
      bool resetDefaultsCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ColumnVisibilityButton(
                columns: columns,
                visibleColumns: visibleColumns,
                onColumnToggled: (k, v) {
                  toggledKey = k;
                  toggledVal = v;
                },
                onSelectAll: () {
                  selectAllCalled = true;
                },
                onResetDefaults: () {
                  resetDefaultsCalled = true;
                },
              ),
            ),
          ),
        ),
      );

      // Verify button renders
      expect(find.byType(ColumnVisibilityButton), findsOneWidget);
      expect(find.textContaining('الأعمدة'), findsOneWidget);

      // Tap button to open dialog
      await tester.tap(find.byType(ColumnVisibilityButton));
      await tester.pumpAndSettle();

      // Check dialog content
      expect(find.text('تخصيص أعمدة الجدول'), findsOneWidget);
      expect(find.text('الاسم'), findsOneWidget);
      expect(find.text('التكلفة'), findsOneWidget);
      expect(find.text('التاريخ'), findsOneWidget);

      // Tap on Date checkbox to toggle it
      final dateCheckboxFinder = find.ancestor(
        of: find.text('التاريخ'),
        matching: find.byType(CheckboxListTile),
      );
      expect(dateCheckboxFinder, findsOneWidget);
      await tester.tap(dateCheckboxFinder);
      await tester.pumpAndSettle();

      expect(toggledKey, equals('date'));
      expect(toggledVal, isTrue);

      // Tap "تحديد الكل"
      await tester.tap(find.text('تحديد الكل'));
      await tester.pumpAndSettle();
      expect(selectAllCalled, isTrue);

      // Tap "الافتراضي"
      await tester.tap(find.text('الافتراضي'));
      await tester.pumpAndSettle();
      expect(resetDefaultsCalled, isTrue);

      // Tap "إغلاق" to close
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();

      expect(find.text('تخصيص أعمدة الجدول'), findsNothing);
    });
  });
}
