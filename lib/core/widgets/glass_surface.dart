import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'gold_field.dart';

/// سطح زجاجي بحدود ذهبية، يستخدم في الهيدر وشريط التنقل السفلي.
///
/// - التدرّج بنفس ألوان خلفية الصفحة (فاتح/داكن) وبنفس اتجاهها.
/// - [transparent] يجعل السطح بلا تعبئة، فتظهر خلفية التطبيق المتدرّجة نفسها
///   خلفه (يُستخدم في الهيدر لتفادي أي انقطاع بين الهيدر وباقي الصفحة).
/// - طبقة زجاجية شفافة (لمعة بيضاء) فوق السطح لإعطاء إحساس الزجاج.
/// - حدود ذهبية بسماكة 1.3 وشفافية 0.55 في الفاتح و0.45 في الداكن.
/// - ظل ذهبي اختياري بنفس قيم بقية العناصر (blur 16، إزاحة 0,6).
class GlassSurface extends StatelessWidget {
  final Widget child;
  final bool isDark;

  /// نصف قطر الزوايا، و0 يعني سطحاً ممتداً بعرض الشاشة.
  final double radius;
  final bool withShadow;
  final EdgeInsetsGeometry? padding;

  /// عند `true` لا يُرسم تدرّج فوق الخلفية، وتظهر خلفية الصفحة نفسها.
  final bool transparent;

  /// عند `false` يُزال الإطار الذهبي (يُستخدم في الهيدر).
  final bool showBorder;

  /// درجة تعتيم تعبئة التدرّج (1 = معتم تماماً، أقل = تظهر الخلفية من خلاله).
  final double fillOpacity;

  const GlassSurface({
    super.key,
    required this.child,
    required this.isDark,
    this.radius = 20,
    this.withShadow = false,
    this.padding,
    this.transparent = false,
    this.showBorder = true,
    this.fillOpacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = radius > 0 ? BorderRadius.circular(radius) : null;
    final gradientColors = isDark
        ? AppColors.darkPageGradientColors
        : AppColors.lightPageGradientColors;

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    // في الوضع الشفاف تذوب اللمعة قبل الحافة السفلية تماماً، فلا يظهر أي خط
    // فاصل بين الهيدر وباقي الخلفية.
    final sheen = transparent
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: isDark ? 0.07 : 0.22),
              Colors.transparent,
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: isDark ? 0.10 : 0.44),
              Colors.white.withValues(alpha: isDark ? 0.02 : 0.10),
            ],
          );

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: transparent
            ? null
            : LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: fillOpacity >= 1
                    ? gradientColors
                    : [
                        for (final color in gradientColors)
                          color.withValues(alpha: fillOpacity),
                      ],
              ),
        border: showBorder
            ? Border.all(
                color: kGoldFieldColor.withValues(alpha: isDark ? 0.45 : 0.55),
                width: 1.3,
              )
            : null,
        boxShadow: withShadow
            ? [
                BoxShadow(
                  color: kGoldFieldColor.withValues(
                    alpha: isDark ? 0.12 : 0.14,
                  ),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: sheen),
          child: content,
        ),
      ),
    );
  }
}
