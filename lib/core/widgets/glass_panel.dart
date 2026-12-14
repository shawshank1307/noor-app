import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Tactile archival stationery card with cotton-paper fill, crisp hairline
/// mineral-ink border, and grounded directional shadow.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 20,
    this.blurSigma = 0,
    this.borderColor,
    this.backgroundColor,
    this.boxShadow,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final Color? borderColor;
  final Color? backgroundColor;
  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final radius = BorderRadius.circular(borderRadius);
    final surfaceColor = backgroundColor ?? palette.glassTint;
    final defaultBorder = palette.isDark
        ? palette.outline.withValues(alpha: 0.34)
        : palette.textPrimary.withValues(alpha: 0.11);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? defaultBorder,
          width: 1,
        ),
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color: palette.shadowColor
                    .withValues(alpha: palette.isDark ? 0.34 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 5),
                spreadRadius: -2,
              ),
            ],
      ),
      child: child,
    );
  }
}

/// Editorial keepsake scaffold backdrop with warm Sanzo Wada linen tone.
class JaanScaffoldBackground extends StatelessWidget {
  const JaanScaffoldBackground({
    super.key,
    required this.child,
    this.overlay,
  });

  final Widget child;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: palette.backgroundGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            right: -80,
            width: 300,
            height: 300,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.accentStart
                          .withValues(alpha: palette.isDark ? 0.08 : 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (overlay != null)
            Positioned.fill(child: IgnorePointer(child: overlay!)),
          child,
        ],
      ),
    );
  }
}
