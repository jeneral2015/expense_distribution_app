import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../utils/database.dart';
import '../utils/platform_utils.dart';

import '../theme/app_colors.dart';

class MainPage extends StatelessWidget {
  final DatabaseManager db;
  final AuthService auth;
  final SyncService sync;

  const MainPage({
    super.key,
    required this.db,
    required this.auth,
    required this.sync,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (auth.isLoadingPermissions) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.headerDarkTeal),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              _showExitDialog(context);
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;

                // Determine Header Height based on screen width/height
                final double headerHeight = width < 600 ? 120 : 100;

                return Stack(
                  children: [
                    // 1. Fixed Background
                    Positioned.fill(
                      child: CustomPaint(painter: BackgroundPainter()),
                    ),

                    // 2. Scrollable Content
                    Positioned.fill(
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(height: headerHeight + 4),
                          ),

                          // Top Title Area
                          SliverToBoxAdapter(
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1000),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: width * 0.05),
                                  child: _MainIllustrationAndTitle(),
                                ),
                              ),
                            ),
                          ),

                          // Flexible Middle Area: Buttons centered between Title and Close Button
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1000),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: width * 0.05),
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const SizedBox.shrink(),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        child: _ResponsiveFeatureGrid(
                                            width: width, auth: auth),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            bottom: 24, top: 12),
                                        child: SafeArea(
                                          top: false,
                                          child: Center(
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minWidth: 180,
                                                maxWidth: 240,
                                              ),
                                              child: ElevatedButton.icon(
                                                onPressed: () =>
                                                    _showExitDialog(context),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      AppColors.closeButtonRed,
                                                  foregroundColor: Colors.white,
                                                  elevation: 3,
                                                  shadowColor: AppColors
                                                      .closeButtonRed
                                                      .withValues(alpha: 0.35),
                                                  minimumSize:
                                                      const Size(180, 46),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 20,
                                                    vertical: 10,
                                                  ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                  Icons
                                                      .power_settings_new_rounded,
                                                  size: 20,
                                                ),
                                                label: const Text(
                                                  'إغلاق التطبيق',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    height: 1.2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 3. Fixed Sticky Header
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ClipPath(
                        clipper: HeaderWaveClipper(),
                        child: Container(
                          height: headerHeight,
                          color: AppColors.headerDarkTeal,
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: width * 0.05,
                                vertical: 10,
                              ),
                              child: _TopBar(auth: auth, db: db, sync: sync),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showExitDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('تأكيد الإغلاق',
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: const Text('هل تريد إغلاق التطبيق؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('لا'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.closeButtonRed,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                db.close();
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

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.35).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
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
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.redAccent.withValues(alpha: 0.8),
                          blurRadius: 6,
                          spreadRadius: 2,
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

class _TopBar extends StatefulWidget {
  const _TopBar({
    required this.auth,
    required this.db,
    required this.sync,
  });

  final AuthService auth;
  final DatabaseManager db;
  final SyncService sync;

  @override
  State<_TopBar> createState() => _TopBarState();
}

class _TopBarState extends State<_TopBar> with WidgetsBindingObserver {
  CloudSyncStatus? _syncStatus;
  bool _checkingSync = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sync.addListener(_onSyncChanged);
    _checkSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.sync.removeListener(_onSyncChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSync();
    }
  }

  void _onSyncChanged() {
    if (mounted) {
      _checkSync();
    }
  }

  Future<void> _checkSync() async {
    final uid = widget.auth.userId;
    if (uid == null) return;
    if (_checkingSync) return;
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

  void _showNotificationsDialog(BuildContext context) {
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
                backgroundColor: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                insetPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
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
                                color: isNewer
                                    ? Colors.amber.withValues(alpha: 0.15)
                                    : Colors.green.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isNewer
                                    ? Icons.notifications_active_rounded
                                    : Icons.notifications_none_rounded,
                                color: isNewer
                                    ? Colors.amberAccent
                                    : Colors.greenAccent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'التنبيهات والإشعارات',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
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
                                        strokeWidth: 2,
                                        color: Colors.white70,
                                      ),
                                    )
                                  : const Icon(Icons.refresh,
                                      color: Colors.white70),
                              tooltip: 'إعادة الفحص',
                              onPressed: _checkingSync
                                  ? null
                                  : () async {
                                      await _checkSync();
                                      setSheetState(() {});
                                    },
                            ),
                            IconButton(
                              icon: const Icon(Icons.close,
                                  color: Colors.white54),
                              tooltip: 'إغلاق',
                              onPressed: () => Navigator.pop(sheetContext),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (isNewer) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.4),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.cloud_download_rounded,
                                    color: Colors.amberAccent,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _syncStatus?.isLocalEmpty == true
                                        ? 'قاعدة بيانات سحابية متوفرة للتنزيل!'
                                        : 'تحديث جديد متوفر في السحابة!',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _syncStatus?.isLocalEmpty == true
                                  ? 'توجد قاعدة بيانات على السحابة بينما لا توجد بيانات محلية على هذا الجهاز حالياً.'
                                  : 'قاعدة البيانات الموجودة في السحابة أحدث من قاعدة البيانات المحلية الحالية على هذا الجهاز.',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'توقيت السحابة:',
                                        style: TextStyle(
                                          color: Colors.amberAccent,
                                          fontSize: 12,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      Text(
                                        _syncStatus!.remoteTime != null
                                            ? _formatDateTime(
                                                _syncStatus!.remoteTime!)
                                            : 'غير محدد',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'توقيت النسخة المحلية:',
                                        style: TextStyle(
                                          color: Colors.white60,
                                          fontSize: 12,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      Text(
                                        _syncStatus?.isLocalEmpty == true ||
                                                _syncStatus?.localTime == null
                                            ? 'لا توجد بيانات محلية'
                                            : _formatDateTime(
                                                _syncStatus!.localTime!),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontFamily: 'Cairo',
                                        ),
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
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 12, horizontal: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () async {
                                  Navigator.pop(sheetContext);
                                  await context.push('/database');
                                  if (mounted) {
                                    _checkSync();
                                  }
                                },
                                icon:
                                    const Icon(Icons.storage_rounded, size: 20),
                                label: const Text(
                                  'الانتقال إلى صفحة قاعدة البيانات',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 24, horizontal: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                    Colors.greenAccent.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_circle_outline_rounded,
                                color: Colors.greenAccent,
                                size: 36,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'لا توجد تنبيهات جديدة',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'قاعدة البيانات المحلية محدثة ومتطابقة مع السحابة.',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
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
    final isCloudNewer = _syncStatus?.isCloudNewer == true;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left side icons (Settings, Logout, Notifications)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.settings_outlined,
                  color: Colors.white, size: 24),
              onPressed: () => context.push('/settings'),
              tooltip: 'الإعدادات',
            ),
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white, size: 24),
              onPressed: () async {
                await widget.auth.signOut();
                if (context.mounted) {
                  context.go('/');
                }
              },
              tooltip: 'تسجيل خروج',
            ),
            if (isCloudNewer)
              _PulsingNotificationBadge(
                child: IconButton(
                  icon: const Icon(
                    Icons.notifications_active_rounded,
                    color: Colors.amberAccent,
                    size: 24,
                  ),
                  onPressed: () => _showNotificationsDialog(context),
                  tooltip: _syncStatus?.isLocalEmpty == true
                      ? 'توجد قاعدة بيانات سحابية متوفرة للتنزيل'
                      : 'يوجد تحديث سحابي جديد',
                ),
              )
            else
              IconButton(
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                onPressed: () => _showNotificationsDialog(context),
                tooltip: 'الإشعارات',
              ),
          ],
        ),

        // Right side (Avatar + Email)
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.auth.displayLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'مرحباً بك في تطبيق إدارة المصاريف',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                      textDirection: TextDirection.rtl,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CircleAvatar(
                radius: 18,
                backgroundColor: Colors.white.withValues(alpha: 0.9),
                child: Icon(
                  widget.auth.isSubAccount
                      ? Icons.person_outline
                      : Icons.admin_panel_settings_outlined,
                  color: AppColors.headerDarkTeal,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MainIllustrationAndTitle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Wallet Illustration Container
        Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(10),
          child: Center(
            child: Image.asset(
              'assets/app_icon.png',
              width: 54,
              height: 54,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Titles
        const Text(
          'برنامج توزيع المصاريف',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _ResponsiveFeatureGrid extends StatelessWidget {
  final double width;
  final AuthService auth;
  const _ResponsiveFeatureGrid({required this.width, required this.auth});

  @override
  Widget build(BuildContext context) {
    // حجم مستطيل أنيق ومتجاوب للأزرار على مختلف مقاسات الشاشات
    final double cardWidth = width < 370 ? 150 : 166;
    final double cardHeight = width < 370 ? 86 : 92;

    final List<Widget> cards = [];

    if (auth.canAccessPage('page_input')) {
      cards.add(_MenuCard(
        title: 'إدخال البيانات',
        subtitle: 'مشاركة ومشتريات',
        icon: Icons.edit_document,
        color: const Color(0xFF3B82F6),
        onTap: () => context.go('/input'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_view')) {
      cards.add(_MenuCard(
        title: 'عرض وبحث',
        subtitle: 'سجلات ومتابعة',
        icon: Icons.manage_search_rounded,
        color: const Color(0xFF10B981),
        onTap: () => context.go('/view'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_distribute')) {
      cards.add(_MenuCard(
        title: 'توزيع المصروفات',
        subtitle: 'وجبات ومشتريات',
        icon: Icons.restaurant_rounded,
        color: const Color(0xFFF97316),
        onTap: () => context.go('/distribute_expenses'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_payments')) {
      cards.add(_MenuCard(
        title: 'سداد المشتركين',
        subtitle: 'تحصيل وترحيل',
        icon: Icons.payments_rounded,
        color: const Color(0xFF0D9488),
        onTap: () => context.go('/payments'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_reports')) {
      cards.add(_MenuCard(
        title: 'التقارير',
        subtitle: 'حالية وأرشيف',
        icon: Icons.bar_chart_rounded,
        color: const Color(0xFF8B5CF6),
        onTap: () => context.go('/reports'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_end_month')) {
      cards.add(_MenuCard(
        title: 'تقفيل الشهر',
        subtitle: 'أرشفة وتنزيلات',
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFFEF4444),
        onTap: () => context.go('/end_month'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    if (auth.canAccessPage('page_database')) {
      cards.add(_MenuCard(
        title: 'قاعدة البيانات',
        subtitle: 'نسخ احتياطي ومزامنة',
        icon: Icons.dns_rounded,
        color: const Color(0xFF14B8A6),
        onTap: () => context.go('/database'),
        cardWidth: cardWidth,
        cardHeight: cardHeight,
      ));
    }

    // توزيع في المنتصف تماماً حتى إذا تبقت بطاقة واحدة في السطر
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 14,
        children: cards,
      ),
    );
  }
}

class _MenuCard extends StatefulWidget {
  const _MenuCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.cardWidth = 166,
    this.cardHeight = 92,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final double cardWidth;
  final double cardHeight;

  @override
  State<_MenuCard> createState() => _MenuCardState();
}

class _MenuCardState extends State<_MenuCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    const goldColor = Color(0xFFD4AF37);
    const lightGoldBorder = Color(0xFFE2C875);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: widget.cardWidth,
        height: widget.cardHeight,
        transform: Matrix4.identity()..translate(0.0, _isHovered ? -3.0 : 0.0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _isHovered
                ? [
                    Colors.white,
                    const Color(0xFFFFFDF5),
                    const Color(0xFFFAF3DB),
                  ]
                : [
                    Colors.white,
                    const Color(0xFFFFFDF8),
                    const Color(0xFFF8F5EB),
                  ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                _isHovered ? goldColor : lightGoldBorder.withValues(alpha: 0.7),
            width: _isHovered ? 1.7 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: goldColor.withValues(alpha: _isHovered ? 0.35 : 0.14),
              blurRadius: _isHovered ? 12 : 6,
              offset: Offset(0, _isHovered ? 4 : 2),
              spreadRadius: _isHovered ? 1 : 0,
            ),
            BoxShadow(
              color: widget.color.withValues(alpha: _isHovered ? 0.12 : 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(14),
            hoverColor: goldColor.withValues(alpha: 0.06),
            splashColor: goldColor.withValues(alpha: 0.14),
            highlightColor: widget.color.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icon Circle with Golden Ring
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            goldColor.withValues(alpha: _isHovered ? 0.8 : 0.4),
                        width: 1.1,
                      ),
                    ),
                    child: Icon(widget.icon, color: widget.color, size: 20),
                  ),
                  const SizedBox(height: 3),
                  // Title: بخط أكبر ومقيّد بسطر واحد دون تخطي الحواف
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.title,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  // Subtitle: بخط أوضح ومقيّد بسطر واحد
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.subtitle,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
