import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'core/navigation/smooth_page_transitions.dart';
import 'core/widgets/adaptive_shell.dart';
import 'firebase_options.dart';
import 'pages/auth/login_page.dart';
import 'pages/auth/register_page.dart';
import 'pages/database_page.dart';
import 'pages/distribute_expenses.dart';
import 'pages/drink_page.dart';
import 'pages/end_month_page/end_month_page.dart';
import 'pages/input_page.dart';
import 'pages/input_purchases.dart';
import 'pages/input_subscribers.dart';
import 'pages/main_page.dart';
import 'pages/manage_records.dart';
import 'pages/meal_page.dart';
import 'pages/member_payments/pages/payments_management_page.dart';
import 'pages/reports_page/reports_page.dart';
import 'pages/settings_page.dart';
import 'pages/show_expenses.dart';
import 'pages/show_subscribers.dart';
import 'pages/transfer_to_misc_page.dart';
import 'pages/view_page.dart';
import 'pages/invoices/show_invoices.dart';
import 'services/auth_service.dart';
import 'services/quick_actions_service.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'utils/database.dart';
import 'utils/platform_database.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initPlatformDatabase();

  if (DefaultFirebaseOptions.isConfigured) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((record) {
    debugPrint('${record.level.name}: ${record.time}: ${record.message}');
  });

  final auth = AuthService();
  await auth.ensureInitialized();
  final db = DatabaseManager();
  final sync = SyncService();

  await _bootstrapUserDatabase(auth, db, sync);

  final themeController = ThemeController(db: db);
  final quickActionsService = QuickActionsService(db: db);
  await Future.wait([
    themeController.load(),
    quickActionsService.load(),
  ]);

  runApp(ExpensesApp(
    db: db,
    auth: auth,
    sync: sync,
    themeController: themeController,
    quickActionsService: quickActionsService,
  ));
}

Future<void> _bootstrapUserDatabase(
  AuthService auth,
  DatabaseManager db,
  SyncService sync,
) async {
  final uid = auth.userId;
  await db.setUserId(uid);
  await db.initializeDatabase();
}

class ExpensesApp extends StatefulWidget {
  const ExpensesApp({
    super.key,
    required this.db,
    required this.auth,
    required this.sync,
    required this.themeController,
    required this.quickActionsService,
  });

  final DatabaseManager db;
  final AuthService auth;
  final SyncService sync;
  final ThemeController themeController;
  final QuickActionsService quickActionsService;

  @override
  State<ExpensesApp> createState() => _ExpensesAppState();
}

