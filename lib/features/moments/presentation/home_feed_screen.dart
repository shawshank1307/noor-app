import 'dart:async';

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
import 'package:noor/features/pairing/domain/pair_model.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:noor/features/widget_sync/widget_sync_service.dart';

enum _HomeFeedViewMode { timeline, gallery }

class _MoodPreset {
  const _MoodPreset(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;
}

const _moodPresets = <_MoodPreset>[
  _MoodPreset('coffee', 'Calm', LucideIcons.coffee),
  _MoodPreset('heart', 'Missing you', LucideIcons.heart),
  _MoodPreset('moon', 'Tired', LucideIcons.moon),
  _MoodPreset('sparkles', 'Warm', LucideIcons.sparkles),
  _MoodPreset('book', 'Busy, with you', LucideIcons.bookOpen),
];

IconData _moodIconFor(String? keyOrEmoji) {
  return switch (keyOrEmoji) {
    'coffee' || '☕' => LucideIcons.coffee,
    'heart' || '🤍' => LucideIcons.heart,
    'moon' || '🌙' => LucideIcons.moon,
    'sparkles' || '✨' => LucideIcons.sparkles,
    'book' || '📖' => LucideIcons.bookOpen,
    _ => LucideIcons.smile,
  };
}

class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  _HomeFeedViewMode _viewMode = _HomeFeedViewMode.timeline;
  MomentModel? _replyingTo;
  int _heartPulseTrigger = 0;
  String? _lastSyncedPartnerMomentId;
  bool _checkedNotifications = false;
  bool _sendingText = false;
  DateTime? _nudgeCooldownUntil;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initNotifications());
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    if (_checkedNotifications || !mounted) return;
    _checkedNotifications = true;

    if (ref.read(previewModeProvider) || !ref.read(firebaseReadyProvider)) {
      return;
    }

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
    final replyTarget = _replyingTo;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendMomentSheet(
        initialDrawingBytes: initialDrawingBytes,
        replyToMomentId: replyTarget?.id,
        replyPreview: _buildReplySnippet(replyTarget),
      ),
    );
    if (sent == true && mounted) {
      setState(() {
        _heartPulseTrigger += 1;
        _replyingTo = null;
      });
    }
  }

  Future<void> _openDrawThenSend() async {
    final bytes = await context.push<Uint8List>(JaanRoutes.draw);
    if (bytes != null && mounted) {
      await _openSendSheet(initialDrawingBytes: bytes);
    }
  }

  String? _buildReplySnippet(MomentModel? target) {
    if (target == null) return null;
    if (target.caption.trim().isNotEmpty) return target.caption.trim();
    return target.type == MomentType.drawing
        ? 'Hand-drawn note'
        : 'Photo moment';
  }

  Future<void> _sendTextMessage({
    required String pairId,
    required String myUid,
    required String myName,
  }) async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sendingText) return;

    final replyTarget = _replyingTo;
    setState(() {
      _sendingText = true;
      _replyingTo = null;
    });
    _messageController.clear();
    await HapticFeedback.lightImpact();

    try {
      await ref.read(momentsRepositoryProvider).sendTextMessage(
            pairId: pairId,
            senderUid: myUid,
            senderName: myName,
            text: text,
            themeId: ref.read(settingsControllerProvider).themeId.id,
            replyToMomentId: replyTarget?.id,
            replyPreview: _buildReplySnippet(replyTarget),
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

  Future<void> _sendNudge({
    required String pairId,
    required String myUid,
    required String partnerName,
  }) async {
    final now = DateTime.now();
    if (_nudgeCooldownUntil != null && now.isBefore(_nudgeCooldownUntil!)) {
      return;
    }

    await HapticFeedback.mediumImpact();
    setState(() {
      _heartPulseTrigger += 1;
      _nudgeCooldownUntil = now.add(const Duration(seconds: 60));
    });
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_nudgeCooldownUntil == null ||
          !DateTime.now().isBefore(_nudgeCooldownUntil!)) {
        timer.cancel();
        setState(() => _nudgeCooldownUntil = null);
      } else {
        setState(() {});
      }
    });

    try {
      await ref.read(pairingRepositoryProvider).sendNudge(
            pairId: pairId,
            uid: myUid,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sent a quiet tap to $partnerName.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  Future<void> _openMoodPicker({
    required String pairId,
    required String myUid,
    required PairMemberInfo? currentMe,
  }) async {
    final selected = await showModalBottomSheet<_MoodPreset?>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final palette = ctx.jaan;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
          child: GlassPanel(
            borderRadius: 26,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'How does your day feel?',
                  textAlign: TextAlign.center,
                  style: JaanTheme.serifItalic(
                    fontSize: 22,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final preset in _moodPresets)
                      ChoiceChip(
                        avatar: Icon(
                          preset.icon,
                          size: 15,
                          color: currentMe?.statusText == preset.label
                              ? palette.romanticAccent
                              : palette.textSecondary,
                        ),
                        label: Text(preset.label),
                        selected: currentMe?.statusText == preset.label,
                        selectedColor:
                            palette.romanticAccent.withValues(alpha: 0.16),
                        backgroundColor: palette.bgBottom,
                        side: BorderSide(
                          color: currentMe?.statusText == preset.label
                              ? palette.romanticAccent
                              : palette.outline.withValues(alpha: 0.30),
                        ),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                        onSelected: (_) => Navigator.of(ctx).pop(preset),
                      ),
                  ],
                ),
                if (currentMe?.hasStatus == true) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(
                      const _MoodPreset('', '', LucideIcons.smile),
                    ),
                    child: const Text('Clear status'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || pairId.isEmpty || myUid.isEmpty) return;
    try {
      await ref.read(pairingRepositoryProvider).updateStatus(
            pairId: pairId,
            uid: myUid,
            emoji: selected.key,
            statusText: selected.label,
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

  void _startReply(MomentModel moment) {
    HapticFeedback.selectionClick();
    setState(() => _replyingTo = moment);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final inPreview = ref.watch(previewModeProvider);
    final isFirebaseReady = ref.watch(firebaseReadyProvider);
    final localProfile = ref.watch(localSessionProvider);

    final myUid = inPreview
        ? previewUserId
        : isFirebaseReady
            ? (ref.watch(authStateProvider).value?.uid ?? '')
            : (localProfile?.uid ?? previewUserId);
    final myName = inPreview
        ? previewUserProfile.displayName
        : isFirebaseReady
            ? (ref.watch(currentUserProfileProvider).value?.displayName ?? 'You')
            : (localProfile?.displayName ?? 'You');

    final watchedPair = ref.watch(activePairProvider).value;
    final pair = inPreview ? (watchedPair ?? previewPairModel) : watchedPair;
    final pairId = pair?.id ?? (inPreview ? previewPairId : '');
    final partner = pair?.partnerFor(myUid);
    final me = pair?.meFor(myUid);
    final partnerName = partner?.displayName ?? 'Partner';
    final daysCount = pair?.daysTogether() ?? 1;

    final momentsAsync = ref.watch(momentsStreamProvider);
    final pendingUpload = ref.watch(momentUploadControllerProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final settings = ref.watch(settingsControllerProvider);

    final now = DateTime.now();
    final nudgeInCooldown =
        _nudgeCooldownUntil != null && now.isBefore(_nudgeCooldownUntil!);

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
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                child: _CoupleMasthead(
                  partnerName: partnerName,
                  partnerStatusEmoji: partner?.statusEmoji,
                  partnerStatusText: partner?.statusText,
                  daysTogether: daysCount,
                  inPreview: inPreview,
                  nudgeInCooldown: nudgeInCooldown,
                  onNudge: pairId.isEmpty || myUid.isEmpty
                      ? null
                      : () => _sendNudge(
                            pairId: pairId,
                            myUid: myUid,
                            partnerName: partnerName,
                          ),
                  onSettingsTap: () => context.push(JaanRoutes.settings),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                child: Row(
                  children: [
                    _SelfMoodChip(
                      emoji: me?.statusEmoji,
                      statusText: me?.statusText,
                      onTap: pairId.isEmpty || myUid.isEmpty
                          ? null
                          : () => _openMoodPicker(
                                pairId: pairId,
                                myUid: myUid,
                                currentMe: me,
                              ),
                    ),
                    const Spacer(),
                    _FeedViewSwitch(
                      mode: _viewMode,
                      onChanged: (next) {
                        HapticFeedback.selectionClick();
                        setState(() => _viewMode = next);
                      },
                    ),
                  ],
                ),
              ),
              if (!isOnline && !inPreview && isFirebaseReady)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: JaanOfflineBanner(),
                ),
              if (pendingUpload != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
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
                        message: 'Opening your room...',
                      ),
                      error: (error, _) => JaanErrorView(
                        message: AppFailure.from(error).message,
                        onRetry: () => ref.invalidate(momentsStreamProvider),
                      ),
                      data: (moments) {
                        if (moments.isEmpty) {
                          return JaanEmptyView(
                            title: 'Quiet for now',
                            subtitle:
                                'Leave a note, photo, or sketch—it lands on $partnerName\'s screen.',
                            actionLabel: 'Send the first note',
                            onAction: _openSendSheet,
                          );
                        }

                        final mediaMoments =
                            moments.where((m) => m.hasMedia).toList();

                        if (_viewMode == _HomeFeedViewMode.gallery) {
                          return _MemoryWallGrid(
                            mediaMoments: mediaMoments,
                            myUid: myUid,
                            onOpenDetail: _openDetail,
                            onDoubleTapHeart: (m) => _toggleHeart(m, myUid),
                            onAddPhoto: _openSendSheet,
                          );
                        }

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
                          key: const ValueKey('noor_timeline_list'),
                          controller: _scrollController,
                          padding: const EdgeInsets.only(top: 6, bottom: 16),
                          children: [
                            if (partnerLatestMedia != null) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BubbleStyleTokens.horizontalMargin,
                                ),
                                child: _EditorialLatestFrame(
                                  moment: partnerLatestMedia,
                                  isMine:
                                      partnerLatestMedia.senderUid == myUid,
                                  isLiked:
                                      partnerLatestMedia.isLikedBy(myUid),
                                  onTap: () => _openDetail(partnerLatestMedia),
                                  onDoubleTap: () =>
                                      _toggleHeart(partnerLatestMedia, myUid),
                                  onLongPress: () =>
                                      _startReply(partnerLatestMedia),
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
                              const SizedBox(height: 10),
                            ],
                            for (var i = 0; i < chronological.length; i++)
                              ..._buildTimelineWithDivider(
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
              if (_replyingTo != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.glassTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.romanticAccent.withValues(alpha: 0.42),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 3,
                          height: 28,
                          decoration: BoxDecoration(
                            color: palette.romanticAccent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Replying to ${_replyingTo!.senderUid == myUid ? "yourself" : _replyingTo!.senderName}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: palette.romanticAccent,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              Text(
                                _buildReplySnippet(_replyingTo) ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cancel reply',
                          onPressed: () => setState(() => _replyingTo = null),
                          icon: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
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

  List<Widget> _buildTimelineWithDivider({
    required List<MomentModel> chronological,
    required int index,
    required String myUid,
    String? heroMediaId,
  }) {
    final item = chronological[index];
    final prev = index > 0 ? chronological[index - 1] : null;
    final showDateHeader =
        prev == null || !isSameCalendarDay(prev.createdAt, item.createdAt);

    return [
      if (showDateHeader)
        _DateDividerPill(
          label: formatDayDivider(item.createdAt),
        ),
      _buildTimelineBubble(
        chronological: chronological,
        index: index,
        myUid: myUid,
        heroMediaId: heroMediaId,
        allowPrevGroup: !showDateHeader,
      ),
    ];
  }

  Widget _buildTimelineBubble({
    required List<MomentModel> chronological,
    required int index,
    required String myUid,
    String? heroMediaId,
    required bool allowPrevGroup,
  }) {
    final item = chronological[index];
    final prev = allowPrevGroup && index > 0 ? chronological[index - 1] : null;
    final nextRaw =
        index < chronological.length - 1 ? chronological[index + 1] : null;
    final next = nextRaw != null && isSameCalendarDay(item.createdAt, nextRaw.createdAt)
        ? nextRaw
        : null;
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
        replyPreview: item.replyPreview,
        onDoubleTap: () => _toggleHeart(item, myUid),
        onLongPress: () => _startReply(item),
      );
    }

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
        replyPreview: item.replyPreview,
        onDoubleTap: () => _toggleHeart(item, myUid),
        onLongPress: () => _startReply(item),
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
      onLongPress: () => _startReply(item),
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
          replyPreview: item.replyPreview,
          onDoubleTap: () => _toggleHeart(item, myUid),
          onLongPress: () => _startReply(item),
        ),
      ],
    );
  }
}

class _CoupleMasthead extends StatelessWidget {
  const _CoupleMasthead({
    required this.partnerName,
    required this.partnerStatusEmoji,
    required this.partnerStatusText,
    required this.daysTogether,
    required this.inPreview,
    required this.nudgeInCooldown,
    required this.onNudge,
    required this.onSettingsTap,
  });

  final String partnerName;
  final String? partnerStatusEmoji;
  final String? partnerStatusText;
  final int daysTogether;
  final bool inPreview;
  final bool nudgeInCooldown;
  final VoidCallback? onNudge;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final hasStatus =
        (partnerStatusText != null && partnerStatusText!.trim().isNotEmpty);
    final statusSubtitle = hasStatus
        ? '${partnerStatusText!.trim()} · Day $daysTogether'
        : 'With $partnerName · Day $daysTogether';

    return GlassPanel(
      borderRadius: 22,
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
                    Flexible(
                      child: Text(
                        hasStatus ? partnerName : NoorConstants.appName,
                        overflow: TextOverflow.ellipsis,
                        style: JaanTheme.serifItalic(
                          fontSize: 21,
                          color: palette.textPrimary,
                        ),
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
                          color: palette.romanticAccent.withValues(alpha: 0.14),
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
                    if (hasStatus)
                      Icon(
                        _moodIconFor(partnerStatusEmoji),
                        size: 12,
                        color: palette.pineAccent,
                      )
                    else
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
                        statusSubtitle,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GlassIconButton(
            icon: LucideIcons.heartHandshake,
            tooltip: nudgeInCooldown
                ? 'Sent a tap recently'
                : 'Send thinking-of-you tap',
            size: 46,
            iconSize: 19,
            iconColor: nudgeInCooldown
                ? palette.onSentBubble
                : palette.romanticAccent,
            backgroundColor:
                nudgeInCooldown ? palette.sentBubble : palette.bgBottom,
            onPressed: nudgeInCooldown ? null : onNudge,
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            icon: LucideIcons.settings,
            tooltip: 'Theme and settings',
            size: 46,
            onPressed: onSettingsTap,
          ),
        ],
      ),
    );
  }
}

class _SelfMoodChip extends StatelessWidget {
  const _SelfMoodChip({
    required this.emoji,
    required this.statusText,
    required this.onTap,
  });

  final String? emoji;
  final String? statusText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final hasMood = statusText != null && statusText!.trim().isNotEmpty;
    final label = hasMood ? 'You · ${statusText!.trim()}' : 'Set your mood';

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: palette.glassTint,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: palette.outline.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasMood ? _moodIconFor(emoji) : LucideIcons.smile,
                  size: 14,
                  color: palette.romanticAccent,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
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

class _FeedViewSwitch extends StatelessWidget {
  const _FeedViewSwitch({
    required this.mode,
    required this.onChanged,
  });

  final _HomeFeedViewMode mode;
  final ValueChanged<_HomeFeedViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.glassTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: palette.outline.withValues(alpha: 0.26),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ViewPill(
            label: 'Timeline',
            selected: mode == _HomeFeedViewMode.timeline,
            onTap: () => onChanged(_HomeFeedViewMode.timeline),
          ),
          _ViewPill(
            label: 'Memories',
            selected: mode == _HomeFeedViewMode.gallery,
            onTap: () => onChanged(_HomeFeedViewMode.gallery),
          ),
        ],
      ),
    );
  }
}

