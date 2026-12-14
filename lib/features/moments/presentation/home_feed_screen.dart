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

/// Focused two-person Widget & Sketch companion screen.
/// Shows your partner's latest photo/drawing live-synced to your Home Screen widget,
/// the latest frame you sent to theirs, your shared visual keepsakes grid,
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
      setState(() => _heartPulseTrigger += 1);
    }
  }

  Future<void> _openDrawThenSend() async {
    final bytes = await context.push<Uint8List>(JaanRoutes.draw);
    if (bytes != null && mounted) {
      await _openSendSheet(initialDrawingBytes: bytes);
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

    // Sync partner's newest photo or drawing automatically to this device's Home Screen widget.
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
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: palette.glassTint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: palette.outline.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.smartphone,
                            size: 13,
                            color: palette.pineAccent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Live widget sync',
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
                                'Send a photo or draw a quick sketch—it updates straight on $partnerName\'s Home Screen widget.',
                            actionLabel: 'Send Photo',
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

                        final gridMoments = partnerLatest == null
                            ? mediaMoments
                            : mediaMoments
                                .where((m) => m.id != partnerLatest.id)
                                .toList();

                        return ListView(
                          key: const ValueKey('noor_widget_home_list'),
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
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
                                  : () => _toggleHeart(partnerLatest, myUid),
                              onHeartTap: partnerLatest == null
                                  ? null
                                  : () => _toggleHeart(partnerLatest, myUid),
                            ),

                            // 2. Compact strip showing what YOU put on HER widget
                            if (myLatest != null) ...[
                              const SizedBox(height: 12),
                              _SentToPartnerBar(
                                moment: myLatest,
                                partnerName: partnerName,
                                onTap: () => _openDetail(myLatest),
                              ),
                            ],

                            // 3. Keepsake History Wall (photos & drawings)
                            if (gridMoments.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'RECENT FRAMES',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          letterSpacing: 1.3,
                                          fontWeight: FontWeight.w700,
                                          color: palette.romanticAccent,
                                        ),
                                  ),
                                  Text(
                                    '${mediaMoments.length} saved',
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.80,
                                ),
                                itemCount: gridMoments.length,
                                itemBuilder: (context, index) {
                                  final item = gridMoments[index];
                                  return _KeepsakeFrameTile(
                                    moment: item,
                                    isMine: item.senderUid == myUid,
                                    isLiked: item.isLikedBy(myUid),
                                    onTap: () => _openDetail(item),
                                    onDoubleTap: () =>
                                        _toggleHeart(item, myUid),
                                  );
                                },
                              ),
                            ],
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
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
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
        : 'Paired · Day $daysTogether';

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

class _WidgetHeroCard extends StatelessWidget {
  const _WidgetHeroCard({
    required this.moment,
    required this.partnerName,
    required this.myUid,
    this.onTap,
    this.onDoubleTap,
    this.onHeartTap,
  });

  final MomentModel? moment;
  final String partnerName;
  final String myUid;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onHeartTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    if (moment == null) {
      return GlassPanel(
        borderRadius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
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
              'As soon as $partnerName snaps a photo or draws something, it shows here and updates on your Home Screen widget.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    final item = moment!;
    final isLiked = item.isLikedBy(myUid);

    return GlassPanel(
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: [
                Icon(
                  item.type == MomentType.drawing
                      ? LucideIcons.penTool
                      : LucideIcons.camera,
                  size: 14,
                  color: palette.romanticAccent,
                ),
                const SizedBox(width: 6),
                Text(
                  'ON YOUR WIDGET · FROM $partnerName'.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.1,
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
            height: 276,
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
              GlassIconButton(
                icon: LucideIcons.heart,
                tooltip: isLiked ? 'Unlike moment' : 'Send heart',
                size: 46,
                iconColor:
                    isLiked ? palette.onSentBubble : palette.romanticAccent,
                backgroundColor:
                    isLiked ? palette.sentBubble : palette.bgBottom,
                onPressed: onHeartTap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SentToPartnerBar extends StatelessWidget {
  const _SentToPartnerBar({
    required this.moment,
    required this.partnerName,
    required this.onTap,
  });

  final MomentModel moment;
  final String partnerName;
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
          borderRadius: BorderRadius.circular(18),
          child: GlassPanel(
            borderRadius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 48,
                    height: 48,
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
                        'On $partnerName\'s widget from you',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 14,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        moment.caption.isNotEmpty
                            ? '${moment.caption} · ${formatTimeAgo(moment.createdAt)}'
                            : formatTimeAgo(moment.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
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

class _KeepsakeFrameTile extends StatelessWidget {
  const _KeepsakeFrameTile({
    required this.moment,
    required this.isMine,
    required this.isLiked,
    required this.onTap,
    required this.onDoubleTap,
  });

  final MomentModel moment;
  final bool isMine;
  final bool isLiked;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: GlassPanel(
        borderRadius: 18,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: MomentPhotoView(imageUrl: moment.imageUrl),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: palette.pillBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            moment.type == MomentType.drawing
                                ? LucideIcons.penTool
                                : LucideIcons.camera,
                            size: 10,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isMine ? 'You' : moment.senderName,
                            style: const TextStyle(
                              fontSize: 10,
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
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    moment.caption.isNotEmpty
                        ? moment.caption
                        : formatDayDivider(moment.createdAt),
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
              label: 'Send Photo',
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
        'Updating partner widget (${(upload.progress * 100).round()}%)',
      UploadStatus.retrying =>
        'Retrying upload (attempt ${upload.attempts})...',
      UploadStatus.failed => upload.errorMessage ?? 'Upload paused',
      UploadStatus.succeeded => 'Updated',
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
