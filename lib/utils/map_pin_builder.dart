import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Builds crisp, high-DPI custom `BitmapDescriptor` pins matching the
/// Addis Guide obsidian + coffee bronze visual identity, cached statically.
class MapPinBuilder {
  MapPinBuilder._();

  static BitmapDescriptor? _destinationCache;
  static BitmapDescriptor? _destinationSelectedCache;
  static BitmapDescriptor? _userCache;

  static Future<BitmapDescriptor> destinationPin({bool selected = false}) async {
    if (!selected && _destinationCache != null) return _destinationCache!;
    if (selected && _destinationSelectedCache != null) {
      return _destinationSelectedCache!;
    }

    const size = ui.Size(112, 136);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    final cx = size.width / 2;
    const cy = 50.0;
    final radius = selected ? 38.0 : 34.0;
    final tipY = selected ? 124.0 : 118.0;

    // Ground contact shadow
    final shadowPaint = Paint()
      ..color = const Color(0x40000000)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, tipY + 2), width: 32, height: 10),
      shadowPaint,
    );

    // Teardrop silhouette
    final path = ui.Path();
    path.moveTo(cx, tipY);
    path.cubicTo(
      cx - 8,
      tipY - 22,
      cx - radius,
      cy + 20,
      cx - radius,
      cy,
    );
    path.arcTo(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      math.pi,
      math.pi,
      false,
    );
    path.cubicTo(
      cx + radius,
      cy + 20,
      cx + 8,
      tipY - 22,
      cx,
      tipY,
    );
    path.close();

    // Soft body drop shadow
    final bodyShadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 6);
    canvas.save();
    canvas.translate(0, 3);
    canvas.drawPath(path, bodyShadow);
    canvas.restore();

    // Fill (obsidian for normal, bronze for selected)
    final fillColor =
        selected ? const Color(0xFF9A5A2B) : const Color(0xFF141413);
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Crisp outer ivory stroke for contrast on any map tile
    final strokePaint = Paint()
      ..color = const Color(0xFFFAF9F6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    // Inner Mesob-inspired compass ring
    final innerRingPaint = Paint()
      ..color = selected ? const Color(0xFFFAF9F6) : const Color(0xFFD4955F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawCircle(Offset(cx, cy), 13.5, innerRingPaint);

    // Small center dot
    final centerDotPaint = Paint()
      ..color = selected ? const Color(0xFFFAF9F6) : const Color(0xFFD4955F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), 5.5, centerDotPaint);

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final descriptor = BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: selected ? 44 : 38,
      height: selected ? 53 : 46,
    );

    if (selected) {
      _destinationSelectedCache = descriptor;
    } else {
      _destinationCache = descriptor;
    }
    return descriptor;
  }

  static Future<BitmapDescriptor> userPin() async {
    if (_userCache != null) return _userCache!;

    const dim = 76.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    const center = Offset(dim / 2, dim / 2);

    // Soft translucent halo
    canvas.drawCircle(
      center,
      30,
      Paint()..color = const Color(0x2E9A5A2B),
    );
    // Crisp white ring
    canvas.drawCircle(
      center,
      16,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    // Obsidian core dot
    canvas.drawCircle(
      center,
      10,
      Paint()..color = const Color(0xFF141413),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(dim.toInt(), dim.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    _userCache = BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: 30,
      height: 30,
    );
    return _userCache!;
  }
}
