import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_distribution_app/core/widgets/app_modern_table.dart';

void main() {
  group('AppModernTable Widget Tests', () {
    testWidgets('renders columns and rows accurately', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppModernTable(
              columns: [
                AppTableColumn.text(text: 'مسلسل', width: 60),
                AppTableColumn.text(text: 'الصنف', width: 180),
                AppTableColumn.text(text: 'السعر', width: 100),
              ],
              rows: const [
                AppTableRow(
                  cells: [
                    Text('1'),
                    Text('سكر'),
                    Text('25.00'),
                  ],
                ),
                AppTableRow(
                  cells: [
                    Text('2'),
                    Text('شاي'),
                    Text('15.00'),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('مسلسل'), findsOneWidget);
      expect(find.text('الصنف'), findsOneWidget);
      expect(find.text('السعر'), findsOneWidget);
      expect(find.text('سكر'), findsOneWidget);
      expect(find.text('شاي'), findsOneWidget);
      expect(find.text('25.00'), findsOneWidget);
      expect(find.text('15.00'), findsOneWidget);
    });

    testWidgets('shows empty widget when rows list is empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppModernTable(
              columns: [
                AppTableColumn.text(text: 'الصنف', width: 180),
              ],
              rows: const [],
              emptyWidget: const Text('قائمة فارغة'),
            ),
          ),
        ),
      );

      expect(find.text('قائمة فارغة'), findsOneWidget);
      expect(find.text('الصنف'), findsOneWidget);
    });

    testWidgets('triggers onTap on row selection', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppModernTable(
              columns: [
                AppTableColumn.text(text: 'الاسم', width: 150),
              ],
              rows: [
                AppTableRow(
                  cells: const [Text('أحمد')],
                  onTap: () {
                    tapped = true;
                  },
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('أحمد'));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('renders sticky header above scrollable content', (tester) async {
      final manyRows = List.generate(
        30,
        (i) => AppTableRow(
          cells: [Text('Item $i')],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppModernTable(
              maxHeight: 200,
              columns: [
                AppTableColumn.text(text: 'Header Title', width: 200),
              ],
              rows: manyRows,
            ),
          ),
        ),
      );

      expect(find.text('Header Title'), findsOneWidget);
      expect(find.text('Item 0'), findsOneWidget);

      // Scroll the vertical list
      await tester.drag(find.text('Item 0'), const Offset(0, -300));
      await tester.pump();

      // Header Title remains visible (Sticky Header)
      expect(find.text('Header Title'), findsOneWidget);
    });

    testWidgets('adapts within tight finite constraints without RenderFlex overflow',
        (tester) async {
      final manyRows = List.generate(
        30,
        (i) => AppTableRow(
          cells: [Text('Item $i')],
        ),
      );

      // Tight height constraints e.g. 350px (same as reported in browser/web overflow)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 350,
              width: 950,
              child: AppModernTable(
                columns: [
                  AppTableColumn.text(text: 'Header Title', width: 200),
                ],
                rows: manyRows,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Header Title'), findsOneWidget);
    });

    testWidgets('renders cleanly inside Dialog with scrollable table and many rows',
        (tester) async {
      final manyRows = List.generate(
        15,
        (i) => AppTableRow(cells: [Text('Item $i'), Text('Price $i')]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => Dialog(
                      child: SizedBox(
                        width: 440,
                        child: AppModernTable(
                          maxHeight: 250,
                          columns: [
                            AppTableColumn.text(text: 'Col A', width: 150),
                            AppTableColumn.text(text: 'Col B', width: 150),
                          ],
                          rows: manyRows,
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Col A'), findsOneWidget);
      expect(find.text('Item 0'), findsOneWidget);
    });

    testWidgets('adapts inside tight Column Expanded with zero overflow',
        (tester) async {
      final manyRows = List.generate(
        20,
        (i) => AppTableRow(
          cells: [Text('Item $i'), Text('Description $i')],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Container(height: 200, color: Colors.blue),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    child: AppModernTable(
                      columns: [
                        AppTableColumn.text(text: 'Col 1', width: 200),
                        AppTableColumn.text(text: 'Col 2', width: 750),
                      ],
                      rows: manyRows,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Col 1'), findsOneWidget);
      expect(find.text('Item 0'), findsOneWidget);
    });
  });
}
