import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/adaptive_shell.dart';
import '../core/widgets/ambient_background.dart';
import '../core/widgets/glass_surface.dart';
import '../theme/app_colors.dart';

class BackgroundScaffold extends StatelessWidget {
  final Widget child;
  final String? backgroundImagePath; // Kept for API compatibility
  final String? title;
  final bool showAppBar;
  final List<Widget>? actions;
  final Widget? leading;
  final VoidCallback? onBack;
  final bool showBackButton;

  const BackgroundScaffold({
    super.key,
    required this.child,
    this.backgroundImagePath,
    this.title,
    this.showAppBar = true,
    this.actions,
    this.leading,
    this.onBack,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // داخل الـAdaptiveShell ترسم القشرة الخلفية المتدرّجة مرة واحدة للشاشة
    // كاملة (لتبقى متصلة خلف الهيدر والفوتر والشريط الجانبي)، لذا لا تعيد
    // الصفحة رسمها هنا ويكون خلفيتها شفافة.
    final inShell = AdaptiveShellScope.of(context);

    Widget? effectiveLeading = leading;
    if (effectiveLeading == null && showBackButton) {
      effectiveLeading = IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: onBack ??
            () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/main');
              }
            },
        tooltip: 'رجوع',
      );
    }

    return Scaffold(
      backgroundColor:
          inShell ? Colors.transparent : theme.scaffoldBackgroundColor,
      // الخلفية المتدرّجة تمتد خلف الهيدر أيضاً، والهيدر نفسه شفاف بحدود
      // ذهبية فقط، فلا يظهر أي انقطاع في اللون عند حدّ الهيدر.
      extendBodyBehindAppBar: true,
      appBar: showAppBar
          ? AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: sem.textPrimary,
              elevation: 0,
              scrolledUnderElevation: 0,
              flexibleSpace: GlassSurface(
                isDark: isDark,
                radius: 0,
                transparent: true,
                showBorder: false,
                child: const SizedBox.expand(),
              ),
              title: title != null
                  ? Text(
                      title!,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                        color: sem.textPrimary,
                        fontFamily: 'Cairo',
                      ),
                    )
                  : null,
              centerTitle: true,
              leading: effectiveLeading,
              actions: [
                if (actions != null) ...actions!,
                IconButton(
                  icon: const Icon(Icons.home_outlined),
                  onPressed: () => context.go('/main'),
                  tooltip: 'الصفحة الرئيسية',
                ),
                const SizedBox(width: 6),
              ],
            )
          : null,
      body: inShell
          ? SafeArea(child: child)
          : AmbientBackground(
              child: SafeArea(child: child),
            ),
    );
  }
}
