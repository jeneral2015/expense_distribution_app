import 'package:flutter/material.dart';
import '../../utils/database.dart';
import '../../utils/button_utils.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/excel_export.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/widgets/meal_details_dialog.dart';
import '../../core/widgets/column_visibility_button.dart';
import '../../core/widgets/app_modern_table.dart';
import '../../services/auth_service.dart';
import '../../utils/helpers.dart' as helpers;

class MealsReportPage extends StatefulWidget {
  final DatabaseManager db;
  final int? archiveKeyId;

  const MealsReportPage({
    super.key,
    required this.db,
    this.archiveKeyId,
  });

  @override
  State<MealsReportPage> createState() => _MealsReportPageState();
}

class _MealsReportPageState extends State<MealsReportPage> {
  final TextStyle textStyle =
      const TextStyle(fontSize: 14, fontFamily: 'Cairo');

  List<Map<String, dynamic>> meals = [];
  List<Map<String, dynamic>> filteredMeals = [];
  Set<int> selectedMealIds = {};

  double totalCost = 0.0;
  int breakfastCount = 0;
  int lunchCount = 0;
  int dinnerCount = 0;
  bool _loading = true;

  String archiveName = '';
  String startDate = '';
  String endDate = '';

  // Filters
  String _selectedMealType = 'الكل';
  String? _selectedMember;
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  List<String> _memberOptions = ['الكل'];

  bool get isArchived => widget.archiveKeyId != null;

