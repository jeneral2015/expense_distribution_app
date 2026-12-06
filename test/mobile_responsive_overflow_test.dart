import 'package:expense_distribution_app/core/widgets/column_visibility_button.dart';
import 'package:expense_distribution_app/pages/meal_page.dart';
import 'package:expense_distribution_app/pages/member_payments/pages/payments_management_page.dart';
import 'package:expense_distribution_app/utils/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

class _FakeSqfliteDatabase implements Database {
  @override
  bool get isOpen => true;

  @override
  Future<List<Map<String, Object?>>> rawQuery(String sql,
      [List<Object?>? arguments]) async {
    if (sql.contains('meal_misc')) {
      return [
        {'meal_misc': 0.0}
      ];
    }
    if (sql.contains('total_remaining_inv')) {
      return [
        {
          'total_remaining_inv': 500.0,
          'total_pur': 1000.0,
          'undist_misc': 250.0,
          'pur_no_misc': 750.0,
        }
      ];
    }
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponsiveDatabaseManager implements DatabaseManager {
  final Database _fakeDb = _FakeSqfliteDatabase();

  @override
  Database? get database => _fakeDb;

  @override
  Future<void> initializeDatabase() async {}

  @override
  Future<Map<String, bool>?> getTableColumnSettings(String tableKey) async =>
      null;

  @override
  Future<void> saveTableColumnSettings(
      String tableKey, Map<String, bool> settings) async {}

  @override
  double asDouble(dynamic v, [double fallback = 0.0]) {
    if (v is num) return v.toDouble();
    return fallback;
  }

  @override
  int asInt(dynamic v, [int fallback = 0]) {
    if (v is num) return v.toInt();
    return fallback;
  }

  @override
  Future<Map<String, dynamic>?> fetchOne(String query,
      [List<dynamic>? params]) async {
    if (query.contains('is_miscellaneous = 1')) {
      return {'total': 250.0};
    }
    if (query.contains('FROM meals')) {
      return {'total': 0.0};
    }
    return null;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAll(String query,
      [List<dynamic>? params]) async {
    if (query.contains('is_drink = 0')) {
      return [
        {
          'item_name': 'لحم بقري بلدي ممتاز',
          'unit': 'كيلوجرام',
          'remaining': 12.5,
          'price': 340.0,
        },
        {
          'item_name': 'أرز بسمتي ذهبي',
          'unit': 'كيلوجرام',
          'remaining': 20.0,
          'price': 65.0,
        },
      ];
    }
    if (query.contains('FROM members m')) {
      return [
        {
          'member_id': 1,
          'name': 'أحمد محمد عبد الله',
          'rank': 'ملازم أول',
          'contribution': 1000.0,
          'carried_over': 150.0,
          'total_meals': 200.0,
          'total_drinks': 50.0,
          'total_misc': 20.0,
          'current_consumption': 270.0,
          'total_paid': 100.0,
        },
        {
          'member_id': 2,
          'name': 'محمود إبراهيم حسن',
          'rank': 'نقيب',
          'contribution': 1000.0,
          'carried_over': 0.0,
          'total_meals': 180.0,
          'total_drinks': 40.0,
          'total_misc': 15.0,
          'current_consumption': 235.0,
          'total_paid': 235.0,
        },
      ];
    }
    if (query.contains('FROM members')) {
      return [
        {'member_id': 1, 'rank': 'ملازم', 'display_name': 'ملازم أحمد'}
      ];
    }
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Mobile narrow screen responsive layout tests', () {
    late _FakeResponsiveDatabaseManager fakeDb;

    setUp(() {
      fakeDb = _FakeResponsiveDatabaseManager();
    });

    for (final size in const [
      Size(320, 640),
      Size(360, 780),
      Size(375, 812),
    ]) {
      testWidgets(
          'MealPage step 1 renders misc card & quick actions without overflow on ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: MealPage(
              db: fakeDb,
              navigateToDistribute_expenses: () {},
              backgroundImagePath: '',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select meal type and navigate to Step 1 (items selection).
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('غداء').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('التالي'));
        await tester.pumpAndSettle();

        final miscTitleFinder = find.text('مصاريف أخرى (نثريات)');
        final miscBadgeFinder = find.text('المتاح: 250 ج.م');
        expect(miscTitleFinder, findsOneWidget);
        expect(miscBadgeFinder, findsOneWidget);

        // Verify the misc text & badge stay strictly within the CheckboxListTile container bounds.
        final miscTileFinder = find.ancestor(
          of: miscTitleFinder,
          matching: find.byType(CheckboxListTile),
        );
        final tileRect = tester.getRect(miscTileFinder);
        final titleRect = tester.getRect(miscTitleFinder);
        final badgeRect = tester.getRect(miscBadgeFinder);

        expect(titleRect.left, greaterThanOrEqualTo(tileRect.left));
        expect(titleRect.right, lessThanOrEqualTo(tileRect.right));
        expect(badgeRect.left, greaterThanOrEqualTo(tileRect.left));
        expect(badgeRect.right, lessThanOrEqualTo(tileRect.right));
      });
    }

    for (final size in const [
      Size(320, 640),
      Size(343, 780),
      Size(375, 812),
      Size(1024, 768),
    ]) {
      testWidgets(
          'PaymentsManagementPage toolbar and table render without overflow on ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: PaymentsManagementPage(db: fakeDb),
          ),
        );
        await tester.pumpAndSettle();

        final columnsBtn = find.byType(ColumnVisibilityButton);
        final filterChip = find.byType(FilterChip);
        final countText = find.text('عدد المشتركين: 2');

        expect(columnsBtn, findsOneWidget);
        expect(filterChip, findsOneWidget);
        expect(countText, findsOneWidget);

        for (final finder in [columnsBtn, filterChip, countText]) {
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0.0));
          expect(rect.right, lessThanOrEqualTo(size.width));
        }

        // Scroll toolbar into view on short mobile viewports and toggle filter chip.
        await tester.ensureVisible(filterChip);
        await tester.pumpAndSettle();
        await tester.tap(filterChip);
        await tester.pumpAndSettle();

        final filteredCountFinder = find.text('عدد المشتركين: 1 من أصل 2');
        expect(filteredCountFinder, findsOneWidget);
        final filteredRect = tester.getRect(filteredCountFinder);
        expect(filteredRect.left, greaterThanOrEqualTo(0.0));
        expect(filteredRect.right, lessThanOrEqualTo(size.width));
      });
    }
  });
}
