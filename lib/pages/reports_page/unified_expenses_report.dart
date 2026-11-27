import 'package:flutter/material.dart';
import '../../utils/database.dart';
import '../../utils/button_utils.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/excel_export.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/widgets/column_visibility_button.dart';
import '../../core/widgets/app_modern_table.dart';

class ExpensesReportPage extends StatefulWidget {
  final DatabaseManager db;
  final int? archiveKeyId;

  const ExpensesReportPage({
    super.key,
    required this.db,
    this.archiveKeyId,
  });

  @override
  State<ExpensesReportPage> createState() => _ExpensesReportPageState();
}

class _ExpensesReportPageState extends State<ExpensesReportPage> {
  final TextStyle textStyle =
      const TextStyle(fontSize: 15, fontFamily: 'Cairo');
  final TextStyle titleStyle = const TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.bold,
    fontFamily: 'Cairo',
  );

  List<Map<String, dynamic>> expenses = [];
  List<Map<String, dynamic>> filteredExpenses = [];
  final TextEditingController searchController = TextEditingController();

  double totalExpenses = 0.0;
  double totalPurchasesExcludingMisc = 0.0;
  double totalMisc = 0.0;
  double totalConsumption = 0.0;
  double totalRemaining = 0.0;
  bool _loading = true;

  String archiveName = '';
  String startDate = '';
  String endDate = '';

  bool get isArchived => widget.archiveKeyId != null;

  static const Map<String, String> _tableColumns = {
    'item_name': 'اسم الصنف',
    'quantity': 'الكمية',
    'price': 'سعر الوحدة',
    'total_price': 'السعر الكامل',
    'consumption': 'الاستهلاك',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _loadColumnSettings();
    _fetchExpensesData();
    searchController.addListener(_applyFilter);
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('expenses_report');
    if (saved != null && mounted) {
      setState(() {
        for (final k in _tableColumns.keys) {
          if (saved.containsKey(k)) {
            _visibleColumns[k] = saved[k]!;
          }
        }
      });
    }
  }

  void _onColumnToggled(String key, bool isVisible) {
    setState(() {
      _visibleColumns[key] = isVisible;
    });
    widget.db.saveTableColumnSettings('expenses_report', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('expenses_report', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('expenses_report', _visibleColumns);
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void _applyFilter() {
    final query = searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        filteredExpenses = expenses;
      } else {
        filteredExpenses = expenses
            .where((item) => (item['item_name']?.toString() ?? '')
                .toLowerCase()
                .contains(query))
            .toList();
      }
      _calculateTotals();
    });
  }

  bool _isItemMisc(Map<String, dynamic> item) {
    final val = item['is_miscellaneous'];
    if (val == null) return false;
    if (val is bool) return val;
    if (val is num) return val.toInt() == 1;
    if (val is String) {
      final s = val.trim().toLowerCase();
      return s == '1' || s == 'true';
    }
    return false;
  }

  void _calculateTotals() {
    totalExpenses = filteredExpenses.fold(
      0.0,
      (sum, item) => sum + Formatters.toDouble(item['total_price']),
    );

    totalMisc = filteredExpenses.where((item) => _isItemMisc(item)).fold(
          0.0,
          (sum, item) => sum + Formatters.toDouble(item['total_price']),
        );

    totalPurchasesExcludingMisc =
        filteredExpenses.where((item) => !_isItemMisc(item)).fold(
              0.0,
              (sum, item) => sum + Formatters.toDouble(item['total_price']),
            );

    totalRemaining = filteredExpenses.where((item) => !_isItemMisc(item)).fold(
      0.0,
      (sum, item) {
        final price = Formatters.toDouble(item['price']);
        double remainingQty = Formatters.toDouble(item['remaining']);
        if (remainingQty <= 0 && item['remaining'] == null) {
          final qty = Formatters.toDouble(item['quantity']);
          final cons = Formatters.toDouble(item['consumption']);
          final calcRem = qty - cons;
          if (calcRem > 0) remainingQty = calcRem;
        }
        return sum + (remainingQty * price);
      },
    );

    // إجمالي الاستهلاك الكلي = استهلاك المخزون (المشتريات بدون نثريات - المتبقي) + إجمالي النثريات
    // لضمان المعادلة: إجمالي المصروفات = إجمالي الاستهلاك + إجمالي المتبقيات، وتطابق التقريرين تماماً
    final inventoryConsumption = (totalPurchasesExcludingMisc - totalRemaining)
        .clamp(0.0, double.infinity);
    totalConsumption = inventoryConsumption + totalMisc;
  }

  Future<void> _fetchExpensesData() async {
    setState(() => _loading = true);
    try {
      if (isArchived) {
        final archiveInfo = await widget.db.fetchAll(
          'SELECT archive_name, start_date, end_date FROM archive_keys WHERE archive_key_id = ?',
          [widget.archiveKeyId],
        );

        if (archiveInfo.isNotEmpty) {
          archiveName = archiveInfo[0]['archive_name'] as String? ?? '';
          startDate = archiveInfo[0]['start_date'] as String? ?? '';
          endDate = archiveInfo[0]['end_date'] as String? ?? '';
        }
      }

      final tableName = isArchived ? 'expenses_archive' : 'expenses';
      final tableInfo =
          await widget.db.fetchAll('PRAGMA table_info($tableName)');
      final existingCols = tableInfo
          .map((c) => (c['name'] as String? ?? '').toLowerCase())
          .toSet();

      final selectRemaining = existingCols.contains('remaining')
          ? 'COALESCE(remaining, 0) as remaining'
          : '0 as remaining';
      final selectMisc = existingCols.contains('is_miscellaneous')
          ? 'COALESCE(is_miscellaneous, 0) as is_miscellaneous'
          : '0 as is_miscellaneous';
      final selectConsumption = existingCols.contains('consumption')
          ? 'COALESCE(consumption, 0) as consumption'
          : '0 as consumption';
      final selectTotalPrice = existingCols.contains('total_price')
          ? 'COALESCE(total_price, price * quantity) as total_price'
          : '(price * quantity) as total_price';

      final query = isArchived
          ? '''
            SELECT item_name, quantity, price, $selectTotalPrice, $selectConsumption, $selectRemaining, $selectMisc
            FROM expenses_archive
            WHERE archive_key_id = ?
          '''
          : '''
            SELECT item_name, quantity, price, $selectTotalPrice, $selectConsumption, $selectRemaining, $selectMisc
            FROM expenses
          ''';

      expenses = isArchived
          ? await widget.db.fetchAll(query, [widget.archiveKeyId])
          : await widget.db.fetchAll(query);

      filteredExpenses = expenses;
      _calculateTotals();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء جلب تقرير المصروفات: $e',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportToExcel() async {
    try {
      if (filteredExpenses.isEmpty) {
        showAppSnackBar(context, 'لا توجد بيانات لتصديرها');
        return;
      }

      final List<String> columns = [];
      if (_visibleColumns['item_name'] ?? true) columns.add('اسم الصنف');
      if (_visibleColumns['quantity'] ?? true) columns.add('الكمية');
      if (_visibleColumns['price'] ?? true) columns.add('سعر الوحدة');
      if (_visibleColumns['total_price'] ?? true) columns.add('السعر الكامل');
      if (_visibleColumns['consumption'] ?? true) columns.add('الاستهلاك');

      final rows = filteredExpenses.map((row) {
        final list = <dynamic>[];
        if (_visibleColumns['item_name'] ?? true) {
          list.add(row['item_name']?.toString() ?? '');
        }
        if (_visibleColumns['quantity'] ?? true) {
          list.add(Formatters.toDouble(row['quantity']));
        }
        if (_visibleColumns['price'] ?? true) {
          list.add(Formatters.toDouble(row['price']));
        }
        if (_visibleColumns['total_price'] ?? true) {
          list.add(Formatters.toDouble(row['total_price']));
        }
        if (_visibleColumns['consumption'] ?? true) {
          list.add(Formatters.toDouble(row['consumption']));
        }
        return list;
      }).toList();

      final extraInfo = <String, String>{
        'نوع التقرير': isArchived
            ? 'تقرير المصروفات (مؤرشف)'
            : 'تقرير المصروفات (الشهر الحالي)',
        'تاريخ التصدير': DateTime.now().toString().substring(0, 19),
        'إجمالي المصروفات': '${totalExpenses.toAppString()} ج.م',
        'مشتريات بدون نثريات':
            '${totalPurchasesExcludingMisc.toAppString()} ج.م',
        'إجمالي النثريات': '${totalMisc.toAppString()} ج.م',
        'إجمالي الاستهلاك': '${totalConsumption.toAppString()} ج.م',
        'إجمالي المتبقيات': '${totalRemaining.toAppString()} ج.م',
      };

      if (isArchived && archiveName.isNotEmpty) {
        extraInfo['الأرشيف'] = archiveName;
        extraInfo['الفترة'] = '$startDate إلى $endDate';
      }

      List<List<dynamic>> totals = [];
      if (columns.isNotEmpty) {
        List<dynamic> makeTotalRow(String label, {double? totalVal, double? consumVal}) {
          final row = <dynamic>[label];
          for (int i = 1; i < columns.length; i++) {
            final colName = columns[i];
            if (colName == 'السعر الكامل' && totalVal != null) {
              row.add(totalVal);
            } else if (colName == 'الاستهلاك' && consumVal != null) {
              row.add(consumVal);
            } else {
              row.add('');
            }
          }
          return row;
        }

        final inventoryConsumption =
            (totalPurchasesExcludingMisc - totalRemaining)
                .clamp(0.0, double.infinity);

        totals = [
          makeTotalRow('إجمالي المصروفات (الكلي)', totalVal: totalExpenses),
          makeTotalRow('إجمالي المشتريات (بدون نثريات)', totalVal: totalPurchasesExcludingMisc),
          makeTotalRow('إجمالي النثريات', totalVal: totalMisc),
          makeTotalRow('استهلاك المشتريات (المخزون)', consumVal: inventoryConsumption),
          makeTotalRow('إجمالي الاستهلاك (الكلي)', consumVal: totalConsumption),
          makeTotalRow('إجمالي قيمة المتبقيات', totalVal: totalRemaining),
        ];
      }

      final title = isArchived
          ? 'تقرير_المصروفات_أرشيف_${widget.archiveKeyId}'
          : 'تقرير_المصروفات_الشهر_الحالي';

      await exportReportToExcel(
        context: context,
        reportTitle: title,
        columns: columns,
        rows: rows,
        extraInfo: extraInfo,
        totals: totals,
      );
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء تصدير التقرير: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BackgroundScaffold(
      title: isArchived ? 'تقرير المصروفات (مؤرشف)' : 'تقرير المصروفات',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Directionality(
              textDirection: TextDirection.rtl,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    if (isArchived) ...[
                      Text(
                        'الأرشيف: $archiveName\nالفترة: $startDate إلى $endDate',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Search box
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16.0, vertical: 8.0),
                      child: TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          hintText: 'بحث باسم الصنف...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => searchController.clear(),
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Table
                    if (filteredExpenses.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Text(
                          'لا توجد بيانات مصروفات!',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ColumnVisibilityButton(
                              columns: _tableColumns,
                              visibleColumns: _visibleColumns,
                              onColumnToggled: _onColumnToggled,
                              onSelectAll: _onSelectAllColumns,
                              onResetDefaults: _onResetDefaultColumns,
                            ),
                            Text(
                              'عدد الأصناف: ${filteredExpenses.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppModernTable(
                        columns: [
                          if (_visibleColumns['item_name'] ?? true)
                            AppTableColumn.text(
                                text: 'اسم الصنف',
                                width: 190,
                                alignment: Alignment.centerRight),
                          if (_visibleColumns['quantity'] ?? true)
                            AppTableColumn.text(text: 'الكمية', width: 100),
                          if (_visibleColumns['price'] ?? true)
                            AppTableColumn.text(text: 'سعر الوحدة', width: 110),
                          if (_visibleColumns['total_price'] ?? true)
                            AppTableColumn.text(
                                text: 'السعر الكامل', width: 120),
                          if (_visibleColumns['consumption'] ?? true)
                            AppTableColumn.text(text: 'الاستهلاك', width: 110),
                        ],
                        rows: filteredExpenses.map((row) {
                          final qty = Formatters.toDouble(row['quantity']);
                          final price = Formatters.toDouble(row['price']);
                          final totalPrice =
                              Formatters.toDouble(row['total_price']);
                          final consumption =
                              Formatters.toDouble(row['consumption']);

                          return AppTableRow(
                            cells: [
                              if (_visibleColumns['item_name'] ?? true)
                                Text(row['item_name']?.toString() ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'Cairo',
                                        fontSize: 13)),
                              if (_visibleColumns['quantity'] ?? true)
                                Text(qty.toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['price'] ?? true)
                                Text(price.toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['total_price'] ?? true)
                                Text(totalPrice.toAppString(),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                        fontSize: 13)),
                              if (_visibleColumns['consumption'] ?? true)
                                Text(consumption.toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // Summary Cards
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildSummaryCard(
                          title: 'إجمالي المصروفات',
                          value: '${totalExpenses.toAppString()} ج.م',
                          color: Colors.green[800]!,
                        ),
                        _buildSummaryCard(
                          title: 'مشتريات (بدون نثريات)',
                          value:
                              '${totalPurchasesExcludingMisc.toAppString()} ج.م',
                          color: Colors.teal[800]!,
                        ),
                        _buildSummaryCard(
                          title: 'إجمالي النثريات',
                          value: '${totalMisc.toAppString()} ج.م',
                          color: Colors.amber[800]!,
                        ),
                        _buildSummaryCard(
                          title: 'إجمالي الاستهلاك',
                          value: '${totalConsumption.toAppString()} ج.م',
                          color: Colors.blue[800]!,
                        ),
                        _buildSummaryCard(
                          title: 'إجمالي المتبقيات',
                          value: '${totalRemaining.toAppString()} ج.م',
                          color: Colors.deepPurple[700]!,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        createButton(
                          text: 'تصدير إلى Excel',
                          onPressed: _exportToExcel,
                          bgColor: Colors.blue[700]!,
                          icon: Icons.download,
                          iconColor: Colors.white,
                          width: 200,
                        ),
                        createButton(
                          text: 'رجوع',
                          onPressed: () => Navigator.of(context).pop(),
                          bgColor: Colors.red[700]!,
                          icon: Icons.arrow_back,
                          iconColor: Colors.white,
                          width: 200,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(title,
              style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}
