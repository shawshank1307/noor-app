import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:noor/app/constants.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';
import 'package:material_ui/material_ui.dart';

/// Renders smooth quadratic Bezier strokes and supports live `BlendMode.clear` erasing.
class JaanDrawingPainter extends CustomPainter {
  const JaanDrawingPainter({
    required this.strokes,
    required this.activeStroke,
    required this.backgroundColor,
    this.cachedCommittedImage,
    this.cachedCount = 0,
  });

  final List<DrawingStroke> strokes;
  final DrawingStroke? activeStroke;
  final Color backgroundColor;
  final ui.Image? cachedCommittedImage;
  final int cachedCount;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = backgroundColor);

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

  /// Paints a single [DrawingStroke] using midpoint quadratic Bezier smoothing.
  static void paintStroke(Canvas canvas, Size size, DrawingStroke stroke) {
    if (stroke.points.isEmpty) return;

    final scale = size.shortestSide;
    final strokeWidth = (stroke.normalizedWidth * scale).clamp(1.5, 96.0);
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

  /// Exports the complete artwork + background fill as a 1080x1080 PNG.
  static Future<Uint8List> exportPng({
    required List<DrawingStroke> strokes,
    required Color backgroundColor,
    int targetSize = NoorConstants.drawingExportSize,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(targetSize.toDouble(), targetSize.toDouble());
    final rect = Offset.zero & size;

    canvas.drawRect(rect, Paint()..color = backgroundColor);
    canvas.saveLayer(rect, Paint());
    for (final stroke in strokes) {
      paintStroke(canvas, size, stroke);
    }
    canvas.restore();

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(targetSize, targetSize);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Unable to encode drawing PNG.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  @override
  bool shouldRepaint(JaanDrawingPainter oldDelegate) {
    return oldDelegate.activeStroke != activeStroke ||
        oldDelegate.strokes != strokes ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.cachedCommittedImage != cachedCommittedImage ||
        oldDelegate.cachedCount != cachedCount;
  }
}
