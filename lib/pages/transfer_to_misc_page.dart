import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../utils/button_utils.dart';
import '../utils/database.dart';
import '../utils/background_scaffold.dart';
import '../core/utils/snackbar_utils.dart';
import '../core/utils/formatters.dart';

class TransferToMiscPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToDistributeExpenses;
  final String backgroundImagePath;

  const TransferToMiscPage({
    super.key,
    required this.db,
    required this.navigateToDistributeExpenses,
    required this.backgroundImagePath,
  });

  @override
  State<TransferToMiscPage> createState() => _TransferToMiscPageState();
}

class _TransferToMiscPageState extends State<TransferToMiscPage> {
  int _currentStep = 0;
  bool _loading = true;
  bool _saving = false;

  List<Map<String, dynamic>> _allItems = [];
  List<Map<String, dynamic>> _filteredItems = [];
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _notesController =
      TextEditingController(text: 'تلف مخزني');

  final Map<String, bool> _selectedItems = {};
  final Map<String, TextEditingController> _quantityControllers = {};
  final Map<String, double> _itemPrices = {};
  final Map<String, double> _itemRemaining = {};
  final Map<String, String> _itemUnits = {};
  final Map<String, int> _itemIsDrink = {};

  @override
  void initState() {
    super.initState();
    _loadItems();
    _searchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _notesController.dispose();
    for (final c in _quantityControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() => _loading = true);
    try {
      final rows = await widget.db.fetchAll('''
        SELECT expense_id, item_name, unit, price, remaining, consumption, is_drink 
        FROM expenses 
        WHERE is_miscellaneous = 0 AND remaining > 0 
        ORDER BY item_name ASC
      ''');

      _allItems = rows;
      _filteredItems = rows;

      for (final row in rows) {
        final name = row['item_name'] as String;
        _itemPrices[name] = Formatters.toDouble(row['price']);
        _itemRemaining[name] = Formatters.toDouble(row['remaining']);
        _itemUnits[name] = (row['unit'] as String?)?.trim() ?? '';
        _itemIsDrink[name] = (row['is_drink'] as int?) ?? 0;
        _selectedItems[name] ??= false;
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'خطأ أثناء تحميل أصناف المخزن: $e',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _filterItems() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredItems = _allItems;
      } else {
        _filteredItems = _allItems.where((item) {
          final name = (item['item_name']?.toString() ?? '').toLowerCase();
          return name.contains(query);
        }).toList();
      }
    });
  }

  void _selectAll(bool select) {
    setState(() {
      for (final item in _filteredItems) {
        final name = item['item_name'] as String;
        _selectedItems[name] = select;
        if (select) {
          _quantityControllers[name] ??= TextEditingController();
        }
      }
    });
  }

  double _calculateTotalTransferCost() {
    double total = 0.0;
    for (final entry in _selectedItems.entries) {
      if (entry.value) {
        final name = entry.key;
        final qty =
            double.tryParse(_quantityControllers[name]?.text.trim() ?? '') ??
                0.0;
        final price = _itemPrices[name] ?? 0.0;
        total += qty * price;
      }
    }
    return total;
  }

  Future<void> _confirmAndExecuteTransfer() async {
    final selectedNames =
        _selectedItems.entries.where((e) => e.value).map((e) => e.key).toList();

    if (selectedNames.isEmpty) {
      showAppSnackBar(context, 'يرجى اختيار صنف واحد على الأقل!',
          isError: true);
      return;
    }

    // Validate quantities
    final List<Map<String, dynamic>> transferQueue = [];
    for (final name in selectedNames) {
      final controller = _quantityControllers[name];
      final text = controller?.text.trim() ?? '';
      final qty = double.tryParse(text);
      final maxAvailable = _itemRemaining[name] ?? 0.0;

      if (qty == null || qty <= 0) {
        showAppSnackBar(
            context, 'يرجى إدخال كمية صحيحة أكبر من الصفر للصنف ($name)',
            isError: true);
        return;
      }

      if (qty > maxAvailable) {
        showAppSnackBar(
          context,
          'الكمية المدخلة للصنف ($name) هي ($qty) وتتجاوز الرصيد المتاح ($maxAvailable)!',
          isError: true,
        );
        return;
      }

      transferQueue.add({
        'item_name': name,
        'quantity': qty,
        'price': _itemPrices[name] ?? 0.0,
        'unit': _itemUnits[name] ?? '',
        'is_drink': _itemIsDrink[name] ?? 0,
      });
    }

    final totalValue = _calculateTotalTransferCost();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
              SizedBox(width: 8),
              Text('تأكيد النقل إلى النثريات'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'سيتم نقل كميات (${transferQueue.length}) أصناف إلى النثريات:'),
              const SizedBox(height: 8),
              ...transferQueue.map((item) => Text(
                    '• ${item['item_name']}: ${item['quantity']} ${item['unit']} (تكلفة: ${(item['quantity'] * item['price']).toStringAsFixed(2)} ج.م)',
                    style: const TextStyle(fontSize: 13),
                  )),
              const Divider(height: 16),
              Text(
                'إجمالي تكلفة النثريات: ${totalValue.toStringAsFixed(2)} ج.م',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.green),
              ),
              const SizedBox(height: 8),
              const Text(
                'ملاحظة: سيتم خصم هذه الكميات من رصيد المخزن المتبقي وتسجيلها كمستهلك وضمن النثريات.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange[800],
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد النقل'),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    setState(() => _saving = true);
    try {
      final currentDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

      await widget.db.transaction((txn) async {
        for (final item in transferQueue) {
          final String name = item['item_name'] as String;
          final double qty = item['quantity'] as double;
          final double price = item['price'] as double;
          final double transferCost = qty * price;
          final String unit = item['unit'] as String;
          final int isDrink = item['is_drink'] as int;

          // 1. خصم الكمية من الصنف الأصلي بالمخزن وزيادة المستهلك
          await txn.rawUpdate('''
            UPDATE expenses 
            SET remaining = remaining - ?, 
                consumption = consumption + ? 
            WHERE item_name = ? AND is_miscellaneous = 0
          ''', [qty, qty, name]);

          // 2. إنشاء أو تحديث بند النثريات في expenses بـ is_miscellaneous = 1
          final miscItemName = '$name (نثريات/تالف)';
          final existingMisc = await txn.rawQuery(
            'SELECT expense_id, quantity, consumption, total_price, price FROM expenses WHERE item_name = ? AND is_miscellaneous = 1',
            [miscItemName],
          );

          if (existingMisc.isNotEmpty) {
            final oldQty = Formatters.toDouble(existingMisc.first['quantity']);
            final oldConsumption =
                Formatters.toDouble(existingMisc.first['consumption']);
            final oldTotalPrice =
                Formatters.toDouble(existingMisc.first['total_price']);

            final double newQty = oldQty + qty;
            final double newConsumption = oldConsumption + qty;
            final double newTotalPrice = oldTotalPrice + transferCost;
            final double newPrice =
                newQty > 0 ? (newTotalPrice / newQty) : price;

            await txn.rawUpdate('''
              UPDATE expenses 
              SET quantity = ?, 
                  consumption = ?, 
                  remaining = 0.0,
                  price = ?,
                  total_price = ?,
                  date = ? 
              WHERE item_name = ? AND is_miscellaneous = 1
            ''', [
              newQty,
              newConsumption,
              newPrice,
              newTotalPrice,
              currentDate,
              miscItemName
            ]);
          } else {
            await txn.rawInsert('''
              INSERT INTO expenses (item_name, unit, quantity, price, total_price, consumption, remaining, is_miscellaneous, is_drink, date)
              VALUES (?, ?, ?, ?, ?, ?, 0.0, 1, ?, ?)
            ''', [
              miscItemName,
              unit,
              qty,
              price,
              transferCost,
              qty,
              isDrink,
              currentDate
            ]);
          }
        }
      });

      if (mounted) {
        showAppSnackBar(context, 'تم نقل الأصناف المحددة إلى النثريات بنجاح!');
        widget.navigateToDistributeExpenses();
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'حدث خطأ أثناء نقل النثريات: $e',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _handleBack() {
    if (_currentStep == 1) {
      setState(() => _currentStep = 0);
    } else {
      widget.navigateToDistributeExpenses();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: BackgroundScaffold(
        title: 'نقل أصناف إلى النثريات',
        onBack: _handleBack,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 20.0),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double containerWidth = constraints.maxWidth < 650
                          ? constraints.maxWidth * 0.95
                          : 600.0;
                      return Container(
                        width: containerWidth,
                        padding: const EdgeInsets.all(16.0),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(16.0),
                          boxShadow: const [
                            BoxShadow(
                                color: Colors.black26,
                                blurRadius: 10,
                                offset: Offset(0, 4)),
                          ],
                        ),
                        child:
                            _currentStep == 0 ? _buildStep0() : _buildStep1(),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildStep0() {
    final selectedCount = _selectedItems.values.where((v) => v).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'الخطوة 1: اختيار الأصناف من المخزن',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        const Text(
          'اختر الأصناف التي حدث بها تلف أو هالك لنقل كمية منها إلى النثريات',
          style: TextStyle(
              color: Colors.white70, fontSize: 13, fontFamily: 'Cairo'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),

        // Search Bar
        TextField(
          controller: _searchController,
          style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
          decoration: InputDecoration(
            hintText: 'بحث عن صنف...',
            hintStyle:
                const TextStyle(color: Colors.white54, fontFamily: 'Cairo'),
            prefixIcon: const Icon(Icons.search, color: Colors.orange),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.12),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Select All / Clear Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: TextButton.icon(
                onPressed: () => _selectAll(true),
                icon: const Icon(Icons.select_all,
                    size: 18, color: Colors.orangeAccent),
                label: const Text('تحديد الكل',
                    style: TextStyle(
                        color: Colors.orangeAccent, fontFamily: 'Cairo')),
              ),
            ),
            Text(
              'تم اختيار: $selectedCount',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo'),
            ),
            Flexible(
              child: TextButton.icon(
                onPressed: () => _selectAll(false),
                icon: const Icon(Icons.clear_all,
                    size: 18, color: Colors.redAccent),
                label: const Text('إلغاء التحديد',
                    style:
                        TextStyle(color: Colors.redAccent, fontFamily: 'Cairo')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Items List
        if (_filteredItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Text(
              'لا توجد أصناف متوفرة مطابقة للبحث بالمخزن',
              style: TextStyle(color: Colors.white70, fontFamily: 'Cairo'),
              textAlign: TextAlign.center,
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 380),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _filteredItems.length,
              itemBuilder: (context, index) {
                final item = _filteredItems[index];
                final String name = item['item_name'] as String;
                final String unit = (item['unit'] as String?)?.trim() ?? '';
                final double remaining = Formatters.toDouble(item['remaining']);
                final double price = Formatters.toDouble(item['price']);
                final bool isSelected = _selectedItems[name] ?? false;

                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 4.0),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.green.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          isSelected ? Colors.green.shade400 : Colors.white12,
                      width: isSelected ? 1.5 : 1.0,
                    ),
                  ),
                  child: CheckboxListTile(
                    value: isSelected,
                    activeColor: Colors.green[700],
                    checkColor: Colors.white,
                    fillColor: WidgetStateProperty.resolveWith<Color>((states) {
                      if (states.contains(WidgetState.selected)) {
                        return Colors.green[700]!;
                      }
                      return Colors.transparent;
                    }),
                    side: BorderSide(
                      color: isSelected ? Colors.green[700]! : Colors.white,
                      width: 2,
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    title: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    subtitle: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'السعر: ${price.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontFamily: 'Cairo'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'المتبقي: ${remaining.toStringAsFixed(remaining.truncateToDouble() == remaining ? 0 : 2)} $unit',
                              style: const TextStyle(
                                color: Color(0xFFFFD54F),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    onChanged: (bool? val) {
                      setState(() {
                        _selectedItems[name] = val ?? false;
                        if (_selectedItems[name] == true) {
                          _quantityControllers[name] ??=
                              TextEditingController();
                        }
                      });
                    },
                  ),
                );
              },
            ),
          ),

        const SizedBox(height: 20),

        // Navigation Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Flexible(
              child: createButton(
                text: 'رجوع',
                onPressed: widget.navigateToDistributeExpenses,
                bgColor: Colors.red[700]!,
                width: 120,
                height: 46,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: createButton(
                text: 'التالي',
                onPressed: () {
                  if (selectedCount == 0) {
                    showAppSnackBar(
                        context, 'يرجى اختيار صنف واحد على الأقل للمتابعة!',
                        isError: true);
                    return;
                  }
                  setState(() => _currentStep = 1);
                },
                bgColor: Colors.green[700]!,
                width: 120,
                height: 46,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep1() {
    final selectedNames =
        _selectedItems.entries.where((e) => e.value).map((e) => e.key).toList();

    final totalTransferCost = _calculateTotalTransferCost();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'الخطوة 2: تحديد الكميات المنقولة للنثريات',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        const Text(
          'أدخل الكمية التي ترغب في نقلها لكل صنف (سيتم خصمها من المخزن وإضافتها للنثريات)',
          style: TextStyle(
              color: Colors.white70, fontSize: 13, fontFamily: 'Cairo'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),

        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: selectedNames.length,
            itemBuilder: (context, index) {
              final name = selectedNames[index];
              final unit = _itemUnits[name] ?? '';
              final remaining = _itemRemaining[name] ?? 0.0;
              final price = _itemPrices[name] ?? 0.0;
              final controller =
                  _quantityControllers[name] ??= TextEditingController();

              final currentQty = double.tryParse(controller.text.trim()) ?? 0.0;
              final currentCost = currentQty * price;

              return Container(
                margin: const EdgeInsets.symmetric(vertical: 6.0),
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade300, width: 1.2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'المتبقي: ${remaining.toStringAsFixed(remaining.truncateToDouble() == remaining ? 0 : 2)} $unit',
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
                    const SizedBox(height: 6),
                    Text(
                      'سعر الوحدة: ${price.toStringAsFixed(2)} ج.م',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontFamily: 'Cairo'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controller,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo'),
                            decoration: InputDecoration(
                              labelText: 'الكمية المنقولة ($unit)',
                              labelStyle: const TextStyle(
                                  color: Colors.orangeAccent,
                                  fontSize: 13,
                                  fontFamily: 'Cairo'),
                              hintText: '0.0',
                              hintStyle: const TextStyle(color: Colors.white30),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.15),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (val) {
                              setState(() {});
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade400),
                            ),
                            child: Text(
                              'التكلفة: ${currentCost.toStringAsFixed(2)} ج.م',
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 12),

        // Notes Field
        TextField(
          controller: _notesController,
          style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
          decoration: InputDecoration(
            labelText: 'ملاحظات / سبب النقل (اختياري)',
            labelStyle: const TextStyle(
                color: Colors.white70, fontSize: 13, fontFamily: 'Cairo'),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),

        const SizedBox(height: 16),

        // Summary Card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.orangeAccent),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'إجمالي تكلفة النثريات:',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      fontFamily: 'Cairo'),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${totalTransferCost.toStringAsFixed(2)} ج.م',
                style: const TextStyle(
                  color: Color(0xFFFFD54F),
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Action Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Flexible(
              child: createButton(
                text: 'السابق',
                onPressed: () => setState(() => _currentStep = 0),
                bgColor: Colors.grey[700]!,
                width: 120,
                height: 46,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: createButton(
                text: _saving ? 'جاري النقل...' : 'تأكيد النقل',
                onPressed: () {
                  if (!_saving) {
                    _confirmAndExecuteTransfer();
                  }
                },
                bgColor: _saving ? Colors.grey : Colors.orange[800]!,
                width: 140,
                height: 46,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
