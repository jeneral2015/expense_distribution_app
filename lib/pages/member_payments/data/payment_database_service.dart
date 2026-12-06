import 'package:sqflite/sqflite.dart';
import '../../../utils/database.dart';
import '../../../utils/logger.dart';
import '../../../core/constants/app_ranks.dart';
import '../../../core/utils/formatters.dart';
import '../models/member_payment_record.dart';
import '../models/mess_financial_balance.dart';

/// خدمة التعامل مع قاعدة البيانات الخاصة بسداد المشتركين وحسابات التوازن المالي
class PaymentDatabaseService {
  final DatabaseManager dbManager;

  PaymentDatabaseService(this.dbManager);

  Database? get _db => dbManager.database;

  Future<void> _ensureDb() async {
    if (_db == null || !_db!.isOpen) {
      await dbManager.initializeDatabase();
    }
  }

  /// جلب سجلات استهلاك وسداد ومرحل المشتركين بالكامل
  Future<List<MemberPaymentRecord>> fetchMemberPaymentRecords() async {
    await _ensureDb();
    try {
      final query = '''
        WITH MealTotals AS (
          SELECT member_id, COALESCE(SUM(final_cost), 0) AS meal_cost
          FROM meal_records
          GROUP BY member_id
        ),
        DrinkTotals AS (
          SELECT member_id, COALESCE(SUM(total_cost), 0) AS drink_cost
          FROM drink_records
          GROUP BY member_id
        ),
        MiscTotals AS (
          SELECT member_id, COALESCE(SUM(misc_amount), 0) AS misc_cost
          FROM miscellaneous_contributions
          GROUP BY member_id
        ),
        PaymentTotals AS (
          SELECT member_id, COALESCE(SUM(amount), 0) AS paid_total
          FROM member_payments
          GROUP BY member_id
        )
        SELECT 
          m.member_id,
          m.name,
          m.rank,
          COALESCE(m.contribution, 0) AS contribution,
          COALESCE(m.carried_over, 0) AS carried_over,
          COALESCE(mt.meal_cost, 0) AS total_meals,
          COALESCE(dt.drink_cost, 0) AS total_drinks,
          COALESCE(mct.misc_cost, 0) AS total_misc,
          (COALESCE(mt.meal_cost, 0) + COALESCE(dt.drink_cost, 0) + COALESCE(mct.misc_cost, 0)) AS current_consumption,
          COALESCE(pt.paid_total, 0) AS total_paid
        FROM members m
        LEFT JOIN MealTotals mt ON m.member_id = mt.member_id
        LEFT JOIN DrinkTotals dt ON m.member_id = dt.member_id
        LEFT JOIN MiscTotals mct ON m.member_id = mct.member_id
        LEFT JOIN PaymentTotals pt ON m.member_id = pt.member_id
        ORDER BY ${AppRanks.sqlRankOrder('m.rank')}, m.name ASC
      ''';

      final results = await dbManager.fetchAll(query);
      return results.map((row) {
        return MemberPaymentRecord(
          memberId: dbManager.asInt(row['member_id']),
          name: row['name']?.toString() ?? '',
          rank: row['rank']?.toString() ?? '',
          contribution: Formatters.toDouble(row['contribution']),
          mealsCost: Formatters.toDouble(row['total_meals']),
          drinksCost: Formatters.toDouble(row['total_drinks']),
          miscCost: Formatters.toDouble(row['total_misc']),
          currentConsumption: Formatters.toDouble(row['current_consumption']),
          carriedOver: Formatters.toDouble(row['carried_over']),
          totalPaidThisMonth: Formatters.toDouble(row['total_paid']),
        );
      }).toList();
    } catch (e) {
      AppLogger.logError('Error fetching member payment records: $e');
      return [];
    }
  }

