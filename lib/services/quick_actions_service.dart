import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../utils/database.dart';
import 'auth_service.dart';

@immutable
class QuickActionItem {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
  final String permissionKey;
  final Object? extra;

  const QuickActionItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.route,
    required this.permissionKey,
    this.extra,
  });
}

/// Manages the catalog of available quick actions and persists the user's
/// customized selection and ordering in [DatabaseManager].
class QuickActionsService extends ChangeNotifier {
  QuickActionsService({DatabaseManager? db}) : _db = db;

  static const String _settingKey = 'home_quick_actions';

  static const List<String> defaultIds = [
    'add_purchase',
    'add_meal',
    'add_drink',
    'record_payment',
  ];

  static const List<QuickActionItem> catalog = [
    QuickActionItem(
      id: 'add_purchase',
      title: 'إضافة مشتريات',
      subtitle: 'تسجيل فاتورة أو صنف',
      icon: Icons.add_shopping_cart_rounded,
      color: AppColors.primary,
      route: '/input_purchases',
      permissionKey: 'page_input',
    ),
    QuickActionItem(
      id: 'add_meal',
      title: 'تسجيل وجبة',
      subtitle: 'توزيع تكلفة الوجبات',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFF97316),
      route: '/meal',
      permissionKey: 'page_distribute',
    ),
    QuickActionItem(
      id: 'add_drink',
      title: 'تسجيل مشروب',
      subtitle: 'توزيع المشروبات',
      icon: Icons.local_cafe_rounded,
      color: Color(0xFF0EA5E9),
      route: '/drink',
      permissionKey: 'page_distribute',
    ),
    QuickActionItem(
      id: 'record_payment',
      title: 'سداد مشترك',
      subtitle: 'تحصيل وترحيل المبالغ',
      icon: Icons.payments_outlined,
      color: AppColors.success,
      route: '/payments',
      permissionKey: 'page_payments',
    ),
    QuickActionItem(
      id: 'add_subscriber',
      title: 'إضافة مشترك',
      subtitle: 'إدارة بيانات الأعضاء',
      icon: Icons.person_add_alt_1_rounded,
      color: AppColors.accentBlue,
      route: '/input_subscribers',
      permissionKey: 'page_input',
    ),
    QuickActionItem(
      id: 'add_misc',
      title: 'إضافة نثريات',
      subtitle: 'تحويل للمصاريف النثرية',
      icon: Icons.inventory_2_outlined,
      color: AppColors.warning,
      route: '/add_misc',
      permissionKey: 'page_distribute',
    ),
    QuickActionItem(
      id: 'show_invoices',
      title: 'عرض الفواتير',
      subtitle: 'مراجعة فواتير الشراء',
      icon: Icons.receipt_long_outlined,
      color: AppColors.secondary,
      route: '/show_invoices',
      permissionKey: 'page_view',
    ),
    QuickActionItem(
      id: 'show_expenses',
      title: 'عرض المتبقيات',
      subtitle: 'مراقبة المخزون المتبقي',
      icon: Icons.account_balance_wallet_outlined,
      color: Color(0xFF14B8A6),
      route: '/show_expenses',
      permissionKey: 'page_view',
      extra: {'isMiscellaneous': false},
    ),
    QuickActionItem(
      id: 'show_subscribers',
      title: 'قائمة المشتركين',
      subtitle: 'عرض وتعديل الأعضاء',
      icon: Icons.groups_outlined,
      color: Color(0xFF6366F1),
      route: '/show_subscribers',
      permissionKey: 'page_view',
    ),
    QuickActionItem(
      id: 'reports',
      title: 'التقارير',
      subtitle: 'الشهر الحالي والأرشيف',
      icon: Icons.bar_chart_rounded,
      color: Color(0xFF8B5CF6),
      route: '/reports',
      permissionKey: 'page_reports',
    ),
    QuickActionItem(
      id: 'end_month',
      title: 'تقفيل الشهر',
      subtitle: 'أرشفة وتصفية الحسابات',
      icon: Icons.event_available_rounded,
      color: AppColors.danger,
      route: '/end_month',
      permissionKey: 'page_end_month',
    ),
    QuickActionItem(
      id: 'database',
      title: 'قاعدة البيانات',
      subtitle: 'نسخ احتياطي ومزامنة',
      icon: Icons.cloud_sync_outlined,
      color: Color(0xFF0D9488),
      route: '/database',
      permissionKey: 'page_database',
    ),
  ];

  final DatabaseManager? _db;
  List<String> _selectedIds = List<String>.from(defaultIds);

  List<String> get selectedIds => List.unmodifiable(_selectedIds);

  static QuickActionItem? findById(String id) {
    for (final item in catalog) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Returns all catalog items the current user is permitted to access.
  List<QuickActionItem> permittedCatalog(AuthService auth) {
    return catalog
        .where((item) => auth.canAccessPage(item.permissionKey))
        .toList();
  }

  /// Returns the user's active quick actions filtered by permissions and ordered.
  List<QuickActionItem> activeActions(AuthService auth) {
    final permittedIds =
        permittedCatalog(auth).map((item) => item.id).toSet();
    final result = <QuickActionItem>[];
    for (final id in _selectedIds) {
      if (permittedIds.contains(id)) {
        final item = findById(id);
        if (item != null) result.add(item);
      }
    }
    return result;
  }

  Future<void> load() async {
    final db = _db;
    if (db == null) return;
    try {
      final raw = await db.getAppSetting(_settingKey, '');
      if (raw.isEmpty) {
        _selectedIds = List<String>.from(defaultIds);
      } else {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final validIds = catalog.map((e) => e.id).toSet();
          final parsed = decoded
              .whereType<String>()
              .where((id) => validIds.contains(id))
              .toList();
          if (parsed.isNotEmpty) {
            _selectedIds = parsed;
          }
        }
      }
      notifyListeners();
    } catch (_) {
      // Keep defaults on parse or DB readiness error.
    }
  }

  Future<void> saveSelection(List<String> ids) async {
    final validIds = catalog.map((e) => e.id).toSet();
    final cleaned = <String>[];
    for (final id in ids) {
      if (validIds.contains(id) && !cleaned.contains(id)) {
        cleaned.add(id);
      }
    }
    _selectedIds = cleaned;
    notifyListeners();
    final db = _db;
    if (db != null) {
      try {
        await db.setAppSetting(_settingKey, jsonEncode(cleaned));
      } catch (_) {
        // Non-fatal persistence error.
      }
    }
  }

  Future<void> resetDefaults() => saveSelection(defaultIds);
}
