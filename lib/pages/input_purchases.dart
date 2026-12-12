import 'package:flutter/material.dart';
import '../utils/button_utils.dart';
import '../utils/database.dart';
import '../utils/background_scaffold.dart';
import '../utils/logger.dart';
import '../services/auth_service.dart';
import '../core/utils/formatters.dart';
import '../core/utils/snackbar_utils.dart';
import '../core/widgets/gold_field.dart';

class InputPurchasesPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToInput;
  final String backgroundImagePath;

  const InputPurchasesPage({
    Key? key,
    required this.db,
    required this.navigateToInput,
    required this.backgroundImagePath,
  }) : super(key: key);

  @override
  _InputPurchasesPageState createState() => _InputPurchasesPageState();
}

class _InputPurchasesPageState extends State<InputPurchasesPage> {
  String? _selectedItemName;
  String? _selectedUnit;
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _totalPriceController = TextEditingController();
  final TextEditingController _newItemNameController = TextEditingController();
  List<String> _similarItems = [];
  final List<String> _tempItems = []; // Temporary list for new items

  final List<String> _unitOptions = ['عدد', 'كيلوجرام', 'لتر'];

  bool _isMiscellaneous =
      false; // نثريات (لا تزيد المخزون، تضاف مباشرة للاستهلاك)
  bool _isDrink = false;
  late Future<List<DropdownMenuItem<String>>> _expenseOptionsFuture;

  double _asDouble(dynamic v, [double fallback = 0.0]) =>
      Formatters.toDouble(v, fallback);

  @override
  void initState() {
    super.initState();
    widget.db.initializeDatabase();
    _expenseOptionsFuture = _getExpenseOptions();
  }

  void _refreshExpenseOptions() {
    _expenseOptionsFuture = _getExpenseOptions();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _totalPriceController.dispose();
    _newItemNameController.dispose();
    super.dispose();
  }

  Future<List<DropdownMenuItem<String>>> _getExpenseOptions() async {
    final results =
        await widget.db.fetchAll('SELECT DISTINCT item_name FROM expenses');
    AppLogger.logInfo('Fetched expense options: $results');
    final dbItems = results.map((row) => row['item_name'] as String).toList();
    final defaultItems = ['سكر', 'قهوة', 'شاي']; // الأصناف الافتراضية
    final allItems =
        <String>{...dbItems, ..._tempItems, ...defaultItems}.toList();
    return allItems
        .map((item) => DropdownMenuItem<String>(
              value: item,
              alignment: Alignment.centerRight,
              child: Text(
                item,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(color: Colors.white),
              ),
            ))
        .toList();
  }

  Future<void> _searchSimilarItems(
      String query, StateSetter dialogSetState) async {
    if (query.trim().isEmpty) {
      dialogSetState(() {
        _similarItems = [];
      });
      return;
    }
    final results = await widget.db.fetchAll(
      'SELECT item_name FROM expenses WHERE item_name LIKE ?',
      ['%${query.trim()}%'],
    );
    AppLogger.logInfo('Similar items found for query "$query": $results');
    dialogSetState(() {
      _similarItems = results.map((row) => row['item_name'] as String).toList();
    });
  }

  void _selectSimilarItem(String item) {
    setState(() {
      _selectedItemName = item;
      _similarItems = [];
      _refreshExpenseOptions();
    });
    _newItemNameController.clear();
    Navigator.of(context).pop();
    _showSnackBar('تم اختيار الصنف: $item');
  }

