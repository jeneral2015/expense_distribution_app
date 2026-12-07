import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../utils/button_utils.dart';
import '../utils/database.dart';
import '../utils/background_scaffold.dart';
import '../core/constants/app_ranks.dart';
import '../core/utils/date_validation_utils.dart';
import '../core/utils/snackbar_utils.dart';
import '../core/widgets/future_date_field.dart';
import '../core/widgets/gold_field.dart';

class DrinkPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToDistribute_expenses;
  final String backgroundImagePath;

  const DrinkPage({
    Key? key,
    required this.db,
    required this.navigateToDistribute_expenses,
    required this.backgroundImagePath,
  }) : super(key: key);

  @override
  _DrinkPageState createState() => _DrinkPageState();
}

class _DrinkPageState extends State<DrinkPage> {
  late TextEditingController _dateController;
  late String? _drinkName;
  late TextEditingController _quantityController;
  late String? _memberId;
  late Future<List<Map<String, dynamic>>> _drinksFuture;
  late Future<List<Map<String, dynamic>>> _membersFuture;

  @override
  void initState() {
    super.initState();
    _dateController = TextEditingController(
      text: formatAppDate(DateTime.now()),
    );
    _drinkName = null;
    _quantityController = TextEditingController();
    _memberId = null;
    _drinksFuture = _fetchDrinks();
    _membersFuture = _fetchMembers();
  }

  Future<List<Map<String, dynamic>>> _fetchDrinks() =>
      widget.db.fetchAll('SELECT item_name FROM expenses WHERE is_drink = 1');

  Future<List<Map<String, dynamic>>> _fetchMembers() => widget.db.fetchAll(
      'SELECT member_id, rank, name FROM members ORDER BY ${AppRanks.sqlRankOrder('rank')}');

