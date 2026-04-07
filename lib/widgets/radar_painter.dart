import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/radar_point.dart';
import '../theme/app_theme.dart';

class RadarPainter extends CustomPainter {
  RadarPainter({required this.points, this.maxDistanceCm = 400});

  final List<RadarPoint> points;
  final double maxDistanceCm;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTWH(0, 0, size.width, size.height);
    final panelPaint = Paint()..color = const Color(0xFF141821);
    canvas.drawRect(area, panelPaint);

    final center = Offset(size.width / 2, size.height - 2);
    final radius = math.min(size.width / 2 - 8, size.height - 8);

    final gridPaint = Paint()
      ..color = const Color(0xFF3A414F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Draw half-circle distance markers from near (25%) to far (100%).
    for (final ratio in <double>[0.25, 0.5, 0.75, 1.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * ratio),
        math.pi,
        math.pi,
        false,
        gridPaint,
      );
    }

    // Draw bearing lines to provide angular context.
    for (final deg in <double>[15, 45, 90, 135, 165]) {
      final theta = _toRadarRadians(deg);
      final p = Offset(
        center.dx + radius * math.cos(theta),
        center.dy - radius * math.sin(theta),
      );
      canvas.drawLine(center, p, gridPaint);
    }

    final obstaclePaint = Paint()..color = AppTheme.criticalCrimson;

    // Polar -> Cartesian conversion for each measurement:
    //   x = r * cos(theta)
    //   y = r * sin(theta)
    // Here theta is remapped to radar coordinates where 0deg is left and
    // 180deg is right, matching a forward-facing servo sweep.
    for (final sample in points) {
      final normalizedRange = (sample.distanceCm / maxDistanceCm).clamp(0.0, 1.0);
      final r = radius * normalizedRange;
      final theta = _toRadarRadians(sample.angleDeg);

      final x = center.dx + r * math.cos(theta);
      final y = center.dy - r * math.sin(theta);

      final markerRect = Rect.fromCenter(center: Offset(x, y), width: 4, height: 4);
      canvas.drawRect(markerRect, obstaclePaint);
    }
  }

  // Converts servo angle to radar-space radians:
  // 0deg -> left edge, 90deg -> straight ahead (up), 180deg -> right edge.
  double _toRadarRadians(double angleDeg) {
    return math.pi - (angleDeg * math.pi / 180.0);
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.maxDistanceCm != maxDistanceCm;
  }
}
