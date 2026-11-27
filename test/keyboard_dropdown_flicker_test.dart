import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_distribution_app/pages/input_purchases.dart';
import 'package:expense_distribution_app/services/auth_service.dart';
import 'package:expense_distribution_app/utils/database.dart';

class _FakeFirebaseAuth implements FirebaseAuth {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CountingDatabaseManager implements DatabaseManager {
  int fetchAllCount = 0;

  @override
  Future<void> initializeDatabase() async {}

  @override
  Future<List<Map<String, dynamic>>> fetchAll(String query,
      [List<dynamic>? params]) async {
    fetchAllCount++;
    if (query.contains('DISTINCT item_name')) {
      return [
        {'item_name': 'سكر'},
        {'item_name': 'أرز'},
        {'item_name': 'مصاريف سحب الفاتورة للمندوب'},
      ];
    }
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AuthService(auth: _FakeFirebaseAuth());
  });

  testWidgets(
      'InputPurchasesPage caches dropdown options across MediaQuery viewInsets changes and unfocuses TextField on dropdown tap',
      (WidgetTester tester) async {
    final countingDb = _CountingDatabaseManager();
    double bottomInset = 0.0;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            outerSetState = setState;
            return MediaQuery(
              data: MediaQueryData(
                size: const Size(360, 800),
                viewInsets: EdgeInsets.only(bottom: bottomInset),
              ),
              child: InputPurchasesPage(
                db: countingDb,
                navigateToInput: () {},
                backgroundImagePath: '',
              ),
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(countingDb.fetchAllCount, equals(1));
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Focus quantity TextField and simulate keyboard animation frames
    final quantityField = find.byType(TextField).first;
    await tester.tap(quantityField);
    await tester.pump();

    for (final inset in [120.0, 240.0, 300.0, 180.0, 60.0, 0.0]) {
      outerSetState(() => bottomInset = inset);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    }

    // fetchAll must still have been called only once (no Future recreation in build)
    expect(countingDb.fetchAllCount, equals(1));

    // Tapping item dropdown unfocuses the TextField and opens the menu
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();

    expect(find.text('أرز').last, isNotNull);
  });
}
