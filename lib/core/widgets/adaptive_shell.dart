import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import 'ambient_background.dart';
import 'glass_surface.dart';

class NavDestinationItem {
  final String route;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String? permissionKey;
  final String group;

  const NavDestinationItem({
    required this.route,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.group,
    this.permissionKey,
  });
}

/// Inherited marker so child scaffolds know they are hosted inside [AdaptiveShell].
class AdaptiveShellScope extends InheritedWidget {
  const AdaptiveShellScope({super.key, required super.child});

  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AdaptiveShellScope>() !=
        null;
  }

  @override
  bool updateShouldNotify(covariant AdaptiveShellScope oldWidget) => false;
}

/// Responsive navigation shell adapting to Mobile (<600), Tablet (600-1023),
/// and Laptop/Desktop (>=1024) using [LayoutBuilder].
class AdaptiveShell extends StatelessWidget {
  final Widget child;
  final String currentLocation;
  final AuthService auth;
  final ThemeController themeController;

  const AdaptiveShell({
    super.key,
    required this.child,
    required this.currentLocation,
    required this.auth,
    required this.themeController,
  });

  static const List<NavDestinationItem> allDestinations = [
    NavDestinationItem(
      route: '/main',
      label: 'الرئيسية',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      group: 'الأساسية',
    ),
    NavDestinationItem(
      route: '/input',
      label: 'إدخال البيانات',
      icon: Icons.edit_document,
      selectedIcon: Icons.edit_document,
      permissionKey: 'page_input',
      group: 'الأساسية',
    ),
    NavDestinationItem(
      route: '/distribute_expenses',
      label: 'توزيع المصروفات',
      icon: Icons.restaurant_outlined,
      selectedIcon: Icons.restaurant_rounded,
      permissionKey: 'page_distribute',
      group: 'الأساسية',
    ),
    NavDestinationItem(
      route: '/view',
      label: 'عرض وبحث',
      icon: Icons.manage_search_outlined,
      selectedIcon: Icons.manage_search_rounded,
      permissionKey: 'page_view',
      group: 'المالية',
    ),
    NavDestinationItem(
      route: '/payments',
      label: 'سداد المشتركين',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments_rounded,
      permissionKey: 'page_payments',
      group: 'المالية',
    ),
    NavDestinationItem(
      route: '/reports',
      label: 'التقارير',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
      permissionKey: 'page_reports',
      group: 'المالية',
    ),
    NavDestinationItem(
      route: '/end_month',
      label: 'تقفيل الشهر',
      icon: Icons.event_available_outlined,
      selectedIcon: Icons.event_available_rounded,
      permissionKey: 'page_end_month',
      group: 'الإدارة',
    ),
    NavDestinationItem(
      route: '/database',
      label: 'قاعدة البيانات',
      icon: Icons.cloud_sync_outlined,
      selectedIcon: Icons.cloud_sync_rounded,
      permissionKey: 'page_database',
      group: 'الإدارة',
    ),
  ];

  List<NavDestinationItem> _permittedDestinations() {
    return allDestinations.where((d) {
      if (d.permissionKey == null) return true;
      return auth.canAccessPage(d.permissionKey!);
    }).toList();
  }

  static String _resolveParentRoute(String location) {
    switch (location) {
      case '/show_subscribers':
      case '/show_invoices':
      case '/show_expenses':
        return '/view';
      case '/input_subscribers':
      case '/input_purchases':
        return '/input';
      case '/drink':
      case '/meal':
      case '/add_misc':
        return '/distribute_expenses';
      default:
        return location;
    }
  }

