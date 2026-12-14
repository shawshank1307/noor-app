import 'package:material_ui/material_ui.dart';

/// Preset brush widths expressed in logical pixels relative to a 1080px export canvas.
enum BrushSize {
  fine('Fine', 10.0, 6.0),
  medium('Medium', 24.0, 12.0),
  bold('Bold', 46.0, 20.0);

  const BrushSize(this.label, this.exportWidthPx, this.indicatorSize);

  final String label;

  /// Stroke width at 1080x1080 export resolution.
  final double exportWidthPx;

  /// Diameter of the toolbar dot indicator.
  final double indicatorSize;

  /// Normalized width relative to canvas dimension.
  double get normalizedWidth => exportWidthPx / 1080.0;
}

/// Optional vector stamp types placed with a single tap on the drawing pad.
enum StampKind { none, heart, sparkle }

/// Immutable freehand stroke or single-tap stamp in normalized [0..1] canvas coordinates.
@immutable
class DrawingStroke {
  const DrawingStroke({
    required this.points,
    required this.color,
    required this.normalizedWidth,
    this.isEraser = false,
    this.stampKind = StampKind.none,
  });

  final List<Offset> points;
  final Color color;
  final double normalizedWidth;
  final bool isEraser;
  final StampKind stampKind;

  DrawingStroke copyWithPoint(Offset nextPoint) {
    return DrawingStroke(
      points: [...points, nextPoint],
      color: color,
      normalizedWidth: normalizedWidth,
      isEraser: isEraser,
      stampKind: stampKind,
    );
  }
}
