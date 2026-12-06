import 'package:expense_distribution_app/core/utils/date_validation_utils.dart';
import 'package:expense_distribution_app/core/widgets/future_date_field.dart';
import 'package:expense_distribution_app/pages/drink_page.dart';
import 'package:expense_distribution_app/pages/meal_page.dart';
import 'package:expense_distribution_app/utils/database.dart';
import 'package:expense_distribution_app/utils/undo_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

class _FakeDatabaseExecutor implements DatabaseExecutor {
  final _FakeDatabaseManager db;

  _FakeDatabaseExecutor(this.db);

  @override
  Future<List<Map<String, Object?>>> rawQuery(String sql,
      [List<Object?>? arguments]) async {
    if (sql.contains('FROM members')) {
      return [
        {'member_id': 1}
      ];
    }
    if (sql.contains('is_drink = 1')) {
      return [
        {'price': 5.0, 'quantity': 50.0}
      ];
    }
    if (sql.contains('FROM drink_records')) {
      return [
        {'total': 0}
      ];
    }
    return [];
  }

  @override
  Future<int> rawInsert(String sql, [List<Object?>? arguments]) async {
    if (sql.contains('INSERT INTO meals')) {
      db.insertedMeals.add({
        'meal_type': arguments?[0],
        'date': arguments?[1],
        'total_cost': arguments?[2],
        'misc_total': arguments?[3],
      });
    } else if (sql.contains('INSERT INTO drink_records')) {
      db.insertedDrinks.add({
        'date': arguments?[0],
        'drink_name': arguments?[1],
        'member_id': arguments?[2],
        'quantity': arguments?[3],
        'total_cost': arguments?[4],
      });
    }
    return 1;
  }

