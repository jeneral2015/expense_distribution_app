/// نموذج بيانات المشترك الخاصة بالاستهلاك والمرحل والسداد
class MemberPaymentRecord {
  final int memberId;
  final String name;
  final String rank;
  final double contribution;
  final double mealsCost;
  final double drinksCost;
  final double miscCost;
  final double currentConsumption;
  final double carriedOver;
  final double totalPaidThisMonth;

  const MemberPaymentRecord({
    required this.memberId,
    required this.name,
    required this.rank,
    required this.contribution,
    required this.mealsCost,
    required this.drinksCost,
    required this.miscCost,
    required this.currentConsumption,
    required this.carriedOver,
    required this.totalPaidThisMonth,
  });

  /// إجمالي الاستهلاك المطلوب = استهلاك الشهر الحالي + المبلغ المرحل
  double get totalConsumptionWithCarried => currentConsumption + carriedOver;

  /// المبلغ المتبقي عليه سداده للمرحل
  double get remainingCarried => carriedOver;

  /// صافي رصيد العضو في تقرير الاستهلاك العام = المساهمة - إجمالي الاستهلاك
  double get remainingBalance => contribution - totalConsumptionWithCarried;

  /// هل سدد كامل المطلوب عليه (المرحل مسدد بالكامل)
  bool get isFullyPaid => carriedOver <= 0.01;

  MemberPaymentRecord copyWith({
    int? memberId,
    String? name,
    String? rank,
    double? contribution,
    double? mealsCost,
    double? drinksCost,
    double? miscCost,
    double? currentConsumption,
    double? carriedOver,
    double? totalPaidThisMonth,
  }) {
    return MemberPaymentRecord(
      memberId: memberId ?? this.memberId,
      name: name ?? this.name,
      rank: rank ?? this.rank,
      contribution: contribution ?? this.contribution,
      mealsCost: mealsCost ?? this.mealsCost,
      drinksCost: drinksCost ?? this.drinksCost,
      miscCost: miscCost ?? this.miscCost,
      currentConsumption: currentConsumption ?? this.currentConsumption,
      carriedOver: carriedOver ?? this.carriedOver,
      totalPaidThisMonth: totalPaidThisMonth ?? this.totalPaidThisMonth,
    );
  }
}
