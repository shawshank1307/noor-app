import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Subtle champagne-gold & frosted snow motes capped at 30fps on light Christmas themes.
class SnowOverlay extends StatefulWidget {
  const SnowOverlay({
    super.key,
    required this.enabled,
  });

  final bool enabled;

  @override
  State<SnowOverlay> createState() => _SnowOverlayState();
}

class _SnowOverlayState extends State<SnowOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final _SnowSimulation _simulation;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _simulation = _SnowSimulation();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
  }

  @override
  void didUpdateWidget(SnowOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTickerState();
  }

  void _syncTickerState() {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final palette = context.jaan;
    final shouldRun =
        widget.enabled && palette.themeId.supportsSnow && !reducedMotion;

    if (shouldRun && !_running) {
      _running = true;
      _ticker.start();
    } else if (!shouldRun && _running) {
      _running = false;
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    _simulation.stepIfDue(elapsed);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _simulation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (!widget.enabled || !palette.themeId.supportsSnow || reducedMotion) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: CustomPaint(
        painter: _SnowPainter(
          simulation: _simulation,
          snowColor: Colors.white,
          glintColor: palette.accentEnd,
        ),
      ),
    );
  }
}

class _SnowFlake {
  _SnowFlake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.driftAmplitude,
    required this.phase,
    required this.alpha,
    required this.isGoldGlint,
  });

  double x;
  double y;
  final double radius;
  final double speed;
  final double driftAmplitude;
  final double phase;
  final double alpha;
  final bool isGoldGlint;
}

class _SnowSimulation extends ChangeNotifier {
  _SnowSimulation() {
    final rng = math.Random(2026);
    _flakes = List.generate(28, (index) {
      return _SnowFlake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 1.4 + rng.nextDouble() * 2.0,
        speed: 0.025 + rng.nextDouble() * 0.032,
        driftAmplitude: 0.008 + rng.nextDouble() * 0.014,
        phase: rng.nextDouble() * math.pi * 2,
        alpha: 0.22 + rng.nextDouble() * 0.24,
        isGoldGlint: index % 4 == 0,
      );
    });
  }

  static const Duration _minFrameInterval = Duration(milliseconds: 33);

  late final List<_SnowFlake> _flakes;
  Duration _lastUpdate = Duration.zero;

  List<_SnowFlake> get flakes => _flakes;
  double get elapsedSeconds => _lastUpdate.inMilliseconds / 1000.0;

  void stepIfDue(Duration elapsed) {
    final delta = elapsed - _lastUpdate;
    if (delta < _minFrameInterval) return;

    final dtSeconds = (delta.inMilliseconds / 1000.0).clamp(0.0, 0.1);
    _lastUpdate = elapsed;

    for (final flake in _flakes) {
      flake.y += flake.speed * dtSeconds;
      if (flake.y > 1.04) {
        flake.y = -0.04;
      }
    }
    notifyListeners();
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.simulation,
    required this.snowColor,
    required this.glintColor,
  }) : super(repaint: simulation);

  final _SnowSimulation simulation;
  final Color snowColor;
  final Color glintColor;

  @override
  void paint(Canvas canvas, Size size) {
    final t = simulation.elapsedSeconds;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final flake in simulation.flakes) {
      final sway =
          math.sin((t * 0.85) + flake.phase) * flake.driftAmplitude * size.width;
      final cx = ((flake.x * size.width) + sway) % size.width;
      final cy = flake.y * size.height;

      paint.color = (flake.isGoldGlint ? glintColor : snowColor)
          .withValues(alpha: flake.alpha);
      canvas.drawCircle(Offset(cx, cy), flake.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) =>
      oldDelegate.snowColor != snowColor || oldDelegate.glintColor != glintColor;
}