  @override
  Future<int> rawUpdate(String sql, [List<Object?>? arguments]) async => 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDatabaseManager implements DatabaseManager {
  final List<Map<String, dynamic>> insertedMeals = [];
  final List<Map<String, dynamic>> insertedDrinks = [];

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
  Future<List<Map<String, dynamic>>> fetchAll(String query,
      [List<dynamic>? params]) async {
    if (query.contains('is_drink = 0')) {
      return [
        {
          'item_name': 'أرز',
          'unit': 'كيلوجرام',
          'remaining': 10.0,
          'price': 30.0,
        }
      ];
    }
    if (query.contains('is_drink = 1')) {
      return [
        {'item_name': 'شاي'}
      ];
    }
    if (query.contains('item_name IN')) {
      return [
        {
          'item_name': 'أرز',
          'unit': 'كيلوجرام',
          'remaining': 10.0,
        }
      ];
    }
    if (query.contains('FROM members')) {
      return [
        {
          'member_id': 1,
          'rank': 'ملازم',
          'name': 'أحمد',
          'display_name': 'ملازم أحمد',
        }
      ];
    }
    return [];
  }

  @override
  Future<Map<String, dynamic>?> fetchOne(String query,
      [List<dynamic>? params]) async {
    if (query.contains('is_miscellaneous = 1') || query.contains('FROM meals')) {
      return {'total': 0.0};
    }
    if (query.contains('SELECT price FROM expenses')) {
      return {'price': 30.0};
    }
    if (query.contains('SELECT remaining FROM expenses')) {
      return {'remaining': 10.0};
    }
    return null;
  }

  @override
  Future<void> transaction(
      Function(DatabaseExecutor) transactionBlock) async {
    await transactionBlock(_FakeDatabaseExecutor(this));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pickDateInCalendar(
  WidgetTester tester,
  DateTime targetDate,
  DateTime currentShownDate,
) async {
  if (targetDate.year != currentShownDate.year ||
      targetDate.month != currentShownDate.month) {
    final nextMonthButton = find.byTooltip('Next month');
    if (nextMonthButton.evaluate().isNotEmpty) {
      await tester.tap(nextMonthButton);
      await tester.pumpAndSettle();
    }
  }
  await tester.tap(find.text('${targetDate.day}').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  group('Date validation utilities', () {
    test('isFutureCalendarDate compares calendar days only', () {
      final now = DateTime(2026, 6, 15, 14, 30);
      expect(isFutureCalendarDate(DateTime(2026, 6, 14, 23, 59), now: now),
          isFalse);
      expect(isFutureCalendarDate(DateTime(2026, 6, 15, 0, 0), now: now),
          isFalse);
      expect(isFutureCalendarDate(DateTime(2026, 6, 15, 23, 59), now: now),
          isFalse);
      expect(isFutureCalendarDate(DateTime(2026, 6, 16, 0, 0), now: now),
          isTrue);
    });

    test('tryParseAppDate and isFutureDateText validate yyyy-MM-dd', () {
      final now = DateTime(2026, 6, 15, 10, 0);
      expect(tryParseAppDate('2026-06-16'), DateTime(2026, 6, 16));
      expect(tryParseAppDate('2026-02-30'), isNull);
      expect(tryParseAppDate('invalid'), isNull);
      expect(tryParseAppDate(''), isNull);

      expect(isFutureDateText('2026-06-15', now: now), isFalse);
      expect(isFutureDateText('2026-06-16', now: now), isTrue);
      expect(isFutureDateText('bad-date', now: now), isFalse);
    });
  });

  group('FutureDateField widget', () {
    testWidgets(
        'reverts on cancel and shows persistent warning banner after confirming future date',
        (tester) async {
      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final tomorrow = today.add(const Duration(days: 1));
      final todayStr = formatAppDate(today);
      final tomorrowStr = formatAppDate(tomorrow);

      final controller = TextEditingController(text: todayStr);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: FutureDateField(controller: controller),
            ),
          ),
        ),
      );

      // Open date picker and pick tomorrow, then cancel warning dialog.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await _pickDateInCalendar(tester, tomorrow, today);

      expect(find.text('تحذير: تاريخ في المستقبل'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      expect(controller.text, todayStr);
      expect(find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsNothing);

      // Open date picker again, pick tomorrow, and confirm.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await _pickDateInCalendar(tester, tomorrow, today);

      expect(find.text('تحذير: تاريخ في المستقبل'), findsOneWidget);
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(controller.text, tomorrowStr);
      expect(
          find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsOneWidget);
    });
  });

  group('MealPage & DrinkPage future date double confirmation', () {
    late _FakeDatabaseManager fakeDb;

    setUp(() {
      fakeDb = _FakeDatabaseManager();
    });

    testWidgets(
        'MealPage requires second confirmation on Next, blocks on cancel, and resets future date after save',
        (tester) async {
      final today = DateUtils.dateOnly(DateTime.now());
      final tomorrow = today.add(const Duration(days: 1));
      final todayStr = formatAppDate(today);
      final tomorrowStr = formatAppDate(tomorrow);

      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(() => UndoManager().dispose());

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(900, 1000),
              textScaler: TextScaler.linear(0.75),
            ),
            child: MealPage(
              db: fakeDb,
              navigateToDistribute_expenses: () {},
              backgroundImagePath: '',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Pick future date and confirm immediately.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await _pickDateInCalendar(tester, tomorrow, today);
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(find.text(tomorrowStr), findsOneWidget);
      expect(
          find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsOneWidget);

      // 2. Select meal type.
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('فطار').last);
      await tester.pumpAndSettle();

      // 3. Tap Next -> second confirmation dialog appears; cancel must keep step 0.
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('تحذير: تاريخ في المستقبل'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      expect(find.text('اختر نوع الوجبة'), findsOneWidget);
      expect(find.text('اختيار مكونات الوجبة من المخزن'), findsNothing);

      // 4. Tap Next again and confirm -> moves to step 1.
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(find.text('اختيار مكونات الوجبة من المخزن'), findsOneWidget);

      // 5. Complete meal flow: select item -> Next -> enter qty -> Next -> select member -> Save.
      await tester.tap(find.text('أرز'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '2');
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      // Verify saved record has tomorrow's date and form reset date back to today.
      expect(fakeDb.insertedMeals.length, 1);
      expect(fakeDb.insertedMeals.first['date'], tomorrowStr);

      expect(find.text(todayStr), findsOneWidget);
      expect(find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsNothing);
      UndoManager().dispose();
    });

    testWidgets(
        'DrinkPage requires second confirmation on Save, prevents save on cancel, and resets future date after save',
        (tester) async {
      final today = DateUtils.dateOnly(DateTime.now());
      final tomorrow = today.add(const Duration(days: 1));
      final todayStr = formatAppDate(today);
      final tomorrowStr = formatAppDate(tomorrow);

      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(() => UndoManager().dispose());

      await tester.pumpWidget(
        MaterialApp(
          home: DrinkPage(
            db: fakeDb,
            navigateToDistribute_expenses: () {},
            backgroundImagePath: '',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Pick future date and confirm immediately.
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await _pickDateInCalendar(tester, tomorrow, today);
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(find.text(tomorrowStr), findsOneWidget);
      expect(
          find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsOneWidget);

      // 2. Fill drink, quantity, and member.
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('شاي').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(1), '2');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 - ملازم أحمد').last);
      await tester.pumpAndSettle();

      // 3. Tap Save -> second confirmation dialog appears; cancel prevents saving.
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      expect(find.text('تحذير: تاريخ في المستقبل'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      expect(fakeDb.insertedDrinks.length, 0);

      // 4. Tap Save again and confirm -> saves record and resets date to today.
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(fakeDb.insertedDrinks.length, 1);
      expect(fakeDb.insertedDrinks.first['date'], tomorrowStr);

      expect(find.text(todayStr), findsOneWidget);
      expect(find.text('تنبيه: التاريخ المختار يقع في المستقبل'), findsNothing);
      UndoManager().dispose();
    });
  });
}
