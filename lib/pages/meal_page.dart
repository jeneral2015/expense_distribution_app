import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../utils/button_utils.dart';
import '../utils/database.dart';
import '../utils/background_scaffold.dart';
import '../utils/undo_manager.dart';
import '../core/constants/app_ranks.dart';
import '../core/utils/date_validation_utils.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/future_date_field.dart';
import '../core/widgets/gold_field.dart';

class MealPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToDistribute_expenses;
  final String backgroundImagePath;

  const MealPage({
    Key? key,
    required this.db,
    required this.navigateToDistribute_expenses,
    required this.backgroundImagePath,
  }) : super(key: key);

  @override
  _MealPageState createState() => _MealPageState();
}

class _MealPageState extends State<MealPage> {
  late TextEditingController _dateController;
  late String? _mealType;
  late Map<String, bool> _selectedMeals;
  late Map<String, TextEditingController> _mealQuantities;
  late bool _miscVar;
  late Map<String, int>
      _memberMeals; // Changed from Map<String, bool> to Map<String, int>
  late Map<String, String> _itemUnits;
  late Map<String, double> _itemRemaining;
  late TextEditingController _itemsSearchController;
  int _currentStep = 0;
  double _availableMisc = 0.0;
  late Future<List<Map<String, dynamic>>> _mealItemsFuture;
  late Future<List<Map<String, dynamic>>> _membersFuture;

  @override
  void initState() {
    super.initState();
    _dateController = TextEditingController(
      text: formatAppDate(DateTime.now()),
    );
    _mealType = null;
    _selectedMeals = {};
    _mealQuantities = {};
    _miscVar = false;
    _memberMeals = {};
    _itemUnits = {};
    _itemRemaining = {};
    _itemsSearchController = TextEditingController();
    _mealItemsFuture = _fetchMealItems();
    _membersFuture = _fetchMembers();
    _loadAvailableMisc();
  }

  Future<void> _loadAvailableMisc() async {
    final balance = await _getAvailableMiscBalance();
    if (mounted) {
      setState(() {
        _availableMisc = balance;
      });
    }
  }

