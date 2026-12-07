import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Soft, hospitality-inspired ambient background with warm cream/espresso
/// gradients and subtle corner glow blobs that never distract from content.
class AmbientBackground extends StatelessWidget {
  final Widget child;

  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? AppColors.darkPageGradientColors
        : AppColors.lightPageGradientColors;

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: gradientColors,
            ),
          ),
        ),
        // Top-right warm amber/terracotta ambient glow
        Positioned(
          top: -90,
          right: -70,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.accentWarm
                          .withValues(alpha: isDark ? 0.10 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Bottom-left fresh sage/emerald ambient glow
        Positioned(
          bottom: -100,
          left: -80,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
