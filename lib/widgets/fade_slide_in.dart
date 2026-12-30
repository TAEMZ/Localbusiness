import 'package:flutter/material.dart';

/// Restrained fade + slight upward slide entrance animation.
/// Automatically respects reduced-motion system preferences.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int delayMs;
  final Duration duration;
  final double offsetY;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.duration = const Duration(milliseconds: 360),
    this.offsetY = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: duration.inMilliseconds + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        final delayFrac = delayMs == 0
            ? 0.0
            : (delayMs / (duration.inMilliseconds + delayMs)).clamp(0.0, 0.7);
        final t = ((value - delayFrac) / (1.0 - delayFrac)).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * offsetY),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
