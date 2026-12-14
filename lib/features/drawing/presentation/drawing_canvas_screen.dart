import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/soft_bubble.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';
import 'package:noor/features/drawing/presentation/canvas_painter.dart';
import 'package:noor/features/drawing/presentation/canvas_toolbar.dart';

/// Smooth 60fps freehand & stamp drawing canvas exporting 1080x1080 PNG straight
/// to your partner's widget.
class DrawingCanvasScreen extends StatefulWidget {
  const DrawingCanvasScreen({super.key});

  @override
  State<DrawingCanvasScreen> createState() => _DrawingCanvasScreenState();
}

class _DrawingCanvasScreenState extends State<DrawingCanvasScreen> {
  final List<DrawingStroke> _strokes = [];
  final List<DrawingStroke> _redoStack = [];
  DrawingStroke? _activeStroke;

  Color? _selectedColor;
  BrushSize _brushSize = BrushSize.medium;
  StampKind _selectedStamp = StampKind.none;
  bool _isEraser = false;
  bool _showDotGrid = true;
  bool _exporting = false;

  ui.Image? _cachedImage;
  int _cachedCount = 0;
  int _cacheEpoch = 0;

  @override
  void dispose() {
    _cachedImage?.dispose();
    super.dispose();
  }

  Color _effectiveColor(JaanPalette palette) =>
      _selectedColor ?? palette.drawingColors.first;

  void _rebuildCacheAsync(int canvasPixelSize) {
    final epoch = ++_cacheEpoch;
    final snapshot = List<DrawingStroke>.from(_strokes);
    if (snapshot.isEmpty) {
      _cachedImage?.dispose();
      _cachedImage = null;
      _cachedCount = 0;
      return;
    }

    JaanDrawingPainter.rasterizeCommittedStrokes(
      strokes: snapshot,
      pixelSize: canvasPixelSize.clamp(256, 1080),
    ).then((image) {
      if (!mounted || epoch != _cacheEpoch) {
        image.dispose();
        return;
      }
      setState(() {
        _cachedImage?.dispose();
        _cachedImage = image;
        _cachedCount = snapshot.length;
      });
    });
  }

  Offset _normalize(Offset localPosition, double size) {
    if (size <= 0) return Offset.zero;
    return Offset(
      (localPosition.dx / size).clamp(0.0, 1.0),
      (localPosition.dy / size).clamp(0.0, 1.0),
    );
  }

  void _onPanStart(DragStartDetails details, double size, JaanPalette palette) {
    final pt = _normalize(details.localPosition, size);
    if (_selectedStamp != StampKind.none && !_isEraser) {
      HapticFeedback.lightImpact();
      setState(() {
        _redoStack.clear();
        _strokes.add(
          DrawingStroke(
            points: [pt],
            color: _effectiveColor(palette),
            normalizedWidth: _brushSize.normalizedWidth,
            stampKind: _selectedStamp,
          ),
        );
      });
      _rebuildCacheAsync(size.round());
      return;
    }

    setState(() {
      _redoStack.clear();
      _activeStroke = DrawingStroke(
        points: [pt],
        color: _effectiveColor(palette),
        normalizedWidth: _brushSize.normalizedWidth,
        isEraser: _isEraser,
      );
    });
  }

  void _onPanUpdate(DragUpdateDetails details, double size) {
    final current = _activeStroke;
    if (current == null) return;
    final pt = _normalize(details.localPosition, size);
    final last = current.points.last;
    if ((pt - last).distanceSquared < 0.000002) return;
    setState(() {
      _activeStroke = current.copyWithPoint(pt);
    });
  }

  void _onPanEnd(double size) {
    final current = _activeStroke;
    if (current == null) return;
    setState(() {
      _strokes.add(current);
      _activeStroke = null;
    });
    _rebuildCacheAsync(size.round());
  }