  void _openAddItemDialog() {
    AppLogger.logInfo('Opening Add Item Dialog');
    _newItemNameController.clear();
    _similarItems = [];

    // Get screen width for responsive dialog
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth < 600 ? screenWidth * 0.9 : 500.0;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter dialogSetState) {
          return SafeArea(
            child: AlertDialog(
              title: Text(
                'إضافة صنف جديد',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              content: Container(
                constraints: BoxConstraints(
                  maxWidth: dialogWidth,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GoldFieldShell(
                        isDark: Theme.of(context).brightness == Brightness.dark,
                        child: TextField(
                          controller: _newItemNameController,
                          decoration: goldFieldDecoration(
                            isDark:
                                Theme.of(context).brightness == Brightness.dark,
                            hasValue:
                                _newItemNameController.text.trim().isNotEmpty,
                            labelText: 'اسم الصنف الجديد',
                            labelColor:
                                Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white
                                    : Colors.black,
                            fillColor: Colors.black.withOpacity(0.7),
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                          textDirection: TextDirection.rtl,
                          onChanged: (query) {
                            AppLogger.logInfo('Searching for: $query');
                            _searchSimilarItems(query, dialogSetState);
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'الأصناف المشابهة:',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                      SizedBox(
                        height: 100,
                        width: double.maxFinite,
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _similarItems.length,
                          itemBuilder: (context, index) {
                            final item = _similarItems[index];
                            return ListTile(
                              title: Text(
                                item,
                                style: TextStyle(
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white
                                      : Colors.black,
                                ),
                                textDirection: TextDirection.rtl,
                              ),
                              onTap: () {
                                AppLogger.logInfo('Selected item: $item');
                                _selectSimilarItem(item);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                createButton(
                  text: 'إضافة',
                  onPressed: () {
                    AppLogger.logInfo('Add button pressed');
                    _addNewItem(dialogContext);
                  },
                  bgColor: Colors.green[700]!,
                  width: 100,
                  height: 40,
                ),
                createButton(
                  text: 'إلغاء',
                  onPressed: () {
                    AppLogger.logInfo('Cancel button pressed');
                    Navigator.of(dialogContext).pop();
                  },
                  bgColor: Colors.red[700]!,
                  width: 100,
                  height: 40,
                ),
              ],
              actionsAlignment: MainAxisAlignment.center,
            ),
          );
        },
      ),
    ).then((_) {
      AppLogger.logInfo('Dialog closed');
      setState(() {});
    });
  }

  void _addNewItem(BuildContext context) {
    final newItem = _newItemNameController.text.trim();
    AppLogger.logInfo('Attempting to add new item: $newItem');
    if (newItem.isEmpty) {
      AppLogger.logInfo('Item name is empty');
      _showThemedSnackBar(context, 'يرجى إدخال اسم الصنف!', isError: true);
      return;
    }

    if (_tempItems.contains(newItem) || _similarItems.contains(newItem)) {
      AppLogger.logInfo('Item already exists in temp or database');
      _showThemedSnackBar(context, 'هذا الصنف موجود بالفعل!', isError: true);
      return;
    }

    setState(() {
      _tempItems.add(newItem);
      _selectedItemName = newItem;
      _refreshExpenseOptions();
    });
    AppLogger.logInfo('Item "$newItem" added to temp list: $_tempItems');
    _newItemNameController.clear();
    _similarItems = [];

    // إظباط الـ SnackBar قبل إغلاق الـ Dialog
    _showThemedSnackBar(context, 'تم إضافة الصنف بنجاح!');

    Navigator.of(context).pop();
  }

  void _showThemedSnackBar(BuildContext context, String message,
      {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            color: Colors.white,
          ),
        ),
        backgroundColor: isError ? Colors.red[800] : const Color(0xFF1E4C54),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _saveExpense() async {
    final itemName = _selectedItemName;
    final quantityText = _quantityController.text.trim();
    final totalPriceText = _totalPriceController.text.trim();
    final unit = _selectedUnit;

    AppLogger.logInfo(
        'Saving expense: item=$itemName, quantity=$quantityText, totalPrice=$totalPriceText, unit=$unit, misc=$_isMiscellaneous, drink=$_isDrink');

    if (itemName == null || quantityText.isEmpty || totalPriceText.isEmpty) {
      AppLogger.logInfo('Missing required fields');
      _showSnackBar('يرجى ملء جميع الحقول بشكل صحيح!');
      return;
    }

    // Validate decimal quantity format (up to 2 decimals)
    final quantityRegex = RegExp(r'^\d+(\.\d{1,2})?$');
    if (!quantityRegex.hasMatch(quantityText)) {
      _showSnackBar('يرجى إدخال كمية صحيحة (رقم مع اختياريًا منزلتين عشريتين)');
      return;
    }

    try {
      final double addQty = double.parse(quantityText);
      final double addTotalPrice =
          double.parse(totalPriceText); // إجمالي سعر الدفعة الجديدة
      if (addQty <= 0 || addTotalPrice <= 0) {
        AppLogger.logInfo('Invalid quantity or price');
        _showSnackBar('الكمية والسعر يجب أن يكونا أكبر من صفر!');
        return;
      }

      final String currentDate = DateTime.now().toIso8601String().split('T')[0];

      // Fetch existing expense data
      final results = await widget.db.fetchAll(
        'SELECT expense_id, quantity, price, remaining, consumption, total_price, is_miscellaneous, is_drink, unit FROM expenses WHERE item_name = ?',
        [itemName],
      );
      AppLogger.logInfo('Fetched existing expense: $results');

      int? currentExpenseId;
      String? effectiveUnit = unit;

      if (results.isNotEmpty) {
        final row = results[0];
        currentExpenseId = row['expense_id'] as int?;
        final double oldQty =
            _asDouble(row['quantity']); // إجمالي ما تم شراؤه حتى الآن
        final double oldPrice =
            _asDouble(row['price']); // سعر الوحدة الحالي في المخزون
        final double oldRemaining =
            _asDouble(row['remaining']); // الرصيد المتبقي الفعلي في المخزن
        final double oldConsumption =
            _asDouble(row['consumption']); // إجمالي الاستهلاك المسجل
        final double oldTotalSpent =
            _asDouble(row['total_price']); // إجمالي المصروف التراكمي
        final String? oldUnit = row['unit'] as String?;
        effectiveUnit = unit ?? oldUnit;

        final double newQtyCumulative = oldQty + addQty;
        final double newTotalSpent = oldTotalSpent + addTotalPrice;

        if (_isMiscellaneous) {
          // النثريات تضاف مباشرة للاستهلاك ولا تحتفظ برصيد مخزني
          final double newConsumption = oldConsumption + addQty;
          final double newUnitPrice = newQtyCumulative > 0
              ? (newTotalSpent / newQtyCumulative)
              : (addTotalPrice / addQty);

          await widget.db.database!.update(
            'expenses',
            {
              'quantity': newQtyCumulative,
              'consumption': newConsumption,
              'remaining': 0.0,
              'price': newUnitPrice,
              'total_price': newTotalSpent,
              'is_miscellaneous': 1,
              'is_drink': _isDrink ? 1 : 0,
              'unit': effectiveUnit,
              'date': currentDate,
            },
            where: 'item_name = ?',
            whereArgs: [itemName],
          );
          AppLogger.logInfo('Updated (misc) expense for item "$itemName"');
        } else {
          // صنف مخزني: الاستهلاك لا يتغير بمجرد الشراء
          final double newConsumption = oldConsumption;
          final double newRemaining = oldRemaining + addQty;

          // حساب متوسط السعر المرجح بناءً على الرصيد المتبقي الفعلي في المخزن
          // مع شرط أمان يضمن تغطية القيمة الدفترية للمخزون ومنع أي عجز مستقبلي
          double newUnitPrice;
          if (oldRemaining > 0) {
            final double inventoryOldValue = oldRemaining * oldPrice;
            final double inventoryTotalQty = oldRemaining + addQty;
            final double inventoryTotalValue =
                inventoryOldValue + addTotalPrice;
            newUnitPrice = inventoryTotalQty > 0
                ? (inventoryTotalValue / inventoryTotalQty)
                : oldPrice;
            if (newUnitPrice * newRemaining < inventoryTotalValue &&
                newRemaining > 0) {
              newUnitPrice = inventoryTotalValue / newRemaining;
            }
          } else {
            // في حال كان الرصيد السابق صفراً، فالسعر الجديد هو سعر الدفعة الحالية
            newUnitPrice = addTotalPrice / addQty;
          }

          await widget.db.database!.update(
            'expenses',
            {
              'quantity': newQtyCumulative,
              'remaining': newRemaining,
              'consumption': newConsumption,
              'price': newUnitPrice,
              'total_price': newTotalSpent,
              'is_miscellaneous': 0,
              'is_drink': _isDrink ? 1 : 0,
              'unit': effectiveUnit,
              'date': currentDate,
            },
            where: 'item_name = ?',
            whereArgs: [itemName],
          );
          AppLogger.logInfo(
              'Updated (stock add) expense for item "$itemName" with unit price $newUnitPrice');
        }
      } else {
        // صنف جديد بالكامل
        final double unitPrice = addTotalPrice / addQty;
        effectiveUnit = unit;

        if (_isMiscellaneous) {
          currentExpenseId = await widget.db.database!.insert(
            'expenses',
            {
              'item_name': itemName,
              'unit': unit,
              'quantity': addQty,
              'price': unitPrice,
              'total_price': addTotalPrice,
              'remaining': 0.0,
              'consumption': addQty,
              'is_miscellaneous': 1,
              'is_drink': _isDrink ? 1 : 0,
              'date': currentDate,
            },
          );
          AppLogger.logInfo('Inserted new (misc) expense for item "$itemName"');
        } else {
          currentExpenseId = await widget.db.database!.insert(
            'expenses',
            {
              'item_name': itemName,
              'unit': unit,
              'quantity': addQty,
              'price': unitPrice,
              'total_price': addTotalPrice,
              'remaining': addQty,
              'consumption': 0.0,
              'is_miscellaneous': 0,
              'is_drink': _isDrink ? 1 : 0,
              'date': currentDate,
            },
          );
          AppLogger.logInfo(
              'Inserted new (stock) expense for item "$itemName"');
        }

        // Remove item from temp list after saving
        setState(() {
          _tempItems.remove(itemName);
        });
      }

      // تسجيل حركة الشراء وربطها بالفاتورة تلقائياً حسب توقيت الإدخال
      final double batchUnitPrice = addTotalPrice / addQty;
      await widget.db.recordPurchaseTransaction(
        expenseId: currentExpenseId,
        itemName: itemName,
        unit: effectiveUnit,
        quantity: addQty,
        unitPrice: batchUnitPrice,
        totalPrice: addTotalPrice,
        isMiscellaneous: _isMiscellaneous,
        isDrink: _isDrink,
        explicitDate: currentDate,
      );

      _resetForm();
      _showSnackBar('تم الحفظ بنجاح!');
    } catch (e) {
      AppLogger.logError('Error saving expense: $e');
      if (e is FormatException) {
        _showSnackBar('خطأ في القيم المدخلة! يرجى التأكد من الأرقام');
      } else {
        _showSnackBar('خطأ غير متوقع: $e');
      }
    }
  }

  void _resetForm() {
    setState(() {
      _selectedItemName = null;
      _selectedUnit = null;
      _quantityController.clear();
      _totalPriceController.clear();
      _isMiscellaneous = false;
      _isDrink = false;
      _refreshExpenseOptions();
    });
  }

  void _handleBack() {
    _resetForm();
    widget.navigateToInput();
  }

  void _showSnackBar(String message) {
    showAppSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final double buttonWidth = isPortrait
        ? MediaQuery.of(context).size.width * 0.5
        : MediaQuery.of(context).size.width * 0.25;
    const double buttonHeight = 60.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleBack();
      },
      child: BackgroundScaffold(
        title: 'إدخال المشتروات',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: _handleBack,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double formWidth = constraints.maxWidth < 650
                ? constraints.maxWidth * 0.90
                : 550.0;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: SizedBox(
                  width: formWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FutureBuilder<List<DropdownMenuItem<String>>>(
                        future: _expenseOptionsFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const CircularProgressIndicator();
                          }
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: GoldFieldShell(
                                  isDark: isDark,
                                  child: DropdownButtonFormField<String>(
                                    value: _selectedItemName,
                                    isExpanded: true,
                                    alignment: Alignment.centerRight,
                                    onTap: () =>
                                        FocusScope.of(context).unfocus(),
                                    decoration: goldFieldDecoration(
                                      isDark: isDark,
                                      hasValue: _selectedItemName != null,
                                      fillColor: Colors.black.withOpacity(0.7),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 14),
                                    ),
                                    hint: const Text(
                                      'اسم الصنف',
                                      textDirection: TextDirection.rtl,
                                      textAlign: TextAlign.right,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Colors.white),
                                    ),
                                    items: snapshot.data ?? [],
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedItemName = value;
                                        // Fetch unit, is_miscellaneous, and is_drink for the selected item
                                        widget.db.fetchAll(
                                          'SELECT unit, is_miscellaneous, is_drink FROM expenses WHERE item_name = ?',
                                          [value],
                                        ).then((results) {
                                          setState(() {
                                            if (results.isNotEmpty) {
                                              _selectedUnit =
                                                  results[0]['unit'] as String?;
                                              _isMiscellaneous =
                                                  (results[0]['is_miscellaneous']
                                                              as int? ??
                                                          0) ==
                                                      1;
                                              _isDrink = (results[0]['is_drink']
                                                          as int? ??
                                                      0) ==
                                                  1;
                                            } else {
                                              // For non-existing items (e.g., default items or temp items), reset to defaults
                                              _selectedUnit = null;
                                              _isMiscellaneous = false;
                                              _isDrink = false;
                                            }
                                          });
                                        });
                                      });
                                    },
                                    style: const TextStyle(color: Colors.white),
                                    dropdownColor:
                                        Colors.black.withOpacity(0.7),
                                    menuMaxHeight:
                                        MediaQuery.of(context).size.height *
                                            0.6,
                                    selectedItemBuilder:
                                        (BuildContext context) {
                                      return (snapshot.data ?? [])
                                          .map(
                                              (DropdownMenuItem<String> item) =>
                                                  Align(
                                                    alignment:
                                                        Alignment.centerRight,
                                                    child: Text(
                                                      item.value!,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      maxLines: 1,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                      ),
                                                      textDirection:
                                                          TextDirection.rtl,
                                                      textAlign:
                                                          TextAlign.right,
                                                    ),
                                                  ))
                                          .toList();
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (AuthService.instance.canAdd)
                                createButton(
                                  text: '➕ إضافة صنف',
                                  onPressed: () {
                                    FocusScope.of(context).unfocus();
                                    _openAddItemDialog();
                                  },
                                  bgColor: Colors.blue[700]!,
                                  width: constraints.maxWidth < 450 ? 120 : 150,
                                  height: 50,
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      GoldFieldShell(
                        isDark: isDark,
                        child: DropdownButtonFormField<String>(
                          value: _selectedUnit,
                          isExpanded: true,
                          alignment: Alignment.centerRight,
                          onTap: () => FocusScope.of(context).unfocus(),
                          decoration: goldFieldDecoration(
                            isDark: isDark,
                            hasValue: _selectedUnit != null,
                            fillColor: Colors.black.withOpacity(0.7),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                          ),
                          hint: const Text(
                            'الوحدة',
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.right,
                            style: TextStyle(color: Colors.white),
                          ),
                          items: _unitOptions
                              .map((unit) => DropdownMenuItem<String>(
                                    value: unit,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      unit,
                                      textDirection: TextDirection.rtl,
                                      textAlign: TextAlign.right,
                                      style:
                                          const TextStyle(color: Colors.white),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedUnit = value;
                            });
                          },
                          style: const TextStyle(color: Colors.white),
                          dropdownColor: Colors.black.withOpacity(0.7),
                          menuMaxHeight:
                              MediaQuery.of(context).size.height * 0.3,
                          selectedItemBuilder: (BuildContext context) {
                            return _unitOptions.map((String unit) {
                              return Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  unit,
                                  style: const TextStyle(color: Colors.white),
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.right,
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      GoldFieldShell(
                        isDark: isDark,
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _quantityController,
                          builder: (context, value, _) => TextField(
                            controller: _quantityController,
                            decoration: goldFieldDecoration(
                              isDark: isDark,
                              hasValue: value.text.trim().isNotEmpty,
                              labelText: 'الكمية',
                              labelColor: Colors.white,
                              fillColor: Colors.black.withOpacity(0.7),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                            ),
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.rtl,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      GoldFieldShell(
                        isDark: isDark,
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _totalPriceController,
                          builder: (context, value, _) => TextField(
                            controller: _totalPriceController,
                            decoration: goldFieldDecoration(
                              isDark: isDark,
                              hasValue: value.text.trim().isNotEmpty,
                              labelText: 'السعر الإجمالي',
                              labelColor: Colors.white,
                              fillColor: Colors.black.withOpacity(0.7),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                            ),
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.rtl,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Checkbox(
                            value: _isMiscellaneous,
                            onChanged: (value) {
                              setState(() {
                                _isMiscellaneous = value ?? false;
                              });
                            },
                          ),
                          Text(
                            'هل هي نثريات؟',
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                            textDirection: TextDirection.rtl,
                          ),
                          const SizedBox(width: 20),
                          Checkbox(
                            value: _isDrink,
                            onChanged: (value) {
                              setState(() {
                                _isDrink = value ?? false;
                              });
                            },
                          ),
                          Text(
                            'هل هي مشروبات؟',
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                            textDirection: TextDirection.rtl,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (AuthService.instance.canAdd) ...[
                        createButton(
                          text: 'حفظ',
                          onPressed: _saveExpense,
                          bgColor: Colors.green[700]!,
                          width: buttonWidth,
                          height: buttonHeight,
                        ),
                        const SizedBox(height: 20),
                      ],
                      createButton(
                        text: 'رجوع',
                        onPressed: _handleBack,
                        bgColor: Colors.red[700]!,
                        width: buttonWidth,
                        height: buttonHeight,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
