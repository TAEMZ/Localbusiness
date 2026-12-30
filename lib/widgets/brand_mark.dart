import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:localbusiness/theme/app_theme.dart';

/// Mesob / Ethiopian sunburst compass emblem representing Addis Ababa's
/// circular woven heritage blended with modern city discovery.
/// Matches `assets/images/app_icon.png` 1:1.
class BrandMark extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? accentColor;

  const BrandMark({
    super.key,
    this.size = 32,
    this.color,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MesobCompassPainter(
          inkColor: color ?? scheme.onSurface,
          accentColor: accentColor ?? AppColors.accentOf(context),
        ),
      ),
    );
  }
}

class _MesobCompassPainter extends CustomPainter {
  final Color inkColor;
  final Color accentColor;

  const _MesobCompassPainter({
    required this.inkColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.50;
    final cy = h * 0.50;
    final unit = math.min(w, h);

    // Cardinal rays (N, E, S, W) — crisp rounded capsules
    final cardinalPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.088
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    for (var i = 0; i < 4; i++) {
      final ang = i * (math.pi / 2) - math.pi / 2;
      canvas.drawLine(
        Offset(cx + math.cos(ang) * unit * 0.22, cy + math.sin(ang) * unit * 0.22),
        Offset(cx + math.cos(ang) * unit * 0.45, cy + math.sin(ang) * unit * 0.45),
        cardinalPaint,
      );
    }

    // Diagonal rays — warm bronze accent echoing Mesob geometric symmetry
    final diagonalPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.068
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    for (var i = 0; i < 4; i++) {
      final ang = i * (math.pi / 2) - math.pi / 4;
      canvas.drawLine(
        Offset(cx + math.cos(ang) * unit * 0.24, cy + math.sin(ang) * unit * 0.24),
        Offset(cx + math.cos(ang) * unit * 0.38, cy + math.sin(ang) * unit * 0.38),
        diagonalPaint,
      );
    }

    // Hollow ring center hub (true transparent core via stroke)
    final hubPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.068
      ..isAntiAlias = true;
    canvas.drawCircle(Offset(cx, cy), unit * 0.102, hubPaint);
  }

  @override
  bool shouldRepaint(covariant _MesobCompassPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor ||
      oldDelegate.accentColor != accentColor;
}

class BrandWordmark extends StatelessWidget {
  final double markSize;
  final double fontSize;
  final Color? color;
  final Color? accentColor;

  const BrandWordmark({
    super.key,
    this.markSize = 26,
    this.fontSize = 18,
    this.color,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(
          size: markSize,
          color: textColor,
          accentColor: accentColor,
        ),
        const SizedBox(width: 9),
        Text(
          'Addis Guide',
          style: AppTypography.display(
            context,
            size: fontSize,
            weight: FontWeight.w700,
            color: textColor,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}
