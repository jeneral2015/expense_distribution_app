import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Rich, hospitality-inspired ambient background shared by every screen.
///
/// Layers (opacities stay gentle so content always remains readable, while the
/// light theme uses a noticeably more saturated pastel wash so the design
/// actually reads on bright screens):
/// 1. Warm cream / apricot / mint base gradient from [AppColors] in light mode,
///    and the espresso gradient in dark mode.
/// 2. Soft radial glows in brand teal, warm terracotta and sky blue.
/// 3. Frosted glass panels with champagne-gold hairline edges and a sheen.
/// 4. Thin geometric accents (gold rings, outline squares, a diamond and a
///    dotted grid) for an elegant, structured touch.
/// 5. Layered flowing waves anchored to the bottom edge in teal, sky and warm
///    terracotta, with a hairline gold wave along the top.
///
/// The whole composition is painted once inside a repaint boundary, so
/// scrolling and typing never repaint it and no ticker keeps the frame
/// scheduler busy.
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
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _AmbientPainter(isDark: isDark),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Paints every ambient layer except the base gradient (drawn behind it).
class _AmbientPainter extends CustomPainter {
  final bool isDark;

  _AmbientPainter({required this.isDark});

  static const Color _gold = Color(0xFFD4AF37);
  static const double _step = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final short = math.min(w, h);
    final teal = isDark ? AppColors.primaryLight : AppColors.primary;
    final warm = isDark ? const Color(0xFFFB923C) : AppColors.accentWarm;
    final sky = isDark ? const Color(0xFF38BDF8) : AppColors.accentBlue;

    // 1) Soft ambient glows in the brand palette.
    _glow(canvas, Offset(w * 0.94, -h * 0.04), short * 0.55, warm,
        isDark ? 0.13 : 0.26);
    _glow(canvas, Offset(-w * 0.05, h * 0.94), short * 0.60, teal,
        isDark ? 0.17 : 0.28);
    _glow(canvas, Offset(w * 0.16, h * 0.02), short * 0.34, sky,
        isDark ? 0.09 : 0.18);
    if (isDark) {
      _glow(canvas, Offset(w * 0.52, h * 0.46), short * 0.40, teal, 0.05);
    }

    // 2) Flowing waves anchored to the bottom edge.
    _wave(
      canvas,
      size,
      baseY: h * 0.855,
      amplitude: short * 0.030,
      wavelength: short * 0.85,
      phase: 0,
      shift: 0,
      color: teal,
      alpha: isDark ? 0.16 : 0.28,
    );
    _wave(
      canvas,
      size,
      baseY: h * 0.905,
      amplitude: short * 0.026,
      wavelength: short * 0.62,
      phase: 1.4,
      shift: 0,
      color: sky,
      alpha: isDark ? 0.11 : 0.17,
    );
    _wave(
      canvas,
      size,
      baseY: h * 0.955,
      amplitude: short * 0.020,
      wavelength: short * 0.50,
      phase: 2.6,
      shift: 0,
      color: warm,
      alpha: isDark ? 0.10 : 0.13,
    );

    // 3) Hairline gold wave near the top for a refined accent.
    _waveStroke(
      canvas,
      size,
      baseY: h * 0.115,
      amplitude: short * 0.014,
      wavelength: short * 0.95,
      phase: 0.6,
      shift: 0,
      color: _gold,
      alpha: isDark ? 0.15 : 0.34,
      width: 1.2,
    );

    // 4) Frosted glass panels.
    _glassPanel(
      canvas,
      center: Offset(w * 0.17, h * 0.21),
      width: short * 0.40,
      height: short * 0.16,
      rotation: -0.20,
      radius: 26,
    );
    _glassPanel(
      canvas,
      center: Offset(w * 0.84, h * 0.70),
      width: short * 0.32,
      height: short * 0.12,
      rotation: 0.16,
      radius: 22,
    );

