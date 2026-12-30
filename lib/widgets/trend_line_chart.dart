import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:localbusiness/theme/app_theme.dart';

class ChartPoint {
  final String label;
  final double value;

  const ChartPoint({required this.label, required this.value});
}

/// Editorial smooth cubic-bezier spline chart with animated draw-in,
/// subtle vertical gradient area fill, optional benchmark line, and
/// interactive tap/drag crosshair tooltip.
class TrendLineChart extends StatefulWidget {
  final List<ChartPoint> points;
  final double? maxY;
  final double minY;
  final double? benchmarkY;
  final String? benchmarkLabel;
  final Color? lineColor;
  final String Function(double value)? valueFormatter;
  final double height;

  const TrendLineChart({
    super.key,
    required this.points,
    this.maxY,
    this.minY = 0,
    this.benchmarkY,
    this.benchmarkLabel,
    this.lineColor,
    this.valueFormatter,
    this.height = 196,
  });

  @override
  State<TrendLineChart> createState() => _TrendLineChartState();
}

class _TrendLineChartState extends State<TrendLineChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant TrendLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _selectedIndex = null;
      _anim
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _updateSelection(Offset localPos, double width) {
    if (widget.points.length < 2) return;
    const leftPad = 38.0;
    const rightPad = 14.0;
    final usable = (width - leftPad - rightPad).clamp(1.0, width);
    final t = ((localPos.dx - leftPad) / usable).clamp(0.0, 1.0);
    final idx = (t * (widget.points.length - 1)).round();
    if (idx != _selectedIndex) {
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = widget.lineColor ?? AppColors.accentOf(context);
    final fmt = widget.valueFormatter ?? (v) => v.toStringAsFixed(0);
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    if (widget.points.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(
            'Not enough data yet.',
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    final maxData = widget.points.map((p) => p.value).reduce(math.max);
    final resolvedMax = widget.maxY ?? math.max(maxData * 1.25, 4.0);
    final activeIdx = _selectedIndex?.clamp(0, widget.points.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 28,
          child: Row(
            children: [
              if (activeIdx != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '${widget.points[activeIdx].label}  ·  ${fmt(widget.points[activeIdx].value)}',
                        style: AppTypography.numeric(
                          context,
                          size: 12,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                Text(
                  'Tap or drag along curve to inspect',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              const Spacer(),
              if (widget.benchmarkLabel != null)
                Text(
                  widget.benchmarkLabel!,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  _updateSelection(d.localPosition, constraints.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _updateSelection(d.localPosition, constraints.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _selectedIndex = null),
              child: AnimatedBuilder(
                animation: _anim,
                builder: (_, __) {
                  final progress = reduceMotion
                      ? 1.0
                      : Curves.easeOutCubic.transform(_anim.value);
                  return SizedBox(
                    height: widget.height,
                    width: constraints.maxWidth,
                    child: CustomPaint(
                      painter: _SplinePainter(
                        points: widget.points,
                        minY: widget.minY,
                        maxY: resolvedMax,
                        benchmarkY: widget.benchmarkY,
                        lineColor: accent,
                        gridColor: scheme.outline,
                        labelColor: scheme.onSurfaceVariant,
                        surfaceColor: scheme.surface,
                        selectedIndex: activeIdx,
                        progress: progress,
                        formatter: fmt,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SplinePainter extends CustomPainter {
  final List<ChartPoint> points;
  final double minY;
  final double maxY;
  final double? benchmarkY;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;
  final int? selectedIndex;
  final double progress;
  final String Function(double) formatter;

  _SplinePainter({
    required this.points,
    required this.minY,
    required this.maxY,
    required this.benchmarkY,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.selectedIndex,
    required this.progress,
    required this.formatter,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 38.0;
    const rightPad = 14.0;
    const topPad = 14.0;
    const bottomPad = 28.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0) return;

    final range = (maxY - minY).abs() < 0.001 ? 1.0 : (maxY - minY);

    // Subtle hairline gridlines + tabular Y labels
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.65)
      ..strokeWidth = 0.85;

    const steps = 3;
    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      final y = topPad + chartH * (1 - frac);
      final val = minY + range * frac;
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: formatter(val),
          style: TextStyle(
            color: labelColor,
            fontSize: 10.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 6);
      tp.paint(canvas, Offset(leftPad - tp.width - 7, y - tp.height / 2));
    }

    // Optional dashed benchmark line
    if (benchmarkY != null && benchmarkY! >= minY && benchmarkY! <= maxY) {
      final yFrac = (benchmarkY! - minY) / range;
      final y = topPad + chartH * (1 - yFrac);
      final bPaint = Paint()
        ..color = lineColor.withValues(alpha: 0.4)
        ..strokeWidth = 1.1;
      for (double x = leftPad; x < size.width - rightPad; x += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, size.width - rightPad), y),
          bPaint,
        );
      }
    }

    // Compute coords
    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final xFrac = points.length == 1 ? 0.5 : i / (points.length - 1);
      final yFrac = ((points[i].value - minY) / range).clamp(0.0, 1.0);
      coords.add(Offset(leftPad + xFrac * chartW, topPad + chartH * (1 - yFrac)));
    }

    // Smooth cubic bezier curve
    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(coords.last.dx, topPad + chartH)
      ..lineTo(coords.first.dx, topPad + chartH)
      ..close();

    // Animated left-to-right clip reveal
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, leftPad + chartW * progress + 12, size.height));

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.22),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
    canvas.drawPath(areaPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(linePath, strokePaint);
    canvas.restore();

    // Active crosshair line
    if (selectedIndex != null && selectedIndex! < coords.length) {
      final sel = coords[selectedIndex!];
      final guidePaint = Paint()
        ..color = lineColor.withValues(alpha: 0.45)
        ..strokeWidth = 1.1;
      canvas.drawLine(
        Offset(sel.dx, topPad),
        Offset(sel.dx, topPad + chartH),
        guidePaint,
      );
    }

    // Data dots + X-axis labels (thin labels if > 6 points)
    final skipStep = points.length > 7 ? 2 : 1;
    final dotFill = Paint()..color = lineColor;
    final dotRing = Paint()..color = surfaceColor;
    final halo = Paint()..color = lineColor.withValues(alpha: 0.20);

    for (var i = 0; i < coords.length; i++) {
      final pt = coords[i];
      final isSelected = i == selectedIndex;
      if (progress > (i / math.max(1, coords.length - 1)) - 0.05) {
        if (isSelected) {
          canvas.drawCircle(pt, 10, halo);
        }
        canvas.drawCircle(pt, isSelected ? 6.0 : 3.8, dotRing);
        canvas.drawCircle(pt, isSelected ? 4.0 : 2.3, dotFill);
      }

      if (i % skipStep == 0 || i == coords.length - 1 || isSelected) {
        final tp = TextPainter(
          text: TextSpan(
            text: points[i].label,
            style: TextStyle(
              color: isSelected ? lineColor : labelColor,
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pt.dx - tp.width / 2, topPad + chartH + 8));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplinePainter old) =>
      old.points != points ||
      old.selectedIndex != selectedIndex ||
      old.progress != progress ||
      old.lineColor != lineColor ||
      old.gridColor != gridColor;
}
