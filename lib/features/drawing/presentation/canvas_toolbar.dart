import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Drawing controls: 8 colors, 3 brush sizes, eraser, undo/redo, and clear.
class CanvasToolbar extends StatelessWidget {
  const CanvasToolbar({
    super.key,
    required this.colors,
    required this.selectedColor,
    required this.selectedBrushSize,
    required this.isEraser,
    required this.canUndo,
    required this.canRedo,
    required this.hasStrokes,
    required this.onSelectColor,
    required this.onSelectBrushSize,
    required this.onToggleEraser,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
  });

  final List<Color> colors;
  final Color selectedColor;
  final BrushSize selectedBrushSize;
  final bool isEraser;
  final bool canUndo;
  final bool canRedo;
  final bool hasStrokes;
  final ValueChanged<Color> onSelectColor;
  final ValueChanged<BrushSize> onSelectBrushSize;
  final VoidCallback onToggleEraser;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;

    return GlassPanel(
      borderRadius: 30,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 8 color swatches in one balanced row (44px+ vertical target)
          Row(
            children: [
              for (var i = 0; i < colors.length; i++)
                Expanded(
                  child: _ColorSwatchButton(
                    color: colors[i],
                    index: i,
                    selected: !isEraser &&
                        selectedColor.toARGB32() == colors[i].toARGB32(),
                    borderColor: palette.accentStart,
                    onTap: () => onSelectColor(colors[i]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Brush sizes + Eraser + Undo/Redo + Clear in a single sleek row on phones
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            runSpacing: 6,
            children: [
              for (final size in BrushSize.values)
                _BrushSizeButton(
                  brushSize: size,
                  selected: selectedBrushSize == size,
                  dotColor: isEraser ? palette.textSecondary : selectedColor,
                  onTap: () => onSelectBrushSize(size),
                ),
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: palette.glassBorder,
              ),
              GlassIconButton(
                icon: LucideIcons.eraser,
                tooltip: 'Eraser',
                size: 44,
                iconSize: 18,
                iconColor:
                    isEraser ? palette.onSentBubble : palette.textPrimary,
                backgroundColor:
                    isEraser ? palette.romanticAccent : Colors.white.withValues(alpha: 0.85),
                onPressed: onToggleEraser,
              ),
              GlassIconButton(
                icon: LucideIcons.undo2,
                tooltip: 'Undo',
                size: 44,
                iconSize: 18,
                iconColor: canUndo
                    ? palette.textPrimary
                    : palette.textSecondary.withValues(alpha: 0.4),
                onPressed: canUndo ? onUndo : null,
              ),
              GlassIconButton(
                icon: LucideIcons.redo2,
                tooltip: 'Redo',
                size: 44,
                iconSize: 18,
                iconColor: canRedo
                    ? palette.textPrimary
                    : palette.textSecondary.withValues(alpha: 0.4),
                onPressed: canRedo ? onRedo : null,
              ),
              GlassIconButton(
                icon: LucideIcons.trash2,
                tooltip: 'Clear canvas',
                size: 44,
                iconSize: 18,
                iconColor: hasStrokes
                    ? palette.romanticAccent
                    : palette.textSecondary.withValues(alpha: 0.4),
                onPressed: hasStrokes ? onClear : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.index,
    required this.selected,
    required this.borderColor,
    required this.onTap,
  });

  final Color color;
  final int index;
  final bool selected;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Color ${index + 1}',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: selected ? 30 : 24,
              height: selected ? 30 : 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? borderColor
                      : Colors.black.withValues(alpha: 0.14),
                  width: selected ? 2.6 : 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrushSizeButton extends StatelessWidget {
  const _BrushSizeButton({
    required this.brushSize,
    required this.selected,
    required this.dotColor,
    required this.onTap,
  });

  final BrushSize brushSize;
  final bool selected;
  final Color dotColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Tooltip(
      message: '${brushSize.label} brush',
      child: Semantics(
        button: true,
        selected: selected,
        label: '${brushSize.label} brush',
        child: SizedBox(
          width: 44,
          height: 44,
          child: Material(
            color: selected
                ? palette.romanticAccent.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.85),
            shape: CircleBorder(
              side: BorderSide(
                color: selected
                    ? palette.romanticAccent
                    : Colors.black.withValues(alpha: 0.08),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(
                child: Container(
                  width: brushSize.indicatorSize,
                  height: brushSize.indicatorSize,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
