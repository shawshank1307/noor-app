import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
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
                ? 'Notifications enabled for live widget updates.'
                : 'Enable notifications in device system settings to receive alerts.',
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
          'Your display name',
          style: JaanTheme.serifItalic(
            fontSize: 22,
            color: context.jaan.textPrimary,
          ),
        ),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'Your first name'),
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
          'Unpair this room?',
          style: JaanTheme.serifItalic(
            fontSize: 22,
            color: context.jaan.textPrimary,
          ),
        ),
        content: Text(
          'This disconnects both partners and clears your widget cache until you pair again.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep paired'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: context.jaan.romanticAccent,
            ),
            child: const Text('Unpair'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(pairingRepositoryProvider).unpair(pairId);
      await ref.read(widgetSyncServiceProvider).clearWidgetCache();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFailure.from(e).message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final settings = ref.watch(settingsControllerProvider);
    final inPreview = ref.watch(previewModeProvider);
    final profile = inPreview
        ? previewUserProfile
        : ref.watch(currentUserProfileProvider).value;
    final pair = inPreview
        ? previewPairModel
        : ref.watch(activePairProvider).value;
    final myUid = profile?.uid ?? ref.watch(authStateProvider).value?.uid ?? '';
    final partner = pair?.partnerFor(myUid);

    return Scaffold(
      body: JaanScaffoldBackground(
        overlay: SnowOverlay(enabled: settings.snowEnabled),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        GlassIconButton(
                          icon: LucideIcons.chevronLeft,
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            'Theme & Settings',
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
                    const SizedBox(height: 18),
                    Text(
                      'Sanzo Wada Color Combinations',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Light editorial palettes from Dictionary of Colour Combinations with one signature red highlight across your chat, cards, and widgets.',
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
                      borderRadius: 24,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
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
                          'Winter snowfall motes',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          settings.themeId.supportsSnow
                              ? 'Subtle 30fps snow motes on Home (pauses with Reduced Motion)'
                              : 'Available on Christmas light themes',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        onChanged: settings.themeId.supportsSnow
                            ? (val) => ref
                                .read(settingsControllerProvider.notifier)
                                .setSnowEnabled(val)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassPanel(
                      borderRadius: 24,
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
                                  'Push notifications',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  inPreview
                                      ? 'Preview mode — connect Firebase in SETUP.md for live push'
                                      : (_checkingNotifications
                                          ? 'Checking permission...'
                                          : (_notificationsGranted
                                              ? 'Active — instant alerts & live widget updates'
                                              : 'Paused — enable for instant partner alerts')),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          if (!inPreview &&
                              !_notificationsGranted &&
                              !_checkingNotifications)
                            TextButton(
                              onPressed: _busy ? null : _enableNotifications,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: palette.romanticAccent,
                              ),
                              child: const Text('Enable'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassPanel(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.user,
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
                                        'Paired with ${partner.displayName}',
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
                              label: 'Exit Preview Mode',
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
                                label: 'Unpair',
                                icon: LucideIcons.heart,
                                onPressed:
                                    _busy ? null : () => _confirmUnpair(pair.id),
                              ),
                            ],
                            const SizedBox(height: 10),
                            GlassOutlineButton(
                              label: 'Sign out',
                              icon: LucideIcons.logOut,
                              onPressed: _busy
                                  ? null
                                  : () => ref
                                      .read(authRepositoryProvider)
                                      .signOut(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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
          borderRadius: BorderRadius.circular(23),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: activePalette.receivedBubble,
              borderRadius: BorderRadius.circular(23),
              border: selected
                  ? Border.all(color: activePalette.romanticAccent, width: 1.6)
                  : null,
              boxShadow: BubbleStyleTokens.softShadow(activePalette.shadowColor),
            ),
            child: Row(
              children: [
                // Wada 3-pigment swatch preview (Light canvas + Sent bubble + Gold/Pine)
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
