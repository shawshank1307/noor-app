import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Signature Sanzo Wada highlighted CTA button with soft shadow and >= 48dp touch target.
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 52,
    this.borderRadius = 999,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final enabled = onPressed != null && !isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height < 48 ? 48 : height,
          minWidth: 48,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: enabled
                ? palette.ctaGradient
                : LinearGradient(
                    colors: [
                      palette.textPrimary.withValues(alpha: 0.10),
                      palette.textPrimary.withValues(alpha: 0.08),
                    ],
                  ),
            borderRadius: BorderRadius.circular(borderRadius),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: (palette.isDark
                              ? palette.shadowColor
                              : palette.romanticAccent)
                          .withValues(alpha: palette.isDark ? 0.42 : 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(borderRadius),
            child: InkWell(
              onTap: enabled
                  ? () {
                      HapticFeedback.lightImpact();
                      onPressed!();
                    }
                  : null,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    if (isLoading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation(
                            enabled
                                ? palette.onSentBubble
                                : palette.textSecondary,
                          ),
                        ),
                      )
                    else ...[
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: 19,
                          color: enabled
                              ? palette.onSentBubble
                              : palette.textSecondary,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: enabled
                                        ? palette.onSentBubble
                                        : palette.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary tactile paper button with crisp mineral-ink outline and >= 48dp target.
class GlassOutlineButton extends StatelessWidget {
  const GlassOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 50,
    this.borderRadius = 999,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final enabled = onPressed != null && !isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height < 48 ? 48 : height,
          minWidth: 48,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.glassTint,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: palette.outline.withValues(alpha: 0.36),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadowColor
                    .withValues(alpha: palette.isDark ? 0.25 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(borderRadius),
            child: InkWell(
              onTap: enabled
                  ? () {
                      HapticFeedback.selectionClick();
                      onPressed!();
                    }
                  : null,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isLoading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor:
                              AlwaysStoppedAnimation(palette.romanticAccent),
                        ),
                      )
                    else ...[
                      if (icon != null) ...[
                        Icon(icon, size: 19, color: palette.romanticAccent),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: palette.textPrimary,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Accessible icon button guaranteeing >= 44dp hit area with crisp tactile fill.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
    this.backgroundColor,
    this.size = 46,
    this.iconSize = 20,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final Color? backgroundColor;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final effectiveSize = size < 44 ? 44.0 : size;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        enabled: onPressed != null,
        child: Container(
          width: effectiveSize,
          height: effectiveSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: backgroundColor ?? palette.glassTint,
            border: Border.all(
              color: palette.outline.withValues(alpha: 0.26),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadowColor
                    .withValues(alpha: palette.isDark ? 0.28 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onPressed!();
                    },
              child: Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: iconColor ?? palette.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
