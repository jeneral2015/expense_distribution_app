import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/ambient_background.dart';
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
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: showAppBar
          ? AppBar(
              backgroundColor: sem.surfaceCard,
              foregroundColor: sem.textPrimary,
              elevation: 0,
              scrolledUnderElevation: 0,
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
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(
                  height: 1,
                  color: sem.border,
                ),
              ),
            )
          : null,
      body: AmbientBackground(
        child: SafeArea(child: child),
      ),
    );
  }
}
