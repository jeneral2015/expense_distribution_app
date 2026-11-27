import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_distribution_app/utils/background_scaffold.dart';

void main() {
  group('BackgroundScaffold Back Button Tests', () {
    testWidgets('Renders back button by default and triggers onBack callback',
        (tester) async {
      bool backPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: BackgroundScaffold(
            title: 'صفحة تجريبية',
            onBack: () {
              backPressed = true;
            },
            child: const Text('محتوى تجريبي'),
          ),
        ),
      );

      final backButtonFinder = find.widgetWithIcon(IconButton, Icons.arrow_back);
      expect(backButtonFinder, findsOneWidget);

      await tester.tap(backButtonFinder);
      await tester.pumpAndSettle();

      expect(backPressed, isTrue);
    });

    testWidgets('Does not render back button when showBackButton is false',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BackgroundScaffold(
            title: 'صفحة تجريبية',
            showBackButton: false,
            child: Text('محتوى تجريبي'),
          ),
        ),
      );

      final backButtonFinder = find.widgetWithIcon(IconButton, Icons.arrow_back);
      expect(backButtonFinder, findsNothing);
    });

    testWidgets('Renders custom leading widget when provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BackgroundScaffold(
            title: 'صفحة تجريبية',
            leading: Icon(Icons.close, key: Key('custom_close')),
            child: Text('محتوى تجريبي'),
          ),
        ),
      );

      expect(find.byKey(const Key('custom_close')), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.arrow_back), findsNothing);
    });
  });
}