    // 5) Geometric accents.
    _ring(canvas, Offset(w * 0.82, h * 0.16), short * 0.17, _gold,
        isDark ? 0.14 : 0.36, 1.2);
    _ring(canvas, Offset(w * 0.82, h * 0.16), short * 0.12, _gold,
        isDark ? 0.07 : 0.22, 1.0);
    _rotatedSquare(canvas, Offset(w * 0.09, h * 0.50), short * 0.18, -0.35,
        teal, isDark ? 0.12 : 0.30, 1.2);
    _diamond(canvas, Offset(w * 0.92, h * 0.58), short * 0.05, warm,
        isDark ? 0.11 : 0.26);
    _dotGrid(canvas, Offset(w * 0.052, h * 0.86), 4, 3, 15, _gold,
        isDark ? 0.16 : 0.42, 1.6);
  }

  // ---------------------------------------------------------------------------
  // Layers
  // ---------------------------------------------------------------------------

  void _glow(
      Canvas canvas, Offset center, double radius, Color color, double alpha) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
        ).createShader(rect),
    );
  }

  Path _openWave(Size size, double baseY, double amplitude, double wavelength,
      double phase, double shift) {
    double yAt(double x) =>
        baseY +
        math.sin(phase + (x - shift) / wavelength * math.pi * 2) * amplitude;

    const startX = -_step;
    final path = Path()..moveTo(startX, yAt(startX));
    for (double x = startX; x <= size.width + _step; x += _step) {
      path.lineTo(x, yAt(x));
    }
    return path;
  }

  void _wave(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double amplitude,
    required double wavelength,
    required double phase,
    required double shift,
    required Color color,
    required double alpha,
  }) {
    final open = _openWave(size, baseY, amplitude, wavelength, phase, shift);
    final path = Path.from(open)
      ..lineTo(size.width + _step, size.height)
      ..lineTo(-_step, size.height)
      ..close();
    final rect = Rect.fromLTRB(0, baseY - amplitude, size.width, size.height);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: alpha * 0.55),
            color.withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );
  }

  void _waveStroke(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double amplitude,
    required double wavelength,
    required double phase,
    required double shift,
    required Color color,
    required double alpha,
    required double width,
  }) {
    canvas.drawPath(
      _openWave(size, baseY, amplitude, wavelength, phase, shift),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: alpha),
    );
  }

  void _glassPanel(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required double rotation,
    required double radius,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final rect =
        Rect.fromCenter(center: Offset.zero, width: width, height: height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Frosted body: blurred translucent white that melts into the page.
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.white.withValues(alpha: 0.045),
                  Colors.white.withValues(alpha: 0.008),
                ]
              : [
                  Colors.white.withValues(alpha: 0.46),
                  Colors.white.withValues(alpha: 0.14),
                ],
        ).createShader(rect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isDark ? 12 : 14),
    );

    // Diagonal sheen, like light catching the glass.
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.05 : 0.36),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55],
        ).createShader(rect),
    );

    // Champagne-gold hairline edge.
    final edge = Color.lerp(Colors.white, _gold, 0.45)!
        .withValues(alpha: isDark ? 0.22 : 0.80);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = edge,
    );
    canvas.restore();
  }

  void _ring(Canvas canvas, Offset center, double radius, Color color,
      double alpha, double width) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: alpha),
    );
  }

  void _rotatedSquare(Canvas canvas, Offset center, double side,
      double rotation, Color color, double alpha, double width) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final rect =
        Rect.fromCenter(center: Offset.zero, width: side, height: side);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(side * 0.18)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: alpha),
    );
    canvas.restore();
  }

  void _diamond(
      Canvas canvas, Offset center, double size, Color color, double alpha) {
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..lineTo(center.dx + size, center.dy)
      ..lineTo(center.dx, center.dy + size)
      ..lineTo(center.dx - size, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
  }

  void _dotGrid(Canvas canvas, Offset start, int columns, int rows,
      double spacing, Color color, double alpha, double radius) {
    final paint = Paint()..color = color.withValues(alpha: alpha);
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < columns; col++) {
        canvas.drawCircle(
          Offset(start.dx + col * spacing, start.dy + row * spacing),
          radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
