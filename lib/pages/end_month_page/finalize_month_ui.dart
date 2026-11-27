import 'package:flutter/material.dart';
import '../../core/widgets/app_modern_table.dart';

class FinalizeMonthUI {
  static Widget buildReportView(
      Map<String, dynamic> reportData, TextStyle titleStyle) {
    final period = reportData['periodData'];
    final summary = reportData['summaryData'] as List<dynamic>? ?? [];
    final totalMeals = reportData['totalMeals'] ?? 0.0;
    final totalDrinks = reportData['totalDrinks'] ?? 0.0;
    final totalMisc = reportData['totalMisc'] ?? 0.0;
    final totalConsumption = reportData['totalConsumption'] ?? 0.0;
    final totalCarriedOver = reportData['totalCarriedOver'] ?? 0.0;
    final totalContributions = reportData['totalContributions'] ?? 0.0;
    final totalRemainingItems = reportData['totalRemainingItems'] ?? 0.0;
    final openingCash = reportData['openingCash'] ?? 0.0;
    final collectedPayments = reportData['collectedPayments'] ?? 0.0;
    final totalRemainingCash = reportData['totalRemainingCash'] ?? 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.center, // ⬅️ المحاذاة العامة للوسطين
        children: [
          // --- الفترة ---
          if (period != null)
            Text(
              "الفترة: ${period['start_date']} إلى ${period['end_date']}\nتاريخ التقفيل: ${period['closure_date']}",
              style: titleStyle.copyWith(color: Colors.black),
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 24),

          // --- عنوان ملخص الأعضاء ---
          const Text(
            "ملخص الأعضاء:",
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),

          // --- الجدول ---
          AppModernTable(
            columns: [
              AppTableColumn.text(
                  text: 'الاسم', width: 170, alignment: Alignment.centerRight),
              AppTableColumn.text(text: 'الوجبات', width: 95),
              AppTableColumn.text(text: 'المشروبات', width: 95),
              AppTableColumn.text(text: 'النثريات', width: 95),
              AppTableColumn.text(text: 'الاستهلاك', width: 105),
              AppTableColumn.text(text: 'المرحل', width: 105),
              AppTableColumn.text(text: 'إجمالي الاستهلاك', width: 115),
              AppTableColumn.text(text: 'المساهمات', width: 105),
              AppTableColumn.text(text: 'المتبقي', width: 110),
            ],
            rows: summary.map((row) {
              final remaining = (row['remaining_cash'] as num).toDouble();
              final carried = ((row['carried_over'] ?? 0) as num).toDouble();
              final totWithCarried = ((row['total_consumption_with_carried'] ??
                      (row['total_consumption'] + carried)) as num)
                  .toDouble();

              return AppTableRow(
                cells: [
                  Text(
                    row['name'] ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    row['total_meals'].toStringAsFixed(2),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  ),
                  Text(
                    row['total_drinks'].toStringAsFixed(2),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  ),
                  Text(
                    row['total_miscellaneous'].toStringAsFixed(2),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  ),
                  Text(
                    row['total_consumption'].toStringAsFixed(2),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: carried > 0 ? Colors.orange.shade50 : null,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      carried.toStringAsFixed(2),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: carried > 0 ? Colors.deepOrange.shade900 : null,
                      ),
                    ),
                  ),
                  Text(
                    totWithCarried.toStringAsFixed(2),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    row['total_contribution'].toStringAsFixed(2),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: remaining < 0
                          ? Colors.red.shade50
                          : Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      row['remaining_cash'].toStringAsFixed(2),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: remaining < 0
                            ? Colors.red[800]
                            : Colors.green[800],
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),

          const SizedBox(height: 32),

          // --- إجماليات الشهر ---
          const Text(
            "إجماليات الشهر:",
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),

          // --- كارت الإجماليات ---
          Card(
            elevation: 4,
            child: SizedBox(
              width: 400, // عرض ثابت للكارت
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildTotalRow("إجمالي الوجبات", totalMeals),
                    _buildTotalRow("إجمالي المشروبات", totalDrinks),
                    _buildTotalRow("إجمالي النثريات", totalMisc),
                    _buildTotalRow("إجمالي الاستهلاك", totalConsumption),
                    _buildTotalRow(
                        "إجمالي المرحل غير المسدد", totalCarriedOver),
                    _buildTotalRow("إجمالي المساهمات", totalContributions),
                    _buildTotalRow(
                        "إجمالي المتبقيات بالمخزون", totalRemainingItems),
                    _buildTotalRow("النقدية المرحلة من السابق", openingCash),
                    _buildTotalRow(
                        "النقدية المحصلة هذا الشهر", collectedPayments),
                    _buildTotalRow("صافي النقدية المتبقية", totalRemainingCash),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- دالة لصف الإجماليات ---
  static Widget _buildTotalRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.black),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 20),
          Container(
            width: 100,
            alignment: Alignment.center,
            child: Text(
              value.toStringAsFixed(2),
              style: TextStyle(
                color: value >= 0 ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
