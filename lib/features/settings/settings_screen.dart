import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/snow_overlay.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/soft_bubble.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/presentation/moment_photo_view.dart';
import 'package:noor/features/notifications/notification_service.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:noor/features/widget_sync/widget_sync_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _notificationsGranted = false;
  bool _checkingNotifications = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadNotificationStatus();
  }

  Future<void> _loadNotificationStatus() async {
    final granted =
        await ref.read(notificationServiceProvider).isPermissionGranted();
    if (mounted) {
      setState(() {
        _notificationsGranted = granted;
        _checkingNotifications = false;
      });
    }
  }

  Future<void> _enableNotifications() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    setState(() => _busy = true);
    final granted = await ref
        .read(notificationServiceProvider)
        .requestPermissionAndSyncToken(uid);
    if (mounted) {
      setState(() {
        _notificationsGranted = granted;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Quiet alerts turned on for partner frames.'
                : 'Allow notifications in system settings to receive alerts.',
          ),
        ),
      );
    }
  }

  Future<void> _pickMeetupDate(DateTime? current) async {
    final now = DateTime.now();
    final initial = current ?? now.add(const Duration(days: 14));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      await ref.read(settingsControllerProvider.notifier).setMeetupDate(picked);
    }
  }

  Future<void> _copyRecoveryKey(String key) async {
    await Clipboard.setData(ClipboardData(text: key));
    HapticFeedback.selectionClick();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Recovery key copied. Keep it somewhere safe.'),
        ),
      );
    }
  }

  Future<void> _editName(String uid, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.jaan.bgTop,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Text(
          'Your keepsake name',
          style: JaanTheme.serifItalic(
            fontSize: 22,
            color: context.jaan.textPrimary,
          ),
        ),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          maxLength: NoorConstants.maxDisplayNameLength,
          decoration:
              const InputDecoration(hintText: 'What should they call you?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            style: TextButton.styleFrom(
              foregroundColor: context.jaan.romanticAccent,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName == null || nextName.isEmpty || !mounted) return;

    if (!ref.read(firebaseReadyProvider)) {
      ref.read(localSessionProvider.notifier).updateDisplayName(nextName);
      return;
    }

    try {
      await ref.read(authRepositoryProvider).updateDisplayName(uid, nextName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  Future<void> _confirmUnpair(String pairId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.jaan.bgTop,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Text(
          'Disconnect both phones?',
          style: JaanTheme.serifItalic(
            fontSize: 22,
            color: context.jaan.textPrimary,
          ),
        ),
        content: Text(
          'This steps both partners apart and clears your widget frame until you pair again.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay paired'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: context.jaan.romanticAccent,
            ),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(pairingRepositoryProvider).unpair(pairId);
      await ref.read(widgetSyncServiceProvider).clearWidgetCache();
      if (!ref.read(firebaseReadyProvider)) {
        ref.read(localSessionProvider.notifier).setPairId(null);
      }
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  Future<void> _signOut() async {
    final isReady = ref.read(firebaseReadyProvider);
    if (!isReady) {
      ref.read(localSessionProvider.notifier).clear();
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final settings = ref.watch(settingsControllerProvider);
    final inPreview = ref.watch(previewModeProvider);
    final isReady = ref.watch(firebaseReadyProvider);

    final profile = inPreview
        ? previewUserProfile
        : isReady
            ? ref.watch(currentUserProfileProvider).value
            : ref.watch(localSessionProvider);
    final watchedPair = ref.watch(activePairProvider).value;
    final pair = inPreview ? (watchedPair ?? previewPairModel) : watchedPair;
    final myUid = profile?.uid ??
        (isReady ? (ref.watch(authStateProvider).value?.uid ?? '') : '');
    final partner = pair?.partnerFor(myUid);
    final daysCount = pair?.daysTogether() ?? 1;
    final meetupDays = settings.daysUntilMeetup();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: JaanScaffoldBackground(
        overlay: SnowOverlay(enabled: settings.snowEnabled && !reducedMotion),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        GlassIconButton(
                          icon: LucideIcons.chevronLeft,
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            'Your space',
                            textAlign: TextAlign.center,
                            style: JaanTheme.serifItalic(
                              fontSize: 26,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 46),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _DualWidgetPreviewCard(
                            partnerName: partner?.displayName ?? 'Her',
                            palette: palette,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'PAPER & PIGMENT',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 10),
                          for (final themeId in JaanThemeId.values) ...[
                            _ThemeOptionCard(
                              themeId: themeId,
                              selected: settings.themeId == themeId,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                ref
                                    .read(settingsControllerProvider.notifier)
                                    .setTheme(themeId);
                              },
                            ),
                            const SizedBox(height: 10),
                          ],
                          const SizedBox(height: 8),
                          GlassPanel(
                            borderRadius: 22,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                value: settings.snowEnabled,
                                activeThumbColor: palette.romanticAccent,
                                activeTrackColor: palette.romanticAccent
                                    .withValues(alpha: 0.35),
                                secondary: Icon(
                                  LucideIcons.snowflake,
                                  size: 21,
                                  color: palette.romanticAccent,
                                ),
                                title: Text(
                                  'Falling snow & haptics',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                subtitle: Text(
                                  settings.themeId.supportsSnow
                                      ? 'Subtle drifting motes (respects Reduce Motion)'
                                      : 'Available on Cranberry, Evergreen & Candlelight',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                onChanged: settings.themeId.supportsSnow
                                    ? (val) => ref
                                        .read(
                                            settingsControllerProvider.notifier)
                                        .setSnowEnabled(val)
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          GlassPanel(
                            borderRadius: 22,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                value: settings.quietAlerts,
                                activeThumbColor: palette.romanticAccent,
                                activeTrackColor: palette.romanticAccent
                                    .withValues(alpha: 0.35),
                                secondary: Icon(
                                  _notificationsGranted
                                      ? LucideIcons.bellRing
                                      : LucideIcons.bellOff,
                                  size: 21,
                                  color: palette.romanticAccent,
                                ),
                                title: Text(
                                  'Quiet alerts (no preview text)',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                subtitle: Text(
                                  (!inPreview &&
                                          isReady &&
                                          !_notificationsGranted &&
                                          !_checkingNotifications)
                                      ? 'Tap Enable below to link notifications'
                                      : 'Gentle widget refresh without lockscreen spoilers',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                onChanged: (val) => ref
                                    .read(settingsControllerProvider.notifier)
                                    .setQuietAlerts(val),
                              ),
                            ),
                          ),
                          if (!inPreview &&
                              isReady &&
                              !_notificationsGranted &&
                              !_checkingNotifications) ...[
                            const SizedBox(height: 8),
                            GlassOutlineButton(
                              label: 'Enable notifications',
                              icon: LucideIcons.bell,
                              height: 48,
                              onPressed: _busy ? null : _enableNotifications,
                            ),
                          ],
                          const SizedBox(height: 10),
                          // Meetup countdown ("Days until we meet")
                          GlassPanel(
                            borderRadius: 22,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.calendarHeart,
                                  size: 21,
                                  color: palette.romanticAccent,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Days until we meet',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      Text(
                                        meetupDays == null
                                            ? 'Pin a date to count down in your header'
                                            : '$meetupDays days remaining',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                if (meetupDays != null)
                                  IconButton(
                                    tooltip: 'Clear meetup date',
                                    onPressed: () => ref
                                        .read(
                                            settingsControllerProvider.notifier)
                                        .setMeetupDate(null),
                                    icon: Icon(
                                      LucideIcons.x,
                                      size: 16,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                TextButton(
                                  onPressed: () =>
                                      _pickMeetupDate(settings.meetupDate),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    foregroundColor: palette.romanticAccent,
                                  ),
                                  child: Text(
                                      meetupDays == null ? 'Set' : 'Change'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          // One-time Recovery key card (passwordless lost-phone backup)
                          GlassPanel(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.keyRound,
                                      size: 20,
                                      color: palette.romanticAccent,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Recovery key',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          Text(
                                            'One-time backup phrase if you switch phones',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (settings.recoveryKey != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.bgBottom,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: palette.outline
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            settings.recoveryKey!,
                                            style: JaanTheme.serifItalic(
                                              fontSize: 18,
                                              color: palette.textPrimary,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Copy recovery key',
                                          onPressed: () => _copyRecoveryKey(
                                            settings.recoveryKey!,
                                          ),
                                          icon: Icon(
                                            LucideIcons.copy,
                                            size: 18,
                                            color: palette.romanticAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else
                                  GlassOutlineButton(
                                    label: 'Generate backup phrase',
                                    icon: LucideIcons.shieldCheck,
                                    height: 48,
                                    onPressed: () async {
                                      final key = await ref
                                          .read(settingsControllerProvider
                                              .notifier)
                                          .generateRecoveryKey();
                                      if (mounted) await _copyRecoveryKey(key);
                                    },
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          GlassPanel(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.heartHandshake,
                                      size: 20,
                                      color: palette.romanticAccent,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            profile?.displayName ?? 'You',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          if (partner != null)
                                            Text(
                                              'Paired with ${partner.displayName} · Day $daysCount',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium,
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (!inPreview && myUid.isNotEmpty)
                                      TextButton(
                                        onPressed: () => _editName(
                                          myUid,
                                          profile?.displayName ?? '',
                                        ),
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(48, 48),
                                          foregroundColor:
                                              palette.romanticAccent,
                                        ),
                                        child: const Text('Edit'),
                                      ),
                                  ],
                                ),
                                if (inPreview) ...[
                                  const SizedBox(height: 12),
                                  GlassOutlineButton(
                                    label: 'Exit preview',
                                    icon: LucideIcons.logOut,
                                    onPressed: () {
                                      ref
                                          .read(previewModeProvider.notifier)
                                          .exit();
                                      Navigator.of(context).pop();
                                    },
                                  ),
                                ] else ...[
                                  if (pair != null) ...[
                                    const SizedBox(height: 12),
                                    GlassOutlineButton(
                                      label: 'Step apart',
                                      icon: LucideIcons.unlink,
                                      onPressed: _busy
                                          ? null
                                          : () => _confirmUnpair(pair.id),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  GlassOutlineButton(
                                    label: 'Sign out',
                                    icon: LucideIcons.logOut,
                                    onPressed: _busy ? null : _signOut,
                                  ),
                                ],
                              ],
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
        ),
      ),
    );
  }
}

/// Shows side-by-side Small Square + Medium Bubble Home Screen widget preview.
class _DualWidgetPreviewCard extends StatelessWidget {
  const _DualWidgetPreviewCard({
    required this.partnerName,
    required this.palette,
  });

  final String partnerName;
  final JaanPalette palette;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WIDGET PREVIEW',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.2,
                  color: palette.romanticAccent,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Small square frame widget preview
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: palette.canvasBackdrop,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: palette.outline.withValues(alpha: 0.25),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: const MomentPhotoView(
                    imageUrl: 'sketch:preview_heart',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Medium note widget preview
              Expanded(
                child: Container(
                  height: 72,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: palette.backgroundGradient,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.outline.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        partnerName,
                        style: JaanTheme.serifItalic(
                          fontSize: 18,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pinned a sketch...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                      ),
                    ],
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

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.themeId,
    required this.selected,
    required this.onTap,
  });

  final JaanThemeId themeId;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = JaanPalette.forTheme(themeId);
    final activePalette = context.jaan;

    return Semantics(
      button: true,
      selected: selected,
      label: '${themeId.label} theme',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: activePalette.glassTint,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? activePalette.romanticAccent
                    : activePalette.outline.withValues(alpha: 0.24),
                width: selected ? 1.8 : 1,
              ),
              boxShadow:
                  BubbleStyleTokens.softShadow(activePalette.shadowColor),
            ),
            child: Row(
              children: [
                // Dual-pigment swatch matching UI V2 ("● ●")
                SizedBox(
                  width: 36,
                  height: 28,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: preview.romanticAccent,
                        ),
                      ),
                      Positioned(
                        left: 14,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: preview.accentEnd,
                            border: Border.all(
                              color: activePalette.glassTint,
                              width: 1.8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        themeId.label,
                        style: JaanTheme.serifItalic(
                          fontSize: 18,
                          color: activePalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        themeId.subtitle,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected ? LucideIcons.check : LucideIcons.palette,
                  size: 18,
                  color: selected
                      ? activePalette.romanticAccent
                      : activePalette.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
