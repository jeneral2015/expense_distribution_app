import 'package:flutter_test/flutter_test.dart';
import 'package:expense_distribution_app/pages/member_payments/models/mess_financial_balance.dart';
import 'package:expense_distribution_app/pages/member_payments/models/member_payment_record.dart';

void main() {
  group('Mess Financial Balance & Accounting Equation Tests', () {
    test('Capital preservation equation matches perfectly', () {
      // إجمالي المساهمات التأسيسية = 10,000 ج.م
      const double contributions = 10000.0;
      const double availableCash = 4000.0;
      const double inventory = 2500.0;
      const double consumption = 2000.0;
      const double unpaidCarried = 1500.0;

      // 4000 + 2500 + 2000 + 1500 = 10000
      const balance = MessFinancialBalance(
        totalContributions: contributions,
        availableCash: availableCash,
        remainingInventory: inventory,
        actualConsumption: consumption,
        unpaidCarriedOver: unpaidCarried,
        openingCash: 5000.0,
        collectedPayments: 1000.0,
        totalPurchases: 4500.0,
      );

      expect(balance.calculatedTotal, equals(10000.0));
      expect(balance.isBalanced, isTrue);
      expect(balance.discrepancy, equals(0.0));
    });

    test('Full payment shifts unpaid carryover to cash with 100% balance preservation', () {
      const double contributions = 10000.0;
      double availableCash = 4000.0;
      const double inventory = 2500.0;
      const double consumption = 2000.0;
      double unpaidCarried = 1500.0;

      // المشترك يسدد كامل مديونيته (1500 ج.م)
      const double paymentAmount = 1500.0;
      unpaidCarried -= paymentAmount;
      availableCash += paymentAmount;

      final balanceAfter = MessFinancialBalance(
        totalContributions: contributions,
        availableCash: availableCash,
        remainingInventory: inventory,
        actualConsumption: consumption,
        unpaidCarriedOver: unpaidCarried,
        openingCash: 5000.0,
        collectedPayments: 2500.0,
        totalPurchases: 4500.0,
      );

      expect(unpaidCarried, equals(0.0));
      expect(availableCash, equals(5500.0));
      expect(balanceAfter.isBalanced, isTrue);
      expect(balanceAfter.calculatedTotal, equals(contributions));
    });

    test('Partial payment preserves total capital balance', () {
      const double contributions = 10000.0;
      double availableCash = 4000.0;
      const double inventory = 2500.0;
      const double consumption = 2000.0;
      double unpaidCarried = 1500.0;

      // سداد جزئي 600 ج.م
      const double paymentAmount = 600.0;
      unpaidCarried -= paymentAmount;
      availableCash += paymentAmount;

      final balanceAfter = MessFinancialBalance(
        totalContributions: contributions,
        availableCash: availableCash,
        remainingInventory: inventory,
        actualConsumption: consumption,
        unpaidCarriedOver: unpaidCarried,
        openingCash: 5000.0,
        collectedPayments: 1600.0,
        totalPurchases: 4500.0,
      );

      expect(unpaidCarried, equals(900.0));
      expect(availableCash, equals(4600.0));
      expect(balanceAfter.isBalanced, isTrue);
      expect(balanceAfter.calculatedTotal, equals(contributions));
    });

    test('Month finalization carryover cycle maintains exact capital balance', () {
      const double contributions = 10000.0;
      const double availableCash = 4600.0;
      const double inventory = 2500.0;
      double closingMonthConsumption = 2000.0;
      double currentUnpaidCarried = 900.0;

      // عند تقفيل الشهر: استهلاك الشهر المنتهي يتحول لمرحل للشهر الجديد
      final double newCarriedForNextMonth = currentUnpaidCarried + closingMonthConsumption;
      const double nextMonthConsumption = 0.0; // عدادات الشهر الجديد تصفر

      final newMonthBalance = MessFinancialBalance(
        totalContributions: contributions,
        availableCash: availableCash,
        remainingInventory: inventory,
        actualConsumption: nextMonthConsumption,
        unpaidCarriedOver: newCarriedForNextMonth,
        openingCash: availableCash,
        collectedPayments: 0.0,
        totalPurchases: inventory,
      );

      expect(newCarriedForNextMonth, equals(2900.0));
      expect(newMonthBalance.isBalanced, isTrue);
      expect(newMonthBalance.calculatedTotal, equals(contributions));
    });

    test('MemberPaymentRecord calculates totals and balances correctly', () {
      const record = MemberPaymentRecord(
        memberId: 1,
        name: 'أحمد محمد',
        rank: 'رائد',
        contribution: 1000.0,
        mealsCost: 200.0,
        drinksCost: 50.0,
        miscCost: 50.0,
        currentConsumption: 300.0,
        carriedOver: 150.0,
        totalPaidThisMonth: 0.0,
      );

      // إجمالي الاستهلاك = 300 + 150 = 450
      expect(record.totalConsumptionWithCarried, equals(450.0));
      // المتبقي = 1000 - 450 = 550
      expect(record.remainingBalance, equals(550.0));
      expect(record.isFullyPaid, isFalse);
    });
  });
}
