import 'package:flutter/material.dart';
import '../../utils/database.dart';
import '../../utils/button_utils.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/excel_export.dart';
import '../../core/constants/app_ranks.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/widgets/column_visibility_button.dart';
import '../../core/widgets/app_modern_table.dart';

class ConsumptionReportPage extends StatefulWidget {
  final DatabaseManager db;
  final int? archiveKeyId;

  const ConsumptionReportPage({
    super.key,
    required this.db,
    this.archiveKeyId,
  });

  @override
  State<ConsumptionReportPage> createState() => _ConsumptionReportPageState();
}

class _ConsumptionReportPageState extends State<ConsumptionReportPage> {
  final TextStyle textStyle =
      const TextStyle(fontSize: 13, fontFamily: 'Cairo');

  List<Map<String, dynamic>> summaryList = [];
  double totalMeals = 0.0;
  double totalDrinks = 0.0;
  double totalMisc = 0.0;
  double totalConsumption = 0.0;
  double totalCarriedOver = 0.0;
  double totalContributions = 0.0;
  double totalRemainingInventory = 0.0;
  double openingCash = 0.0;
  double collectedPayments = 0.0;
  double totalRemainingCash = 0.0;

  bool _loading = true;
  String archiveName = '';
  String startDate = '';
  String endDate = '';

  bool get isArchived => widget.archiveKeyId != null;

