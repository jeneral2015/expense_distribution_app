import 'package:sqflite/sqflite.dart';
import '../core/utils/formatters.dart';
import '../utils/database.dart';
import '../utils/logger.dart';

/// بيانات مشترك تم حذفه بنجاح.
class DeletedMemberInfo {
  final int memberId;
  final String name;
  final String rank;
  final double contribution;

  const DeletedMemberInfo({
    required this.memberId,
    required this.name,
    required this.rank,
    required this.contribution,
  });

  String get displayName => rank.isNotEmpty ? '$rank / $name' : name;
}

/// بيانات مشترك تعذر حذفه لوجود حركات نشطة أو رصيد مرحل.
class BlockedMemberInfo {
  final int memberId;
  final String name;
  final String rank;
  final double contribution;
  final double carriedOver;
  final int mealCount;
  final int drinkCount;
  final int miscExpenseCount;
  final int miscContributionCount;
  final List<String> reasons;

  const BlockedMemberInfo({
    required this.memberId,
    required this.name,
    required this.rank,
    required this.contribution,
    required this.carriedOver,
    required this.mealCount,
    required this.drinkCount,
    required this.miscExpenseCount,
    required this.miscContributionCount,
    required this.reasons,
  });

  String get displayName => rank.isNotEmpty ? '$rank / $name' : name;
}

/// نتيجة عملية حذف مشترك أو مجموعة مشتركين.
class SubscriberBatchDeletionResult {
  final List<DeletedMemberInfo> deletedMembers;
  final List<BlockedMemberInfo> blockedMembers;
  final double totalDeductedContribution;

  const SubscriberBatchDeletionResult({
    required this.deletedMembers,
    required this.blockedMembers,
    required this.totalDeductedContribution,
  });

  Set<int> get deletedIds => deletedMembers.map((m) => m.memberId).toSet();
  bool get hasDeleted => deletedMembers.isNotEmpty;
  bool get hasBlocked => blockedMembers.isNotEmpty;
}

/// خدمة مركزية لفحص وحذف المشتركين مع حماية التوازن المالي وموانع الحذف في الشهر الحالي.
class SubscriberDeletionService {
  final DatabaseManager dbManager;

  SubscriberDeletionService(this.dbManager);

  /// حذف قائمة محددة من المشتركين داخل معاملة ذرية:
  /// يحذف المشتركين غير النشطين (بدون حركات حالية وبدون رصيد مرحل) ويبقي الممنوعين مع أسبابهم.
  Future<SubscriberBatchDeletionResult> deleteMembers(
      Iterable<int> memberIds) async {
    final ids = memberIds.toSet();
    if (ids.isEmpty) {
      return const SubscriberBatchDeletionResult(
        deletedMembers: [],
        blockedMembers: [],
        totalDeductedContribution: 0.0,
      );
    }

    if (dbManager.database == null || !dbManager.database!.isOpen) {
      await dbManager.initializeDatabase();
    }
    await dbManager.ensureSchemaVersion5();

    late SubscriberBatchDeletionResult result;
    await dbManager.transaction((txn) async {
      result = await deleteMembersInTransaction(txn, ids);
    });
    return result;
  }

  /// فحص وحذف كافة المشتركين المؤهلين داخل معاملة قائمة (مفيد لأداة مسح البيانات).
  Future<SubscriberBatchDeletionResult> deleteAllEligibleMembersInTxn(
      DatabaseExecutor txn) async {
    final rows = await txn.rawQuery('SELECT member_id FROM members');
    final ids = rows.map((r) => dbManager.asInt(r['member_id'])).toList();
    return deleteMembersInTransaction(txn, ids);
  }

  /// تنفيذ الفحص والحذف لمجموعة معرفات داخل معاملة قاعدة بيانات نشطة.
  Future<SubscriberBatchDeletionResult> deleteMembersInTransaction(
    DatabaseExecutor txn,
    Iterable<int> memberIds,
  ) async {
    final deleted = <DeletedMemberInfo>[];
    final blocked = <BlockedMemberInfo>[];
    double totalDeducted = 0.0;

    for (final memberId in memberIds.toSet()) {
      final memberRows = await txn.rawQuery(
        'SELECT member_id, name, rank, COALESCE(contribution, 0) AS contribution, COALESCE(carried_over, 0) AS carried_over '
        'FROM members WHERE member_id = ?',
        [memberId],
      );
      if (memberRows.isEmpty) continue;

      final member = memberRows.first;
      final name = member['name']?.toString() ?? '';
      final rank = member['rank']?.toString() ?? '';
      final contribution = Formatters.toDouble(member['contribution']);
      final carriedOver = Formatters.toDouble(member['carried_over']);

      final mealCount = await _countRecords(txn, 'meal_records', memberId);
      final drinkCount = await _countRecords(txn, 'drink_records', memberId);
      final miscExpenseCount =
          await _countRecords(txn, 'miscellaneous_expenses', memberId);
      final miscContributionCount =
          await _countRecords(txn, 'miscellaneous_contributions', memberId);

      final reasons = <String>[];
      if (mealCount > 0) reasons.add('وجبات مسجلة ($mealCount)');
      if (drinkCount > 0) reasons.add('مشروبات مسجلة ($drinkCount)');
      if (miscExpenseCount > 0) {
        reasons.add('نثريات وجبات ($miscExpenseCount)');
      }
      if (miscContributionCount > 0) {
        reasons.add('توزيع نثريات ($miscContributionCount)');
      }
      if (carriedOver.abs() > 0.001) {
        reasons.add('مبلغ مرحّل غير مسدد (${carriedOver.toAppString()} ج.م)');
      }

      if (reasons.isNotEmpty) {
        blocked.add(BlockedMemberInfo(
          memberId: memberId,
          name: name,
          rank: rank,
          contribution: contribution,
          carriedOver: carriedOver,
          mealCount: mealCount,
          drinkCount: drinkCount,
          miscExpenseCount: miscExpenseCount,
          miscContributionCount: miscContributionCount,
          reasons: reasons,
        ));
        continue;
      }

      await txn.delete(
        'members',
        where: 'member_id = ?',
        whereArgs: [memberId],
      );

      totalDeducted += contribution;
      deleted.add(DeletedMemberInfo(
        memberId: memberId,
        name: name,
        rank: rank,
        contribution: contribution,
      ));
    }

    if (deleted.isNotEmpty) {
      AppLogger.logInfo(
        'Deleted ${deleted.length} members; deducted contribution: $totalDeducted',
      );
    }

    return SubscriberBatchDeletionResult(
      deletedMembers: deleted,
      blockedMembers: blocked,
      totalDeductedContribution: totalDeducted,
    );
  }

  Future<int> _countRecords(
    DatabaseExecutor txn,
    String table,
    int memberId,
  ) async {
    final res = await txn.rawQuery(
      'SELECT COUNT(*) AS cnt FROM $table WHERE member_id = ?',
      [memberId],
    );
    if (res.isEmpty) return 0;
    return dbManager.asInt(res.first['cnt']);
  }
}
