import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:noor/features/auth/data/auth_repository.dart';

/// 1-step passwordless welcome screen asking only for the partner's keepsake name
/// before moving straight into 2-person QR / key pairing.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _nameController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String get _trimmedName => _nameController.text.trim();

  String get _initial {
    if (_trimmedName.isEmpty) return 'N';
    return _trimmedName.characters.first.toUpperCase();
  }

  Future<void> _continueWithName() async {
    final name = _trimmedName;
    if (name.isEmpty) {
      HapticFeedback.selectionClick();
      setState(() => _error = 'Tell them what to call you.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    final firebaseReady = ref.read(firebaseReadyProvider);
    if (!firebaseReady) {
      HapticFeedback.lightImpact();
      ref.read(localSessionProvider.notifier).start(name);
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }

    try {
      await ref.read(authRepositoryProvider).continueWithName(name);
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        setState(() => _error = AppFailure.from(e).message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final firebaseReady = ref.watch(firebaseReadyProvider);

    return Scaffold(
      body: JaanScaffoldBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: JaanLogoMark(size: 56)),
                    const SizedBox(height: 12),
                    Text(
                      'Noor',
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 36,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A quiet room for two.',
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                        color: palette.romanticAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Live photos and sketches, pinned to each other's Home Screen.",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    GlassPanel(
                      borderRadius: 22,
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: _trimmedName.isNotEmpty
                                      ? palette.ctaGradient
                                      : palette.goldGradient,
                                ),
                                child: Center(
                                  child: Text(
                                    _initial,
                                    style: JaanTheme.serifItalic(
                                      fontSize: 20,
                                      color: _trimmedName.isNotEmpty
                                          ? palette.onSentBubble
                                          : palette.onAccent,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Your keepsake name',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      'Only your partner sees this.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            key: const ValueKey('noor_name_input'),
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            maxLength: NoorConstants.maxDisplayNameLength,
                            onChanged: (_) => setState(() {
                              if (_error != null) _error = null;
                            }),
                            onSubmitted: (_) => _continueWithName(),
                            decoration: const InputDecoration(
                              hintText: 'What should they call you?',
                              counterText: '',
                              prefixIcon: Icon(LucideIcons.feather, size: 18),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: palette.romanticAccent
                                    .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: palette.romanticAccent
                                      .withValues(alpha: 0.40),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.alertCircle,
                                    size: 16,
                                    color: palette.romanticAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: palette.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          // Always rendered as a high-contrast primary pill (inline validation on empty)
                          GoldButton(
                            label: 'Step inside',
                            icon: LucideIcons.arrowRight,
                            isLoading: _loading,
                            onPressed: _loading ? null : _continueWithName,
                          ),
                        ],
                      ),
                    ),
                    if (!firebaseReady) ...[
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: () =>
                              ref.read(previewModeProvider.notifier).enter(),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            foregroundColor: palette.romanticAccent,
                          ),
                          child: const Text(
                            'Just looking? Peek inside',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.lock,
                          size: 13,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Strictly two people. Never anyone else.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall,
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
    );
  }
}