  static const Map<String, String> _tableColumns = {
    'index': 'المسلسل',
    'rank': 'الرتبة',
    'name': 'الاسم',
    'meals': 'الوجبات',
    'drinks': 'المشروبات',
    'misc': 'النثريات',
    'consumption': 'الاستهلاك',
    'carried_over': 'المرحل',
    'total_consumption': 'إجمالي الاستهلاك',
    'contribution': 'المساهمات',
    'remaining': 'المتبقي',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _loadColumnSettings();
    _fetchConsumptionData();
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('consumption_report');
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
    widget.db.saveTableColumnSettings('consumption_report', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('consumption_report', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('consumption_report', _visibleColumns);
  }

  Future<void> _fetchConsumptionData() async {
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

        final query = '''
          SELECT 
            m.name,
            m.rank,
            COALESCE(csa.total_meals, 0) AS total_meals,
            COALESCE(csa.total_drinks, 0) AS total_drinks,
            COALESCE(csa.total_miscellaneous, 0) AS total_miscellaneous,
            COALESCE(csa.total_consumption, 0) AS total_consumption,
            COALESCE(csa.carried_over, 0) AS carried_over,
            COALESCE(csa.total_consumption_with_carried, (COALESCE(csa.total_consumption, 0) + COALESCE(csa.carried_over, 0))) AS total_consumption_with_carried,
            COALESCE(csa.total_contribution, 0) AS total_contribution,
            COALESCE(csa.remaining_cash, (COALESCE(csa.total_contribution, 0) - (COALESCE(csa.total_consumption, 0) + COALESCE(csa.carried_over, 0)))) AS remaining_cash
          FROM closure_summary_archive csa
          JOIN members_archive m ON csa.member_id = m.member_id
          WHERE csa.archive_key_id = ? AND m.archive_key_id = ?
          ORDER BY ${AppRanks.sqlRankOrder('m.rank')}, m.name ASC
        ''';
        summaryList = await widget.db
            .fetchAll(query, [widget.archiveKeyId, widget.archiveKeyId]);

        const remQuery = '''
          SELECT COALESCE(SUM(remaining * price), 0) AS total_remaining
          FROM expenses_archive
          WHERE archive_key_id = ? AND remaining > 0
        ''';
        final remResults =
            await widget.db.fetchAll(remQuery, [widget.archiveKeyId]);
        totalRemainingInventory = remResults.isNotEmpty
            ? Formatters.toDouble(remResults[0]['total_remaining'])
            : 0.0;
      } else {
        final query = '''
          WITH MealTotals AS (
            SELECT member_id, COALESCE(SUM(final_cost), 0) as meal_cost
            FROM meal_records
            GROUP BY member_id
          ),
          DrinkTotals AS (
            SELECT member_id, COALESCE(SUM(total_cost), 0) as drink_cost
            FROM drink_records
            GROUP BY member_id
          ),
          MiscTotals AS (
            SELECT member_id, COALESCE(SUM(misc_amount), 0) as misc_cost
            FROM miscellaneous_contributions
            GROUP BY member_id
          )
          SELECT m.member_id, m.name, m.rank,
                 COALESCE(mt.meal_cost, 0) as total_meals,
                 COALESCE(dt.drink_cost, 0) as total_drinks,
                 COALESCE(mct.misc_cost, 0) as total_miscellaneous,
                 (COALESCE(mt.meal_cost, 0) + COALESCE(dt.drink_cost, 0) + COALESCE(mct.misc_cost, 0)) as total_consumption,
                 COALESCE(m.carried_over, 0) as carried_over,
                 ((COALESCE(mt.meal_cost, 0) + COALESCE(dt.drink_cost, 0) + COALESCE(mct.misc_cost, 0)) + COALESCE(m.carried_over, 0)) as total_consumption_with_carried,
                 COALESCE(m.contribution, 0) as total_contribution,
                 (COALESCE(m.contribution, 0) - ((COALESCE(mt.meal_cost, 0) + COALESCE(dt.drink_cost, 0) + COALESCE(mct.misc_cost, 0)) + COALESCE(m.carried_over, 0))) as remaining_cash
          FROM members m
          LEFT JOIN MealTotals mt ON m.member_id = mt.member_id
          LEFT JOIN DrinkTotals dt ON m.member_id = dt.member_id
          LEFT JOIN MiscTotals mct ON m.member_id = mct.member_id
          ORDER BY ${AppRanks.sqlRankOrder('m.rank')}, m.name ASC
        ''';
        summaryList = await widget.db.fetchAll(query);

        const remQuery = '''
          SELECT COALESCE(SUM(remaining * price), 0) AS total_remaining
          FROM expenses
          WHERE remaining > 0
        ''';
        final remResults = await widget.db.fetchAll(remQuery);
        totalRemainingInventory = remResults.isNotEmpty
            ? Formatters.toDouble(remResults[0]['total_remaining'])
            : 0.0;
      }

      double totalPurchasesExcludingMisc = 0.0;
      double undistributedMisc = 0.0;
      if (isArchived) {
        const purQuery = '''
          SELECT COALESCE(SUM(total_price), 0) AS total_purchases
          FROM expenses_archive
          WHERE archive_key_id = ? AND COALESCE(is_miscellaneous, 0) = 0
        ''';
        final purResults =
            await widget.db.fetchAll(purQuery, [widget.archiveKeyId]);
        if (purResults.isNotEmpty) {
          totalPurchasesExcludingMisc =
              Formatters.toDouble(purResults[0]['total_purchases']);
        }

        const miscPurQuery = '''
          SELECT COALESCE(SUM(total_price), 0) AS total_misc
          FROM expenses_archive
          WHERE archive_key_id = ? AND COALESCE(is_miscellaneous, 0) = 1
        ''';
        final miscPurResults =
            await widget.db.fetchAll(miscPurQuery, [widget.archiveKeyId]);
        if (miscPurResults.isNotEmpty) {
          undistributedMisc =
              Formatters.toDouble(miscPurResults[0]['total_misc']);
        }
      } else {
        const purQuery = '''
          SELECT COALESCE(SUM(total_price), 0) AS total_purchases
          FROM expenses
          WHERE COALESCE(is_miscellaneous, 0) = 0
        ''';
        final purResults = await widget.db.fetchAll(purQuery);
        if (purResults.isNotEmpty) {
          totalPurchasesExcludingMisc =
              Formatters.toDouble(purResults[0]['total_purchases']);
        }

        const miscPurQuery = '''
          SELECT COALESCE(SUM(total_price), 0) AS total_misc
          FROM expenses
          WHERE COALESCE(is_miscellaneous, 0) = 1
        ''';
        final miscPurResults = await widget.db.fetchAll(miscPurQuery);
        if (miscPurResults.isNotEmpty) {
          undistributedMisc =
              Formatters.toDouble(miscPurResults[0]['total_misc']);
        }
      }

      double mealMiscTotal = 0.0;
      if (isArchived) {
        final mealMiscRes = await widget.db.fetchAll(
          'SELECT COALESCE(SUM(misc_total), 0) AS meal_misc FROM meals_archive WHERE archive_key_id = ?',
          [widget.archiveKeyId],
        );
        if (mealMiscRes.isNotEmpty) {
          mealMiscTotal = Formatters.toDouble(mealMiscRes[0]['meal_misc']);
        }
      } else {
        final mealMiscRes = await widget.db.fetchAll(
          'SELECT COALESCE(SUM(misc_total), 0) AS meal_misc FROM meals',
        );
        if (mealMiscRes.isNotEmpty) {
          mealMiscTotal = Formatters.toDouble(mealMiscRes[0]['meal_misc']);
        }
      }

      totalMeals = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['total_meals']));
      totalDrinks = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['total_drinks']));
      final recordedMisc = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['total_miscellaneous']));

      // النثريات الفعلية (الموزعة على المشتركين + غير الموزعة بعد خصم ما وُزع بالوجبات)
      final double netUndistributedMisc =
          (undistributedMisc - mealMiscTotal).clamp(0.0, double.infinity);

      final double baseMisc = isArchived
          ? (recordedMisc > 0 ? recordedMisc : netUndistributedMisc)
          : (recordedMisc + netUndistributedMisc);

      // حساب فارق تسوية الاستهلاك لضمان مطابقة (المشتريات = الاستهلاك + المتبقي)
      // الفارق هو ما خرج من المخزن ولم يُسجل كوجبات أو مشروبات
      if (totalPurchasesExcludingMisc > 0) {
        final inventoryConsumed =
            (totalPurchasesExcludingMisc - totalRemainingInventory)
                .clamp(0.0, double.infinity);
        final recordedMealsAndDrinks =
            (totalMeals - mealMiscTotal).clamp(0.0, double.infinity) +
                totalDrinks;
        final inventoryDiscrepancy = inventoryConsumed - recordedMealsAndDrinks;

        // إذا كان هناك فارق ولم يكن قد استوعب بالفعل في النثريات الموزعة
        final alreadyAbsorbedInMisc = (baseMisc - netUndistributedMisc);
        final remainingDiscrepancy =
            (inventoryDiscrepancy - alreadyAbsorbedInMisc)
                .clamp(0.0, double.infinity);

        totalMisc = baseMisc + remainingDiscrepancy;
      } else {
        totalMisc = baseMisc;
      }

      totalConsumption = totalMeals + totalDrinks + totalMisc;
      totalCarriedOver = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['carried_over']));
      totalContributions = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['total_contribution']));

      if (isArchived) {
        final totalArch = await widget.db.fetchAll(
          'SELECT total_carried_over, remaining_cash FROM monthly_totals_archive WHERE archive_key_id = ?',
          [widget.archiveKeyId],
        );
        if (totalArch.isNotEmpty) {
          if (totalArch.first['total_carried_over'] != null) {
            totalCarriedOver =
                Formatters.toDouble(totalArch.first['total_carried_over']);
          }
          totalRemainingCash =
              Formatters.toDouble(totalArch.first['remaining_cash']);
        } else {
          totalRemainingCash = totalContributions -
              (totalConsumption + totalRemainingInventory + totalCarriedOver);
        }
      } else {
        totalRemainingCash = totalContributions -
            (totalConsumption + totalRemainingInventory + totalCarriedOver);
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء جلب ملخص الاستهلاك: $e',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportToExcel() async {
    try {
      if (summaryList.isEmpty) {
        showAppSnackBar(context, 'لا توجد بيانات لتصديرها');
        return;
      }

      final List<String> columns = [];
      for (final entry in _tableColumns.entries) {
        if (_visibleColumns[entry.key] ?? true) {
          columns.add(entry.value);
        }
      }

      final rows = summaryList.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final row = entry.value;
        final cellMap = <String, dynamic>{
          'index': index,
          'rank': row['rank']?.toString() ?? '',
          'name': row['name']?.toString() ?? '',
          'meals': Formatters.toDouble(row['total_meals']),
          'drinks': Formatters.toDouble(row['total_drinks']),
          'misc': Formatters.toDouble(row['total_miscellaneous']),
          'consumption': Formatters.toDouble(row['total_consumption']),
          'carried_over': Formatters.toDouble(row['carried_over']),
          'total_consumption':
              Formatters.toDouble(row['total_consumption_with_carried']),
          'contribution': Formatters.toDouble(row['total_contribution']),
          'remaining': Formatters.toDouble(row['remaining_cash']),
        };
        return _tableColumns.keys
            .where((k) => _visibleColumns[k] ?? true)
            .map((k) => cellMap[k])
            .toList();
      }).toList();

      final extraInfo = <String, String>{
        'نوع التقرير': isArchived
            ? 'تقرير استهلاك الأعضاء (مؤرشف)'
            : 'تقرير استهلاك الأعضاء (الشهر الحالي)',
        'تاريخ التصدير': DateTime.now().toString().substring(0, 19),
        'إجمالي المساهمات': '${totalContributions.toAppString()} ج.م',
        'إجمالي الاستهلاك': '${totalConsumption.toAppString()} ج.م',
        'إجمالي المرحل غير المسدد': '${totalCarriedOver.toAppString()} ج.م',
        'إجمالي النثريات': '${totalMisc.toAppString()} ج.م',
        'إجمالي المتبقيات (المخزون)':
            '${totalRemainingInventory.toAppString()} ج.م',
        'صافي النقدية الموجودة': '${totalRemainingCash.toAppString()} ج.م',
      };

      if (isArchived && archiveName.isNotEmpty) {
        extraInfo['الأرشيف'] = archiveName;
        extraInfo['الفترة'] = '$startDate إلى $endDate';
      }

      final memberRemainingTotal = summaryList.fold(
          0.0, (s, i) => s + Formatters.toDouble(i['remaining_cash']));

      final totals = [
        [
          'إجمالي استهلاك ومساهمات الأعضاء',
          '',
          '',
          totalMeals,
          totalDrinks,
          totalMisc,
          totalConsumption,
          totalCarriedOver,
          totalConsumption + totalCarriedOver,
          totalContributions,
          memberRemainingTotal,
        ],
        [
          'إجمالي المتبقيات (المخزون المتبقي)',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          totalRemainingInventory,
        ],
        [
          'صافي النقدية الموجودة (النهائي)',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          '',
          totalRemainingCash,
        ]
      ];

      final title = isArchived
          ? 'تقرير_الاستهلاك_العام_أرشيف_${widget.archiveKeyId}'
          : 'تقرير_الاستهلاك_العام_الشهر_الحالي';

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
      title: isArchived ? 'تقرير الاستهلاك (مؤرشف)' : 'تقرير الاستهلاك العام',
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
                      const SizedBox(height: 14),
                    ],

                    if (summaryList.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Text(
                          'لا توجد بيانات استهلاك لهذا الشهر!',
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
                              'عدد المشتركين: ${summaryList.length}',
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
                          if (_visibleColumns['index'] ?? true)
                            AppTableColumn.text(text: 'المسلسل', width: 55),
                          if (_visibleColumns['rank'] ?? true)
                            AppTableColumn.text(text: 'الرتبة', width: 100),
                          if (_visibleColumns['name'] ?? true)
                            AppTableColumn.text(
                                text: 'الاسم',
                                width: 170,
                                alignment: Alignment.centerRight),
                          if (_visibleColumns['meals'] ?? true)
                            AppTableColumn.text(text: 'الوجبات', width: 90),
                          if (_visibleColumns['drinks'] ?? true)
                            AppTableColumn.text(text: 'المشروبات', width: 90),
                          if (_visibleColumns['misc'] ?? true)
                            AppTableColumn.text(text: 'النثريات', width: 90),
                          if (_visibleColumns['consumption'] ?? true)
                            AppTableColumn.text(text: 'الاستهلاك', width: 105),
                          if (_visibleColumns['carried_over'] ?? true)
                            AppTableColumn.text(text: 'المرحل', width: 105),
                          if (_visibleColumns['total_consumption'] ?? true)
                            AppTableColumn.text(
                                text: 'إجمالي الاستهلاك', width: 115),
                          if (_visibleColumns['contribution'] ?? true)
                            AppTableColumn.text(text: 'المساهمات', width: 105),
                          if (_visibleColumns['remaining'] ?? true)
                            AppTableColumn.text(text: 'المتبقي', width: 110),
                        ],
                        rows: summaryList.asMap().entries.map((entry) {
                          final idx = entry.key + 1;
                          final row = entry.value;
                          final rem =
                              Formatters.toDouble(row['remaining_cash']);
                          final carried =
                              Formatters.toDouble(row['carried_over']);
                          final totWithCarried = Formatters.toDouble(
                              row['total_consumption_with_carried']);

                          return AppTableRow(
                            cells: [
                              if (_visibleColumns['index'] ?? true)
                                Text('$idx',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                        fontSize: 13)),
                              if (_visibleColumns['rank'] ?? true)
                                Text(
                                  row['rank']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              if (_visibleColumns['name'] ?? true)
                                Text(row['name']?.toString() ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                        fontSize: 13)),
                              if (_visibleColumns['meals'] ?? true)
                                Text(
                                    Formatters.toDouble(row['total_meals'])
                                        .toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['drinks'] ?? true)
                                Text(
                                    Formatters.toDouble(row['total_drinks'])
                                        .toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['misc'] ?? true)
                                Text(
                                    Formatters.toDouble(
                                            row['total_miscellaneous'])
                                        .toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['consumption'] ?? true)
                                Text(
                                  Formatters.toDouble(row['total_consumption'])
                                      .toAppString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      fontSize: 13),
                                ),
                              if (_visibleColumns['carried_over'] ?? true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: carried > 0
                                        ? Colors.orange.shade50
                                        : null,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    carried.toAppString(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      fontSize: 13,
                                      color: carried > 0
                                          ? Colors.deepOrange.shade900
                                          : null,
                                    ),
                                  ),
                                ),
                              if (_visibleColumns['total_consumption'] ?? true)
                                Text(
                                  totWithCarried.toAppString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      fontSize: 13),
                                ),
                              if (_visibleColumns['contribution'] ?? true)
                                Text(
                                    Formatters.toDouble(
                                            row['total_contribution'])
                                        .toAppString(),
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['remaining'] ?? true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: rem < 0
                                        ? Colors.red.shade50
                                        : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    rem.toAppString(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      fontSize: 13,
                                      color: rem < 0
                                          ? Colors.red[800]
                                          : Colors.green[800],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.info_outline,
                              size: 18, color: Colors.blue.shade800),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'ملاحظة: عمود الاستهلاك بالجدول يمثل وجبات ومشروبات كل مشترك، وإجمالي الاستهلاك بالبطاقات أدناه يشمل النثريات وفارق تسوية المخزون لضمان تمام مطابقة الصندوق بنسبة 100%.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.blue.shade900,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Totals summary: all total cards grouped in a single
                    // container below the table, formatted like the
                    // settlement page summary, adaptive to screen size.
                    _buildTotalsSummaryContainer(),
                    const SizedBox(height: 24),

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

  /// كرت مختصر لإجمالية واحدة (مثل كروت صندوق الملخص في صفحة الساداد)
  static const double _totalCardHeight = 64.0;

  Widget _buildTotalCard(String title, double value, MaterialColor color) {
    return Container(
      height: _totalCardHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
        border: Border.all(color: color.shade300),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(fontSize: 11, color: color.shade800),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 1),
            Text(
              '${value.toAppString()} ج.م',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color.shade900,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// تجميع كل كروت الإجماليات في كونتينر واحد أسفل الجدول،
  /// بتصميم كروت صندوق الملخص في صفحة الساداد
  /// (خلفية متدرّجة، حدود ذهبية بسماكة 1.3، زوايا 20، ظل ذهبي blur 16
  /// مع إزاحة (0, 6)، وحد أقصى 1040 مع اتجاه التدرّج),
  /// مع تكيف الكروت حسب حجم الشاشة (4 أعمدة على الشاشات الكبيرة، 2 على الأصغر).
  Widget _buildTotalsSummaryContainer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const gold = Color(0xFFD4AF37);
    final boxes = <Widget>[
      _buildTotalCard('إجمالي الوجبات', totalMeals, Colors.teal),
      _buildTotalCard('إجمالي المشروبات', totalDrinks, Colors.brown),
      _buildTotalCard('إجمالي النثريات', totalMisc, Colors.orange),
      _buildTotalCard('إجمالي الاستهلاك', totalConsumption, Colors.indigo),
      _buildTotalCard(
          'إجمالي المرحل (غير المسدد)', totalCarriedOver, Colors.deepOrange),
      _buildTotalCard('إجمالي المساهمات', totalContributions, Colors.blueGrey),
      _buildTotalCard(
          'إجمالي المتبقيات (المخزون)', totalRemainingInventory, Colors.purple),
      _buildTotalCard('صافي النقدية الموجودة', totalRemainingCash,
          totalRemainingCash < 0 ? Colors.red : Colors.green),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? const [Color(0xFF231E18), Color(0xFF172623)]
                  : const [
                      Color(0xFFFFFFFF),
                      Color(0xFFFFFBEB),
                      Color(0xFFF0FDF4),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: gold.withValues(alpha: isDark ? 0.45 : 0.55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: gold.withValues(alpha: isDark ? 0.12 : 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 560 ? 4 : 2;
              final rows = <Widget>[];
              final dividerColor = isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.grey.shade300;

              for (var i = 0; i < boxes.length; i += columns) {
                final end =
                    i + columns > boxes.length ? boxes.length : i + columns;
                final rowBoxes = boxes.sublist(i, end);
                final rowChildren = <Widget>[];
                for (var j = 0; j < rowBoxes.length; j++) {
                  rowChildren.add(Expanded(child: rowBoxes[j]));
                  if (j < rowBoxes.length - 1) {
                    rowChildren.add(
                      Container(
                        height: _totalCardHeight,
                        width: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        color: dividerColor,
                      ),
                    );
                  }
                }
                rows.add(
                    Row(mainAxisSize: MainAxisSize.min, children: rowChildren));
                if (i + columns < boxes.length) {
                  rows.add(
                    Divider(
                      height: 16,
                      thickness: 1,
                      color: dividerColor,
                    ),
                  );
                }
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              );
            },
          ),
        ),
      ),
    );
  }
}