  static const Map<String, String> _tableColumns = {
    'member': 'اسم المشترك',
    'meal_type': 'نوع الوجبة',
    'date': 'التاريخ',
    'cost': 'التكلفة',
    'details': 'التفاصيل',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _loadColumnSettings();
    _fetchMealsData();
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('meals_report');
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
    widget.db.saveTableColumnSettings('meals_report', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('meals_report', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('meals_report', _visibleColumns);
  }

  Future<void> _fetchMealsData() async {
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

        const query = '''
          SELECT mr.meal_record_id, m.name, m.rank, mr.meal_type, mr.date, mr.final_cost, mr.meal_id
          FROM meal_records_archive mr
          JOIN members_archive m ON (mr.member_id = m.member_id AND m.archive_key_id = mr.archive_key_id)
          WHERE mr.archive_key_id = ?
          ORDER BY mr.date DESC, mr.meal_record_id DESC
        ''';
        meals = await widget.db.fetchAll(query, [widget.archiveKeyId]);
      } else {
        const query = '''
          SELECT mr.meal_record_id, m.name, m.rank, mr.meal_type, mr.date, mr.final_cost, mr.meal_id
          FROM meal_records mr
          JOIN members m ON mr.member_id = m.member_id
          ORDER BY mr.date DESC, mr.meal_record_id DESC
        ''';
        meals = await widget.db.fetchAll(query);
      }

      final distinctMembers = meals
          .map((m) => _formatMember(m['rank'], m['name']))
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      _memberOptions = ['الكل', ...distinctMembers];

      _applyFilters();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء جلب تقرير الوجبات: $e',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatMember(dynamic rank, dynamic name) {
    final r = rank?.toString().trim() ?? '';
    final n = name?.toString().trim() ?? '';
    if (r.isNotEmpty && n.isNotEmpty) {
      return '$r / $n';
    }
    return n.isNotEmpty ? n : (r.isNotEmpty ? r : 'غير معروف');
  }

  void _applyFilters() {
    List<Map<String, dynamic>> result = meals;

    if (_selectedMealType != 'الكل') {
      result =
          result.where((m) => m['meal_type'] == _selectedMealType).toList();
    }

    if (_selectedMember != null && _selectedMember != 'الكل') {
      result = result
          .where((m) => _formatMember(m['rank'], m['name']) == _selectedMember)
          .toList();
    }

    if (_filterStartDate != null) {
      result = result.where((m) {
        final d = DateTime.tryParse(m['date']?.toString() ?? '');
        return d != null && !d.isBefore(_filterStartDate!);
      }).toList();
    }

    if (_filterEndDate != null) {
      result = result.where((m) {
        final d = DateTime.tryParse(m['date']?.toString() ?? '');
        return d != null && !d.isAfter(_filterEndDate!);
      }).toList();
    }

    filteredMeals = result;

    breakfastCount = 0;
    lunchCount = 0;
    dinnerCount = 0;
    for (final m in filteredMeals) {
      final t = m['meal_type']?.toString() ?? '';
      if (t == 'فطار') breakfastCount++;
      if (t == 'غداء') lunchCount++;
      if (t == 'عشاء') dinnerCount++;
    }

    totalCost = filteredMeals.fold(
      0.0,
      (sum, item) => sum + Formatters.toDouble(item['final_cost']),
    );
  }

  void _showMealDetails(Map<String, dynamic> row) {
    MealDetailsDialog.show(
      context: context,
      db: widget.db,
      mealId: row['meal_id'] as int?,
      mealRecordId: row['meal_record_id'] as int?,
      archiveKeyId: widget.archiveKeyId,
      memberName: _formatMember(row['rank'], row['name']),
      mealType: row['meal_type']?.toString() ?? 'وجبة',
      date: row['date']?.toString() ?? '',
      memberFinalCost: Formatters.toDouble(row['final_cost']),
    );
  }

  Future<void> _deleteSelectedMeals() async {
    if (selectedMealIds.isEmpty) {
      showAppSnackBar(context, 'لم يتم اختيار أي وجبة للحذف!');
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content:
              Text('هل أنت متأكد من حذف ${selectedMealIds.length} وجبة محددة؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    try {
      await widget.db.transaction((txn) async {
        for (final recId in selectedMealIds) {
          final row = meals.firstWhere((m) => m['meal_record_id'] == recId);
          final mealId = row['meal_id'] as int?;
          if (mealId != null) {
            await helpers.Helpers.reverseMealEffects(txn, mealId);
          } else {
            await txn.rawDelete(
              'DELETE FROM meal_records WHERE meal_record_id = ?',
              [recId],
            );
          }
        }
      });

      if (mounted) {
        showAppSnackBar(context, 'تم حذف الوجبات المحددة بنجاح');
      }
      selectedMealIds.clear();
      await _fetchMealsData();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء حذف الوجبات: $e', isError: true);
      }
    }
  }

  Future<void> _exportToExcel() async {
    try {
      if (filteredMeals.isEmpty) {
        showAppSnackBar(context, 'لا توجد بيانات لتصديرها');
        return;
      }

      final List<String> columns = [];
      if (_visibleColumns['member'] ?? true) columns.add('اسم المشترك');
      if (_visibleColumns['meal_type'] ?? true) columns.add('نوع الوجبة');
      if (_visibleColumns['date'] ?? true) columns.add('التاريخ');
      if (_visibleColumns['cost'] ?? true) columns.add('التكلفة');

      final rows = filteredMeals.map((row) {
        final list = <dynamic>[];
        if (_visibleColumns['member'] ?? true) {
          list.add(_formatMember(row['rank'], row['name']));
        }
        if (_visibleColumns['meal_type'] ?? true) {
          list.add(row['meal_type']?.toString() ?? '');
        }
        if (_visibleColumns['date'] ?? true) {
          list.add(row['date']?.toString() ?? '');
        }
        if (_visibleColumns['cost'] ?? true) {
          list.add(Formatters.toDouble(row['final_cost']));
        }
        return list;
      }).toList();

      final extraInfo = <String, String>{
        'نوع التقرير': isArchived
            ? 'تقرير الوجبات (مؤرشف)'
            : 'تقرير الوجبات (الشهر الحالي)',
        'تاريخ التصدير': DateTime.now().toString().substring(0, 19),
        'عدد السجلات': '${filteredMeals.length}',
      };

      if (isArchived && archiveName.isNotEmpty) {
        extraInfo['الأرشيف'] = archiveName;
        extraInfo['الفترة'] = '$startDate إلى $endDate';
      }

      final totals = [
        ['إجمالي التكلفة', '', '', totalCost],
      ];

      final title = isArchived
          ? 'تقرير_الوجبات_أرشيف_${widget.archiveKeyId}'
          : 'تقرير_الوجبات_الشهر_الحالي';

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
      title: isArchived ? 'تقرير الوجبات (مؤرشف)' : 'تقرير الوجبات',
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

                    // Info banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline,
                              color: Colors.blue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '💡 اضغط على أي وجبة في الجدول لعرض مكوناتها والتكلفة المحسوبة لهذا المشترك بالتفصيل.',
                              style:
                                  TextStyle(fontSize: 13, color: Colors.blue),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Filter Card
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Meal Type
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('النوع: ',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                DropdownButton<String>(
                                  value: _selectedMealType,
                                  alignment: Alignment.centerRight,
                                  items:
                                      ['الكل', 'فطار', 'غداء', 'عشاء'].map((t) {
                                    return DropdownMenuItem(
                                      value: t,
                                      alignment: Alignment.centerRight,
                                      child: Text(t,
                                          textAlign: TextAlign.right,
                                          textDirection: TextDirection.rtl),
                                    );
                                  }).toList(),
                                  selectedItemBuilder: (context) => [
                                    'الكل',
                                    'فطار',
                                    'غداء',
                                    'عشاء'
                                  ]
                                      .map((t) => Align(
                                            alignment: Alignment.centerRight,
                                            child: Text(t,
                                                textAlign: TextAlign.right,
                                                textDirection:
                                                    TextDirection.rtl),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedMealType = val ?? 'الكل';
                                      _applyFilters();
                                    });
                                  },
                                ),
                              ],
                            ),

                            // Member Name
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('المشترك: ',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                DropdownButton<String>(
                                  value: _selectedMember ?? 'الكل',
                                  alignment: Alignment.centerRight,
                                  items: _memberOptions.map((m) {
                                    return DropdownMenuItem(
                                      value: m,
                                      alignment: Alignment.centerRight,
                                      child: Text(m,
                                          textAlign: TextAlign.right,
                                          textDirection: TextDirection.rtl),
                                    );
                                  }).toList(),
                                  selectedItemBuilder: (context) =>
                                      _memberOptions
                                          .map((m) => Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child: Text(m,
                                                    textAlign: TextAlign.right,
                                                    textDirection:
                                                        TextDirection.rtl),
                                              ))
                                          .toList(),
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedMember = val;
                                      _applyFilters();
                                    });
                                  },
                                ),
                              ],
                            ),

                            // Date Range Pickers
                            TextButton.icon(
                              icon: const Icon(Icons.date_range, size: 18),
                              label: Text(_filterStartDate == null
                                  ? 'من تاريخ'
                                  : _filterStartDate
                                      .toString()
                                      .substring(0, 10)),
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate:
                                      _filterStartDate ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (d != null) {
                                  setState(() {
                                    _filterStartDate = d;
                                    _applyFilters();
                                  });
                                }
                              },
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.date_range, size: 18),
                              label: Text(_filterEndDate == null
                                  ? 'إلى تاريخ'
                                  : _filterEndDate.toString().substring(0, 10)),
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: _filterEndDate ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (d != null) {
                                  setState(() {
                                    _filterEndDate = d;
                                    _applyFilters();
                                  });
                                }
                              },
                            ),
                            if (_filterStartDate != null ||
                                _filterEndDate != null)
                              IconButton(
                                icon:
                                    const Icon(Icons.clear, color: Colors.red),
                                tooltip: 'إلغاء فلترة التاريخ',
                                onPressed: () {
                                  setState(() {
                                    _filterStartDate = null;
                                    _filterEndDate = null;
                                    _applyFilters();
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Table
                    if (filteredMeals.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Text(
                          'لا توجد وجبات تطابق الفلاتر المحددة!',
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
                              'عدد الوجبات: ${filteredMeals.length}',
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
                          if (!isArchived)
                            AppTableColumn(
                              width: 55,
                              label: Tooltip(
                                message: 'تحديد الكل',
                                child: Checkbox(
                                  value: filteredMeals.isNotEmpty &&
                                      selectedMealIds.length ==
                                          filteredMeals.length,
                                  activeColor: Colors.teal[800],
                                  checkColor: Colors.white,
                                  onChanged: (bool? isAllSelected) {
                                    setState(() {
                                      if (isAllSelected == true) {
                                        selectedMealIds = filteredMeals
                                            .map((m) =>
                                                m['meal_record_id'] as int)
                                            .toSet();
                                      } else {
                                        selectedMealIds.clear();
                                      }
                                    });
                                  },
                                ),
                              ),
                            ),
                          if (_visibleColumns['member'] ?? true)
                            AppTableColumn.text(
                                text: 'اسم المشترك',
                                width: 180,
                                alignment: Alignment.centerRight),
                          if (_visibleColumns['meal_type'] ?? true)
                            AppTableColumn.text(text: 'نوع الوجبة', width: 110),
                          if (_visibleColumns['date'] ?? true)
                            AppTableColumn.text(text: 'التاريخ', width: 110),
                          if (_visibleColumns['cost'] ?? true)
                            AppTableColumn.text(text: 'التكلفة', width: 110),
                          if (_visibleColumns['details'] ?? true)
                            AppTableColumn.text(text: 'المكونات', width: 125),
                        ],
                        rows: filteredMeals.map((row) {
                          final recId = row['meal_record_id'] as int;
                          final isSelected = selectedMealIds.contains(recId);
                          final cost = Formatters.toDouble(row['final_cost']);

                          return AppTableRow(
                            isSelectedForDeletion: isSelected,
                            onTap: () => _showMealDetails(row),
                            cells: [
                              if (!isArchived)
                                Checkbox(
                                  value: isSelected,
                                  activeColor: Colors.red[700],
                                  checkColor: Colors.white,
                                  onChanged: (sel) {
                                    setState(() {
                                      if (sel == true) {
                                        selectedMealIds.add(recId);
                                      } else {
                                        selectedMealIds.remove(recId);
                                      }
                                    });
                                  },
                                ),
                              if (_visibleColumns['member'] ?? true)
                                Text(
                                  _formatMember(row['rank'], row['name']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      fontSize: 13),
                                ),
                              if (_visibleColumns['meal_type'] ?? true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    row['meal_type']?.toString() ?? '',
                                    style: TextStyle(
                                        color: Colors.teal[900],
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'Cairo',
                                        fontSize: 12),
                                  ),
                                ),
                              if (_visibleColumns['date'] ?? true)
                                Text(row['date']?.toString() ?? '',
                                    style: const TextStyle(
                                        fontFamily: 'Cairo', fontSize: 13)),
                              if (_visibleColumns['cost'] ?? true)
                                Text('${cost.toAppString()} ج',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                        fontSize: 13)),
                              if (_visibleColumns['details'] ?? true)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange.shade50,
                                    foregroundColor: Colors.orange.shade900,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      side: BorderSide(
                                          color: Colors.orange.shade300),
                                    ),
                                  ),
                                  icon: const Icon(Icons.receipt_long,
                                      size: 16),
                                  label: const Text('المكونات',
                                      style: TextStyle(
                                          fontSize: 12, fontFamily: 'Cairo')),
                                  onPressed: () => _showMealDetails(row),
                                ),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Meal Counts & Total
                    Wrap(
                      spacing: 14,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildCounterCard('فطار', breakfastCount, Colors.teal),
                        _buildCounterCard('غداء', lunchCount, Colors.orange),
                        _buildCounterCard('عشاء', dinnerCount, Colors.indigo),
                        _buildCounterCard(
                          'إجمالي التكلفة',
                          totalCost,
                          Colors.green,
                          isCurrency: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Actions
                    if (!isArchived &&
                        selectedMealIds.isNotEmpty &&
                        AuthService.instance.canDelete)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: createButton(
                          text:
                              'حذف الوجبات المحددة (${selectedMealIds.length})',
                          onPressed: _deleteSelectedMeals,
                          bgColor: Colors.red[800]!,
                          icon: Icons.delete,
                          iconColor: Colors.white,
                          width: 260,
                        ),
                      ),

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

  Widget _buildCounterCard(String title, num value, MaterialColor color,
      {bool isCurrency = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
        border: Border.all(color: color.shade300),
      ),
      child: Column(
        children: [
          Text(title, style: TextStyle(fontSize: 13, color: color.shade800)),
          const SizedBox(height: 2),
          Text(
            isCurrency ? '${value.toAppString()} ج.م' : '$value',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color.shade900,
            ),
          ),
        ],
      ),
    );
  }
}