class _ViewPill extends StatelessWidget {
  const _ViewPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.sentBubble : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? palette.onSentBubble : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _DateDividerPill extends StatelessWidget {
  const _DateDividerPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: palette.glassTint,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: palette.outline.withValues(alpha: 0.24),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ),
    );
  }
}

class _EditorialLatestFrame extends StatelessWidget {
  const _EditorialLatestFrame({
    required this.moment,
    required this.isMine,
    required this.isLiked,
    required this.onTap,
    required this.onDoubleTap,
    required this.onLongPress,
  });

  final MomentModel moment;
  final bool isMine;
  final bool isLiked;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return SoftMediaBubble(
      fullWidth: true,
      height: 236,
      isMine: isMine,
      isLiked: isLiked,
      timestampLabel: '${moment.senderName} · ${formatTimeAgo(moment.createdAt)}',
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      onLongPress: onLongPress,
      media: Hero(
        tag: 'hero_${moment.id}',
        child: MomentPhotoView(imageUrl: moment.imageUrl),
      ),
    );
  }
}

class _MemoryWallGrid extends StatelessWidget {
  const _MemoryWallGrid({
    required this.mediaMoments,
    required this.myUid,
    required this.onOpenDetail,
    required this.onDoubleTapHeart,
    required this.onAddPhoto,
  });

