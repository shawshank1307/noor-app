import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Tasteful frosted loading state respecting reduced motion.
class JaanLoadingView extends StatelessWidget {
  const JaanLoadingView({
    super.key,
    this.message = 'Warming up your private frame...',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const JaanLogoMark(size: 56),
              const SizedBox(height: 20),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(palette.romanticAccent),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: JaanTheme.serifItalic(
                  fontSize: 18,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Editorial empty state for screens with no moments yet.
class JaanEmptyView extends StatelessWidget {
  const JaanEmptyView({
    super.key,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Icon(icon, size: 42, color: palette.romanticAccent)
              else
                const JaanLogoMark(size: 64),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: JaanTheme.serifItalic(
                  fontSize: 22,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 22),
                GoldButton(
                  label: actionLabel!,
                  icon: LucideIcons.camera,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Error state with calm messaging and an explicit retry CTA.
class JaanErrorView extends StatelessWidget {
  const JaanErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Could not load right now',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.refreshCw,
                size: 34,
                color: palette.romanticAccent,
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: JaanTheme.serifItalic(
                  fontSize: 21,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 20),
                GlassOutlineButton(
                  label: 'Try again',
                  icon: LucideIcons.rotateCcw,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Persistent slim glass banner displayed when device is offline.
class JaanOfflineBanner extends StatelessWidget {
  const JaanOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      liveRegion: true,
      label: 'You are offline. Showing your cached moments.',
      child: GlassPanel(
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        borderColor: palette.romanticAccent.withValues(alpha: 0.6),
        child: Row(
          children: [
            Icon(
              LucideIcons.wifiOff,
              size: 16,
              color: palette.romanticAccent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Offline — cached moments & pending uploads stay ready.',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textPrimary,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
