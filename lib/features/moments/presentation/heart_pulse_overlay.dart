import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Gentle pulsing heart emblem triggered briefly when sending or reacting to a moment.
/// Respects system reduced-motion preferences.
class HeartPulseOverlay extends StatefulWidget {
  const HeartPulseOverlay({
    super.key,
    required this.triggerKey,
    this.size = 76,
  });

  /// Increment or change this key whenever a pulse should play.
  final int triggerKey;
  final double size;

  @override
  State<HeartPulseOverlay> createState() => _HeartPulseOverlayState();
}

class _HeartPulseOverlayState extends State<HeartPulseOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.55, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 0.96)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.96, end: 1.05),
        weight: 30,
      ),
    ]).animate(_controller);

    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 35),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(HeartPulseOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerKey != oldWidget.triggerKey && widget.triggerKey > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return;
      }
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.triggerKey == 0 || MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }

    final palette = context.jaan;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          if (_controller.isDismissed || _controller.isCompleted) {
            return const SizedBox.shrink();
          }
          return Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              child: child,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.92),
            boxShadow: [
              BoxShadow(
                color: palette.romanticAccent.withValues(alpha: 0.28),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Icon(
            LucideIcons.heart,
            size: widget.size * 0.56,
            color: palette.romanticAccent,
          ),
        ),
      ),
    );
  }
}
