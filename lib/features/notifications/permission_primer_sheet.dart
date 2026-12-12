import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/notifications/notification_service.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Graceful pre-permission primer explaining why notifications power instant widgets.
class PermissionPrimerSheet extends ConsumerStatefulWidget {
  const PermissionPrimerSheet({
    super.key,
    required this.uid,
    required this.partnerName,
  });

  final String uid;
  final String partnerName;

  @override
  ConsumerState<PermissionPrimerSheet> createState() =>
      _PermissionPrimerSheetState();
}

class _PermissionPrimerSheetState extends ConsumerState<PermissionPrimerSheet> {
  bool _requesting = false;

  Future<void> _allow() async {
    setState(() => _requesting = true);
    await ref
        .read(notificationServiceProvider)
        .requestPermissionAndSyncToken(widget.uid);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _notNow() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await ref.read(notificationServiceProvider).dismissPrimer(prefs);
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: GlassPanel(
        borderRadius: 32,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accentStart.withValues(alpha: 0.16),
                  border: Border.all(color: palette.glassBorder, width: 1),
                ),
                child: Icon(
                  LucideIcons.bellRing,
                  size: 26,
                  color: palette.accentStart,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Instant moments on your screen',
              textAlign: TextAlign.center,
              style: JaanTheme.serifItalic(
                fontSize: 24,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Allow notifications so ${widget.partnerName}\'s new photos & drawings appear on your home screen widget within seconds.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 22),
            GoldButton(
              label: 'Allow notifications',
              icon: LucideIcons.bell,
              isLoading: _requesting,
              onPressed: _allow,
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: _requesting ? null : _notNow,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: palette.textSecondary,
                ),
                child: const Text('Not now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