  final List<MomentModel> mediaMoments;
  final String myUid;
  final ValueChanged<MomentModel> onOpenDetail;
  final ValueChanged<MomentModel> onDoubleTapHeart;
  final VoidCallback onAddPhoto;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    if (mediaMoments.isEmpty) {
      return JaanEmptyView(
        title: 'No keepsake frames yet',
        subtitle:
            'Photos and hand-drawn notes you exchange appear on your shared wall.',
        actionLabel: 'Add a photo or sketch',
        icon: LucideIcons.image,
        onAction: onAddPhoto,
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.80,
      ),
      itemCount: mediaMoments.length,
      itemBuilder: (context, index) {
        final item = mediaMoments[index];
        final isLiked = item.isLikedBy(myUid);
        return GestureDetector(
          onTap: () => onOpenDetail(item),
          onDoubleTap: () => onDoubleTapHeart(item),
          child: GlassPanel(
            borderRadius: 18,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: MomentPhotoView(imageUrl: item.imageUrl),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.caption.isNotEmpty
                            ? item.caption
                            : formatDayDivider(item.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    if (isLiked) ...[
                      const SizedBox(width: 4),
                      Icon(
                        LucideIcons.heart,
                        size: 13,
                        color: palette.romanticAccent,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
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
              borderRadius: BorderRadius.circular(20),
              border: isActive
                  ? Border.all(color: palette.romanticAccent, width: 1.8)
                  : null,
              boxShadow: BubbleStyleTokens.softShadow(palette.shadowColor),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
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
                hintText: 'Write a note...',
                counterText: '',
                filled: true,
                fillColor: palette.bgBottom,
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
            label: hasText ? 'Send note' : 'Send moment',
            child: SizedBox(
              width: 44,
              height: 44,
              child: Material(
                color: palette.sentBubble,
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
      borderRadius: 18,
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
                backgroundColor: palette.shadowColor.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation(palette.romanticAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