  Future<double> _getAvailableMiscBalance() async {
    try {
      final miscPurchasesRes = await widget.db.fetchOne(
        'SELECT COALESCE(SUM(total_price), 0) AS total FROM expenses WHERE is_miscellaneous = 1',
      );
      final mealsMiscRes = await widget.db.fetchOne(
        'SELECT COALESCE(SUM(misc_total), 0) AS total FROM meals',
      );
      final totalMiscPurchased =
          Formatters.toDouble(miscPurchasesRes?['total']);
      final totalMealMisc = Formatters.toDouble(mealsMiscRes?['total']);
      return (totalMiscPurchased - totalMealMisc).clamp(0.0, double.infinity);
    } catch (e) {
      return 0.0;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchMealItems() => widget.db.fetchAll(
        'SELECT item_name, unit, remaining, price FROM expenses WHERE is_drink = 0 AND is_miscellaneous = 0 AND remaining > 0',
      );

  Future<List<Map<String, dynamic>>> _fetchMembers() => widget.db.fetchAll(
        'SELECT member_id, rank, rank || \' \' || name AS display_name FROM members ORDER BY ${AppRanks.sqlRankOrder('rank')}',
      );

  @override
  void dispose() {
    _dateController.dispose();
    _itemsSearchController.dispose();
    _mealQuantities.forEach((_, controller) => controller.dispose());
    _itemUnits.clear();
    _itemRemaining.clear();
    super.dispose();
  }

  void _navigateTo(String page) {
    if (page == 'distribute_expenses') {
      widget.navigateToDistribute_expenses();
    } else {
      context.go('/$page');
    }
  }

  Future<void> _saveMealData() async {
    try {
      final selectedMembersWithMeals =
          _memberMeals.entries.where((e) => e.value > 0).toList();

      if (selectedMembersWithMeals.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لم يتم اختيار أي أعضاء!')),
        );
        return;
      }

      double totalCost = 0;
      final hasSelectedItems = _selectedMeals.values.any((v) => v);

      // Calculate total cost and prepare meal items
      final Map<String, Map<String, dynamic>> mealItemsData = {};

      if (hasSelectedItems) {
        for (var entry in _selectedMeals.entries.where((e) => e.value)) {
          final quantity = double.parse(_mealQuantities[entry.key]!.text);
          final priceData = await widget.db.fetchOne(
            'SELECT price FROM expenses WHERE item_name = ?',
            [entry.key],
          );

          if (priceData == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('الصنف ${entry.key} غير موجود!')),
            );
            return;
          }

          final price = priceData['price'] as double;
          final itemCost = quantity * price;
          totalCost += itemCost;

          mealItemsData[entry.key] = {
            'quantity': quantity,
            'price': price,
            'cost': itemCost,
          };
        }
      }

      // Add miscellaneous expenses if selected
      double miscTotal = 0;
      if (_miscVar) {
        miscTotal = double.parse(_mealQuantities['misc']!.text.trim());
        final currentAvailableMisc = await _getAvailableMiscBalance();
        if (miscTotal > currentAvailableMisc) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'مبلغ المصاريف الأخرى (${miscTotal.toAppString()} ج.م) يتجاوز رصيد النثريات المتاح (${currentAvailableMisc.toAppString()} ج.م)!'),
              backgroundColor: Colors.red[800],
            ),
          );
          return;
        }
        totalCost += miscTotal;
      }

      // Calculate total meals across all members
      final int totalMeals =
          _memberMeals.values.fold(0, (sum, meals) => sum + meals);
      final double costPerMeal = totalCost / totalMeals;
      final double miscPerMeal = miscTotal / totalMeals;

      await widget.db.transaction((txn) async {
        // Insert into meals table first
        final mealId = await txn.rawInsert(
          'INSERT INTO meals (meal_type, date, total_cost, misc_total) VALUES (?, ?, ?, ?)',
          [_mealType, _dateController.text, totalCost, miscTotal],
        );

        // Insert meal items
        for (var entry in mealItemsData.entries) {
          await txn.rawInsert(
            'INSERT INTO meal_items (meal_id, item_name, quantity_used, price_at_time) VALUES (?, ?, ?, ?)',
            [mealId, entry.key, entry.value['quantity'], entry.value['price']],
          );

          // Update consumption in expenses
          await txn.rawUpdate(
            'UPDATE expenses SET consumption = consumption + ?, remaining = remaining - ? WHERE item_name = ?',
            [entry.value['quantity'], entry.value['quantity'], entry.key],
          );
        }

        for (var entry in selectedMembersWithMeals) {
          final member = entry.key;
          final meals = entry.value;
          final memberIdData = await txn.rawQuery(
            'SELECT member_id FROM members WHERE rank || \' \' || name = ?',
            [member],
          );

          if (memberIdData.isEmpty) {
            throw Exception('العضو $member غير موجود.');
          }

          final memberId = memberIdData.first['member_id'] as int;
          final memberCost = meals * costPerMeal;
          final memberMisc = meals * miscPerMeal;

          // Insert meal record
          final mealRecordId = await txn.rawInsert(
            'INSERT INTO meal_records (meal_type, date, member_id, final_cost, meal_id, is_legacy) VALUES (?, ?, ?, ?, ?, ?)',
            [_mealType, _dateController.text, memberId, memberCost, mealId, 0],
          );

          // Update member dues
          await txn.rawUpdate(
            'UPDATE members SET total_due = total_due + ? WHERE member_id = ?',
            [memberCost, memberId],
          );

          // Insert miscellaneous expense if applicable
          if (_miscVar && memberMisc > 0) {
            await txn.rawInsert(
              'INSERT INTO miscellaneous_expenses (date, amount, meal_type, meal_record_id, member_id) VALUES (?, ?, ?, ?, ?)',
              [
                _dateController.text,
                memberMisc,
                _mealType,
                mealRecordId,
                memberId,
              ],
            );
          }
        }
      });

      // Add undo action
      final undoManager = UndoManager();
      undoManager.addAction(UndoAction(
        type: 'meal',
        id: -1, // Will be updated with actual meal_id after transaction
        data: {
          'meal_type': _mealType,
          'date': _dateController.text,
          'total_cost': totalCost,
          'misc_total': miscTotal,
          'selected_members':
              selectedMembersWithMeals.map((e) => e.key).toList(),
          'member_meals': Map<String, int>.from(_memberMeals),
          'meal_items': mealItemsData,
        },
        timestamp: DateTime.now(),
      ));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ البيانات بنجاح!')),
      );

      // Reset form
      setState(() {
        _currentStep = 0;
        _mealType = null;
        if (isFutureDateText(_dateController.text)) {
          _dateController.text = formatAppDate(DateTime.now());
        }
        _selectedMeals.clear();
        _mealQuantities.forEach((_, controller) => controller.dispose());
        _mealQuantities.clear();
        _miscVar = false;
        _memberMeals.clear();
        _itemUnits.clear();
        _itemRemaining.clear();
        _mealItemsFuture = _fetchMealItems();
        _loadAvailableMisc();
      });
    } catch (e) {
      debugPrint('خطأ أثناء حفظ المأكولات: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ: $e')),
      );
    }
  }

  Widget _buildResponsiveButton({
    required String text,
    required VoidCallback onPressed,
    required Color bgColor,
    required BuildContext context,
    double minWidth = 100,
    double maxWidth = 200,
    double heightRatio = 0.06,
  }) {
    final mediaQuery = MediaQuery.of(context);
    final bool isPortrait = mediaQuery.orientation == Orientation.portrait;
    final double screenWidth = mediaQuery.size.width;
    final double buttonWidth =
        isPortrait ? screenWidth * 0.4 : screenWidth * 0.25;
    final double buttonHeight = mediaQuery.size.height * heightRatio;

    return Container(
      constraints: BoxConstraints(
        minWidth: minWidth,
        maxWidth: maxWidth,
      ),
      width: buttonWidth.clamp(minWidth, maxWidth),
      height: buttonHeight,
      child: createButton(
        text: text,
        onPressed: onPressed,
        bgColor: bgColor,
        width: buttonWidth.clamp(minWidth, maxWidth),
        height: buttonHeight,
      ),
    );
  }

  Widget _buildNavigationButtons({
    required BuildContext context,
    required VoidCallback onBack,
    required VoidCallback onNext,
    required String nextText,
    bool isLastStep = false,
  }) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        _buildResponsiveButton(
          context: context,
          text: 'رجوع',
          onPressed: onBack,
          bgColor: Colors.red[700]!,
        ),
        _buildResponsiveButton(
          context: context,
          text: isLastStep ? 'حفظ' : nextText,
          onPressed: onNext,
          bgColor: Colors.green[700]!,
        ),
      ],
    );
  }

  Widget _buildItemsList(List<Map<String, dynamic>> items) {
    for (var row in items) {
      final name = row['item_name'] as String?;
      final unit = row['unit'] as String?;
      final remaining = Formatters.toDouble(row['remaining']);
      if (name != null) {
        _itemRemaining[name] = remaining;
        if (unit != null && unit.trim().isNotEmpty) {
          _itemUnits[name] = unit.trim();
        }
      }
    }
    return StatefulBuilder(
      builder: (context, setLocalState) {
        final query = _itemsSearchController.text.trim().toLowerCase();
        final filteredItems = query.isEmpty
            ? items
            : items.where((it) {
                final name = (it['item_name'] as String? ?? '').toLowerCase();
                return name.contains(query);
              }).toList();

        final bool showMisc = query.isEmpty ||
            'مصاريف أخرى'.contains(query) ||
            'نثريات'.contains(query);

        final int selectedCount =
            _selectedMeals.values.where((v) => v).length + (_miscVar ? 1 : 0);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'اختيار مكونات الوجبة من المخزن',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'حدد الأصناف المراد استهلاكها لإعداد هذه الوجبة',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontFamily: 'Cairo',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),

                  // Search Bar
                  GoldFieldShell(
                    isDark: Theme.of(context).brightness == Brightness.dark,
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _itemsSearchController,
                      builder: (context, value, _) => TextField(
                        controller: _itemsSearchController,
                        style: const TextStyle(
                            color: Colors.white, fontFamily: 'Cairo'),
                        decoration: goldFieldDecoration(
                          isDark:
                              Theme.of(context).brightness == Brightness.dark,
                          hasValue: value.text.trim().isNotEmpty,
                          hintText: 'بحث عن صنف...',
                          hintColor: Colors.white54,
                          prefixIcon:
                              const Icon(Icons.search, color: Colors.green),
                          suffixIcon: _itemsSearchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear,
                                      color: Colors.white70),
                                  onPressed: () {
                                    _itemsSearchController.clear();
                                    setLocalState(() {});
                                  },
                                )
                              : null,
                          fillColor: Colors.white.withValues(alpha: 0.12),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                        ),
                        onChanged: (_) => setLocalState(() {}),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Quick Actions Bar
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            setLocalState(() {
                              for (var it in filteredItems) {
                                final name = it['item_name'] as String;
                                _selectedMeals[name] = true;
                              }
                            });
                          },
                          icon: const Icon(Icons.select_all,
                              size: 18, color: Colors.greenAccent),
                          label: const Text('تحديد الكل',
                              style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontFamily: 'Cairo')),
                        ),
                        Text(
                          'تم اختيار: $selectedCount',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo'),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setLocalState(() {
                              _selectedMeals.clear();
                              _miscVar = false;
                            });
                          },
                          icon: const Icon(Icons.clear_all,
                              size: 18, color: Colors.redAccent),
                          label: const Text('إلغاء التحديد',
                              style: TextStyle(
                                  color: Colors.redAccent,
                                  fontFamily: 'Cairo')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // List of items
                  if (filteredItems.isEmpty && !showMisc)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Text(
                        'لا توجد أصناف متوفرة مطابقة للبحث بالمخزن',
                        style: TextStyle(
                            color: Colors.white70, fontFamily: 'Cairo'),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    Column(
                      children: [
                        ...filteredItems.map((row) {
                          final String itemName = row['item_name'] as String;
                          final String unit =
                              (row['unit'] as String?)?.trim() ?? '';
                          final double remaining =
                              Formatters.toDouble(row['remaining']);
                          final double price =
                              Formatters.toDouble(row['price']);
                          final bool isSelected =
                              _selectedMeals[itemName] ?? false;

                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 4.0),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.green.shade400
                                    : Colors.white12,
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            child: CheckboxListTile(
                              value: isSelected,
                              activeColor: Colors.green[700],
                              checkColor: Colors.white,
                              fillColor: WidgetStateProperty.resolveWith<Color>(
                                  (states) {
                                if (states.contains(WidgetState.selected)) {
                                  return Colors.green[700]!;
                                }
                                return Colors.transparent;
                              }),
                              side: BorderSide(
                                color: isSelected
                                    ? Colors.green[700]!
                                    : Colors.white,
                                width: 2,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 2),
                              title: Text(
                                itemName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              subtitle: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (price > 0)
                                    Text(
                                      'السعر: ${price.toStringAsFixed(2)} ج.م',
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontFamily: 'Cairo'),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.amber.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'المتبقي: ${remaining.toStringAsFixed(remaining.truncateToDouble() == remaining ? 0 : 2)}${unit.isNotEmpty ? " $unit" : ""}',
                                      style: const TextStyle(
                                        color: Color(0xFFFFD54F),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              onChanged: (bool? val) {
                                setLocalState(() {
                                  _selectedMeals[itemName] = val ?? false;
                                });
                              },
                            ),
                          );
                        }),

                        // بطاقة مصاريف أخرى
                        if (showMisc)
                          Container(
                            margin: const EdgeInsets.symmetric(vertical: 4.0),
                            decoration: BoxDecoration(
                              color: _miscVar
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _miscVar
                                    ? Colors.green.shade400
                                    : Colors.white12,
                                width: _miscVar ? 1.5 : 1.0,
                              ),
                            ),
                            child: CheckboxListTile(
                              value: _miscVar,
                              activeColor: Colors.green[700],
                              checkColor: Colors.white,
                              fillColor: WidgetStateProperty.resolveWith<Color>(
                                  (states) {
                                if (states.contains(WidgetState.selected)) {
                                  return Colors.green[700]!;
                                }
                                return Colors.transparent;
                              }),
                              side: BorderSide(
                                color: _miscVar
                                    ? Colors.green[700]!
                                    : Colors.white,
                                width: 2,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 2),
                              title: SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    const Text(
                                      'مصاريف أخرى (نثريات)',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _availableMisc > 0
                                            ? Colors.green
                                                .withValues(alpha: 0.3)
                                            : Colors.red.withValues(alpha: 0.3),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'المتاح: ${_availableMisc.toAppString()} ج.م',
                                        style: TextStyle(
                                          color: _availableMisc > 0
                                              ? Colors.greenAccent
                                              : Colors.orangeAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              subtitle: Text(
                                _availableMisc > 0
                                    ? 'إضافة تكلفة نقدية مباشرة للوجبة من رصيد النثريات المتاح'
                                    : 'لا يوجد رصيد نثريات متاح بالمخزن للتوزيع',
                                style: TextStyle(
                                    color: _availableMisc > 0
                                        ? Colors.white70
                                        : Colors.orange.shade200,
                                    fontSize: 12,
                                    fontFamily: 'Cairo'),
                              ),
                              onChanged: (bool? val) {
                                setLocalState(() {
                                  _miscVar = val ?? false;
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMembersList(List<Map<String, dynamic>> members) {
    return StatefulBuilder(
      builder: (context, setState) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              for (int i = 0; i < members.length; i++)
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4.0),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value:
                              (_memberMeals[members[i]['display_name']] ?? 0) >
                                  0, // Fixed: Convert int to bool
                          onChanged: (bool? value) {
                            setState(() {
                              final name = members[i]['display_name'];
                              if (value == true) {
                                _memberMeals[name] =
                                    1; // Default to 1 meal when selected
                              } else {
                                _memberMeals
                                    .remove(name); // Remove if unchecked
                              }
                            });
                          },
                          activeColor: Colors.green,
                          checkColor: Colors.white,
                          side: const BorderSide(color: Colors.white, width: 2),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              '${(i + 1)} - ${members[i]['display_name']}',
                              style: const TextStyle(
                                color: Colors.white,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ),
                        if ((_memberMeals[members[i]['display_name']] ?? 0) > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove,
                                    color: Colors.white, size: 20),
                                onPressed: () {
                                  setState(() {
                                    final name = members[i]['display_name'];
                                    int current = _memberMeals[name] ?? 0;
                                    if (current > 1) {
                                      _memberMeals[name] = current - 1;
                                    } else {
                                      _memberMeals.remove(
                                          name); // Uncheck if meals reach 0
                                    }
                                  });
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 24, minHeight: 24),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${_memberMeals[members[i]['display_name']] ?? 0}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add,
                                    color: Colors.white, size: 20),
                                onPressed: () {
                                  setState(() {
                                    final name = members[i]['display_name'];
                                    _memberMeals[name] =
                                        (_memberMeals[name] ?? 0) + 1;
                                  });
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 24, minHeight: 24),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildStepContent(BuildContext context) {
    if (_currentStep == 0) {
      final double formWidth = MediaQuery.of(context).size.width < 600
          ? MediaQuery.of(context).size.width * 0.88
          : 450.0;
      return [
        SizedBox(
          width: formWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FutureDateField(controller: _dateController),
              const SizedBox(height: 20),
              GoldFieldShell(
                isDark: Theme.of(context).brightness == Brightness.dark,
                child: DropdownButtonFormField<String>(
                  value: _mealType,
                  alignment: Alignment.centerRight,
                  decoration: goldFieldDecoration(
                    isDark: Theme.of(context).brightness == Brightness.dark,
                    hasValue: _mealType != null,
                    labelText: 'اختر نوع الوجبة',
                    labelColor: Colors.white,
                    fillColor: Colors.black.withOpacity(0.7),
                  ),
                  hint: const Text(
                    'نوع الوجبة',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                  ),
                  items: ['فطار', 'غداء', 'عشاء'].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      alignment: Alignment.centerRight,
                      child: Text(
                        value,
                        style: const TextStyle(
                          color: Colors.white,
                        ),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                      ),
                    );
                  }).toList(),
                  selectedItemBuilder: (BuildContext context) {
                    return ['فطار', 'غداء', 'عشاء'].map((String value) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          value,
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                        ),
                      );
                    }).toList();
                  },
                  onChanged: (String? newValue) {
                    setState(() {
                      _mealType = newValue;
                    });
                  },
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                  dropdownColor: Colors.black.withOpacity(0.7),
                  isExpanded: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _buildNavigationButtons(
          context: context,
          onBack: () => _navigateTo('distribute_expenses'),
          onNext: () async {
            if (_mealType == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('يرجى اختيار نوع الوجبة!')),
              );
              return;
            }
            final selectedDate = tryParseAppDate(_dateController.text);
            if (selectedDate != null && isFutureCalendarDate(selectedDate)) {
              final confirmed = await confirmFutureDateDialog(
                context,
                selectedDate,
                isProceeding: true,
              );
              if (!mounted || !confirmed) return;
            }
            await _loadAvailableMisc();
            if (!mounted) return;
            setState(() {
              _currentStep = 1;
            });
          },
          nextText: 'التالي',
        ),
      ];
    } else if (_currentStep == 1) {
      return [
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _mealItemsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            } else if (snapshot.hasError) {
              return const Text(
                'حدث خطأ أثناء تحميل الأصناف',
                style: TextStyle(
                  color: Colors.black,
                ),
              );
            } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Column(
                children: [
                  const Text(
                    'لا توجد أصناف متاحة',
                    style: TextStyle(
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildItemsList([]),
                ],
              );
            }
            return _buildItemsList(snapshot.data!);
          },
        ),
        const SizedBox(height: 20),
        _buildNavigationButtons(
          context: context,
          onBack: () {
            setState(() {
              _currentStep = 0;
            });
          },
          onNext: () async {
            if (!(_selectedMeals.values.any((v) => v) || _miscVar)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content:
                        Text('يرجى اختيار صنف واحد على الأقل أو مصاريف أخرى!')),
              );
            } else {
              // ضمان تحميل الوحدات لجميع الأصناف المختارة من قاعدة البيانات
              final selectedNames = _selectedMeals.entries
                  .where((e) => e.value)
                  .map((e) => e.key)
                  .toList();
              if (selectedNames.isNotEmpty) {
                final placeholders =
                    List.filled(selectedNames.length, '?').join(',');
                final unitsData = await widget.db.fetchAll(
                  'SELECT item_name, unit, remaining FROM expenses WHERE item_name IN ($placeholders)',
                  selectedNames,
                );
                for (var row in unitsData) {
                  final name = row['item_name'] as String?;
                  final unit = row['unit'] as String?;
                  final remaining = Formatters.toDouble(row['remaining']);
                  if (name != null) {
                    _itemRemaining[name] = remaining;
                    if (unit != null && unit.trim().isNotEmpty) {
                      _itemUnits[name] = unit.trim();
                    }
                  }
                }
              }
              setState(() {
                _currentStep = 2;
              });
            }
          },
          nextText: 'التالي',
        ),
      ];
    } else if (_currentStep == 2) {
      return [
        ..._selectedMeals.entries.where((e) => e.value).map((e) {
          final controller = _mealQuantities[e.key] ??= TextEditingController();
          final unit = _itemUnits[e.key] ?? '';
          final unitLabel = unit.isNotEmpty ? ' ($unit)' : '';
          final remaining = _itemRemaining[e.key] ?? 0.0;
          final unitStr = unit.isNotEmpty ? ' $unit' : '';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: GoldFieldShell(
              isDark: Theme.of(context).brightness == Brightness.dark,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => TextField(
                  controller: controller,
                  decoration: goldFieldDecoration(
                    isDark: Theme.of(context).brightness == Brightness.dark,
                    hasValue: value.text.trim().isNotEmpty,
                    labelText: 'كمية ${e.key}$unitLabel',
                    labelColor: Colors.white,
                    helperText:
                        'الكمية المتبقية في المخزن: ${remaining.toAppString()}$unitStr',
                    helperStyle: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      fontFamily: 'Cairo',
                    ),
                    suffixText: unit.isNotEmpty ? unit : null,
                    suffixStyle: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                    fillColor: Colors.black.withOpacity(0.7),
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
            ),
          );
        }).toList(),
        if (_miscVar)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: GoldFieldShell(
              isDark: Theme.of(context).brightness == Brightness.dark,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _mealQuantities['misc'] ??=
                    TextEditingController(),
                builder: (context, value, _) => TextField(
                  controller: _mealQuantities['misc'],
                  decoration: goldFieldDecoration(
                    isDark: Theme.of(context).brightness == Brightness.dark,
                    hasValue: value.text.trim().isNotEmpty,
                    labelText: 'مبلغ المصاريف الأخرى (نثريات)',
                    labelColor: Colors.white,
                    helperText:
                        'الرصيد المتاح بالمخزن: ${_availableMisc.toAppString()} ج.م',
                    helperStyle: TextStyle(
                      color: _availableMisc > 0
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    suffixText: 'ج.م',
                    suffixStyle: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                    fillColor: Colors.black.withOpacity(0.7),
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
            ),
          ),
        const SizedBox(height: 20),
        _buildNavigationButtons(
          context: context,
          onBack: () {
            setState(() {
              _currentStep = 1;
            });
          },
          onNext: () async {
            bool hasError = false;

            // التحقق من صحة المدخلات للأصناف المختارة
            for (var entry in _selectedMeals.entries.where((e) => e.value)) {
              final controller =
                  _mealQuantities[entry.key] ?? TextEditingController();
              final value = controller.text;

              if (value.isEmpty) {
                hasError = true;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('حقل كمية ${entry.key} مطلوب!')),
                );
                break;
              }

              try {
                final quantity = double.parse(value);
                if (quantity <= 0) {
                  hasError = true;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content:
                            Text('كمية ${entry.key} يجب أن تكون أكبر من صفر!')),
                  );
                  break;
                }

                final remaining = (await widget.db.fetchOne(
                      'SELECT remaining FROM expenses WHERE item_name = ?',
                      [entry.key],
                    ))?['remaining'] ??
                    0.0;

                final unit = _itemUnits[entry.key] ?? '';
                final unitStr = unit.isNotEmpty ? ' $unit' : '';

                if (quantity > remaining) {
                  hasError = true;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            'الكمية المطلوبة لـ ${entry.key} غير متوفرة! المتاح: $remaining$unitStr')),
                  );
                  break;
                }
              } catch (e) {
                hasError = true;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(
                          'حقل كمية ${entry.key} يجب أن يكون رقمًا صحيحًا أو عشريًا!')),
                );
                break;
              }
            }

            // التحقق من صحة المدخلات للمصاريف الأخرى (إذا تم اختيارها)
            if (_miscVar && !hasError) {
              final miscController =
                  _mealQuantities['misc'] ?? TextEditingController();
              final miscValue = miscController.text;

              if (miscValue.isEmpty) {
                hasError = true;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('حقل مبلغ المصاريف الأخرى مطلوب!')),
                );
              } else {
                try {
                  final miscAmount = double.parse(miscValue);
                  if (miscAmount <= 0) {
                    hasError = true;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'مبلغ المصاريف الأخرى يجب أن يكون أكبر من صفر!')),
                    );
                  } else if (miscAmount > _availableMisc) {
                    hasError = true;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'مبلغ المصاريف الأخرى (${miscAmount.toAppString()} ج.م) يتجاوز رصيد النثريات المتاح (${_availableMisc.toAppString()} ج.م)!'),
                        backgroundColor: Colors.red[800],
                      ),
                    );
                  }
                } catch (e) {
                  hasError = true;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'حقل مبلغ المصاريف الأخرى يجب أن يكون رقمًا!')),
                  );
                }
              }
            }

            // التحقق من أنه تم اختيار صنف واحد على الأقل أو مصاريف أخرى
            final hasSelectedItems = _selectedMeals.values.any((v) => v);
            if (!hasSelectedItems && !_miscVar && !hasError) {
              hasError = true;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content:
                        Text('يرجى اختيار صنف واحد على الأقل أو مصاريف أخرى!')),
              );
            }

            if (!hasError) {
              setState(() {
                _currentStep = 3;
              });
            }
          },
          nextText: 'التالي',
        ),
      ];
    } else if (_currentStep == 3) {
      return [
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _membersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            } else if (snapshot.hasError) {
              return const Text(
                'حدث خطأ أثناء تحميل الأعضاء',
                style: TextStyle(
                  color: Colors.black,
                ),
              );
            } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Text(
                'لا يوجد أعضاء متاحين',
                style: TextStyle(
                  color: Colors.black,
                ),
              );
            }
            return _buildMembersList(snapshot.data!);
          },
        ),
        const SizedBox(height: 20),
        _buildNavigationButtons(
          context: context,
          onBack: () {
            setState(() {
              _currentStep = 2;
            });
          },
          onNext: () async {
            if (_memberMeals.values.any((meals) => meals > 0)) {
              await _saveMealData();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('لم يتم اختيار أي أعضاء!')),
              );
            }
          },
          nextText: 'حفظ',
          isLastStep: true,
        ),
      ];
    }
    return [];
  }

  void _handleBack() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    } else {
      widget.navigateToDistribute_expenses();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (bool didPop) {
        if (didPop) return;
        _handleBack();
      },
      child: BackgroundScaffold(
        title: 'توزيع الوجبات',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: _handleBack,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 32.0)
                      .clamp(0.0, double.infinity),
                  minWidth:
                      (constraints.maxWidth - 32.0).clamp(0.0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ..._buildStepContent(context),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
