import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Position of a bubble inside a consecutive group from the same sender.
enum BubblePosition {
  solo,
  first,
  middle,
  last,
}

/// Computes consecutive sender grouping across a chronological message list.
class BubbleGroupHelper {
  const BubbleGroupHelper._();

  static BubblePosition positionAt({
    required String? prevSenderUid,
    required String currentSenderUid,
    required String? nextSenderUid,
  }) {
    final samePrev = prevSenderUid == currentSenderUid;
    final sameNext = nextSenderUid == currentSenderUid;
    if (samePrev && sameNext) return BubblePosition.middle;
    if (!samePrev && sameNext) return BubblePosition.first;
    if (samePrev && !sameNext) return BubblePosition.last;
    return BubblePosition.solo;
  }
}

/// Canonical soft-bubble design tokens shared across chat bubbles, photo cards, and widgets.
class BubbleStyleTokens {
  const BubbleStyleTokens._();

  static const double outerRadius = 23.0;
  static const double groupedInnerRadius = 6.0;
  static const double horizontalMargin = 12.0;
  static const double maxWidthFraction = 0.75;
  static const EdgeInsets textPadding =
      EdgeInsets.symmetric(vertical: 10, horizontal: 14);

  /// Returns exact WhatsApp / iMessage-style corner radii with zero tails:
  /// outer corners stay at 23px; corners touching adjacent bubbles from the
  /// same sender shrink to 6px; the last bubble restores full 23px.
  static BorderRadius borderRadiusFor({
    required bool isMine,
    required BubblePosition position,
  }) {
    const outer = Radius.circular(outerRadius);
    const inner = Radius.circular(groupedInnerRadius);

    if (position == BubblePosition.solo) {
      return const BorderRadius.all(outer);
    }

    if (isMine) {
      return switch (position) {
        BubblePosition.solo => const BorderRadius.all(outer),
        BubblePosition.first => const BorderRadius.only(
            topLeft: outer,
            topRight: outer,
            bottomLeft: outer,
            bottomRight: inner,
          ),
        BubblePosition.middle => const BorderRadius.only(
            topLeft: outer,
            topRight: inner,
            bottomLeft: outer,
            bottomRight: inner,
          ),
        BubblePosition.last => const BorderRadius.only(
            topLeft: outer,
            topRight: inner,
            bottomLeft: outer,
            bottomRight: outer,
          ),
      };
    }

    return switch (position) {
      BubblePosition.solo => const BorderRadius.all(outer),
      BubblePosition.first => const BorderRadius.only(
          topLeft: outer,
          topRight: outer,
          bottomLeft: inner,
          bottomRight: outer,
        ),
      BubblePosition.middle => const BorderRadius.only(
          topLeft: inner,
          topRight: outer,
          bottomLeft: inner,
          bottomRight: outer,
        ),
      BubblePosition.last => const BorderRadius.only(
          topLeft: inner,
          topRight: outer,
          bottomLeft: outer,
          bottomRight: outer,
        ),
    };
  }

  static List<BoxShadow> softShadow(Color baseShadowColor) => [
        BoxShadow(
          color: baseShadowColor.withValues(alpha: 0.08),
          blurRadius: 12,
          offset: const Offset(0, 3),
          spreadRadius: -1,
        ),
      ];
}

/// Smooth fade + slight scale-up (0.96 -> 1.0) entrance animation for new messages & photos.
class SoftBubbleAppear extends StatefulWidget {
  const SoftBubbleAppear({
    super.key,
    required this.child,
    this.animate = true,
  });

  final Widget child;
  final bool animate;

  @override
  State<SoftBubbleAppear> createState() => _SoftBubbleAppearState();
}

class _SoftBubbleAppearState extends State<SoftBubbleAppear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);

    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: ScaleTransition(
        scale: _scale,
        child: widget.child,
      ),
    );
  }
}

/// Borderless soft text bubble with 10x14 padding, 75% max width, 12px flush margin,
/// consecutive-sender 6px touching corners, and subtle shadow.
class SoftTextBubble extends StatelessWidget {
  /// Soft-bubble text card with 10x14 padding, 75% max width, 12px flush margin,
  /// optional left-ruled reply quote, and consecutive-sender 6px touching corners.
  const SoftTextBubble({
    super.key,
    required this.text,
    required this.timestampLabel,
    required this.isMine,
    this.position = BubblePosition.solo,
    this.isLiked = false,
    this.replyPreview,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.animateAppear = true,
  });

