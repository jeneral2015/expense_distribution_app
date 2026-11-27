/// نموذج التوازن المالي لميز المشتركين يضمن مطابقة وحفظ مبلغ المساهمة بنسبة 100%
/// المعادلة الأساسية:
/// إجمالي المساهمات = النقدي المتوفر + المخزون المتبقي + الاستهلاك الفعلي + المرحل غير المسدد
class MessFinancialBalance {
  final double totalContributions;
  final double availableCash;
  final double remainingInventory;
  final double actualConsumption;
  final double unpaidCarriedOver;
  final double openingCash;
  final double collectedPayments;
  final double totalPurchases;

  const MessFinancialBalance({
    required this.totalContributions,
    required this.availableCash,
    required this.remainingInventory,
    required this.actualConsumption,
    required this.unpaidCarriedOver,
    required this.openingCash,
    required this.collectedPayments,
    required this.totalPurchases,
  });

  /// مجموع الأصول والمصروفات والمديونيات
  double get calculatedTotal =>
      availableCash + remainingInventory + actualConsumption + unpaidCarriedOver;

  /// فارق الموازنة إن وجد (صفر يعني مطابقة 100%)
  double get discrepancy => calculatedTotal - totalContributions;

  /// هل الحسابات متطابقة تماماً بدون أي تعارض
  bool get isBalanced => discrepancy.abs() < 0.05;

  factory MessFinancialBalance.empty() {
    return const MessFinancialBalance(
      totalContributions: 0.0,
      availableCash: 0.0,
      remainingInventory: 0.0,
      actualConsumption: 0.0,
      unpaidCarriedOver: 0.0,
      openingCash: 0.0,
      collectedPayments: 0.0,
      totalPurchases: 0.0,
    );
  }

  MessFinancialBalance copyWith({
    double? totalContributions,
    double? availableCash,
    double? remainingInventory,
    double? actualConsumption,
    double? unpaidCarriedOver,
    double? openingCash,
    double? collectedPayments,
    double? totalPurchases,
  }) {
    return MessFinancialBalance(
      totalContributions: totalContributions ?? this.totalContributions,
      availableCash: availableCash ?? this.availableCash,
      remainingInventory: remainingInventory ?? this.remainingInventory,
      actualConsumption: actualConsumption ?? this.actualConsumption,
      unpaidCarriedOver: unpaidCarriedOver ?? this.unpaidCarriedOver,
      openingCash: openingCash ?? this.openingCash,
      collectedPayments: collectedPayments ?? this.collectedPayments,
      totalPurchases: totalPurchases ?? this.totalPurchases,
    );
  }
}
