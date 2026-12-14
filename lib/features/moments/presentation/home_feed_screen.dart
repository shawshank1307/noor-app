import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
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

class _MoodPreset {
  const _MoodPreset(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;
}

/// 6 gentle mood options per Noor UI V2.
const _moodPresets = <_MoodPreset>[
  _MoodPreset('coffee', 'Calm', LucideIcons.coffee),
  _MoodPreset('heart', 'Missing you', LucideIcons.heart),
  _MoodPreset('moon', 'Sleepy', LucideIcons.moon),
  _MoodPreset('sparkles', 'Warm', LucideIcons.sparkles),
  _MoodPreset('book', 'Busy, with you', LucideIcons.bookOpen),
  _MoodPreset('smile', 'Thinking of you', LucideIcons.sun),
];

IconData _moodIconFor(String? keyOrEmoji) {
  return switch (keyOrEmoji) {
    'coffee' || '☕' => LucideIcons.coffee,
    'heart' || '🤍' => LucideIcons.heart,
    'moon' || '🌙' => LucideIcons.moon,
    'sparkles' || '✨' => LucideIcons.sparkles,
    'book' || '📖' => LucideIcons.bookOpen,
    'smile' => LucideIcons.sun,
    _ => LucideIcons.heart,
  };
}

/// Focused two-person Widget & Sketch companion screen.
/// Shows your partner's latest frame on your widget, 3 gentle reactions (♥ 🤗 😘),
/// your live mood, optional "days until we meet" counter, "THIS WEEK" memory strip,
/// and direct Send Photo / Draw actions (zero texting clutter).
class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen> {
  final _scrollController = ScrollController();