  final String text;
  final String timestampLabel;
  final bool isMine;
  final BubblePosition position;
  final bool isLiked;
  final String? replyPreview;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final bool animateAppear;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = screenWidth * BubbleStyleTokens.maxWidthFraction;
    final radius = BubbleStyleTokens.borderRadiusFor(
      isMine: isMine,
      position: position,
    );

    final bgColor = isMine ? palette.sentBubble : palette.receivedBubble;
    final fgColor = isMine ? palette.onSentBubble : palette.onReceivedBubble;
    final metaColor = fgColor.withValues(alpha: 0.72);

    return SoftBubbleAppear(
      animate: animateAppear,
      child: Padding(
        padding: EdgeInsets.only(
          left: BubbleStyleTokens.horizontalMargin,
          right: BubbleStyleTokens.horizontalMargin,
          top: (position == BubblePosition.middle ||
                  position == BubblePosition.last)
              ? 2
              : 8,
          bottom: (position == BubblePosition.first ||
                  position == BubblePosition.middle)
              ? 1
              : 4,
        ),
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: GestureDetector(
              onTap: onTap,
              onDoubleTap: onDoubleTap,
              onLongPress: onLongPress,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: radius,
                  border: isMine
                      ? null
                      : Border.all(
                          color: palette.outline.withValues(alpha: 0.16),
                          width: 1,
                        ),
                  boxShadow: BubbleStyleTokens.softShadow(palette.shadowColor),
                ),
                child: Padding(
                  padding: BubbleStyleTokens.textPadding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: isMine
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      if (replyPreview != null &&
                          replyPreview!.trim().isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (isMine ? palette.onSentBubble : palette.romanticAccent)
                                .withValues(alpha: isMine ? 0.14 : 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border(
                              left: BorderSide(
                                color: isMine
                                    ? palette.accentStart
                                    : palette.romanticAccent,
                                width: 2.5,
                              ),
                            ),
                          ),
                          child: Text(
                            replyPreview!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: fgColor.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                      Text(
                        text,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: fgColor,
                              fontSize: 15,
                              height: 1.35,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLiked) ...[
                            Icon(
                              LucideIcons.heart,
                              size: 11,
                              color: isMine
                                  ? palette.accentStart
                                  : palette.romanticAccent,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            timestampLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: metaColor,
                            ),
                          ),
                        ],
                      ),
                    ],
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

/// Frameless, borderless media bubble clipped directly to the 23px soft-bubble shape
/// with a small translucent timestamp pill overlaid at bottom-right.
class SoftMediaBubble extends StatelessWidget {
  const SoftMediaBubble({
    super.key,
    required this.media,
    required this.timestampLabel,
    required this.isMine,
    this.position = BubblePosition.solo,
    this.isLiked = false,
    this.width,
    this.height,
    this.fullWidth = false,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.animateAppear = true,
  });

  final Widget media;
  final String timestampLabel;
  final bool isMine;
  final BubblePosition position;
  final bool isLiked;
  final double? width;
  final double? height;
  final bool fullWidth;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final bool animateAppear;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final mediaWidth =
        width ?? (fullWidth ? screenWidth - 24 : screenWidth * 0.72);
    final mediaHeight = height ?? mediaWidth;
    final radius = BubbleStyleTokens.borderRadiusFor(
      isMine: isMine,
      position: position,
    );

    final content = GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      onLongPress: onLongPress,
      child: Container(
        width: fullWidth ? double.infinity : mediaWidth,
        height: mediaHeight,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: BubbleStyleTokens.softShadow(palette.shadowColor),
        ),
        child: ClipRRect(
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              media,
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.pillBackground,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLiked) ...[
                        Icon(
                          LucideIcons.heart,
                          size: 11,
                          color: palette.romanticAccent,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        timestampLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (fullWidth) {
      return SoftBubbleAppear(animate: animateAppear, child: content);
    }

    return SoftBubbleAppear(
      animate: animateAppear,
      child: Padding(
        padding: EdgeInsets.only(
          left: BubbleStyleTokens.horizontalMargin,
          right: BubbleStyleTokens.horizontalMargin,
          top: (position == BubblePosition.middle ||
                  position == BubblePosition.last)
              ? 2
              : 8,
          bottom: (position == BubblePosition.first ||
                  position == BubblePosition.middle)
              ? 1
              : 4,
        ),
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: content,
        ),
      ),
    );
  }
}
