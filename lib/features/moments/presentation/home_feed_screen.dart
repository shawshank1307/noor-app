import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/app/router.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/snow_overlay.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/utils/connectivity_provider.dart';
import 'package:noor/core/utils/time_ago.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:noor/core/widgets/soft_bubble.dart';
import 'package:noor/core/widgets/state_views.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/data/moments_repository.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/moments/presentation/heart_pulse_overlay.dart';
import 'package:noor/features/moments/presentation/moment_detail_screen.dart';
import 'package:noor/features/moments/presentation/moment_photo_view.dart';
import 'package:noor/features/moments/presentation/send_moment_sheet.dart';
import 'package:noor/features/notifications/notification_service.dart';
import 'package:noor/features/notifications/permission_primer_sheet.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:noor/features/widget_sync/widget_sync_service.dart';

class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  int _heartPulseTrigger = 0;
  String? _lastSyncedPartnerMomentId;
  bool _checkedNotifications = false;
  bool _sendingText = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initNotifications());
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    if (_checkedNotifications || !mounted) return;
    _checkedNotifications = true;

    if (ref.read(previewModeProvider)) return;

    final notif = ref.read(notificationServiceProvider);
    await notif.initialize();

    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null || !mounted) return;

    final granted = await notif.isPermissionGranted();
    if (granted) {
      await notif.syncTokenForUser(uid);
      return;
    }

    final prefs = ref.read(sharedPreferencesProvider);
    final shouldShow = await notif.shouldShowPermissionPrimer(prefs);
    if (!shouldShow || !mounted) return;

    final pair = ref.read(activePairProvider).value;
    final partnerName = pair?.partnerFor(uid)?.displayName ?? 'your partner';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PermissionPrimerSheet(
        uid: uid,
        partnerName: partnerName,
      ),
    );
  }

  Future<void> _openSendSheet({Uint8List? initialDrawingBytes}) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendMomentSheet(
        initialDrawingBytes: initialDrawingBytes,
      ),
    );
    if (sent == true && mounted) {
      setState(() => _heartPulseTrigger += 1);
    }
  }

  Future<void> _openDrawThenSend() async {
    final bytes = await context.push<Uint8List>(JaanRoutes.draw);
    if (bytes != null && mounted) {
      await _openSendSheet(initialDrawingBytes: bytes);
    }
  }

  Future<void> _sendTextMessage({
    required String pairId,
    required String myUid,
    required String myName,
  }) async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sendingText) return;

    setState(() => _sendingText = true);
    _messageController.clear();
    await HapticFeedback.lightImpact();

    try {
      await ref.read(momentsRepositoryProvider).sendTextMessage(
            pairId: pairId,
            senderUid: myUid,
            senderName: myName,
            text: text,
            themeId: ref.read(settingsControllerProvider).themeId.id,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingText = false);
    }
  }

  Future<void> _toggleHeart(MomentModel moment, String myUid) async {
    await HapticFeedback.mediumImpact();
    if (!moment.isLikedBy(myUid)) {
      setState(() => _heartPulseTrigger += 1);
    }
    try {
      await ref.read(momentsRepositoryProvider).toggleReaction(
            moment: moment,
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

  void _openDetail(MomentModel moment) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MomentDetailScreen(moment: moment),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inPreview = ref.watch(previewModeProvider);
    final myUid = inPreview
        ? previewUserId
        : (ref.watch(authStateProvider).value?.uid ?? '');
    final myName = inPreview
        ? previewUserProfile.displayName
        : (ref.watch(currentUserProfileProvider).value?.displayName ?? 'You');
    final pair = inPreview
        ? previewPairModel
        : ref.watch(activePairProvider).value;
    final pairId = pair?.id ?? (inPreview ? previewPairId : '');
    final partner = pair?.partnerFor(myUid);

    final momentsAsync = ref.watch(momentsStreamProvider);
    final pendingUpload = ref.watch(momentUploadControllerProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final settings = ref.watch(settingsControllerProvider);

    ref.listen<AsyncValue<List<MomentModel>>>(momentsStreamProvider, (prev, next) {
      final list = next.value;
      if (list == null || list.isEmpty || myUid.isEmpty) return;
      final latestPartner = list.cast<MomentModel?>().firstWhere(
            (m) => m != null && m.senderUid != myUid,
            orElse: () => null,
          );
      if (latestPartner != null &&
          latestPartner.id != _lastSyncedPartnerMomentId) {
        _lastSyncedPartnerMomentId = latestPartner.id;
        ref.read(widgetSyncServiceProvider).syncMoment(
              moment: latestPartner,
              themeId: settings.themeId,
            );
      }
    });

    return Scaffold(
      body: JaanScaffoldBackground(
        overlay: SnowOverlay(enabled: settings.snowEnabled),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: _TopLiquidBar(
                  partnerName: partner?.displayName ?? 'Partner',
                  inPreview: inPreview,
                  onSettingsTap: () => context.push(JaanRoutes.settings),
                ),
              ),
              if (settings.shouldSuggestChristmasTheme)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _DecemberThemeSuggestionBanner(
                    onApply: () => ref
                        .read(settingsControllerProvider.notifier)
                        .setTheme(JaanThemeId.christmasPremium),
                    onDismiss: () => ref
                        .read(settingsControllerProvider.notifier)
                        .dismissDecemberPrompt(),
                  ),
                ),
              if (!isOnline && !inPreview)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: JaanOfflineBanner(),
                ),
              if (pendingUpload != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: _UploadProgressBanner(
                    upload: pendingUpload,
                    onRetry: () => ref
                        .read(momentUploadControllerProvider.notifier)
                        .retryLast(),
                    onDismiss: () => ref
                        .read(momentUploadControllerProvider.notifier)
                        .dismiss(),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    momentsAsync.when(
                      loading: () => const JaanLoadingView(
                        message: 'Opening your couple space...',
                      ),
                      error: (error, _) => JaanErrorView(
                        message: AppFailure.from(error).message,
                        onRetry: () => ref.invalidate(momentsStreamProvider),
                      ),
                      data: (moments) {
                        if (moments.isEmpty) {
                          return JaanEmptyView(
                            title: 'No moments yet',
                            subtitle:
                                'Send a note, photo, or sketch — it lands right on ${partner?.displayName ?? "your partner"}\'s screen.',
                            actionLabel: 'Send first moment',
                            onAction: _openSendSheet,
                          );
                        }

                        final mediaMoments =
                            moments.where((m) => m.hasMedia).toList();
                        final partnerLatestMedia = mediaMoments
                            .cast<MomentModel?>()
                            .firstWhere(
                              (m) => m != null && m.senderUid != myUid,
                              orElse: () => mediaMoments.isNotEmpty
                                  ? mediaMoments.first
                                  : null,
                            );

                        // Chronological order for soft-bubble chat stream (oldest -> newest).
                        final chronological = moments.reversed.toList();

                        return ListView(
                          controller: _scrollController,
                          padding: const EdgeInsets.only(top: 6, bottom: 16),
                          children: [
                            if (partnerLatestMedia != null) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BubbleStyleTokens.horizontalMargin,
                                ),
                                child: SoftMediaBubble(
                                  fullWidth: true,
                                  height: 230,
                                  isMine: partnerLatestMedia.senderUid == myUid,
                                  isLiked: partnerLatestMedia.isLikedBy(myUid),
                                  timestampLabel:
                                      '${partnerLatestMedia.senderName} · ${formatTimeAgo(partnerLatestMedia.createdAt)}',
                                  onTap: () => _openDetail(partnerLatestMedia),
                                  onDoubleTap: () =>
                                      _toggleHeart(partnerLatestMedia, myUid),
                                  media: Hero(
                                    tag: 'hero_${partnerLatestMedia.id}',
                                    child: MomentPhotoView(
                                      imageUrl: partnerLatestMedia.imageUrl,
                                    ),
                                  ),
                                ),
                              ),
                              if (mediaMoments.length > 1) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 68,
                                  child: ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal:
                                          BubbleStyleTokens.horizontalMargin,
                                    ),
                                    scrollDirection: Axis.horizontal,
                                    itemCount: mediaMoments.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      final item = mediaMoments[index];
                                      return _FramelessHistoryThumb(
                                        moment: item,
                                        isActive:
                                            item.id == partnerLatestMedia.id,
                                        onTap: () => _openDetail(item),
                                      );
                                    },
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                            ],
                            for (var i = 0; i < chronological.length; i++)
                              _buildTimelineBubble(
                                chronological: chronological,
                                index: i,
                                myUid: myUid,
                                heroMediaId: partnerLatestMedia?.id,
                              ),
                          ],
                        );
                      },
                    ),
                    Center(
                      child: HeartPulseOverlay(triggerKey: _heartPulseTrigger),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: _SoftComposerBar(
                  controller: _messageController,
                  sending: _sendingText,
                  onCameraOrGallery: _openSendSheet,
                  onDraw: _openDrawThenSend,
                  onSendText: pairId.isEmpty
                      ? null
                      : () => _sendTextMessage(
                            pairId: pairId,
                            myUid: myUid,
                            myName: myName,
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineBubble({
    required List<MomentModel> chronological,
    required int index,
    required String myUid,
    String? heroMediaId,
  }) {
    final item = chronological[index];
    final prev = index > 0 ? chronological[index - 1] : null;
    final next =
        index < chronological.length - 1 ? chronological[index + 1] : null;
    final isMine = item.senderUid == myUid;
    final isPinnedHeroMedia = item.id == heroMediaId;
    final hasAttachedCaption = item.hasMedia && item.caption.isNotEmpty;

    final position = BubbleGroupHelper.positionAt(
      prevSenderUid: prev?.senderUid,
      currentSenderUid: item.senderUid,
      nextSenderUid: hasAttachedCaption && !isPinnedHeroMedia
          ? item.senderUid
          : next?.senderUid,
    );

    final timeLabel = formatTimeAgo(item.createdAt);

    if (item.isTextOnly) {
      return SoftTextBubble(
        key: ValueKey('msg_${item.id}'),
        text: item.caption,
        timestampLabel: timeLabel,
        isMine: isMine,
        position: position,
        isLiked: item.isLikedBy(myUid),
        onDoubleTap: () => _toggleHeart(item, myUid),
      );
    }

    // Avoid duplicating the hero image right below itself in the chat stream;
    // render its attached caption pill/bubble cleanly in chronological order.
    if (isPinnedHeroMedia) {
      if (!hasAttachedCaption) return const SizedBox.shrink();
      return SoftTextBubble(
        key: ValueKey('cap_${item.id}'),
        text: item.caption,
        timestampLabel: timeLabel,
        isMine: isMine,
        position: BubbleGroupHelper.positionAt(
          prevSenderUid: prev?.senderUid,
          currentSenderUid: item.senderUid,
          nextSenderUid: next?.senderUid,
        ),
        isLiked: item.isLikedBy(myUid),
        onDoubleTap: () => _toggleHeart(item, myUid),
      );
    }

    final mediaWidget = SoftMediaBubble(
      key: ValueKey('media_${item.id}'),
      isMine: isMine,
      position: position,
      isLiked: item.isLikedBy(myUid),
      timestampLabel: timeLabel,
      onTap: () => _openDetail(item),
      onDoubleTap: () => _toggleHeart(item, myUid),
      media: MomentPhotoView(imageUrl: item.imageUrl),
    );

    if (!hasAttachedCaption) return mediaWidget;

    final captionPosition = BubbleGroupHelper.positionAt(
      prevSenderUid: item.senderUid,
      currentSenderUid: item.senderUid,
      nextSenderUid: next?.senderUid,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mediaWidget,
        SoftTextBubble(
          key: ValueKey('cap_${item.id}'),
          text: item.caption,
          timestampLabel: timeLabel,
          isMine: isMine,
          position: captionPosition,
          isLiked: item.isLikedBy(myUid),
          onDoubleTap: () => _toggleHeart(item, myUid),
        ),
      ],
    );
  }
}

class _TopLiquidBar extends StatelessWidget {
  const _TopLiquidBar({
    required this.partnerName,
    required this.inPreview,
    required this.onSettingsTap,
  });

  final String partnerName;
  final bool inPreview;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return GlassPanel(
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const JaanLogoMark(size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      NoorConstants.appName,
                      style: JaanTheme.serifItalic(
                        fontSize: 22,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (inPreview) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.romanticAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Preview',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: palette.romanticAccent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.pineAccent,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'With $partnerName',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GlassIconButton(
            icon: LucideIcons.settings,
            tooltip: 'Theme and settings',
            onPressed: onSettingsTap,
          ),
        ],
      ),
    );
  }
}

