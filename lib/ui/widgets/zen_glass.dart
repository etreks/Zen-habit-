import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';

/// Subtle etched frosted-matte micro-grain overlay painted via a cached GPU
/// tile shader. Gives solid color cards a velvety frosted texture without any
/// glossy white wash, specular streaks, or color dilution.
class ZenFrostedGrainOverlay extends StatelessWidget {
  final double opacity;

  const ZenFrostedGrainOverlay({
    super.key,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _ZenFrostedGrainPainter(opacity: opacity),
        isComplex: true,
        willChange: false,
      ),
    );
  }
}

class _ZenFrostedGrainPainter extends CustomPainter {
  static ImageShader? _cachedShader;
  final double opacity;

  const _ZenFrostedGrainPainter({required this.opacity});

  static ImageShader _getShader() {
    final existing = _cachedShader;
    if (existing != null) return existing;

    const int tileSize = 96;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);

    // Deterministic fine frosted grain (equal bright/dark micro-specks so
    // overall pigment hue and luminance remain 100% unchanged).
    int state = 0x5EED1234;
    int nextRand() {
      state = (state * 1664525 + 1013904223) & 0x7FFFFFFF;
      return state;
    }

    final lightPoints = <Offset>[];
    final darkPoints = <Offset>[];
    for (int i = 0; i < 1600; i++) {
      final x = (nextRand() % tileSize).toDouble();
      final y = (nextRand() % tileSize).toDouble();
      if ((i & 1) == 0) {
        lightPoints.add(Offset(x, y));
      } else {
        darkPoints.add(Offset(x, y));
      }
    }

    canvas.drawPoints(
      PointMode.points,
      lightPoints,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..strokeWidth = 1.0,
    );
    canvas.drawPoints(
      PointMode.points,
      darkPoints,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.05)
        ..strokeWidth = 1.0,
    );

    final picture = recorder.endRecording();
    final image = picture.toImageSync(tileSize, tileSize);
    picture.dispose();

    // Scale tile to 0.5x logical px so frost grain stays razor-fine on HiDPI displays.
    final matrix = Float64List.fromList(<double>[
      0.5, 0, 0, 0,
      0, 0.5, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1,
    ]);
    final shader = ImageShader(
      image,
      TileMode.repeated,
      TileMode.repeated,
      matrix,
    );
    _cachedShader = shader;
    return shader;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = _getShader()
      ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0));
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _ZenFrostedGrainPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

/// Subtle Apple Liquid Glass translucent surface:
/// Crisp frosted blur, whisper-thin luminous specular highlight, and gentle ambient elevation.
class ZenGlassContainer extends StatelessWidget {
  final Widget child;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final Color? tintColor;
  final Color? borderColor;
  final bool showShadow;
  final bool topBorderOnly;

  const ZenGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding,
    this.blurSigma = 20,
    this.tintColor,
    this.borderColor,
    this.showShadow = false,
    this.topBorderOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    final fill = tintColor ??
        (isDark
            ? const Color(0xC8141418)
            : const Color(0xD8FFFFFF));
    final border = borderColor ??
        (isDark
            ? const Color(0x1EFFFFFF)
            : const Color(0x14111113));
    final highlightTop = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.82);

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.07),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(highlightTop.withValues(alpha: 0.25), fill),
                  fill,
                ],
              ),
              border: border == Colors.transparent
                  ? null
                  : (topBorderOnly
                      ? Border(top: BorderSide(color: border, width: 0.75))
                      : Border.all(color: border, width: 0.75)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Tactile micro-animation press wrapper with subtle spring scale compression.
class ZenPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const ZenPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.978,
  });

  @override
  State<ZenPressable> createState() => _ZenPressableState();
}

class _ZenPressableState extends State<ZenPressable> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) {
      setState(() => _pressed = v);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null || widget.onLongPress != null
          ? (_) => _setPressed(true)
          : null,
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Gentle staggered entrance micro-animation (safe for Flutter widget tests).
class ZenFadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double offsetY;

  const ZenFadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offsetY = 10,
  });

  @override
  Widget build(BuildContext context) {
    final ms = (240 + (index.clamp(0, 6) * 45));
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, t, inner) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * offsetY),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }
}

/// Crisp upward pointer triangle `▲` used under active boxless tabs and duration pills.
class ZenTriangleIndicator extends StatelessWidget {
  final Color color;
  final double width;
  final double height;

  const ZenTriangleIndicator({
    super.key,
    required this.color,
    this.width = 7,
    this.height = 4.5,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _TrianglePainter(color: color),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;

  const _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Solid right-pointing Notion-style toggle triangle (`▶`) that rotates smoothly
/// to `▼` when expanded.
class ZenToggleTriangle extends StatelessWidget {
  final Color color;
  final bool expanded;
  final double size;

  const ZenToggleTriangle({
    super.key,
    required this.color,
    required this.expanded,
    this.size = 9,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: expanded ? 0.25 : 0.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: CustomPaint(
        size: Size(size * 0.85, size),
        painter: _RightTrianglePainter(color: color),
      ),
    );
  }
}

class _RightTrianglePainter extends CustomPainter {
  final Color color;

  const _RightTrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RightTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Minimalist 1.5px-stroke 3-bar stats glyph matching Zen's Row 8 icon language.
class ZenStatsBarsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const ZenStatsBarsIcon({
    super.key,
    required this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StatsBarsPainter(color: color),
    );
  }
}

class _StatsBarsPainter extends CustomPainter {
  final Color color;

  const _StatsBarsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round;
    final bottom = size.height * 0.82;
    canvas.drawLine(
      Offset(size.width * 0.22, bottom),
      Offset(size.width * 0.22, size.height * 0.52),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.50, bottom),
      Offset(size.width * 0.50, size.height * 0.18),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.78, bottom),
      Offset(size.width * 0.78, size.height * 0.38),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _StatsBarsPainter oldDelegate) =>
      oldDelegate.color != color;
}
