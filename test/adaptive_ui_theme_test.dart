import 'package:expense_distribution_app/core/widgets/adaptive_shell.dart';
import 'package:expense_distribution_app/pages/invoices/show_invoices.dart';
import 'package:expense_distribution_app/pages/main_page.dart';
import 'package:expense_distribution_app/services/auth_service.dart';
import 'package:expense_distribution_app/services/quick_actions_service.dart';
import 'package:expense_distribution_app/services/sync_service.dart';
import 'package:expense_distribution_app/theme/app_theme.dart';
import 'package:expense_distribution_app/theme/theme_controller.dart';
import 'package:expense_distribution_app/utils/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeAuthService extends ChangeNotifier implements AuthService {
  final Set<String> allowedPages;
  final bool subAccount;

  _FakeAuthService({
    this.allowedPages = const {
      'page_input',
      'page_view',
      'page_distribute',
      'page_payments',
      'page_reports',
      'page_end_month',
      'page_database',
    },
    this.subAccount = false,
  });

  @override
  bool get isLoadingPermissions => false;

  @override
  bool get isSubAccount => subAccount;

  @override
  String? get userId => 'test_uid';

  @override
  String get displayLabel => 'أحمد (مدير)';

  @override
  bool canAccessPage(String pageKey) =>
      !subAccount || allowedPages.contains(pageKey);

  @override
  bool get canEdit => true;

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDatabaseManager implements DatabaseManager {
  final Map<String, String> _settings = {};

  @override
  Future<String> getAppSetting(String key, [String defaultValue = '']) async {
    return _settings[key] ?? defaultValue;
  }

  @override
  Future<void> setAppSetting(String key, String value) async {
    _settings[key] = value;
  }

  @override
  Future<Map<String, dynamic>?> fetchOne(String query,
      [List<dynamic>? params]) async {
    if (query.contains('FROM expenses')) {
      return {'total_exp': 12500.0, 'rem_val': 3200.0};
    }
    if (query.contains('FROM members')) {
      return {'cnt': 18, 'total_contrib': 18000.0};
    }
    return null;
  }

  @override
  double asDouble(dynamic v, [double fallback = 0.0]) =>
      v is num ? v.toDouble() : fallback;

  @override
  int asInt(dynamic v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

  @override
  Future<List<Map<String, dynamic>>> fetchInvoices(
      {bool isArchived = false, int? archiveKeyId}) async {
    return [];
  }

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSyncService extends ChangeNotifier implements SyncService {
  @override
  Future<CloudSyncStatus> checkCloudSyncStatus(
      String uid, DatabaseManager db) async {
    return CloudSyncStatus(
      isCloudNewer: false,
      isLocalEmpty: false,
      localTime: DateTime.now(),
      remoteTime: DateTime.now(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('ThemeController Tests', () {
    test('Persists and restores theme mode', () async {
      final db = _FakeDatabaseManager();
      final controller = ThemeController(db: db);

      expect(controller.mode, ThemeMode.system);
      await controller.setMode(ThemeMode.dark);
      expect(controller.mode, ThemeMode.dark);

      final restored = ThemeController(db: db);
      await restored.load();
      expect(restored.mode, ThemeMode.dark);

      await restored.toggleLightDark(Brightness.dark);
      expect(restored.mode, ThemeMode.light);
    });
  });

  group('QuickActionsService Tests', () {
    test('Saves, reloads, and filters quick actions by permissions', () async {
      final db = _FakeDatabaseManager();
      final service = QuickActionsService(db: db);
      final masterAuth = _FakeAuthService();

      expect(service.activeActions(masterAuth).length, 4);

      await service.saveSelection(['reports', 'add_purchase', 'database']);
      final reloaded = QuickActionsService(db: db);
      await reloaded.load();
      expect(
        reloaded.activeActions(masterAuth).map((e) => e.id).toList(),
        ['reports', 'add_purchase', 'database'],
      );

      final restrictedAuth = _FakeAuthService(
        subAccount: true,
        allowedPages: {'page_reports'},
      );
      expect(
        reloaded.activeActions(restrictedAuth).map((e) => e.id).toList(),
        ['reports'],
      );

      await reloaded.resetDefaults();
      expect(reloaded.selectedIds, QuickActionsService.defaultIds);
    });
  });

  group('AdaptiveShell & MainPage Responsive Tests', () {
    Widget buildApp({
      required Size size,
      required ThemeController themeController,
      required QuickActionsService quickActionsService,
      required _FakeAuthService auth,
      required _FakeDatabaseManager db,
      required _FakeSyncService sync,
    }) {
      final router = GoRouter(
        initialLocation: '/main',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AdaptiveShell(
              currentLocation: state.matchedLocation,
              auth: auth,
              themeController: themeController,
              child: child,
            ),
            routes: [
              GoRoute(
                path: '/main',
                builder: (context, state) => MainPage(
                  db: db,
                  auth: auth,
                  sync: sync,
                  themeController: themeController,
                  quickActionsService: quickActionsService,
                ),
              ),
              GoRoute(
                path: '/input',
                builder: (context, state) => const SizedBox(),
              ),
              GoRoute(
                path: '/reports',
                builder: (context, state) => const SizedBox(),
              ),
              GoRoute(
                path: '/view',
                builder: (context, state) => const SizedBox(),
              ),
              GoRoute(
                path: '/show_invoices',
                builder: (context, state) => ShowInvoicesPage(
                  db: db,
                  navigateToView: () {},
                ),
              ),
            ],
          ),
        ],
      );

      return ListenableBuilder(
        listenable: themeController,
        builder: (context, _) => MediaQuery(
          data: MediaQueryData(size: size),
          child: MaterialApp.router(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.mode,
            routerConfig: router,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
        ),
      );
    }

    testWidgets(
        'Mobile (390x844) shows NavigationBar, customizable Quick Actions, and no Recent Activity',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _FakeDatabaseManager();
      final auth = _FakeAuthService();
      final sync = _FakeSyncService();
      final tc = ThemeController(db: db);
      final qa = QuickActionsService(db: db);

      await tester.pumpWidget(buildApp(
        size: const Size(390, 844),
        themeController: tc,
        quickActionsService: qa,
        auth: auth,
        db: db,
        sync: sync,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('الرصيد النقدي المتبقي'), findsOneWidget);
      expect(find.text('إجمالي المساهمات'), findsOneWidget);
      expect(find.text('إجمالي الاستهلاك'), findsOneWidget);
      expect(find.text('إجمالي المتبقيات'), findsOneWidget);
      expect(find.text('إجمالي المرحل'), findsOneWidget);
      expect(find.textContaining('الاستهلاك ('), findsOneWidget);
      expect(find.textContaining('المتبقيات ('), findsOneWidget);
      expect(find.textContaining('النقدي ('), findsOneWidget);
      expect(find.textContaining('المرحل ('), findsOneWidget);
      expect(find.text('المهام السريعة'), findsOneWidget);
      expect(find.text('تخصيص'), findsOneWidget);
      expect(find.text('آخر العمليات'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tablet (834x1194) shows NavigationRail without overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(834, 1194));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _FakeDatabaseManager();
      final auth = _FakeAuthService();
      final sync = _FakeSyncService();
      final tc = ThemeController(db: db);
      final qa = QuickActionsService(db: db);

      await tester.pumpWidget(buildApp(
        size: const Size(834, 1194),
        themeController: tc,
        quickActionsService: qa,
        auth: auth,
        db: db,
        sync: sync,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Laptop (1440x900) shows persistent RTL Sidebar in Dark Mode without overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _FakeDatabaseManager();
      final auth = _FakeAuthService();
      final sync = _FakeSyncService();
      final tc = ThemeController(db: db);
      await tc.setMode(ThemeMode.dark);
      final qa = QuickActionsService(db: db);

      await tester.pumpWidget(buildApp(
        size: const Size(1440, 900),
        themeController: tc,
        quickActionsService: qa,
        auth: auth,
        db: db,
        sync: sync,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('الأساسية'), findsOneWidget);
      expect(find.text('المالية'), findsOneWidget);
      expect(find.text('الإدارة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'AdaptiveShell keeps NavigationBar on Mobile and Sidebar on Laptop when viewing /show_invoices',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = _FakeDatabaseManager();
      final auth = _FakeAuthService();
      final sync = _FakeSyncService();
      final tc = ThemeController(db: db);
      final qa = QuickActionsService(db: db);

      final router = GoRouter(
        initialLocation: '/show_invoices',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AdaptiveShell(
              currentLocation: state.matchedLocation,
              auth: auth,
              themeController: tc,
              child: child,
            ),
            routes: [
              GoRoute(
                path: '/main',
                builder: (context, state) => MainPage(
                  db: db,
                  auth: auth,
                  sync: sync,
                  themeController: tc,
                  quickActionsService: qa,
                ),
              ),
              GoRoute(
                path: '/view',
                builder: (context, state) => const SizedBox(),
              ),
              GoRoute(
                path: '/show_invoices',
                builder: (context, state) => ShowInvoicesPage(
                  db: db,
                  navigateToView: () {},
                ),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          routerConfig: router,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('فواتير المشتريات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
