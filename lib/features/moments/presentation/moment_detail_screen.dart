import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/utils/time_ago.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/soft_bubble.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/data/moments_repository.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/moments/presentation/heart_pulse_overlay.dart';
import 'package:noor/features/moments/presentation/moment_photo_view.dart';

/// Full-screen moment viewer using the frameless 23px soft-bubble photo card
/// and bottom-right translucent timestamp pill.
class MomentDetailScreen extends ConsumerStatefulWidget {
  const MomentDetailScreen({
    super.key,
    required this.moment,
  });

  final MomentModel moment;

  @override
  ConsumerState<MomentDetailScreen> createState() => _MomentDetailScreenState();
}

class _MomentDetailScreenState extends ConsumerState<MomentDetailScreen> {
  int _heartTrigger = 0;
  bool _deleting = false;

  Future<void> _toggleHeart(MomentModel current, String myUid) async {
    await HapticFeedback.mediumImpact();
    if (!current.isLikedBy(myUid)) {
      setState(() => _heartTrigger += 1);
    }
    try {
      await ref.read(momentsRepositoryProvider).toggleReaction(
            moment: current,
            userUid: myUid,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  Future<void> _deleteMoment(MomentModel current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.jaan.bgTop,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Text(
          'Remove this moment?',
          style: JaanTheme.serifItalic(
            fontSize: 22,
            color: context.jaan.textPrimary,
          ),
        ),
        content: Text(
          'This removes the photo from both you and your partner.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: context.jaan.romanticAccent,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(momentsRepositoryProvider).deleteMoment(current);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final inPreview = ref.watch(previewModeProvider);
    final isReady = ref.watch(firebaseReadyProvider);
    final localProfile = ref.watch(localSessionProvider);
    final myUid = inPreview
        ? previewUserId
        : isReady
            ? (ref.watch(authStateProvider).value?.uid ?? '')
            : (localProfile?.uid ?? previewUserId);
    final moments = ref.watch(momentsStreamProvider).value ?? const [];
    final liveMoment = moments.cast<MomentModel?>().firstWhere(
          (m) => m?.id == widget.moment.id,
          orElse: () => widget.moment,
        )!;
    final isLiked = liveMoment.isLikedBy(myUid);
    final isMine = liveMoment.senderUid == myUid;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: JaanScaffoldBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    GlassIconButton(
                      icon: LucideIcons.chevronLeft,
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMine ? 'Sent by you' : liveMoment.senderName,
                            style: JaanTheme.serifItalic(
                              fontSize: 22,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            formatTimeAgo(liveMoment.createdAt),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    if (isMine)
                      GlassIconButton(
                        icon: LucideIcons.trash2,
                        tooltip: 'Delete moment',
                        onPressed:
                            _deleting ? null : () => _deleteMoment(liveMoment),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SoftMediaBubble(
                        fullWidth: true,
                        height: double.infinity,
                        isMine: isMine,
                        isLiked: isLiked,
                        timestampLabel: formatTimeAgo(liveMoment.createdAt),
                        animateAppear: false,
                        onDoubleTap: () => _toggleHeart(liveMoment, myUid),
                        media: Hero(
                          tag: 'moment_${liveMoment.id}',
                          child: MomentPhotoView(
                            imageUrl: liveMoment.imageUrl,
                            errorIconSize: 48,
                            fadeInDuration: reducedMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 280),
                          ),
                        ),
                      ),
                      HeartPulseOverlay(triggerKey: _heartTrigger),
                    ],
                  ),
                ),
                if (liveMoment.caption.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SoftTextBubble(
                    text: liveMoment.caption,
                    timestampLabel: formatTimeAgo(liveMoment.createdAt),
                    isMine: isMine,
                    position: BubblePosition.solo,
                    isLiked: isLiked,
                    animateAppear: false,
                  ),
                ],
                const SizedBox(height: 10),
                GlassPanel(
                  borderRadius: 24,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            liveMoment.type == MomentType.drawing
                                ? LucideIcons.penTool
                                : LucideIcons.camera,
                            size: 16,
                            color: palette.romanticAccent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            liveMoment.type == MomentType.drawing
                                ? 'Hand-drawn note'
                                : 'Captured moment',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                      GlassIconButton(
                        icon: LucideIcons.heart,
                        tooltip:
                            isLiked ? 'Unlike moment' : 'Send heart reaction',
                        iconColor: isLiked
                            ? palette.onSentBubble
                            : palette.romanticAccent,
                        backgroundColor: isLiked
                            ? palette.romanticAccent
                            : palette.glassTint,
                        onPressed: () => _toggleHeart(liveMoment, myUid),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
