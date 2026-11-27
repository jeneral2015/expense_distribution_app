import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../data/payment_database_service.dart';
import '../../models/member_payment_record.dart';

class PaymentActionDialogs {
  /// نافذة السداد الكلي للمرحل - ترجع المبلغ المسدد أو null
  static Future<double?> showFullPaymentDialog({
    required BuildContext context,
    required MemberPaymentRecord member,
    required PaymentDatabaseService service,
  }) async {
    final amount = member.carriedOver;
    if (amount <= 0) {
      showAppSnackBar(context, 'المشترك ليس عليه أي مبلغ مرحل للسداد!',
          isError: true);
      return null;
    }

    final notesController = TextEditingController(text: 'سداد كلي للمرحل');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.green),
              const SizedBox(width: 8),
              Text('سداد كلي: ${member.rank} / ${member.name}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  children: [
                    const Text('المبلغ المطلوب سداده بالكامل:',
                        style: TextStyle(fontSize: 13, color: Colors.black54)),
                    const SizedBox(height: 4),
                    Text('${amount.toAppString()} ج.م',
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.green)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.green[700]),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد السداد وتصفير المرحل'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final success = await service.processFullPayment(
        memberId: member.memberId,
        amount: amount,
        notes: notesController.text.trim(),
      );
      if (context.mounted) {
        if (success) {
          showAppSnackBar(context, 'تم تسجيل السداد الكلي وتصفير المرحل بنجاح');
          return amount;
        } else {
          showAppSnackBar(context, 'حدث خطأ أثناء تسجيل السداد', isError: true);
        }
      }
    }
    return null;
  }

  /// نافذة السداد الجزئي - ترجع المبلغ المسدد أو null
  static Future<double?> showPartialPaymentDialog({
    required BuildContext context,
    required MemberPaymentRecord member,
    required PaymentDatabaseService service,
  }) async {
    if (member.carriedOver <= 0) {
      showAppSnackBar(context, 'المشترك ليس عليه أي مبلغ مرحل للسداد!', isError: true);
      return null;
    }

    final amountController = TextEditingController();
    final notesController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.payments_rounded, color: Colors.blue),
              const SizedBox(width: 8),
              Text('سداد جزئي: ${member.rank} / ${member.name}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'المرحل الحالي المسجل: ${member.carriedOver.toAppString()} ج.م',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange)),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'المبلغ المدفوع (ج.م) *',
                  hintText: 'مثال: 150',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.blue[700]),
              onPressed: () {
                final text = amountController.text.trim();
                final val = double.tryParse(text);
                if (val == null || val <= 0) {
                  showAppSnackBar(context, 'يرجى إدخال مبلغ صحيح أكبر من صفر',
                      isError: true);
                  return;
                }
                if (val > member.carriedOver) {
                  showAppSnackBar(
                    context,
                    'المبلغ المطلوب سداده لا يمكن أن يتجاوز إجمالي المبلغ المرحل (${member.carriedOver.toAppString()} ج.م)',
                    isError: true,
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('تسجيل الدفعة'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final amount = double.parse(amountController.text.trim());
      final success = await service.processPartialPayment(
        memberId: member.memberId,
        amount: amount,
        notes: notesController.text.trim(),
      );
      if (context.mounted) {
        if (success) {
          showAppSnackBar(context, 'تم تسجيل الدفعة وخصمها من المرحل بنجاح');
          return amount;
        } else {
          showAppSnackBar(context, 'حدث خطأ أثناء تسجيل الدفعة', isError: true);
        }
      }
    }
    return null;
  }

  /// نافذة تعديل / إضافة مبلغ مرحل يدوياً (لتسوية الواقع) - ترجع القيمة الجديدة أو null
  static Future<double?> showEditCarriedOverDialog({
    required BuildContext context,
    required MemberPaymentRecord member,
    required PaymentDatabaseService service,
  }) async {
    final carriedController =
        TextEditingController(text: member.carriedOver.toAppString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Text('تعديل المرحل: ${member.rank} / ${member.name}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'يمكنك إدخال أي مبلغ مرحل أو مديونية سابقة لتسوية رصيد المشترك مع الواقع تماماً.',
                style: TextStyle(fontSize: 12, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: carriedController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'المبلغ المرحل (ج.م)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.history_toggle_off),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.deepPurple[700]),
              onPressed: () {
                final text = carriedController.text.trim();
                final val = double.tryParse(text);
                if (val == null || val < 0) {
                  showAppSnackBar(context, 'يرجى إدخال رقم صحيح (0 أو أكبر)',
                      isError: true);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('حفظ التعديل'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final newAmount = double.parse(carriedController.text.trim());
      final success = await service.updateCarriedOverManual(
        memberId: member.memberId,
        newCarriedOver: newAmount,
      );
      if (context.mounted) {
        if (success) {
          showAppSnackBar(context, 'تم تحديث المبلغ المرحل للمشترك بنجاح');
          return newAmount;
        } else {
          showAppSnackBar(context, 'حدث خطأ أثناء تحديث المرحل', isError: true);
        }
      }
    }
    return null;
  }

  /// نافذة ضبط رصيد النقدية الافتتاحي للشهر - ترجع الرصيد الجديد أو null
  static Future<double?> showOpeningCashDialog({
    required BuildContext context,
    required double currentOpeningCash,
    required PaymentDatabaseService service,
  }) async {
    final cashController =
        TextEditingController(text: currentOpeningCash.toAppString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.account_balance_wallet_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('رصيد النقدية الافتتاحي (أول الشهر)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'هذا المبلغ يمثل النقدية المرحلة الفعلية الموجودة في الصندوق عند بداية هذا الشهر لتسوية الصندوق 100%.',
                style: TextStyle(fontSize: 12, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cashController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'النقدية المرحلة من الشهر السابق (ج.م)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.monetization_on),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.teal[700]),
              onPressed: () {
                final text = cashController.text.trim();
                final val = double.tryParse(text);
                if (val == null) {
                  showAppSnackBar(context, 'يرجى إدخال قيمة رقمية صحيحة',
                      isError: true);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('حفظ الرصيد'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final newCash = double.parse(cashController.text.trim());
      final success = await service.setOpeningCashBalance(newCash);
      if (context.mounted) {
        if (success) {
          showAppSnackBar(context, 'تم تحديث رصيد النقدية الافتتاحي بنجاح');
          return newCash;
        } else {
          showAppSnackBar(context, 'حدث خطأ أثناء حفظ رصيد النقدية',
              isError: true);
        }
      }
    }
    return null;
  }

  /// نافذة عرض سجل السدادات لمشترك مع إمكانية التراجع - ترجع إجمالي المبلغ المسترجع أو null
  static Future<double?> showPaymentHistoryDialog({
    required BuildContext context,
    required MemberPaymentRecord member,
    required PaymentDatabaseService service,
  }) async {
    final history = List<Map<String, dynamic>>.from(
        await service.fetchMemberPaymentsHistory(member.memberId));
    if (!context.mounted) return null;

    double totalReverted = 0.0;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('سجل مدفوعات: ${member.rank} / ${member.name}',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: 450,
              child: history.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text(
                          'لا توجد أي حركات سداد مسجلة لهذا المشترك حتى الآن.',
                          textAlign: TextAlign.center),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: history.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, index) {
                        final item = history[index];
                        final paymentId = item['payment_id'] as int;
                        final amount = Formatters.toDouble(item['amount']);
                        final date =
                            item['payment_date']?.toString().substring(0, 16) ??
                                '';
                        final notes = item['notes']?.toString() ?? '';
                        final type = item['payment_type'] == 'full'
                            ? 'سداد كلي'
                            : 'سداد جزئي';

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${amount.toAppString()} ج.م ($type)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                              '$date ${notes.isNotEmpty ? '• $notes' : ''}',
                              style: const TextStyle(fontSize: 12)),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            tooltip: 'تراجع عن هذه الدفعة وإعادتها للمرحل',
                            onPressed: () async {
                              final ok = await service.revertPayment(paymentId);
                              if (ok) {
                                totalReverted += amount;
                                setModalState(() {
                                  history.removeAt(index);
                                });
                                if (context.mounted) {
                                  showAppSnackBar(
                                      context, 'تم التراجع عن الدفعة بنجاح');
                                }
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );

    return totalReverted > 0 ? totalReverted : null;
  }
}