  /// تنفيذ سداد كلي لمشترك: تصفير المبلغ المرحل وتسجيل دفعة
  Future<bool> processFullPayment({
    required int memberId,
    required double amount,
    String? notes,
  }) async {
    await _ensureDb();
    try {
      await dbManager.transaction((txn) async {
        // تسجيل حركة السداد
        await txn.rawInsert('''
          INSERT INTO member_payments (member_id, amount, payment_type, notes, payment_date)
          VALUES (?, ?, 'full', ?, datetime('now'))
        ''', [memberId, amount, notes ?? 'سداد كلي للمرحل']);

        // تصفير المرحل
        await txn.rawUpdate('''
          UPDATE members SET carried_over = 0 WHERE member_id = ?
        ''', [memberId]);
      });
      await dbManager.touchLocalRevision();
      return true;
    } catch (e) {
      AppLogger.logError(
          'Error processing full payment for member $memberId: $e');
      return false;
    }
  }

  /// تنفيذ سداد جزئي: خصم المبلغ من المرحل وتسجيل دفعة
  Future<bool> processPartialPayment({
    required int memberId,
    required double amount,
    String? notes,
  }) async {
    await _ensureDb();
    if (amount <= 0) return false;
    try {
      await dbManager.transaction((txn) async {
        // تسجيل حركة السداد
        await txn.rawInsert('''
          INSERT INTO member_payments (member_id, amount, payment_type, notes, payment_date)
          VALUES (?, ?, 'partial', ?, datetime('now'))
        ''', [memberId, amount, notes ?? 'سداد جزئي للمرحل']);

        // خصم المبلغ من المرحل
        await txn.rawUpdate('''
          UPDATE members 
          SET carried_over = CASE 
            WHEN carried_over >= ? THEN carried_over - ? 
            ELSE 0 
          END 
          WHERE member_id = ?
        ''', [amount, amount, memberId]);
      });
      await dbManager.touchLocalRevision();
      return true;
    } catch (e) {
      AppLogger.logError(
          'Error processing partial payment for member $memberId: $e');
      return false;
    }
  }

  /// تعديل قيمة المرحل يدوياً لمشترك (لتسوية الأرصدة الواقعية الحالية)
  Future<bool> updateCarriedOverManual({
    required int memberId,
    required double newCarriedOver,
  }) async {
    await _ensureDb();
    try {
      await _db!.rawUpdate('''
        UPDATE members SET carried_over = ? WHERE member_id = ?
      ''', [newCarriedOver, memberId]);
      await dbManager.touchLocalRevision();
      return true;
    } catch (e) {
      AppLogger.logError(
          'Error manually updating carried_over for member $memberId: $e');
      return false;
    }
  }

  /// جلب رصيد النقدية الافتتاحي (المرحل من الشهر السابق)
  Future<double> getOpeningCashBalance() async {
    await _ensureDb();
    try {
      final val = await dbManager.getAppSetting('opening_cash_balance');
      if (val.isNotEmpty) {
        final parsed = double.tryParse(val);
        if (parsed != null) return parsed;
      }

      // إذا لم يكن مضبوطاً يدوياً، نجلب آخر رصيد نقدية مرحل من الأرشيف إن وجد
      final archived = await _db!.rawQuery('''
        SELECT remaining_cash FROM monthly_totals_archive 
        ORDER BY id DESC LIMIT 1
      ''');
      if (archived.isNotEmpty && archived.first['remaining_cash'] != null) {
        return Formatters.toDouble(archived.first['remaining_cash']);
      }
    } catch (e) {
      AppLogger.logError('Error getting opening cash balance: $e');
    }
    return 0.0;
  }

  /// حفظ وتعيين رصيد النقدية الافتتاحي يدوياً
  Future<bool> setOpeningCashBalance(double amount) async {
    await _ensureDb();
    try {
      await dbManager.setAppSetting('opening_cash_balance', amount.toString());
      await dbManager.touchLocalRevision();
      return true;
    } catch (e) {
      AppLogger.logError('Error setting opening cash balance: $e');
      return false;
    }
  }

