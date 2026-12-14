import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';

/// Renders smooth quadratic Bezier strokes, optional dot-grid paper, stamps,
/// and supports live `BlendMode.clear` erasing.
class JaanDrawingPainter extends CustomPainter {
  const JaanDrawingPainter({
    required this.strokes,
    required this.activeStroke,
    required this.backgroundColor,
    this.cachedCommittedImage,
    this.cachedCount = 0,
    this.showDotGrid = true,
    this.dotGridColor,
  });

  final List<DrawingStroke> strokes;
  final DrawingStroke? activeStroke;
  final Color backgroundColor;
  final ui.Image? cachedCommittedImage;
  final int cachedCount;
  final bool showDotGrid;
  final Color? dotGridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = backgroundColor);

    if (showDotGrid) {
      paintDotGrid(
        canvas,
        size,
        dotGridColor ?? const Color(0xFF8C777A).withValues(alpha: 0.24),
      );
    }

    canvas.saveLayer(rect, Paint());

    final canUseCache =
        cachedCommittedImage != null && cachedCount == strokes.length;
    if (canUseCache) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: cachedCommittedImage!,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    } else {
      for (final stroke in strokes) {
        paintStroke(canvas, size, stroke);
      }
    }

    if (activeStroke != null) {
      paintStroke(canvas, size, activeStroke!);
    }

    canvas.restore();
  }

  static void paintDotGrid(Canvas canvas, Size size, Color color) {
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    const cols = 12;
    final step = size.shortestSide / (cols + 1);
    final radius = (size.shortestSide * 0.004).clamp(1.2, 3.0);
    for (var row = 1; row <= cols; row++) {
      for (var col = 1; col <= cols; col++) {
        canvas.drawCircle(Offset(col * step, row * step), radius, dotPaint);
      }
    }
  }

  /// Paints a single [DrawingStroke] (freehand Bezier or vector stamp).
  static void paintStroke(Canvas canvas, Size size, DrawingStroke stroke) {
    if (stroke.points.isEmpty) return;

    final scale = size.shortestSide;
    final strokeWidth = (stroke.normalizedWidth * scale).clamp(1.5, 96.0);

    if (stroke.stampKind != StampKind.none) {
      final center = Offset(
        stroke.points.first.dx * size.width,
        stroke.points.first.dy * size.height,
      );
      _paintStamp(canvas, center, stroke.stampKind, stroke.color, strokeWidth);
      return;
    }

    final paint = Paint()
      ..color = stroke.isEraser ? Colors.transparent : stroke.color
      ..blendMode = stroke.isEraser ? BlendMode.clear : BlendMode.srcOver
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    final scaled = stroke.points
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList(growable: false);

    if (scaled.length == 1) {
      final dotPaint = Paint()
        ..color = paint.color
        ..blendMode = paint.blendMode
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawCircle(scaled.first, strokeWidth * 0.5, dotPaint);
      return;
    }

    final path = Path()..moveTo(scaled.first.dx, scaled.first.dy);
    if (scaled.length == 2) {
      path.lineTo(scaled[1].dx, scaled[1].dy);
    } else {
      for (var i = 1; i < scaled.length - 1; i++) {
        final current = scaled[i];
        final next = scaled[i + 1];
        final mid = Offset(
          (current.dx + next.dx) * 0.5,
          (current.dy + next.dy) * 0.5,
        );
        path.quadraticBezierTo(current.dx, current.dy, mid.dx, mid.dy);
      }
      path.lineTo(scaled.last.dx, scaled.last.dy);
    }

    canvas.drawPath(path, paint);
  }

  static void _paintStamp(
    Canvas canvas,
    Offset center,
    StampKind kind,
    Color color,
    double strokeWidth,
  ) {
    final radius = (strokeWidth * 2.2).clamp(16.0, 72.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (radius * 0.16).clamp(2.4, 8.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    if (kind == StampKind.heart) {
      final heart = Path()
        ..moveTo(center.dx, center.dy + radius * 0.72)
        ..cubicTo(
          center.dx - radius * 1.15,
          center.dy + radius * 0.05,
          center.dx - radius * 0.72,
          center.dy - radius * 0.92,
          center.dx,
          center.dy - radius * 0.25,
        )
        ..cubicTo(
          center.dx + radius * 0.72,
          center.dy - radius * 0.92,
          center.dx + radius * 1.15,
          center.dy + radius * 0.05,
          center.dx,
          center.dy + radius * 0.72,
        );
      canvas.drawPath(heart, paint);
      return;
    }

    if (kind == StampKind.sparkle) {
      final r = radius * 0.75;
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..quadraticBezierTo(
            center.dx + r * 0.15, center.dy - r * 0.15, center.dx + r, center.dy)
        ..quadraticBezierTo(
            center.dx + r * 0.15, center.dy + r * 0.15, center.dx, center.dy + r)
        ..quadraticBezierTo(
            center.dx - r * 0.15, center.dy + r * 0.15, center.dx - r, center.dy)
        ..quadraticBezierTo(
            center.dx - r * 0.15, center.dy - r * 0.15, center.dx, center.dy - r)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  /// Rasterizes committed strokes into an offscreen [ui.Image] for 60fps drag performance.
  static Future<ui.Image> rasterizeCommittedStrokes({
    required List<DrawingStroke> strokes,
    required int pixelSize,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(pixelSize.toDouble(), pixelSize.toDouble());
    final rect = Offset.zero & size;

    canvas.saveLayer(rect, Paint());
    for (final stroke in strokes) {
      paintStroke(canvas, size, stroke);
    }
    canvas.restore();

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(pixelSize, pixelSize);
    } finally {
      picture.dispose();
    }
  }

  /// Exports the complete artwork + background fill (plus optional dot grid) as 1080x1080 PNG.
  static Future<Uint8List> exportPng({
    required List<DrawingStroke> strokes,
    required Color backgroundColor,
    int targetSize = NoorConstants.drawingExportSize,
    bool showDotGrid = false,
    Color? dotGridColor,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(targetSize.toDouble(), targetSize.toDouble());
    final rect = Offset.zero & size;

    canvas.drawRect(rect, Paint()..color = backgroundColor);
    if (showDotGrid) {
      paintDotGrid(
        canvas,
        size,
        dotGridColor ?? const Color(0xFF8C777A).withValues(alpha: 0.24),
      );
    }
    canvas.saveLayer(rect, Paint());
    for (final stroke in strokes) {
      paintStroke(canvas, size, stroke);
    }
    canvas.restore();

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(targetSize, targetSize);
      try {
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw StateError('Unable to encode drawing PNG.');
        }
        return byteData.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant JaanDrawingPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activeStroke != activeStroke ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.cachedCommittedImage != cachedCommittedImage ||
        oldDelegate.cachedCount != cachedCount ||
        oldDelegate.showDotGrid != showDotGrid;
  }
}
