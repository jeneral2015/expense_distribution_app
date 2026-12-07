import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../core/utils/formatters.dart';
import '../core/widgets/adaptive_shell.dart';
import '../core/widgets/ambient_background.dart';
import '../core/widgets/fintech_components.dart';
import '../core/widgets/glass_surface.dart';
import '../core/widgets/quick_actions_customizer.dart';
import '../services/auth_service.dart';
import '../services/dashboard_stats_service.dart';
import '../services/quick_actions_service.dart';
import '../services/sync_service.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import '../utils/database.dart';
import '../utils/platform_utils.dart';

class MainPage extends StatefulWidget {
  final DatabaseManager db;
  final AuthService auth;
  final SyncService sync;
  final ThemeController? themeController;
  final QuickActionsService? quickActionsService;

  const MainPage({
    super.key,
    required this.db,
    required this.auth,
    required this.sync,
    this.themeController,
    this.quickActionsService,
  });

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  late final DashboardStatsService _statsService;
  late final QuickActionsService _quickActions;
  late final bool _ownsQuickActions;

  DashboardStats _stats = DashboardStats.empty;
  bool _loadingStats = true;
  CloudSyncStatus? _syncStatus;
  bool _checkingSync = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _statsService = DashboardStatsService(widget.db);
    _ownsQuickActions = widget.quickActionsService == null;
    _quickActions =
        widget.quickActionsService ?? QuickActionsService(db: widget.db);
    widget.sync.addListener(_onSyncChanged);
    _loadAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.sync.removeListener(_onSyncChanged);
    if (_ownsQuickActions) {
      _quickActions.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSync();
      _loadStats();
    }
  }

  void _onSyncChanged() {
    if (mounted) {
      _checkSync();
      _loadStats();
    }
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadStats(),
      _checkSync(),
      if (_ownsQuickActions) _quickActions.load(),
    ]);
  }

  Future<void> _loadStats() async {
    final stats = await _statsService.load();
    if (mounted) {
      setState(() {
        _stats = stats;
        _loadingStats = false;
      });
    }
  }

  Future<void> _checkSync() async {
    final uid = widget.auth.userId;
    if (uid == null || _checkingSync) return;
    setState(() => _checkingSync = true);
    try {
      final status = await widget.sync.checkCloudSyncStatus(uid, widget.db);
      if (mounted) {
        setState(() {
          _syncStatus = status;
          _checkingSync = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _checkingSync = false);
      }
    }
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.isUtc ? dt.toLocal() : dt;
    return DateFormat('yyyy/MM/dd – HH:mm').format(local);
  }

  void _showExitDialog(BuildContext context) {
    final sem = context.appColors;
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('تأكيد الإغلاق',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: sem.textPrimary)),
          content: const Text('هل تريد إغلاق التطبيق؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('لا'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: sem.danger,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                widget.db.close();
                Navigator.pop(context);
                if (kIsWeb) return;
                exitApp();
              },
              child: const Text('نعم'),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context) {
    final sem = context.appColors;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final isNewer = _syncStatus?.isCloudNewer == true;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: Dialog(
                backgroundColor: sem.surfaceCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                insetPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: (isNewer ? sem.warning : sem.success)
                                        .withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isNewer
                                        ? Icons.notifications_active_rounded
                                        : Icons.notifications_none_rounded,
                                    color: isNewer ? sem.warning : sem.success,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'التنبيهات والإشعارات',
                                  style: TextStyle(
                                    color: sem.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: _checkingSync
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : Icon(Icons.refresh,
                                          color: sem.textMuted),
                                  tooltip: 'إعادة الفحص',
                                  onPressed: _checkingSync
                                      ? null
                                      : () async {
                                          await _checkSync();
                                          setSheetState(() {});
                                        },
                                ),
                                IconButton(
                                  icon: Icon(Icons.close, color: sem.textMuted),
                                  tooltip: 'إغلاق',
                                  onPressed: () => Navigator.pop(sheetContext),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (isNewer)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: sem.surfaceSubtle,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: sem.warning.withValues(alpha: 0.45),
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.cloud_download_rounded,
                                        color: sem.warning, size: 24),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _syncStatus?.isLocalEmpty == true
                                            ? 'قاعدة بيانات سحابية متوفرة للتنزيل!'
                                            : 'تحديث جديد متوفر في السحابة!',
                                        style: TextStyle(
                                          color: sem.textPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _syncStatus?.isLocalEmpty == true
                                      ? 'توجد قاعدة بيانات على السحابة بينما لا توجد بيانات محلية على هذا الجهاز حالياً.'
                                      : 'قاعدة البيانات الموجودة في السحابة أحدث من قاعدة البيانات المحلية الحالية على هذا الجهاز.',
                                  style: TextStyle(
                                    color: sem.textMuted,
                                    fontSize: 13,
                                    fontFamily: 'Cairo',
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: sem.surfaceCard,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: sem.border),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('توقيت السحابة:',
                                              style: TextStyle(
                                                  color: sem.warning,
                                                  fontSize: 12,
                                                  fontFamily: 'Cairo')),
                                          Text(
                                            _syncStatus!.remoteTime != null
                                                ? _formatDateTime(
                                                    _syncStatus!.remoteTime!)
                                                : 'غير محدد',
                                            style: TextStyle(
                                                color: sem.textPrimary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'Cairo'),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('توقيت النسخة المحلية:',
                                              style: TextStyle(
                                                  color: sem.textMuted,
                                                  fontSize: 12,
                                                  fontFamily: 'Cairo')),
                                          Text(
                                            _syncStatus?.isLocalEmpty == true ||
                                                    _syncStatus?.localTime ==
                                                        null
                                                ? 'لا توجد بيانات محلية'
                                                : _formatDateTime(
                                                    _syncStatus!.localTime!),
                                            style: TextStyle(
                                                color: sem.textMuted,
                                                fontSize: 12,
                                                fontFamily: 'Cairo'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: () async {
                                      Navigator.pop(sheetContext);
                                      await context.push('/database');
                                      if (mounted) _checkSync();
                                    },
                                    icon: const Icon(Icons.storage_rounded,
                                        size: 20),
                                    label: const Text(
                                      'الانتقال إلى صفحة قاعدة البيانات',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo'),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                                vertical: 24, horizontal: 16),
                            decoration: BoxDecoration(
                              color: sem.surfaceSubtle,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: sem.success.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: sem.success,
                                    size: 36,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'لا توجد تنبيهات جديدة',
                                  style: TextStyle(
                                    color: sem.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'قاعدة البيانات المحلية محدثة ومتطابقة مع السحابة.',
                                  style: TextStyle(
                                    color: sem.textMuted,
                                    fontSize: 13,
                                    fontFamily: 'Cairo',
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([widget.auth, _quickActions]),
      builder: (context, _) {
        if (widget.auth.isLoadingPermissions) {
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final isCloudNewer = _syncStatus?.isCloudNewer == true;
        final activeActions = _quickActions.activeActions(widget.auth);
        // داخل الـAdaptiveShell ترسم القشرة الخلفية المتدرّجة، فلا نعيد رسمها.
        final inShell = AdaptiveShellScope.of(context);

        final pageContent = SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final horizontalPad = width >= 900 ? 32.0 : 18.0;

              return RefreshIndicator(
                onRefresh: _loadAll,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1040),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                horizontalPad, 16, horizontalPad, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildHeader(context, isCloudNewer, width),
                                const SizedBox(height: 20),
                                _buildHeroCard(context, isCloudNewer),
                                const SizedBox(height: 26),
                                _buildQuickActionsHeader(context, sem),
                                const SizedBox(height: 12),
                                _buildQuickActionsGrid(
                                  context,
                                  activeActions,
                                  width,
                                  sem,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _showExitDialog(context);
          },
          child: Scaffold(
            backgroundColor:
                inShell ? Colors.transparent : theme.scaffoldBackgroundColor,
            body: inShell ? pageContent : AmbientBackground(child: pageContent),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool isCloudNewer, double width) {
    final sem = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showMobileUtilities = width < 600;

    return GlassSurface(
      isDark: isDark,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            child: Icon(
              widget.auth.isSubAccount
                  ? Icons.person_outline_rounded
                  : Icons.admin_panel_settings_outlined,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مرحباً، ${widget.auth.displayLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                Text(
                  'برنامج توزيع المصاريف',
                  style: TextStyle(
                    color: sem.textMuted,
                    fontSize: 12,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
          if (widget.themeController != null && showMobileUtilities)
            IconButton(
              onPressed: () => widget.themeController!
                  .toggleLightDark(Theme.of(context).brightness),
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: sem.textPrimary,
              ),
              tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
            ),
          if (isCloudNewer)
            _PulsingNotificationBadge(
              child: IconButton(
                icon: Icon(Icons.notifications_active_rounded,
                    color: sem.warning),
                onPressed: () => _showNotificationsDialog(context),
                tooltip: 'يوجد تحديث سحابي جديد',
              ),
            )
          else
            IconButton(
              icon: Icon(Icons.notifications_none_rounded,
                  color: sem.textPrimary),
              onPressed: () => _showNotificationsDialog(context),
              tooltip: 'الإشعارات',
            ),
          if (showMobileUtilities)
            IconButton(
              icon: Icon(Icons.logout_rounded, color: sem.textMuted),
              onPressed: () async {
                await widget.auth.signOut();
                if (context.mounted) context.go('/login');
              },
              tooltip: 'تسجيل خروج',
            ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context, bool isCloudNewer) {
    final sem = context.appColors;

    return HeroBalanceCard(
      title: 'الرصيد النقدي المتبقي',
      primaryValue: _loadingStats
          ? '...'
          : '${Formatters.formatNum(_stats.availableCash)} ج.م',
      contributionsValue: _loadingStats
          ? '...'
          : '${Formatters.formatNum(_stats.totalContributions)} ج.م',
      consumptionValue: _loadingStats
          ? '...'
          : '${Formatters.formatNum(_stats.actualConsumption)} ج.م',
      remainingValue: _loadingStats
          ? '...'
          : '${Formatters.formatNum(_stats.remainingInventory)} ج.م',
      carriedOverValue: _loadingStats
          ? '...'
          : '${Formatters.formatNum(_stats.unpaidCarriedOver)} ج.م',
      subscribersText:
          _loadingStats ? '...' : '${_stats.subscribersCount} مشترك نشط',
      consumptionAmount: _loadingStats ? 0.0 : _stats.actualConsumption,
      remainingAmount: _loadingStats ? 0.0 : _stats.remainingInventory,
      cashAmount: _loadingStats ? 0.0 : _stats.availableCash,
      carriedOverAmount: _loadingStats ? 0.0 : _stats.unpaidCarriedOver,
      trailingBadge: StatusBadge(
        label: isCloudNewer ? 'تحديث متاح' : 'متزامن',
        icon: isCloudNewer
            ? Icons.cloud_download_outlined
            : Icons.cloud_done_outlined,
        color: isCloudNewer ? sem.warning : sem.success,
      ),
    );
  }

  Widget _buildQuickActionsHeader(BuildContext context, AppSemanticColors sem) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'المهام السريعة',
                style: TextStyle(
                  color: sem.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              Text(
                'اختصاراتك المخصصة للوصول السريع',
                style: TextStyle(
                  color: sem.textMuted,
                  fontSize: 12,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => showQuickActionsCustomizer(
            context: context,
            service: _quickActions,
            auth: widget.auth,
          ),
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('تخصيص'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsGrid(
    BuildContext context,
    List<QuickActionItem> actions,
    double width,
    AppSemanticColors sem,
  ) {
    if (actions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sem.border),
        ),
        child: Column(
          children: [
            Icon(Icons.touch_app_outlined, size: 36, color: sem.textMuted),
            const SizedBox(height: 10),
            Text(
              'لم يتم اختيار مهام سريعة للعرض',
              style: TextStyle(
                color: sem.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يمكنك اختيار المهام التي تستخدمها يومياً لتظهر هنا.',
              style: TextStyle(
                color: sem.textMuted,
                fontSize: 12.5,
                fontFamily: 'Cairo',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => showQuickActionsCustomizer(
                context: context,
                service: _quickActions,
                auth: widget.auth,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('اختيار المهام السريعة'),
            ),
          ],
        ),
      );
    }

    const spacing = 12.0;
    final double cardWidth = width < 370
        ? 144.0
        : width < 600
            ? 162.0
            : 178.0;

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (int i = 0; i < actions.length; i++)
            _StaggeredEntrance(
              index: i,
              child: SizedBox(
                width: cardWidth,
                child: QuickActionTile(
                  title: actions[i].title,
                  subtitle: actions[i].subtitle,
                  icon: actions[i].icon,
                  color: actions[i].color,
                  onTap: () => _openAction(context, actions[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openAction(BuildContext context, QuickActionItem item) {
    if (item.extra != null) {
      context.push(item.route, extra: item.extra);
    } else {
      context.go(item.route);
    }
  }
}

class _PulsingNotificationBadge extends StatefulWidget {
  final Widget child;

  const _PulsingNotificationBadge({required this.child});

  @override
  State<_PulsingNotificationBadge> createState() =>
      _PulsingNotificationBadgeState();
}

class _PulsingNotificationBadgeState extends State<_PulsingNotificationBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.3).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned(
          top: 8,
          right: 8,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Opacity(
                  opacity: _opacityAnimation.value,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.warning.withValues(alpha: 0.7),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StaggeredEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const _StaggeredEntrance({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final delayMs = (index * 45).clamp(0, 270);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 240 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1.0 - value) * 10),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