  /// جلب سجل حركات السداد الخاصة بمشترك
  Future<List<Map<String, dynamic>>> fetchMemberPaymentsHistory(
      int memberId) async {
    await _ensureDb();
    try {
      final results = await _db!.rawQuery('''
        SELECT payment_id, amount, payment_type, notes, payment_date
        FROM member_payments
        WHERE member_id = ?
        ORDER BY payment_id DESC
      ''', [memberId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      AppLogger.logError(
          'Error fetching payments history for member $memberId: $e');
      return [];
    }
  }

  /// التراجع عن حركة سداد (في حال الخطأ) واسترجاع القيمة للمرحل
  Future<bool> revertPayment(int paymentId) async {
    await _ensureDb();
    try {
      await dbManager.transaction((txn) async {
        final rec = await txn.rawQuery('''
          SELECT member_id, amount FROM member_payments WHERE payment_id = ?
        ''', [paymentId]);

        if (rec.isNotEmpty) {
          final memberId = dbManager.asInt(rec.first['member_id']);
          final amount = Formatters.toDouble(rec.first['amount']);

          // إعادة المبلغ إلى المرحل
          await txn.rawUpdate('''
            UPDATE members SET carried_over = carried_over + ? WHERE member_id = ?
          ''', [amount, memberId]);

          // حذف حركة السداد
          await txn.rawDelete('''
            DELETE FROM member_payments WHERE payment_id = ?
          ''', [paymentId]);
        }
      });
      await dbManager.touchLocalRevision();
      return true;
    } catch (e) {
      AppLogger.logError('Error reverting payment $paymentId: $e');
      return false;
    }
  }

  /// تحميل متوازي فائق السرعة لبيانات صفحة السداد بالكامل
  Future<({List<MemberPaymentRecord> members, MessFinancialBalance balance})>
      loadPaymentsPageData() async {
    await _ensureDb();
    try {
      final membersFuture = fetchMemberPaymentRecords();
      final openingCashFuture = getOpeningCashBalance();
      final mealMiscFuture = _db!.rawQuery(
        'SELECT COALESCE(SUM(misc_total), 0) AS meal_misc FROM meals',
      );
      final expAggFuture = _db!.rawQuery('''
        SELECT 
          COALESCE(SUM(remaining * price), 0) AS total_remaining_inv,
          COALESCE(SUM(total_price), 0) AS total_pur,
          COALESCE(SUM(CASE WHEN COALESCE(is_miscellaneous, 0) = 1 THEN total_price ELSE 0 END), 0) AS undist_misc,
          COALESCE(SUM(CASE WHEN COALESCE(is_miscellaneous, 0) = 0 THEN total_price ELSE 0 END), 0) AS pur_no_misc
        FROM expenses
      ''');

      final results = await Future.wait([
        membersFuture,
        expAggFuture,
        openingCashFuture,
        mealMiscFuture,
      ]);

      final members = results[0] as List<MemberPaymentRecord>;
      final expRows = results[1] as List<Map<String, dynamic>>;
      final openingCash = results[2] as double;
      final mealMiscRows = results[3] as List<Map<String, dynamic>>;

      final expAgg = expRows.isNotEmpty ? expRows.first : <String, dynamic>{};
      final double remainingInventory =
          Formatters.toDouble(expAgg['total_remaining_inv']);
      final double totalPurchases = Formatters.toDouble(expAgg['total_pur']);
      final double undistMisc = Formatters.toDouble(expAgg['undist_misc']);
      final double purNoMisc = Formatters.toDouble(expAgg['pur_no_misc']);
      final double mealMiscTotal = mealMiscRows.isNotEmpty
          ? Formatters.toDouble(mealMiscRows.first['meal_misc'])
          : 0.0;

      double totalContributions = 0.0;
      double unpaidCarriedOver = 0.0;
      double mealsCost = 0.0;
      double drinksCost = 0.0;
      double miscCost = 0.0;
      double collectedPayments = 0.0;

      for (final m in members) {
        totalContributions += m.contribution;
        unpaidCarriedOver += m.carriedOver;
        mealsCost += m.mealsCost;
        drinksCost += m.drinksCost;
        miscCost += m.miscCost;
        collectedPayments += m.totalPaidThisMonth;
      }

      final double netUndistMisc =
          (undistMisc - mealMiscTotal).clamp(0.0, double.infinity);
      final double baseMisc = miscCost + netUndistMisc;
      double finalMisc = baseMisc;

      if (purNoMisc > 0) {
        final inventoryConsumed =
            (purNoMisc - remainingInventory).clamp(0.0, double.infinity);
        final recordedMealsAndDrinks =
            (mealsCost - mealMiscTotal).clamp(0.0, double.infinity) + drinksCost;
        final discrepancy = inventoryConsumed - recordedMealsAndDrinks;
        final alreadyAbsorbed = (baseMisc - netUndistMisc);
        final remainingDiscrepancy =
            (discrepancy - alreadyAbsorbed).clamp(0.0, double.infinity);
        finalMisc = baseMisc + remainingDiscrepancy;
      }

      final double actualConsumption = mealsCost + drinksCost + finalMisc;
      final double availableCash = totalContributions -
          (actualConsumption + remainingInventory + unpaidCarriedOver);

      final balance = MessFinancialBalance(
        totalContributions: totalContributions,
        availableCash: availableCash,
        remainingInventory: remainingInventory,
        actualConsumption: actualConsumption,
        unpaidCarriedOver: unpaidCarriedOver,
        openingCash: openingCash,
        collectedPayments: collectedPayments,
        totalPurchases: totalPurchases,
      );

      return (members: members, balance: balance);
    } catch (e) {
      AppLogger.logError('Error loading payments page data: $e');
      return (members: <MemberPaymentRecord>[], balance: MessFinancialBalance.empty());
    }
  }

  /// حساب التوازن المالي الكامل للميز بدقة 100%
  Future<MessFinancialBalance> fetchFinancialBalance([List<MemberPaymentRecord>? precomputedMembers]) async {
    await _ensureDb();
    try {
      final openingCashFuture = getOpeningCashBalance();
      final mealMiscFuture = _db!.rawQuery(
        'SELECT COALESCE(SUM(misc_total), 0) AS meal_misc FROM meals',
      );
      final expAggFuture = _db!.rawQuery('''
        SELECT 
          COALESCE(SUM(remaining * price), 0) AS total_remaining_inv,
          COALESCE(SUM(total_price), 0) AS total_pur,
          COALESCE(SUM(CASE WHEN COALESCE(is_miscellaneous, 0) = 1 THEN total_price ELSE 0 END), 0) AS undist_misc,
          COALESCE(SUM(CASE WHEN COALESCE(is_miscellaneous, 0) = 0 THEN total_price ELSE 0 END), 0) AS pur_no_misc
        FROM expenses
      ''');

      final results = await Future.wait([
        expAggFuture,
        openingCashFuture,
        mealMiscFuture,
      ]);

      final expRows = results[0] as List<Map<String, dynamic>>;
      final openingCash = results[1] as double;
      final mealMiscRows = results[2] as List<Map<String, dynamic>>;

      final expAgg = expRows.isNotEmpty ? expRows.first : <String, dynamic>{};
      final double remainingInventory =
          Formatters.toDouble(expAgg['total_remaining_inv']);
      final double totalPurchases = Formatters.toDouble(expAgg['total_pur']);
      final double undistMisc = Formatters.toDouble(expAgg['undist_misc']);
      final double purNoMisc = Formatters.toDouble(expAgg['pur_no_misc']);
      final double mealMiscTotal = mealMiscRows.isNotEmpty
          ? Formatters.toDouble(mealMiscRows.first['meal_misc'])
          : 0.0;

      double totalContributions = 0.0;
      double unpaidCarriedOver = 0.0;
      double mealsCost = 0.0;
      double drinksCost = 0.0;
      double miscCost = 0.0;
      double collectedPayments = 0.0;

      if (precomputedMembers != null && precomputedMembers.isNotEmpty) {
        for (final m in precomputedMembers) {
          totalContributions += m.contribution;
          unpaidCarriedOver += m.carriedOver;
          mealsCost += m.mealsCost;
          drinksCost += m.drinksCost;
          miscCost += m.miscCost;
          collectedPayments += m.totalPaidThisMonth;
        }
      } else {
        final memberAgg = await _db!.rawQuery('''
          SELECT 
            COALESCE(SUM(contribution), 0) AS total_contrib,
            COALESCE(SUM(carried_over), 0) AS total_carried
          FROM members
        ''');
        totalContributions = memberAgg.isNotEmpty
            ? Formatters.toDouble(memberAgg.first['total_contrib'])
            : 0.0;
        unpaidCarriedOver = memberAgg.isNotEmpty
            ? Formatters.toDouble(memberAgg.first['total_carried'])
            : 0.0;

        final mealsRes = await _db!.rawQuery(
            'SELECT COALESCE(SUM(final_cost), 0) AS total FROM meal_records');
        mealsCost = mealsRes.isNotEmpty
            ? Formatters.toDouble(mealsRes.first['total'])
            : 0.0;

        final drinksRes = await _db!.rawQuery(
            'SELECT COALESCE(SUM(total_cost), 0) AS total FROM drink_records');
        drinksCost = drinksRes.isNotEmpty
            ? Formatters.toDouble(drinksRes.first['total'])
            : 0.0;

        final miscRes = await _db!.rawQuery(
            'SELECT COALESCE(SUM(misc_amount), 0) AS total FROM miscellaneous_contributions');
        miscCost = miscRes.isNotEmpty
            ? Formatters.toDouble(miscRes.first['total'])
            : 0.0;

        final payRes = await _db!.rawQuery(
            'SELECT COALESCE(SUM(amount), 0) AS total FROM member_payments');
        collectedPayments = payRes.isNotEmpty
            ? Formatters.toDouble(payRes.first['total'])
            : 0.0;
      }

      final double netUndistMisc =
          (undistMisc - mealMiscTotal).clamp(0.0, double.infinity);
      final double baseMisc = miscCost + netUndistMisc;
      double finalMisc = baseMisc;

      if (purNoMisc > 0) {
        final inventoryConsumed =
            (purNoMisc - remainingInventory).clamp(0.0, double.infinity);
        final recordedMealsAndDrinks =
            (mealsCost - mealMiscTotal).clamp(0.0, double.infinity) + drinksCost;
        final discrepancy = inventoryConsumed - recordedMealsAndDrinks;
        final alreadyAbsorbed = (baseMisc - netUndistMisc);
        final remainingDiscrepancy =
            (discrepancy - alreadyAbsorbed).clamp(0.0, double.infinity);
        finalMisc = baseMisc + remainingDiscrepancy;
      }

      final double actualConsumption = mealsCost + drinksCost + finalMisc;

      final double availableCash = totalContributions -
          (actualConsumption + remainingInventory + unpaidCarriedOver);

      return MessFinancialBalance(
        totalContributions: totalContributions,
        availableCash: availableCash,
        remainingInventory: remainingInventory,
        actualConsumption: actualConsumption,
        unpaidCarriedOver: unpaidCarriedOver,
        openingCash: openingCash,
        collectedPayments: collectedPayments,
        totalPurchases: totalPurchases,
      );
    } catch (e) {
      AppLogger.logError('Error fetching financial balance: $e');
      return MessFinancialBalance.empty();
    }
  }
}