  int _heartPulseTrigger = 0;
  String? _lastSyncedPartnerMomentId;
  bool _checkedNotifications = false;
  bool _justSentRecent = false;
  Timer? _sentStateTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initNotifications());
  }

  @override
  void dispose() {
    _sentStateTimer?.cancel();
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
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendMomentSheet(
        initialDrawingBytes: initialDrawingBytes,
      ),
    );
    if (sent == true && mounted) {
      setState(() {
        _heartPulseTrigger += 1;
        _justSentRecent = true;
      });
      _sentStateTimer?.cancel();
      _sentStateTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _justSentRecent = false);
      });
    }
  }

  Future<void> _openDrawThenSend() async {
    final bytes = await context.push<Uint8List>(JaanRoutes.draw);
    if (bytes != null && mounted) {
      await _openSendSheet(initialDrawingBytes: bytes);
    }
  }

  Future<void> _reactToMoment(
    MomentModel moment,
    String myUid, {
    String reactionKey = MomentReactions.heart,
  }) async {
    HapticFeedback.mediumImpact();
    if (moment.reactionFor(myUid) != reactionKey) {
      setState(() => _heartPulseTrigger += 1);
    }
    try {
      await ref.read(momentsRepositoryProvider).toggleReaction(
            moment: moment,
            userUid: myUid,
            reactionKey: reactionKey,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  Future<void> _openReactionMenu(MomentModel moment, String myUid) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final palette = ctx.jaan;
        final activeKey = moment.reactionFor(myUid);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
          child: GlassPanel(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Send a reaction to her widget',
                  style: JaanTheme.serifItalic(
                    fontSize: 20,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final key in const [
                      MomentReactions.heart,
                      MomentReactions.hug,
                      MomentReactions.kiss,
                    ])
                      _ReactionOptionButton(
                        glyph: MomentReactions.glyphFor(key),
                        label: MomentReactions.labelFor(key),
                        selected: activeKey == key,
                        onTap: () => Navigator.of(ctx).pop(key),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null) {
      await _reactToMoment(moment, myUid, reactionKey: chosen);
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
            borderRadius: 24,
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
                            palette.romanticAccent.withValues(alpha: 0.14),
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

    final watchedPair = ref.watch(activePairProvider).value;
    final pair = inPreview ? (watchedPair ?? previewPairModel) : watchedPair;
    final partner = pair?.partnerFor(myUid);
    final me = pair?.meFor(myUid);
    final partnerName = partner?.displayName ?? 'Partner';
    final daysCount = pair?.daysTogether() ?? 1;

    final momentsAsync = ref.watch(momentsStreamProvider);
    final pendingUpload = ref.watch(momentUploadControllerProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final settings = ref.watch(settingsControllerProvider);
    final meetupDays = settings.daysUntilMeetup();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    ref.listen<AsyncValue<List<MomentModel>>>(momentsStreamProvider, (prev, next) {
      final list = next.value;
      if (list == null || list.isEmpty || myUid.isEmpty) return;
      final latestPartner = list.cast<MomentModel?>().firstWhere(
            (m) => m != null && m.hasMedia && m.senderUid != myUid,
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
        overlay: SnowOverlay(enabled: settings.snowEnabled && !reducedMotion),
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
                  meetupDays: meetupDays,
                  inPreview: inPreview,
                  onSettingsTap: () => context.push(JaanRoutes.settings),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: Row(
                  children: [
                    _SelfMoodChip(
                      emoji: me?.statusEmoji,
                      statusText: me?.statusText,
                      onTap: (pair == null || myUid.isEmpty)
                          ? null
                          : () => _openMoodPicker(
                                pairId: pair.id,
                                myUid: myUid,
                                currentMe: me,
                              ),
                    ),
                    const Spacer(),
                    // Evergreen live badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: palette.glassTint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: palette.outline.withValues(alpha: 0.24),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.pineAccent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Widget live',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!isOnline && !inPreview && isFirebaseReady)
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: JaanOfflineBanner(),
                ),
              if (pendingUpload != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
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
                        message: 'Opening your shared frame...',
                      ),
                      error: (error, _) => JaanErrorView(
                        message: AppFailure.from(error).message,
                        onRetry: () => ref.invalidate(momentsStreamProvider),
                      ),
                      data: (moments) {
                        final mediaMoments =
                            moments.where((m) => m.hasMedia).toList();

                        if (mediaMoments.isEmpty) {
                          return JaanEmptyView(
                            title: 'Your frame is clear',
                            subtitle:
                                'Send a photo or draw a quick sketch—it pins straight onto $partnerName\'s Home Screen widget.',
                            actionLabel: 'Send photo',
                            onAction: _openSendSheet,
                          );
                        }

                        final partnerLatest = mediaMoments
                            .cast<MomentModel?>()
                            .firstWhere(
                              (m) => m != null && m.senderUid != myUid,
                              orElse: () => null,
                            );
                        final myLatest = mediaMoments
                            .cast<MomentModel?>()
                            .firstWhere(
                              (m) => m != null && m.senderUid == myUid,
                              orElse: () => null,
                            );

                        final thisWeekItems = mediaMoments.take(5).toList();

                        return ListView(
                          key: const ValueKey('noor_widget_home_list'),
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                          children: [
                            // 1. Primary Hero Card — Partner's frame on YOUR widget
                            _WidgetHeroCard(
                              moment: partnerLatest,
                              partnerName: partnerName,
                              myUid: myUid,
                              onTap: partnerLatest == null
                                  ? null
                                  : () => _openDetail(partnerLatest),
                              onDoubleTap: partnerLatest == null
                                  ? null
                                  : () => _reactToMoment(partnerLatest, myUid),
                              onHeartTap: partnerLatest == null
                                  ? null
                                  : () => _reactToMoment(partnerLatest, myUid),
                              onHeartLongPress: partnerLatest == null
                                  ? null
                                  : () => _openReactionMenu(
                                        partnerLatest,
                                        myUid,
                                      ),
                            ),

                            if (myLatest != null) ...[
                              const SizedBox(height: 10),
                              _SentToPartnerBar(
                                moment: myLatest,
                                partnerName: partnerName,
                                sendStateLabel: _justSentRecent
                                    ? 'Delivered · Seen on widget'
                                    : 'Seen on widget',
                                onTap: () => _openDetail(myLatest),
                              ),
                            ],

                            // 2. THIS WEEK 5-slot Memory Strip (no dead empty void)
                            const SizedBox(height: 16),
                            Text(
                              'THIS WEEK',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textSecondary,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            _ThisWeekStrip(
                              items: thisWeekItems,
                              onTapItem: _openDetail,
                              onTapEmpty: _openSendSheet,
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
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                child: _WidgetActionDock(
                  onSendPhoto: _openSendSheet,
                  onDraw: _openDrawThenSend,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoupleMasthead extends StatelessWidget {
  const _CoupleMasthead({
    required this.partnerName,
    required this.partnerStatusEmoji,
    required this.partnerStatusText,
    required this.daysTogether,
    required this.meetupDays,
    required this.inPreview,
    required this.onSettingsTap,
  });

  final String partnerName;
  final String? partnerStatusEmoji;
  final String? partnerStatusText;
  final int daysTogether;
  final int? meetupDays;
  final bool inPreview;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final hasStatus =
        (partnerStatusText != null && partnerStatusText!.trim().isNotEmpty);
    final meetupSuffix =
        meetupDays != null ? ' · ${meetupDays}d to meet' : '';
    final statusSubtitle = hasStatus
        ? '${partnerStatusText!.trim()} · Day $daysTogether$meetupSuffix'
        : 'Day $daysTogether$meetupSuffix';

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
                        partnerName,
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
                            fontSize: 12,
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
                    Icon(
                      _moodIconFor(partnerStatusEmoji),
                      size: 13,
                      color: palette.pineAccent,
                    ),
                    const SizedBox(width: 5),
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
            icon: LucideIcons.settings,
            tooltip: 'Your space & settings',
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
                color: palette.outline.withValues(alpha: 0.24),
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

class _WidgetHeroCard extends StatelessWidget {
  const _WidgetHeroCard({
    required this.moment,
    required this.partnerName,
    required this.myUid,
    this.onTap,
    this.onDoubleTap,
    this.onHeartTap,
    this.onHeartLongPress,
  });

  final MomentModel? moment;
  final String partnerName;
  final String myUid;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onHeartTap;
  final VoidCallback? onHeartLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    if (moment == null) {
      return GlassPanel(
        borderRadius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Icon(
              LucideIcons.frame,
              size: 36,
              color: palette.romanticAccent,
            ),
            const SizedBox(height: 12),
            Text(
              'Waiting for $partnerName',
              style: JaanTheme.serifItalic(
                fontSize: 22,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'As soon as $partnerName sends a photo or sketch, it pins right onto your Home Screen widget.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    final item = moment!;
    final myReaction = item.reactionFor(myUid);
    final isLiked = myReaction != null;
    final badgeGlyph = MomentReactions.glyphFor(myReaction);

    return GlassPanel(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: [
                Text(
                  'ON YOUR WIDGET · FROM $partnerName'.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: palette.romanticAccent,
                      ),
                ),
                const Spacer(),
                Text(
                  formatTimeAgo(item.createdAt),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          SoftMediaBubble(
            fullWidth: true,
            height: 244,
            isMine: false,
            isLiked: isLiked,
            timestampLabel: item.senderName,
            onTap: onTap,
            onDoubleTap: onDoubleTap,
            media: Hero(
              tag: 'hero_${item.id}',
              child: MomentPhotoView(imageUrl: item.imageUrl),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.caption.isNotEmpty
                      ? item.caption
                      : (item.type == MomentType.drawing
                          ? 'Hand-drawn note'
                          : 'Pinned to your home screen'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: JaanTheme.serifItalic(
                    fontSize: 18,
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Tap to heart, hold for more reactions',
                child: GestureDetector(
                  onLongPress: onHeartLongPress,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          isLiked ? palette.sentBubble : palette.bgBottom,
                      border: Border.all(
                        color: palette.outline.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onHeartTap,
                        child: Center(
                          child: myReaction != null &&
                                  myReaction != MomentReactions.heart
                              ? Text(
                                  badgeGlyph,
                                  style: const TextStyle(fontSize: 18),
                                )
                              : Icon(
                                  LucideIcons.heart,
                                  size: 20,
                                  color: isLiked
                                      ? palette.onSentBubble
                                      : palette.romanticAccent,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReactionOptionButton extends StatelessWidget {
  const _ReactionOptionButton({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String glyph;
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
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? palette.romanticAccent.withValues(alpha: 0.14)
                : palette.bgBottom,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? palette.romanticAccent
                  : palette.outline.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(glyph, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 4),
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
    );
  }
}

class _SentToPartnerBar extends StatelessWidget {
  const _SentToPartnerBar({
    required this.moment,
    required this.partnerName,
    required this.sendStateLabel,
    required this.onTap,
  });

  final MomentModel moment;
  final String partnerName;
  final String sendStateLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      button: true,
      label: 'Latest frame sent to $partnerName',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: GlassPanel(
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: MomentPhotoView(
                      imageUrl: moment.imageUrl,
                      errorIconSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sent to $partnerName\'s widget',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 14,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$sendStateLabel · ${formatTimeAgo(moment.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: palette.pineAccent,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: palette.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 5-slot "THIS WEEK" visual memory strip matching Noor UI V2.
class _ThisWeekStrip extends StatelessWidget {
  const _ThisWeekStrip({
    required this.items,
    required this.onTapItem,
    required this.onTapEmpty,
  });

  final List<MomentModel> items;
  final ValueChanged<MomentModel> onTapItem;
  final VoidCallback onTapEmpty;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    const slotCount = 5;

    return Row(
      children: [
        for (var i = 0; i < slotCount; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: i < items.length
                  ? Semantics(
                      button: true,
                      label:
                          'Saved frame ${i + 1} from ${items[i].senderName}',
                      child: GestureDetector(
                        onTap: () => onTapItem(items[i]),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: palette.outline.withValues(alpha: 0.25),
                            ),
                            boxShadow: BubbleStyleTokens.softShadow(
                              palette.shadowColor,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: MomentPhotoView(
                              imageUrl: items[i].imageUrl,
                              errorIconSize: 18,
                            ),
                          ),
                        ),
                      ),
                    )
                  : GestureDetector(
                      onTap: onTapEmpty,
                      child: Container(
                        decoration: BoxDecoration(
                          color: palette.glassTint
                              .withValues(alpha: palette.isDark ? 0.55 : 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: palette.outline.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

class _WidgetActionDock extends StatelessWidget {
  const _WidgetActionDock({
    required this.onSendPhoto,
    required this.onDraw,
  });

  final VoidCallback onSendPhoto;
  final VoidCallback onDraw;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: 28,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: GoldButton(
              label: 'Send photo',
              icon: LucideIcons.camera,
              height: 50,
              onPressed: onSendPhoto,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: GlassOutlineButton(
              label: 'Draw',
              icon: LucideIcons.penTool,
              height: 50,
              onPressed: onDraw,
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
      UploadStatus.compressing => 'Preparing frame...',
      UploadStatus.uploading =>
        'Sending to widget (${(upload.progress * 100).round()}%)',
      UploadStatus.retrying =>
        'Retrying upload (attempt ${upload.attempts})...',
      UploadStatus.failed => upload.errorMessage ?? 'Upload paused',
      UploadStatus.succeeded => 'Seen on widget',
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