class _FramelessHistoryThumb extends StatelessWidget {
  const _FramelessHistoryThumb({
    required this.moment,
    required this.isActive,
    required this.onTap,
  });

  final MomentModel moment;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      button: true,
      label:
          'Moment from ${moment.senderName}, ${formatTimeAgo(moment.createdAt)}',
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: isActive ? 1.0 : 0.78,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: BubbleStyleTokens.softShadow(palette.shadowColor),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: MomentPhotoView(
                imageUrl: moment.imageUrl,
                errorIconSize: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SoftComposerBar extends StatefulWidget {
  const _SoftComposerBar({
    required this.controller,
    required this.sending,
    required this.onCameraOrGallery,
    required this.onDraw,
    required this.onSendText,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onCameraOrGallery;
  final VoidCallback onDraw;
  final VoidCallback? onSendText;

  @override
  State<_SoftComposerBar> createState() => _SoftComposerBarState();
}

class _SoftComposerBarState extends State<_SoftComposerBar> {
  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final hasText = widget.controller.text.trim().isNotEmpty;

    return GlassPanel(
      borderRadius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          GlassIconButton(
            icon: LucideIcons.camera,
            tooltip: 'Send photo',
            size: 44,
            iconSize: 19,
            onPressed: widget.onCameraOrGallery,
          ),
          const SizedBox(width: 4),
          GlassIconButton(
            icon: LucideIcons.penTool,
            tooltip: 'Draw a note',
            size: 44,
            iconSize: 19,
            onPressed: widget.onDraw,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: widget.controller,
              maxLength: NoorConstants.maxTextMessageLength,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => widget.onSendText?.call(),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontSize: 15,
                  ),
              decoration: InputDecoration(
                hintText: 'Message...',
                counterText: '',
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.72),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: hasText ? 'Send message' : 'Send moment',
            child: SizedBox(
              width: 44,
              height: 44,
              child: Material(
                color: hasText
                    ? palette.romanticAccent
                    : palette.romanticAccent.withValues(alpha: 0.90),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: hasText
                      ? widget.onSendText
                      : widget.onCameraOrGallery,
                  child: Center(
                    child: widget.sending
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation(palette.onSentBubble),
                            ),
                          )
                        : Icon(
                            hasText ? LucideIcons.send : LucideIcons.plus,
                            size: 19,
                            color: palette.onSentBubble,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadProgressBanner extends StatelessWidget {
  const _UploadProgressBanner({
    required this.upload,
    required this.onRetry,
    required this.onDismiss,
  });

  final PendingMomentUpload upload;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final failed = upload.status == UploadStatus.failed;
    final statusLabel = switch (upload.status) {
      UploadStatus.compressing => 'Preparing photo...',
      UploadStatus.uploading =>
        'Sending moment (${(upload.progress * 100).round()}%)',
      UploadStatus.retrying =>
        'Retrying upload (attempt ${upload.attempts})...',
      UploadStatus.failed => upload.errorMessage ?? 'Upload paused',
      UploadStatus.succeeded => 'Sent',
    };

    return GlassPanel(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                failed ? LucideIcons.refreshCw : LucideIcons.send,
                size: 16,
                color: palette.romanticAccent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.textPrimary,
                      ),
                ),
              ),
              if (failed) ...[
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 36),
                    foregroundColor: palette.romanticAccent,
                  ),
                  child: const Text('Retry'),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: Icon(
                    LucideIcons.x,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                  tooltip: 'Dismiss',
                ),
              ],
            ],
          ),
          if (!failed) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: upload.progress.clamp(0.05, 1.0),
                minHeight: 4,
                backgroundColor: palette.shadowColor.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation(palette.romanticAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecemberThemeSuggestionBanner extends StatelessWidget {
  const _DecemberThemeSuggestionBanner({
    required this.onApply,
    required this.onDismiss,
  });

  final VoidCallback onApply;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return GlassPanel(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Icon(
            LucideIcons.snowflake,
            size: 16,
            color: palette.romanticAccent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'December mood: switch to Pompeian & Ivory?',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.textPrimary,
                  ),
            ),
          ),
          TextButton(
            onPressed: onApply,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              foregroundColor: palette.romanticAccent,
            ),
            child: const Text('Apply'),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: Icon(
              LucideIcons.x,
              size: 16,
              color: palette.textSecondary,
            ),
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }
}