  int _selectedIndex(List<NavDestinationItem> items) {
    final effective = _resolveParentRoute(currentLocation);
    final idx = items.indexWhere((d) => effective == d.route);
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([auth, themeController]),
      builder: (context, _) {
        final permitted = _permittedDestinations();
        return AdaptiveShellScope(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              if (width >= 1024) {
                return _buildDesktopLayout(context, permitted);
              }
              if (width >= 600) {
                return _buildTabletLayout(context, permitted);
              }
              return _buildMobileLayout(context, permitted);
            },
          ),
        );
      },
    );
  }

  Widget _buildDesktopLayout(
      BuildContext context, List<NavDestinationItem> permitted) {
    final sem = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groups = <String, List<NavDestinationItem>>{};
    for (final item in permitted) {
      groups.putIfAbsent(item.group, () => []).add(item);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        child: Row(
          children: [
            // Persistent RTL Sidebar on the right (start in RTL)
            Container(
              width: 260,
              decoration: BoxDecoration(
                color: sem.sidebarBg.withValues(alpha: isDark ? 0.60 : 0.55),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Image.asset('assets/app_icon.png',
                                fit: BoxFit.contain),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'برنامج توزيع المصاريف',
                              style: TextStyle(
                                color: sem.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                fontFamily: 'Cairo',
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: sem.border, height: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        children: [
                          for (final entry in groups.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                              child: Text(
                                entry.key,
                                style: TextStyle(
                                  color: sem.textMuted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            for (final item in entry.value)
                              _SidebarTile(
                                item: item,
                                selected:
                                    _resolveParentRoute(currentLocation) ==
                                        item.route,
                                onTap: () => context.go(item.route),
                              ),
                          ],
                        ],
                      ),
                    ),
                    Divider(color: sem.border, height: 1),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          _SidebarActionTile(
                            icon: Icons.settings_outlined,
                            label: 'الإعدادات',
                            selected: currentLocation == '/settings',
                            onTap: () => context.go('/settings'),
                          ),
                          const SizedBox(height: 4),
                          _SidebarActionTile(
                            icon: isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            label: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
                            onTap: () => themeController
                                .toggleLightDark(Theme.of(context).brightness),
                          ),
                          const SizedBox(height: 4),
                          _SidebarActionTile(
                            icon: Icons.logout_rounded,
                            label: 'تسجيل الخروج',
                            iconColor: sem.danger,
                            labelColor: sem.danger,
                            onTap: () async {
                              await auth.signOut();
                              if (context.mounted) context.go('/login');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: sem.border),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  Widget _buildTabletLayout(
      BuildContext context, List<NavDestinationItem> permitted) {
    final sem = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final railItems = permitted.take(6).toList();
    final idx = _selectedIndex(railItems);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: idx,
              onDestinationSelected: (i) => context.go(railItems[i].route),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Image.asset('assets/app_icon.png', fit: BoxFit.contain),
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined),
                          onPressed: () => themeController
                              .toggleLightDark(Theme.of(context).brightness),
                          tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
                        ),
                        IconButton(
                          icon: const Icon(Icons.settings_outlined),
                          onPressed: () => context.go('/settings'),
                          tooltip: 'الإعدادات',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              destinations: [
                for (final item in railItems)
                  NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: Text(item.label, maxLines: 1),
                  ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: sem.border),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
      BuildContext context, List<NavDestinationItem> permitted) {
    // Build 3 primary tabs + "المزيد" sheet for clean uncluttered mobile navigation
    final primaryTabs = <NavDestinationItem>[
      permitted.firstWhere((e) => e.route == '/main',
          orElse: () => allDestinations.first),
      if (auth.canAccessPage('page_input'))
        permitted.firstWhere((e) => e.route == '/input'),
      if (auth.canAccessPage('page_reports'))
        permitted.firstWhere((e) => e.route == '/reports'),
    ];

    final effectiveLoc = _resolveParentRoute(currentLocation);
    int selectedIdx =
        primaryTabs.indexWhere((element) => element.route == effectiveLoc);
    if (selectedIdx < 0) {
      // Highlight "المزيد" when on any secondary destination
      selectedIdx = primaryTabs.length;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // شفاف بالكامل مع extendBody حتى تمتد الخلفية المتدرجة خلف الفوتر
      // وحول شريط التنقل العائم بدل ظهور شريط لون مسطّح مقطوع.
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: AmbientBackground(child: child),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: GlassSurface(
          isDark: isDark,
          radius: 20,
          withShadow: true,
          // شفافية أعلى لشريط التنقل حتى تظهر خلفية التطبيق من خلاله.
          fillOpacity: isDark ? 0.55 : 0.62,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            elevation: 0,
            selectedIndex: selectedIdx,
            onDestinationSelected: (index) {
              if (index < primaryTabs.length) {
                context.go(primaryTabs[index].route);
              } else {
                _showMoreSheet(context, permitted);
              }
            },
            destinations: [
              for (final tab in primaryTabs)
                NavigationDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.selectedIcon),
                  label: tab.label,
                ),
              const NavigationDestination(
                icon: Icon(Icons.grid_view_rounded),
                selectedIcon: Icon(Icons.grid_view_rounded),
                label: 'المزيد',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreSheet(
      BuildContext context, List<NavDestinationItem> permitted) {
    final sem = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: sem.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sem.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'جميع الأقسام',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: sem.textPrimary,
                    fontFamily: 'Cairo',
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in permitted)
                        ListTile(
                          leading: Icon(
                            item.selectedIcon,
                            color: currentLocation == item.route
                                ? AppColors.primary
                                : sem.textMuted,
                          ),
                          title: Text(
                            item.label,
                            style: TextStyle(
                              fontWeight: currentLocation == item.route
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: sem.textPrimary,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded,
                              color: sem.textMuted),
                          onTap: () {
                            Navigator.pop(ctx);
                            context.go(item.route);
                          },
                        ),
                      Divider(color: sem.border),
                      ListTile(
                        leading:
                            Icon(Icons.settings_outlined, color: sem.textMuted),
                        title: Text(
                          'الإعدادات',
                          style: TextStyle(
                              color: sem.textPrimary, fontFamily: 'Cairo'),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          context.go('/settings');
                        },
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
  }
}

class _SidebarTile extends StatelessWidget {
  final NavDestinationItem item;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark
        ? AppColors.primaryLight.withValues(alpha: 0.22)
        : AppColors.primary.withValues(alpha: 0.10);
    final selectedFg = isDark ? Colors.white : AppColors.primary;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: selected ? selectedBg : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  color: selected ? selectedFg : sem.textMuted,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? selectedFg : sem.textPrimary,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13.5,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Color? iconColor;
  final Color? labelColor;

  const _SidebarActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.iconColor,
    this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark
        ? AppColors.primaryLight.withValues(alpha: 0.22)
        : AppColors.primary.withValues(alpha: 0.10);

    return Material(
      color: selected ? selectedBg : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? sem.textMuted, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: labelColor ?? sem.textPrimary,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
