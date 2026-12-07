import 'package:flutter/material.dart';
import '../core/widgets/tactile_press_wrapper.dart';

/// Modern Material 3 button helper with tactile press animation,
/// preserving API compatibility across legacy pages.
Widget createButton({
  required String text,
  required VoidCallback onPressed,
  Color bgColor = const Color(0xFF0F766E),
  Color textColor = Colors.white,
  double width = 200.0,
  double height = 50.0,
  double elevation = 0.0,
  Color? shadowColor,
  IconData? icon,
  Color? iconColor,
}) {
  return TactilePressWrapper(
    child: SizedBox(
      width: width,
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          elevation: elevation,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.0),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: iconColor ?? textColor, size: 20),
                const SizedBox(width: 8.0),
              ],
              Text(
                text,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                  fontFamily: 'Cairo',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Legacy no-op home button helper kept for backward compatibility.
Widget createHomeButton({
  required VoidCallback onPressed,
}) {
  return const SizedBox.shrink();
}
