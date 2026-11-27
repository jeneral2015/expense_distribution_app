import 'package:flutter/material.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../services/subscriber_deletion_service.dart';
import '../../utils/database.dart';


class ClearData {
  final BuildContext context;
  final DatabaseManager db;
  final Map<String, bool> checkboxValues = {
    'members': false,
    'expenses': false,
    'meals': false,
    'drinks': false,
    'misc': false,
    'select_all': false,
  };

  ClearData(this.context, this.db);

  void showConfirmation() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("مسح البيانات"),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildCheckboxRow(
                      'select_all',
                      'الكل',
                      setState,
                    ),
                    _buildCheckboxRow(
                      'members',
                      'سجل المشتركين',
                      setState,
                    ),
                    _buildCheckboxRow(
                      'expenses',
                      'سجل المشتروات',
                      setState,
                    ),
                    _buildCheckboxRow(
                      'meals',
                      'سجل الوجبات',
                      setState,
                    ),
                    _buildCheckboxRow(
                      'drinks',
                      'سجل المشروبات',
                      setState,
                    ),
                    _buildCheckboxRow(
                      'misc',
                      'سجل المصروفات الأخرى',
                      setState,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: const Text("لا"),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                TextButton(
                  child: const Text("نعم"),
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await _confirmClear();
                  },
                ),
              ],
              actionsAlignment: MainAxisAlignment.end,
            );
          },
        );
      },
    );
  }

  Widget _buildCheckboxRow(String key, String label, StateSetter setState) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Checkbox(
          value: checkboxValues[key],
          onChanged: (bool? value) {
            setState(() {
              if (key == 'select_all') {
                // عند تغيير خيار "الكل"
                final checked = value ?? false;
                for (var k in checkboxValues.keys) {
                  checkboxValues[k] = checked;
                }
              } else {
                // عند تغيير أي خيار آخر
                checkboxValues[key] = value!;
                
                // تحديث حالة خيار "الكل"
                checkboxValues['select_all'] = (checkboxValues['members'] ?? false) &&
                    (checkboxValues['expenses'] ?? false) &&
                    (checkboxValues['meals'] ?? false) &&
                    (checkboxValues['drinks'] ?? false) &&
                    (checkboxValues['misc'] ?? false);
              }
            });
          },
        ),
        Text(label),
      ],
    );
  }

  Future<void> _confirmClear() async {
    try {
      final clearMembers = checkboxValues['members'] == true;
      final clearExpenses = checkboxValues['expenses'] == true;
      final clearMeals = checkboxValues['meals'] == true;
      final clearDrinks = checkboxValues['drinks'] == true;
      final clearMisc = checkboxValues['misc'] == true;

      if (!clearMembers &&
          !clearExpenses &&
          !clearMeals &&
          !clearDrinks &&
          !clearMisc) {
        showSnackbar("لم يتم اختيار أي جداول!");
        return;
      }

      final bool isFullClear = clearMembers &&
          clearExpenses &&
          clearMeals &&
          clearDrinks &&
          clearMisc;

      await db.ensureSchemaVersion5();
      SubscriberBatchDeletionResult? memberResult;

      await db.transaction((txn) async {
        // حذف الجداول التابعة بالترتيب الصحيح من الابن للأب لتفادي أخطاء المفاتيح الأجنبية
        if (clearMisc) {
          await txn.rawDelete("DELETE FROM miscellaneous_expenses");
          await txn.rawDelete("DELETE FROM miscellaneous_contributions");
        }
        if (clearMeals) {
          await txn.rawDelete("DELETE FROM miscellaneous_expenses");
          await txn.rawDelete("DELETE FROM meal_records");
          await txn.rawDelete("DELETE FROM meal_items");
          await txn.rawDelete("DELETE FROM meals");
        }
        if (clearDrinks) {
          await txn.rawDelete("DELETE FROM drink_records");
        }
        if (clearExpenses) {
          await txn.rawDelete("DELETE FROM purchase_invoice_items");
          await txn.rawDelete("DELETE FROM purchase_invoices");
          await txn.rawDelete("DELETE FROM expenses");
        }

        if (clearMembers) {
          if (isFullClear) {
            await txn.rawDelete("DELETE FROM member_payments");
            await txn.rawDelete("DELETE FROM members");
          } else {
            final deletionService = SubscriberDeletionService(db);
            memberResult =
                await deletionService.deleteAllEligibleMembersInTxn(txn);
          }
        }
      });

      if (memberResult != null && memberResult!.hasBlocked) {
        if (context.mounted) {
          await _showBlockedMembersDialog(memberResult!);
        }
      } else {
        showSnackbar("تم المسح بنجاح!");
      }
    } catch (e) {
      debugPrint("Error clearing data: $e");
      showSnackbar("خطأ: $e", isError: true);
    }
  }

  Future<void> _showBlockedMembersDialog(
      SubscriberBatchDeletionResult result) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'نتيجة مسح المشتركين',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (result.hasDeleted) ...[
                    Text(
                      'تم مسح ${result.deletedMembers.length} مشترك غير نشط (خصم ${Formatters.toAppString(result.totalDeductedContribution)} ج.م من إجمالي المساهمات).',
                      style: TextStyle(
                        color: Colors.green[800],
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const Text(
                    'تعذّر مسح المشتركين التاليين لوجود حركات نشطة أو مبالغ مرحّلة:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ...result.blockedMembers.map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• ${b.displayName}: ${b.reasons.join('، ')}',
                        style: TextStyle(fontSize: 12, color: Colors.red[900]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('حسناً'),
            ),
          ],
        ),
      ),
    );
  }

  void showSnackbar(String message, {bool isError = false}) {
    showAppSnackBar(context, message, isError: isError);
  }
}