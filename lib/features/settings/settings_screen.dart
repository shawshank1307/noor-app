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
                ? 'Quiet alerts turned on for notes & widgets.'
                : 'Allow notifications in system settings to receive alerts.',
          ),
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
          borderRadius: BorderRadius.circular(24),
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
          decoration: const InputDecoration(hintText: 'What should they call you?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            style:
                TextButton.styleFrom(foregroundColor: context.jaan.romanticAccent),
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
          borderRadius: BorderRadius.circular(24),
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

    return Scaffold(
      body: JaanScaffoldBackground(
        overlay: SnowOverlay(enabled: settings.snowEnabled),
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
                            'Your Space',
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
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _WidgetPreviewCard(
                            partnerName: partner?.displayName ?? 'Her',
                            palette: palette,
                          ),
                    const SizedBox(height: 20),
                    Text(
                      'Paper & Pigment',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sanzo Wada palettes & evening candlelight synced across your room and Home Screen widgets.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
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
                          activeTrackColor:
                              palette.romanticAccent.withValues(alpha: 0.35),
                          secondary: Icon(
                            LucideIcons.snowflake,
                            size: 22,
                            color: palette.romanticAccent,
                          ),
                          title: Text(
                            'Soft winter snow',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          subtitle: Text(
                            settings.themeId.supportsSnow
                                ? 'Gentle drifting motes (respects Reduced Motion)'
                                : 'Available on Pompeian, Diamine & Candlelight themes',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          onChanged: settings.themeId.supportsSnow
                              ? (val) => ref
                                  .read(settingsControllerProvider.notifier)
                                  .setSnowEnabled(val)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassPanel(
                      borderRadius: 22,
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(
                            _notificationsGranted
                                ? LucideIcons.bellRing
                                : LucideIcons.bellOff,
                            size: 22,
                            color: palette.romanticAccent,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Quiet alerts',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  inPreview || !isReady
                                      ? 'Local mode — connect Firebase in SETUP.md for live push'
                                      : (_checkingNotifications
                                          ? 'Checking permission...'
                                          : (_notificationsGranted
                                              ? 'Active — instant notes & live widget refresh'
                                              : 'Paused — turn on for instant partner notes')),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          if (!inPreview &&
                              isReady &&
                              !_notificationsGranted &&
                              !_checkingNotifications)
                            TextButton(
                              onPressed: _busy ? null : _enableNotifications,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: palette.romanticAccent,
                              ),
                              child: const Text('Turn on'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                    foregroundColor: palette.romanticAccent,
                                  ),
                                  child: const Text('Edit'),
                                ),
                            ],
                          ),
                          if (inPreview) ...[
                            const SizedBox(height: 12),
                            GlassOutlineButton(
                              label: 'Exit Preview',
                              icon: LucideIcons.logOut,
                              onPressed: () {
                                ref.read(previewModeProvider.notifier).exit();
                                Navigator.of(context).pop();
                              },
                            ),
                          ] else ...[
                            if (pair != null) ...[
                              const SizedBox(height: 12),
                              GlassOutlineButton(
                                label: 'Step apart',
                                icon: LucideIcons.unlink,
                                onPressed:
                                    _busy ? null : () => _confirmUnpair(pair.id),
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

class _WidgetPreviewCard extends StatelessWidget {
  const _WidgetPreviewCard({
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
            'HOME SCREEN WIDGET PREVIEW',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.2,
                  color: palette.romanticAccent,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: palette.backgroundGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: palette.outline.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: palette.ctaGradient,
                  ),
                  child: Icon(
                    LucideIcons.heart,
                    color: palette.onSentBubble,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                        'Pinned a sketch for your Home Screen',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
              boxShadow: BubbleStyleTokens.softShadow(activePalette.shadowColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: preview.backgroundGradient,
                    border: Border.all(
                      color: preview.accentEnd,
                      width: 1.4,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: preview.sentBubble,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        themeId.label,
                        style: JaanTheme.serifItalic(
                          fontSize: 19,
                          color: activePalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        themeId.subtitle,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected ? LucideIcons.checkCircle2 : LucideIcons.palette,
                  size: 20,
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