class _ExpensesAppState extends State<ExpensesApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_onAuthChanged);
    _router = _buildRouter();
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  Future<void> _onAuthChanged() async {
    final uid = widget.auth.userId;

    // If we're just toggling loading state, only refresh the router.
    if (widget.auth.isLoadingPermissions) {
      _router.refresh();
      return;
    }

    await widget.db.setUserId(uid);
    await widget.db.initializeDatabase();
    await Future.wait([
      widget.themeController.load(),
      widget.quickActionsService.load(),
    ]);

    // Refresh the UI IMMEDIATELY so the loading circle disappears.
    _router.refresh();
  }

  GoRouter _buildRouter() {
    final db = widget.db;
    final auth = widget.auth;

    final firebaseEnabled = DefaultFirebaseOptions.isConfigured;

    return GoRouter(
      initialLocation: !firebaseEnabled || auth.isLoggedIn ? '/main' : '/login',
      refreshListenable: auth,
      redirect: (context, state) {
        if (!firebaseEnabled) {
          return null;
        }
        final loggedIn = auth.isLoggedIn;
        final loc = state.matchedLocation;
        final onAuth = loc == '/login' || loc == '/register';
        if (!loggedIn && !onAuth) return '/login';
        if (loggedIn && onAuth) return '/main';
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          pageBuilder: (context, state) => buildSmoothTransitionPage(
            key: state.pageKey,
            child: LoginPage(auth: auth),
          ),
        ),
        GoRoute(
          path: '/register',
          pageBuilder: (context, state) => buildSmoothTransitionPage(
            key: state.pageKey,
            child: RegisterPage(auth: auth),
          ),
        ),
        ShellRoute(
          builder: (context, state, child) => AdaptiveShell(
            currentLocation: state.matchedLocation,
            auth: auth,
            themeController: widget.themeController,
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/main',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: MainScreen(
                  db: db,
                  auth: auth,
                  sync: widget.sync,
                  themeController: widget.themeController,
                  quickActionsService: widget.quickActionsService,
                ),
              ),
            ),
            GoRoute(
              path: '/input',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: InputPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/view',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: ViewPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/distribute_expenses',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: DistributeExpensesPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/payments',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: PaymentsManagementPage(db: db),
              ),
            ),
            GoRoute(
              path: '/reports',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: ReportsPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/end_month',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: EndMonthPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/database',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: DatabasePage(
                  db: db,
                  auth: auth,
                  sync: widget.sync,
                  navigateToMain: () => context.go('/main'),
                ),
              ),
            ),
            GoRoute(
              path: '/settings',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: SettingsPage(
                  auth: auth,
                  themeController: widget.themeController,
                  quickActionsService: widget.quickActionsService,
                ),
              ),
            ),
            GoRoute(
              path: '/manage_records',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: ManageRecordsPage(
                  db: db,
                  navigateToMain: () => context.go('/main'),
                ),
              ),
            ),
            GoRoute(
              path: '/input_subscribers',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: InputSubscribersPage(
                  db: db,
                  navigateToInput: () => context.replace('/input'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/input_purchases',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: InputPurchasesPage(
                  db: db,
                  navigateToInput: () => context.replace('/input'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/show_subscribers',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: ShowSubscribersPage(
                  db: db,
                  navigateToView: () => context.go('/view'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/show_invoices',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: ShowInvoicesPage(
                  db: db,
                  navigateToView: () => context.go('/view'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/show_expenses',
              pageBuilder: (context, state) {
                final extra = state.extra as Map<String, dynamic>? ?? {};
                final bool isMiscellaneous =
                    extra['isMiscellaneous'] as bool? ?? false;
                return buildSmoothTransitionPage(
                  key: state.pageKey,
                  child: ShowExpensesPage(
                    db: db,
                    navigateToView: () => context.go('/view'),
                    backgroundImagePath: 'assets/3.jpg',
                    isMiscellaneous: isMiscellaneous,
                  ),
                );
              },
            ),
            GoRoute(
              path: '/drink',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: DrinkPage(
                  db: db,
                  navigateToDistribute_expenses: () =>
                      context.go('/distribute_expenses'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/meal',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: MealPage(
                  db: db,
                  navigateToDistribute_expenses: () =>
                      context.go('/distribute_expenses'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
            GoRoute(
              path: '/add_misc',
              pageBuilder: (context, state) => buildSmoothTransitionPage(
                key: state.pageKey,
                child: TransferToMiscPage(
                  db: db,
                  navigateToDistributeExpenses: () =>
                      context.go('/distribute_expenses'),
                  backgroundImagePath: 'assets/3.jpg',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.themeController,
      builder: (context, _) {
        return MaterialApp.router(
          title: 'برنامج توزيع المصاريف',
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: widget.themeController.mode,
          routerConfig: _router,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

class MainScreen extends StatelessWidget {
  final DatabaseManager db;
  final AuthService auth;
  final SyncService sync;
  final ThemeController? themeController;
  final QuickActionsService? quickActionsService;

  const MainScreen({
    super.key,
    required this.db,
    required this.auth,
    required this.sync,
    this.themeController,
    this.quickActionsService,
  });

  @override
  Widget build(BuildContext context) {
    return MainPage(
      db: db,
      auth: auth,
      sync: sync,
      themeController: themeController,
      quickActionsService: quickActionsService,
    );
  }
}