  @override
  void dispose() {
    _dateController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _navigateTo(String page) {
    if (page == 'distribute_expenses') {
      widget.navigateToDistribute_expenses();
    } else {
      context.go('/$page');
    }
  }

  void _resetFields() {
    _drinkName = null;
    _quantityController.clear();
    _memberId = null;
    if (isFutureDateText(_dateController.text)) {
      _dateController.text = formatAppDate(DateTime.now());
    }
    _drinksFuture = _fetchDrinks();
    setState(() {});
  }

  void _saveDrinkDistribution() async {
    final drinkName = _drinkName;
    final quantityText = _quantityController.text.trim();
    final memberInfo = _memberId;
    final date = _dateController.text;

    if (drinkName != null &&
        quantityText.isNotEmpty &&
        memberInfo != null &&
        date.isNotEmpty) {
      try {
        final quantity = int.tryParse(quantityText);
        if (quantity == null || quantity <= 0) {
          showAppSnackBar(
            context,
            'العدد يجب أن يكون عددًا صحيحًا أكبر من صفر!',
            isError: true,
          );
          return;
        }

        final selectedDate = tryParseAppDate(date);
        if (selectedDate != null && isFutureCalendarDate(selectedDate)) {
          final confirmed = await confirmFutureDateDialog(
            context,
            selectedDate,
            isProceeding: true,
          );
          if (!mounted || !confirmed) return;
        }

        debugPrint(
            'Starting save transaction for drink: $drinkName, quantity: $quantity, member: $memberInfo');

        String? warningMessage;

        await widget.db.transaction((txn) async {
          // جلب بيانات المشروب
          final priceDataList = await txn.rawQuery(
            'SELECT price, quantity FROM expenses WHERE item_name = ? AND is_drink = 1',
            [drinkName],
          );
          if (priceDataList.isEmpty) {
            throw Exception('المشروب غير موجود.');
          }
          final priceData = priceDataList.first;
          final unitPrice = widget.db.asDouble(priceData['price']);
          final originalQuantity = widget.db.asInt(priceData['quantity']);

          // جلب بيانات السكر
          final sugarDataList = await txn.rawQuery(
            'SELECT price, quantity FROM expenses WHERE item_name = ?',
            ['سكر'],
          );

          double sugarCostPerCup = 0.0;
          double finalUnitPrice = unitPrice;
          bool sugarAvailable = false;

          if (sugarDataList.isNotEmpty) {
            final sugarData = sugarDataList.first;
            final sugarPricePerKg = widget.db.asDouble(sugarData['price']);
            final sugarOriginalQuantity =
                widget.db.asDouble(sugarData['quantity']);

            if (sugarPricePerKg > 0 && sugarOriginalQuantity > 0) {
              // حساب تكلفة السكر لكل كوب (20 جرام = 0.02 كجم)
              sugarCostPerCup = (sugarPricePerKg * 0.02);
              finalUnitPrice = unitPrice + sugarCostPerCup;
              sugarAvailable = true;

              // التحقق من الكمية المتاحة للسكر
              final sugarConsumedDataList = await txn.rawQuery(
                'SELECT COALESCE(SUM(quantity * 0.02), 0) as total_kg FROM drink_records',
              );
              final sugarConsumedKg = sugarConsumedDataList.isNotEmpty
                  ? widget.db.asDouble(sugarConsumedDataList.first['total_kg'])
                  : 0.0;

              final newSugarConsumptionKg = quantity * 0.02;
              final totalSugarConsumedAfter =
                  sugarConsumedKg + newSugarConsumptionKg;

              if (totalSugarConsumedAfter > sugarOriginalQuantity) {
                warningMessage =
                    'كمية السكر غير كافية، تم الحفظ بدون إضافة سكر';
                sugarCostPerCup = 0.0;
                finalUnitPrice = unitPrice;
                sugarAvailable = false;
              }
            } else {
              warningMessage =
                  'سعر أو كمية السكر غير صحيحة، تم الحفظ بدون إضافة سكر';
              sugarCostPerCup = 0.0;
              finalUnitPrice = unitPrice;
              sugarAvailable = false;
            }
          } else {
            warningMessage =
                'تم الحفظ بدون إضافة سكر لعدم توفر صنف السكر في المخزون';
            sugarCostPerCup = 0.0;
            finalUnitPrice = unitPrice;
            sugarAvailable = false;
          }

          // التحقق من الكمية المتاحة للمشروب
          final totalConsumedDataList = await txn.rawQuery(
            'SELECT COALESCE(SUM(quantity), 0) as total FROM drink_records WHERE drink_name = ?',
            [drinkName],
          );
          final totalConsumed = totalConsumedDataList.isNotEmpty
              ? widget.db.asInt(totalConsumedDataList.first['total'])
              : 0;

          final newConsumption = quantity;
          final totalConsumedAfter = totalConsumed + newConsumption;

          if (totalConsumedAfter <= originalQuantity) {
            final totalCost = newConsumption * finalUnitPrice;

            // تحديث مستحقات العضو
            await txn.rawUpdate(
              'UPDATE members SET total_due = total_due + ? WHERE member_id = ?',
              [totalCost, int.parse(memberInfo)],
            );

            // تحديث استهلاك المشروب
            await txn.rawUpdate(
              'UPDATE expenses SET consumption = ?, remaining = ? WHERE item_name = ?',
              [
                totalConsumedAfter,
                originalQuantity - totalConsumedAfter,
                drinkName
              ],
            );

            // تحديث استهلاك السكر فقط إذا كان متوفراً وبكمية كافية
            if (sugarAvailable && sugarCostPerCup > 0) {
              final newSugarConsumptionKg = quantity * 0.02;
              await txn.rawUpdate(
                'UPDATE expenses SET consumption = consumption + ?, remaining = remaining - ? WHERE item_name = ?',
                [newSugarConsumptionKg, newSugarConsumptionKg, 'سكر'],
              );
            }

            // تسجيل عملية توزيع المشروب
            await txn.rawInsert(
              'INSERT INTO drink_records (date, drink_name, member_id, quantity, total_cost) VALUES (?, ?, ?, ?, ?)',
              [
                date,
                drinkName,
                int.parse(memberInfo),
                newConsumption,
                totalCost
              ],
            );
          } else {
            throw Exception('الكمية المطلوبة تتجاوز الكمية المتاحة للمشروب.');
          }
        });

        debugPrint('Save successful for drink: $drinkName');

        // عرض رسالة النجاح مع التحذير إذا كان موجود
        if (warningMessage != null) {
          showAppSnackBar(
            context,
            'تم توزيع المشروبات بنجاح!\n$warningMessage',
          );
        } else {
          showAppSnackBar(context, 'تم توزيع المشروبات بنجاح!');
        }

        _resetFields();
      } catch (e) {
        debugPrint('خطأ أثناء الحفظ: $e');
        showAppSnackBar(
          context,
          'حدث خطأ أثناء توزيع المشروبات: $e',
          isError: true,
        );
      }
    } else {
      showAppSnackBar(
        context,
        'يرجى ملء جميع الحقول بشكل صحيح.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        widget.navigateToDistribute_expenses();
      },
      child: BackgroundScaffold(
        title: 'توزيع المشروبات',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: () => widget.navigateToDistribute_expenses(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double formWidth = constraints.maxWidth < 600
                ? constraints.maxWidth * 0.88
                : 450.0;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: SizedBox(
                  width: formWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      FutureDateField(controller: _dateController),
                      const SizedBox(height: 20),
                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: _drinksFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const CircularProgressIndicator();
                          } else if (snapshot.hasError) {
                            return const Text(
                              'حدث خطأ أثناء تحميل الأصناف',
                              style: TextStyle(
                                color: Colors.black,
                              ),
                            );
                          } else if (!snapshot.hasData ||
                              snapshot.data!.isEmpty) {
                            return const Text(
                              'لا توجد مشروبات متاحة',
                              style: TextStyle(
                                color: Colors.black,
                              ),
                            );
                          }
                          return GoldFieldShell(
                            isDark:
                                Theme.of(context).brightness == Brightness.dark,
                            child: DropdownButtonFormField<String>(
                              value: _drinkName,
                              onTap: () => FocusScope.of(context).unfocus(),
                              decoration: goldFieldDecoration(
                                isDark: Theme.of(context).brightness ==
                                    Brightness.dark,
                                hasValue: _drinkName != null,
                                labelText: 'اختر المشروب',
                                labelColor: Colors.white,
                                fillColor: Colors.black.withOpacity(0.7),
                              ),
                              hint: const Text(
                                'اختر المشروب',
                                style: TextStyle(
                                  color: Colors.white,
                                ),
                                textDirection: TextDirection.rtl,
                                textAlign: TextAlign.right,
                              ),
                              items: snapshot.data!
                                  .map((row) => DropdownMenuItem<String>(
                                        value: row['item_name'],
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          row['item_name'],
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                          textDirection: TextDirection.rtl,
                                          textAlign: TextAlign.right,
                                        ),
                                      ))
                                  .toList(),
                              selectedItemBuilder: (BuildContext context) {
                                return snapshot.data!.map((row) {
                                  return Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      row['item_name'],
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
                                  _drinkName = newValue;
                                });
                              },
                              style: const TextStyle(
                                color: Colors.white,
                              ),
                              dropdownColor: Colors.black.withOpacity(0.7),
                              isExpanded: true,
                              alignment: Alignment.centerRight,
                              itemHeight: 50,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      GoldFieldShell(
                        isDark: Theme.of(context).brightness == Brightness.dark,
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _quantityController,
                          builder: (context, value, _) => TextField(
                            controller: _quantityController,
                            decoration: goldFieldDecoration(
                              isDark: Theme.of(context).brightness ==
                                  Brightness.dark,
                              hasValue: value.text.trim().isNotEmpty,
                              labelText: 'العدد',
                              alignLabelWithHint: true,
                              labelColor: Colors.white,
                              fillColor: Colors.black.withOpacity(0.7),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                            ),
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.right,
                            textAlignVertical: TextAlignVertical.center,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: _membersFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const CircularProgressIndicator();
                          } else if (snapshot.hasError) {
                            return const Text(
                              'حدث خطأ أثناء تحميل الأعضاء',
                              style: TextStyle(
                                color: Colors.black,
                              ),
                            );
                          } else if (!snapshot.hasData ||
                              snapshot.data!.isEmpty) {
                            return const Text(
                              'لا يوجد أعضاء متاحين',
                              style: TextStyle(
                                color: Colors.black,
                              ),
                            );
                          }
                          return GoldFieldShell(
                            isDark:
                                Theme.of(context).brightness == Brightness.dark,
                            child: DropdownButtonFormField<String>(
                              value: _memberId,
                              onTap: () => FocusScope.of(context).unfocus(),
                              decoration: goldFieldDecoration(
                                isDark: Theme.of(context).brightness ==
                                    Brightness.dark,
                                hasValue: _memberId != null,
                                labelText: 'اختر الشخص',
                                labelColor: Colors.white,
                                fillColor: Colors.black.withOpacity(0.7),
                              ),
                              hint: const Text(
                                'اختر الشخص',
                                style: TextStyle(
                                  color: Colors.white,
                                ),
                                textDirection: TextDirection.rtl,
                                textAlign: TextAlign.right,
                              ),
                              items:
                                  snapshot.data!.asMap().entries.map((entry) {
                                final index = entry.key;
                                final row = entry.value;
                                return DropdownMenuItem<String>(
                                  value: row['member_id'].toString(),
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${index + 1} - ${row['rank'] ?? ''} ${row['name'] ?? ''}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                    ),
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.right,
                                  ),
                                );
                              }).toList(),
                              selectedItemBuilder: (BuildContext context) {
                                return snapshot.data!
                                    .asMap()
                                    .entries
                                    .map((entry) {
                                  final index = entry.key;
                                  final row = entry.value;
                                  return Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '${index + 1} - ${row['rank'] ?? ''} ${row['name'] ?? ''}',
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
                                  _memberId = newValue;
                                });
                              },
                              style: const TextStyle(
                                color: Colors.white,
                              ),
                              dropdownColor: Colors.black.withOpacity(0.7),
                              isExpanded: true,
                              alignment: Alignment.centerRight,
                              itemHeight: 50,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      createButton(
                        text: 'حفظ',
                        onPressed: _saveDrinkDistribution,
                        bgColor: Colors.green[700]!,
                      ),
                      const SizedBox(height: 20),
                      createButton(
                        text: 'رجوع',
                        onPressed: () => _navigateTo('distribute_expenses'),
                        bgColor: Colors.red[700]!,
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
