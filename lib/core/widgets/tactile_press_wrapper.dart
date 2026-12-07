import 'package:flutter/material.dart';

/// Wraps any interactive widget to provide a smooth tactile spring scale-down
/// on press (1.0 -> 0.96) without changing layout bounds or using haptics.
class TactilePressWrapper extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final Duration duration;

  const TactilePressWrapper({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.duration = const Duration(milliseconds: 110),
  });

  @override
  State<TactilePressWrapper> createState() => _TactilePressWrapperState();
}

class _TactilePressWrapperState extends State<TactilePressWrapper> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (!disableAnimations && _isPressed) ? widget.pressedScale : 1.0,
        duration: disableAnimations ? Duration.zero : widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
