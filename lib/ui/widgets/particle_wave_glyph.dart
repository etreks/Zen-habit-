import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habit_chats/data/services/concentration_service.dart';

/// Compact double-slit inspired glyph:
/// - [FocusState.particle]: tight dot inside a crisp ring (concentrated direction)
/// - [FocusState.wave]: dispersed sine wave (scattered effort)
/// - [FocusState.empty]: subtle hollow dot
class ParticleWaveGlyph extends StatelessWidget {
  final FocusState state;
  final Color color;
  final double width;
  final double height;

  const ParticleWaveGlyph({
    super.key,
    required this.state,
    required this.color,
    this.width = 20,
    this.height = 14,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _ParticleWavePainter(state: state, color: color),
    );
  }
}

class _ParticleWavePainter extends CustomPainter {
  final FocusState state;
  final Color color;

  const _ParticleWavePainter({
    required this.state,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final cx = size.width / 2;

    if (state == FocusState.particle) {
      final ringPaint = Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25;
      final dotPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      final r = math.min(size.width, size.height) * 0.42;
      canvas.drawCircle(Offset(cx, cy), r, ringPaint);
      canvas.drawCircle(Offset(cx, cy), r * 0.46, dotPaint);
      return;
    }

    if (state == FocusState.wave) {
      final wavePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path();
      final amp = size.height * 0.30;
      const steps = 20;
      for (int i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = 1.0 + t * (size.width - 2.0);
        final y = cy - math.sin(t * math.pi * 2) * amp;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, wavePaint);
      return;
    }

    // Empty
    final emptyPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(Offset(cx, cy), 3.0, emptyPaint);
  }

  @override
  bool shouldRepaint(covariant _ParticleWavePainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.color != color;
}
