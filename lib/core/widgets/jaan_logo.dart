import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Bespoke Onyx8-inspired minimalist monogram for Noor:
/// two interlocking champagne-gold loops anchored by a Carmine Red diamond spark.
class JaanLogoMark extends StatelessWidget {
  const JaanLogoMark({
    super.key,
    this.size = 64,
    this.showJewel = true,
  });

  final double size;
  final bool showJewel;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      label: 'Noor emblem',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _NoorMonogramPainter(
            goldStart: palette.accentEnd,
            goldEnd: palette.accentStart,
            carmineRed: palette.romanticAccent,
            showJewel: showJewel,
          ),
        ),
      ),
    );
  }
}

class _NoorMonogramPainter extends CustomPainter {
  _NoorMonogramPainter({
    required this.goldStart,
    required this.goldEnd,
    required this.carmineRed,
    required this.showJewel,
  });

  final Color goldStart;
  final Color goldEnd;
  final Color carmineRed;
  final bool showJewel;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final strokePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldStart, goldEnd],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Two tilted interlocking pill loops forming an architectural heart/infinity knot.
    void drawLoop(double angleRad) {
      canvas.save();
      canvas.translate(w * 0.5, h * 0.5);
      canvas.rotate(angleRad);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: w * 0.80,
          height: h * 0.42,
        ),
        Radius.circular(w * 0.21),
      );
      canvas.drawRRect(rrect, strokePaint);
      canvas.restore();
    }

    drawLoop(0.785398); // +45 deg
    drawLoop(-0.785398); // -45 deg

    if (showJewel) {
      final cx = w * 0.5;
      final cy = h * 0.5;
      final r = w * 0.11;
      final star = Path()
        ..moveTo(cx, cy - r)
        ..quadraticBezierTo(cx + r * 0.2, cy - r * 0.2, cx + r, cy)
        ..quadraticBezierTo(cx + r * 0.2, cy + r * 0.2, cx, cy + r)
        ..quadraticBezierTo(cx - r * 0.2, cy + r * 0.2, cx - r, cy)
        ..quadraticBezierTo(cx - r * 0.2, cy - r * 0.2, cx, cy - r)
        ..close();

      canvas.drawPath(
        star,
        Paint()
          ..color = carmineRed
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(_NoorMonogramPainter oldDelegate) =>
      oldDelegate.goldStart != goldStart ||
      oldDelegate.goldEnd != goldEnd ||
      oldDelegate.carmineRed != carmineRed ||
      oldDelegate.showJewel != showJewel;
}
