import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Shared image widget supporting network URLs (cached), `file://`, `asset:`,
/// and programmatic hand-drawn preview sketches (`sketch:...`).
class MomentPhotoView extends StatelessWidget {
  const MomentPhotoView({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.errorIconSize = 44,
    this.fadeInDuration = const Duration(milliseconds: 300),
  });

  final String imageUrl;
  final BoxFit fit;
  final double errorIconSize;
  final Duration fadeInDuration;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;

    if (imageUrl.startsWith('sketch:')) {
      return _ProgrammaticSketchView(palette: palette);
    }

    if (imageUrl.startsWith('file://')) {
      final path = Uri.parse(imageUrl).toFilePath();
      return Image.file(
        File(path),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _errorFallback(palette),
      );
    }

    if (imageUrl.startsWith('asset:')) {
      return Image.asset(
        imageUrl.substring('asset:'.length),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _errorFallback(palette),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: fadeInDuration,
      placeholder: (_, _) => Container(
        color: palette.bgBottom,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation(palette.accentStart),
          ),
        ),
      ),
      errorWidget: (_, _, _) => _errorFallback(palette),
    );
  }

  Widget _errorFallback(JaanPalette palette) {
    return Container(
      color: palette.bgBottom,
      child: Center(
        child: Icon(
          LucideIcons.image,
          size: errorIconSize,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// Pure Flutter vector line-art doodle used in Interactive Preview mode (zero stock/AI photos).
class _ProgrammaticSketchView extends StatelessWidget {
  const _ProgrammaticSketchView({required this.palette});

  final JaanPalette palette;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.canvasBackdrop),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showLabel =
              constraints.maxWidth >= 140 && constraints.maxHeight >= 140;
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _MinimalDoodlePainter(
                  inkColor: palette.textPrimary,
                  accentRed: palette.romanticAccent,
                  goldColor: palette.accentEnd,
                  subtleLineColor: palette.outline.withValues(alpha: 0.14),
                ),
              ),
              if (showLabel)
                Positioned(
                  left: 16,
                  top: 14,
                  child: Text(
                    'hand-drawn preview',
                    style: JaanTheme.serifItalic(
                      fontSize: 13,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MinimalDoodlePainter extends CustomPainter {
  _MinimalDoodlePainter({
    required this.inkColor,
    required this.accentRed,
    required this.goldColor,
    required this.subtleLineColor,
  });

  final Color inkColor;
  final Color accentRed;
  final Color goldColor;
  final Color subtleLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final isCompact = size.shortestSide < 120;
    final strokeFactor = (size.shortestSide / 240).clamp(0.45, 1.0);

    // Subtle stationery ruled lines
    final rulePaint = Paint()
      ..color = subtleLineColor
      ..strokeWidth = isCompact ? 0.6 : 1;
    final step = isCompact ? 14.0 : 28.0;
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }

    final cx = size.width * 0.5;
    final cy = size.height * 0.52;
    final scale = size.shortestSide * 0.28;

    // Continuous hand-drawn ink loop leading into a crimson heart
    final loopPaint = Paint()
      ..color = inkColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * strokeFactor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final swoosh = Path()
      ..moveTo(cx - scale * 1.45, cy + scale * 0.45)
      ..cubicTo(
        cx - scale * 0.9,
        cy + scale * 0.72,
        cx - scale * 0.55,
        cy - scale * 0.05,
        cx - scale * 0.25,
        cy + scale * 0.10,
      );
    canvas.drawPath(swoosh, loopPaint);

    final heartPaint = Paint()
      ..color = accentRed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2 * strokeFactor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final heart = Path()
      ..moveTo(cx, cy + scale * 0.58)
      ..cubicTo(
        cx - scale * 1.05,
        cy - scale * 0.05,
        cx - scale * 0.65,
        cy - scale * 0.92,
        cx,
        cy - scale * 0.28,
      )
      ..cubicTo(
        cx + scale * 0.65,
        cy - scale * 0.92,
        cx + scale * 1.05,
        cy - scale * 0.05,
        cx,
        cy + scale * 0.58,
      );
    canvas.drawPath(heart, heartPaint);

    // Three warm gold sparkles around the sketch
    final sparkPaint = Paint()
      ..color = goldColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * strokeFactor
      ..strokeCap = StrokeCap.round;

    void drawSpark(Offset center, double r) {
      final sr = r * strokeFactor;
      canvas.drawLine(
        Offset(center.dx, center.dy - sr),
        Offset(center.dx, center.dy + sr),
        sparkPaint,
      );
      canvas.drawLine(
        Offset(center.dx - sr, center.dy),
        Offset(center.dx + sr, center.dy),
        sparkPaint,
      );
    }

    drawSpark(Offset(cx + scale * 0.95, cy - scale * 0.55), 8);
    drawSpark(Offset(cx - scale * 0.92, cy - scale * 0.48), 6);
    drawSpark(Offset(cx + scale * 1.15, cy + scale * 0.20), 5);
  }

  @override
  bool shouldRepaint(covariant _MinimalDoodlePainter oldDelegate) =>
      oldDelegate.inkColor != inkColor ||
      oldDelegate.accentRed != accentRed ||
      oldDelegate.goldColor != goldColor;
}
