import '../pages/member_payments/data/payment_database_service.dart';
import '../utils/database.dart';

class DashboardStats {
  final double availableCash;
  final double remainingInventory;
  final double actualConsumption;
  final double unpaidCarriedOver;
  final double totalContributions;
  final double totalPurchases;
  final int subscribersCount;

  const DashboardStats({
    required this.availableCash,
    required this.remainingInventory,
    required this.actualConsumption,
    required this.unpaidCarriedOver,
    required this.totalContributions,
    required this.totalPurchases,
    required this.subscribersCount,
  });

  static const DashboardStats empty = DashboardStats(
    availableCash: 0,
    remainingInventory: 0,
    actualConsumption: 0,
    unpaidCarriedOver: 0,
    totalContributions: 0,
    totalPurchases: 0,
    subscribersCount: 0,
  );
}

/// Read-only service that loads the exact financial balance KPIs for the Home Dashboard.
class DashboardStatsService {
  const DashboardStatsService(this.db);

  final DatabaseManager db;

  Future<DashboardStats> load() async {
    try {
      // Reuse PaymentDatabaseService when an open SQLite database is available
      // so the Dashboard matches the financial balance screen 100%.
      if (db.database != null) {
        final data = await PaymentDatabaseService(db).loadPaymentsPageData();
        final b = data.balance;
        return DashboardStats(
          availableCash: b.availableCash,
          remainingInventory: b.remainingInventory,
          actualConsumption: b.actualConsumption,
          unpaidCarriedOver: b.unpaidCarriedOver,
          totalContributions: b.totalContributions,
          totalPurchases: b.totalPurchases,
          subscribersCount: data.members.length,
        );
      }
    } catch (_) {
      // Fall back to lightweight query path (e.g. in unit tests with fake DB).
    }

    try {
      final expRow = await db.fetchOne(
        'SELECT COALESCE(SUM(total_price), 0) AS total_exp, '
        'COALESCE(SUM(remaining * price), 0) AS rem_val FROM expenses',
      );
      final memRow = await db.fetchOne(
        'SELECT COUNT(*) AS cnt, '
        'COALESCE(SUM(contribution), 0) AS total_contrib, '
        'COALESCE(SUM(carried_over), 0) AS total_carried FROM members',
      );

      final totalPurchases = db.asDouble(expRow?['total_exp']);
      final remainingInventory = db.asDouble(expRow?['rem_val']);
      final totalContributions = db.asDouble(memRow?['total_contrib']);
      final unpaidCarriedOver = db.asDouble(memRow?['total_carried']);
      final actualConsumption =
          (totalPurchases - remainingInventory).clamp(0.0, double.infinity);
      final availableCash = totalContributions -
          (actualConsumption + remainingInventory + unpaidCarriedOver);

      return DashboardStats(
        availableCash: availableCash,
        remainingInventory: remainingInventory,
        actualConsumption: actualConsumption,
        unpaidCarriedOver: unpaidCarriedOver,
        totalContributions: totalContributions,
        totalPurchases: totalPurchases,
        subscribersCount: db.asInt(memRow?['cnt']),
      );
    } catch (_) {
      return DashboardStats.empty;
    }
  }
}
