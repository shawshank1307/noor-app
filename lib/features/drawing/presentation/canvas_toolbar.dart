import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';

/// Drawing controls: 8 colors, 3 brush sizes, stamps (heart/sparkle), eraser, undo/redo, clear.
class CanvasToolbar extends StatelessWidget {
  const CanvasToolbar({
    super.key,
    required this.colors,
    required this.selectedColor,
    required this.selectedBrushSize,
    required this.selectedStamp,
    required this.isEraser,
    required this.canUndo,
    required this.canRedo,
    required this.hasStrokes,
    required this.onSelectColor,
    required this.onSelectBrushSize,
    required this.onSelectStamp,
    required this.onToggleEraser,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
  });

  final List<Color> colors;
  final Color selectedColor;
  final BrushSize selectedBrushSize;
  final StampKind selectedStamp;
  final bool isEraser;
  final bool canUndo;
  final bool canRedo;
  final bool hasStrokes;
  final ValueChanged<Color> onSelectColor;
  final ValueChanged<BrushSize> onSelectBrushSize;
  final ValueChanged<StampKind> onSelectStamp;
  final VoidCallback onToggleEraser;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;

    return GlassPanel(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (var i = 0; i < colors.length; i++)
                Expanded(
                  child: _ColorSwatchButton(
                    color: colors[i],
                    index: i,
                    selected: !isEraser &&
                        selectedColor.toARGB32() == colors[i].toARGB32(),
                    borderColor: palette.accentEnd,
                    onTap: () => onSelectColor(colors[i]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < BrushSize.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    _BrushSizeButton(
                      brushSize: BrushSize.values[i],
                      selected: selectedStamp == StampKind.none &&
                          !isEraser &&
                          selectedBrushSize == BrushSize.values[i],
                      dotColor:
                          isEraser ? palette.textSecondary : selectedColor,
                      onTap: () => onSelectBrushSize(BrushSize.values[i]),
                    ),
                  ],
                  Container(
                    width: 1,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: palette.outline.withValues(alpha: 0.25),
                  ),
                  GlassIconButton(
                    icon: LucideIcons.heart,
                    tooltip: 'Heart stamp',
                    size: 42,
                    iconSize: 17,
                    iconColor: selectedStamp == StampKind.heart
                        ? palette.onSentBubble
                        : palette.romanticAccent,
                    backgroundColor: selectedStamp == StampKind.heart
                        ? palette.romanticAccent
                        : palette.glassTint,
                    onPressed: () => onSelectStamp(
                      selectedStamp == StampKind.heart
                          ? StampKind.none
                          : StampKind.heart,
                    ),
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: LucideIcons.sparkles,
                    tooltip: 'Sparkle stamp',
                    size: 42,
                    iconSize: 17,
                    iconColor: selectedStamp == StampKind.sparkle
                        ? palette.onSentBubble
                        : palette.accentEnd,
                    backgroundColor: selectedStamp == StampKind.sparkle
                        ? palette.romanticAccent
                        : palette.glassTint,
                    onPressed: () => onSelectStamp(
                      selectedStamp == StampKind.sparkle
                          ? StampKind.none
                          : StampKind.sparkle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: LucideIcons.eraser,
                    tooltip: 'Eraser',
                    size: 42,
                    iconSize: 17,
                    iconColor:
                        isEraser ? palette.onSentBubble : palette.textPrimary,
                    backgroundColor:
                        isEraser ? palette.romanticAccent : palette.glassTint,
                    onPressed: onToggleEraser,
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: LucideIcons.undo2,
                    tooltip: 'Undo',
                    size: 42,
                    iconSize: 17,
                    iconColor: canUndo
                        ? palette.textPrimary
                        : palette.textSecondary.withValues(alpha: 0.45),
                    onPressed: canUndo ? onUndo : null,
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: LucideIcons.redo2,
                    tooltip: 'Redo',
                    size: 42,
                    iconSize: 17,
                    iconColor: canRedo
                        ? palette.textPrimary
                        : palette.textSecondary.withValues(alpha: 0.45),
                    onPressed: canRedo ? onRedo : null,
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: LucideIcons.trash2,
                    tooltip: 'Clear canvas',
                    size: 42,
                    iconSize: 17,
                    iconColor: hasStrokes
                        ? palette.romanticAccent
                        : palette.textSecondary.withValues(alpha: 0.45),
                    onPressed: hasStrokes ? onClear : null,
                  ),
                ],
              ),
            ),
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
                ? palette.romanticAccent.withValues(alpha: 0.16)
                : palette.glassTint,
            shape: CircleBorder(
              side: BorderSide(
                color: selected
                    ? palette.romanticAccent
                    : palette.outline.withValues(alpha: 0.25),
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