  void _undo(double canvasSize) {
    if (_strokes.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _redoStack.add(_strokes.removeLast());
    });
    _rebuildCacheAsync(canvasSize.round());
  }

  void _redo(double canvasSize) {
    if (_redoStack.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _strokes.add(_redoStack.removeLast());
    });
    _rebuildCacheAsync(canvasSize.round());
  }

  void _clear() {
    if (_strokes.isEmpty && _redoStack.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _strokes.clear();
      _redoStack.clear();
      _activeStroke = null;
      _cacheEpoch++;
      _cachedImage?.dispose();
      _cachedImage = null;
      _cachedCount = 0;
    });
  }

  Future<void> _exportAndReturn(JaanPalette palette) async {
    if (_exporting) return;
    if (_strokes.isEmpty) {
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Draw or stamp something on the pad first.'),
        ),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      HapticFeedback.mediumImpact();
      final bytes = await JaanDrawingPainter.exportPng(
        strokes: _strokes,
        backgroundColor: palette.canvasBackdrop,
        showDotGrid: _showDotGrid,
        dotGridColor: palette.outline.withValues(alpha: 0.20),
      );
      if (mounted) Navigator.of(context).pop(bytes);
    } catch (_) {
      if (mounted) {
        setState(() => _exporting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not export drawing. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final colors = palette.drawingColors;
    final activeColor = _effectiveColor(palette);

    return Scaffold(
      body: JaanScaffoldBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvasSide =
                    (constraints.maxWidth).clamp(220.0, constraints.maxHeight * 0.50);

                return Column(
                  children: [
                    Row(
                      children: [
                        GlassIconButton(
                          icon: LucideIcons.x,
                          tooltip: 'Cancel drawing',
                          onPressed: _exporting
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            'Draw a note',
                            textAlign: TextAlign.center,
                            style: JaanTheme.serifItalic(
                              fontSize: 24,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        GlassIconButton(
                          icon: LucideIcons.grid3x3,
                          tooltip:
                              _showDotGrid ? 'Hide dot grid' : 'Show dot grid',
                          iconColor: _showDotGrid
                              ? palette.romanticAccent
                              : palette.textSecondary,
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _showDotGrid = !_showDotGrid);
                          },
                        ),
                      ],
                    ),
                    const Spacer(),
                    Semantics(
                      label: 'Freehand drawing pad',
                      child: Container(
                        width: canvasSide,
                        height: canvasSide,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: palette.outline.withValues(alpha: 0.25),
                          ),
                          boxShadow: BubbleStyleTokens.softShadow(
                            palette.shadowColor,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: GestureDetector(
                            key: const ValueKey('jaan_drawing_surface'),
                            onPanStart: (d) =>
                                _onPanStart(d, canvasSide, palette),
                            onPanUpdate: (d) => _onPanUpdate(d, canvasSide),
                            onPanEnd: (_) => _onPanEnd(canvasSide),
                            child: RepaintBoundary(
                              child: CustomPaint(
                                size: Size.square(canvasSide),
                                isComplex: true,
                                willChange: _activeStroke != null,
                                painter: JaanDrawingPainter(
                                  strokes: _strokes,
                                  activeStroke: _activeStroke,
                                  backgroundColor: palette.canvasBackdrop,
                                  cachedCommittedImage: _cachedImage,
                                  cachedCount: _cachedCount,
                                  showDotGrid: _showDotGrid,
                                  dotGridColor:
                                      palette.outline.withValues(alpha: 0.24),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "She'll see this on her widget the moment you send it.",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const Spacer(),
                    CanvasToolbar(
                      colors: colors,
                      selectedColor: activeColor,
                      selectedBrushSize: _brushSize,
                      selectedStamp: _selectedStamp,
                      isEraser: _isEraser,
                      canUndo: _strokes.isNotEmpty,
                      canRedo: _redoStack.isNotEmpty,
                      hasStrokes: _strokes.isNotEmpty,
                      onSelectColor: (c) => setState(() {
                        _selectedColor = c;
                        _isEraser = false;
                      }),
                      onSelectBrushSize: (size) => setState(() {
                        _brushSize = size;
                        _selectedStamp = StampKind.none;
                        _isEraser = false;
                      }),
                      onSelectStamp: (kind) => setState(() {
                        _selectedStamp = kind;
                        _isEraser = false;
                      }),
                      onToggleEraser: () => setState(() {
                        _isEraser = !_isEraser;
                        if (_isEraser) _selectedStamp = StampKind.none;
                      }),
                      onUndo: () => _undo(canvasSide),
                      onRedo: () => _redo(canvasSide),
                      onClear: _clear,
                    ),
                    const SizedBox(height: 12),
                    GoldButton(
                      label: 'Send to her widget',
                      icon: LucideIcons.check,
                      isLoading: _exporting,
                      onPressed:
                          _exporting ? null : () => _exportAndReturn(palette),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
