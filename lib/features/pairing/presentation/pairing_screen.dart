import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/utils/connectivity_provider.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:noor/core/widgets/state_views.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';
import 'package:noor/features/pairing/presentation/pairing_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  final _codeController = TextEditingController();
  bool _showJoinTab = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(pairingControllerProvider.notifier).generateCode();
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    await HapticFeedback.lightImpact();
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Invite code copied — send it to your partner.')),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final state = ref.watch(pairingControllerProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final firstName = profile?.displayName.split(' ').first ?? 'love';

    return Scaffold(
      body: JaanScaffoldBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Hi, $firstName',
                          style: JaanTheme.serifItalic(
                            fontSize: 22,
                            color: palette.textPrimary,
                          ),
                        ),
                        GlassIconButton(
                          icon: LucideIcons.logOut,
                          tooltip: 'Sign out',
                          onPressed: () =>
                              ref.read(authRepositoryProvider).signOut(),
                        ),
                      ],
                    ),
                    if (!isOnline) ...[
                      const SizedBox(height: 14),
                      const JaanOfflineBanner(),
                    ],
                    const SizedBox(height: 20),
                    const Center(child: JaanLogoMark(size: 62)),
                    const SizedBox(height: 16),
                    Text(
                      'Pair with your partner',
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 30,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Noor is strictly for the two of you. Share your private code or enter theirs below.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    GlassPanel(
                      borderRadius: 26,
                      padding: const EdgeInsets.all(6),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ModeTab(
                              label: 'Share my code',
                              selected: !_showJoinTab,
                              onTap: () {
                                ref
                                    .read(pairingControllerProvider.notifier)
                                    .clearError();
                                setState(() => _showJoinTab = false);
                              },
                            ),
                          ),
                          Expanded(
                            child: _ModeTab(
                              label: 'Enter partner code',
                              selected: _showJoinTab,
                              onTap: () {
                                ref
                                    .read(pairingControllerProvider.notifier)
                                    .clearError();
                                setState(() => _showJoinTab = true);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (!_showJoinTab)
                      _ShareCodeCard(
                        state: state,
                        copied: _copied,
                        isOnline: isOnline,
                        onCopy: _copyCode,
                        onRefresh: () => ref
                            .read(pairingControllerProvider.notifier)
                            .generateCode(forceRefresh: true),
                      )
                    else
                      _JoinCodeCard(
                        controller: _codeController,
                        state: state,
                        isOnline: isOnline,
                        onJoin: () => ref
                            .read(pairingControllerProvider.notifier)
                            .joinWithCode(_codeController.text),
                      ),
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      GlassPanel(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(14),
                        borderColor: palette.romanticAccent.withValues(alpha: 0.7),
                        child: Text(
                          state.errorMessage!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: palette.textPrimary),
                        ),
                      ),
                    ],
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

class _ModeTab extends StatelessWidget {
  const _ModeTab({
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              gradient: selected ? palette.ctaGradient : null,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 14,
                    color:
                        selected ? palette.onSentBubble : palette.textSecondary,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareCodeCard extends StatelessWidget {
  const _ShareCodeCard({
    required this.state,
    required this.copied,
    required this.isOnline,
    required this.onCopy,
    required this.onRefresh,
  });

  final PairingUiState state;
  final bool copied;
  final bool isOnline;
  final void Function(String code) onCopy;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final code = state.activeInvite?.code;

    return GlassPanel(
      borderRadius: 32,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your private invite code',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (state.isGenerating && code == null)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(palette.accentStart),
                ),
              ),
            )
          else if (code == null)
            Center(
              child: GlassOutlineButton(
                label: 'Generate invite code',
                icon: LucideIcons.sparkles,
                onPressed: isOnline ? onRefresh : null,
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: palette.receivedBubble,
                borderRadius: BorderRadius.circular(23),
                boxShadow: [
                  BoxShadow(
                    color: palette.shadowColor.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: SelectableText(
                code.split('').join(' '),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: JaanTheme.bodyFontFamily,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                  color: palette.romanticAccent,
                ),
              ),
            ),
            const SizedBox(height: 18),
            GoldButton(
              label: copied ? 'Copied to clipboard' : 'Copy invite code',
              icon: copied ? LucideIcons.check : LucideIcons.copy,
              onPressed: () => onCopy(code),
            ),
            const SizedBox(height: 12),
            GlassOutlineButton(
              label: 'New code',
              icon: LucideIcons.refreshCw,
              isLoading: state.isGenerating,
              onPressed: isOnline ? onRefresh : null,
            ),
            const SizedBox(height: 16),
            Text(
              'Waiting for your partner to join. Once paired, no third person can ever enter.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _JoinCodeCard extends StatelessWidget {
  const _JoinCodeCard({
    required this.controller,
    required this.state,
    required this.isOnline,
    required this.onJoin,
  });

  final TextEditingController controller;
  final PairingUiState state;
  final bool isOnline;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;

    return GlassPanel(
      borderRadius: 32,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enter the 6-character code from your partner',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: controller,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            inputFormatters: [
              LengthLimitingTextInputFormatter(6),
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            ],
            onChanged: (value) {
              final upper = InviteCodeHelper.normalize(value);
              if (upper != value) {
                controller.value = TextEditingValue(
                  text: upper,
                  selection: TextSelection.collapsed(offset: upper.length),
                );
              }
            },
            style: TextStyle(
              fontFamily: JaanTheme.bodyFontFamily,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: 6,
              color: palette.romanticAccent,
            ),
            decoration: const InputDecoration(
              hintText: 'K8P2WR',
            ),
            onSubmitted: (_) => onJoin(),
          ),
          const SizedBox(height: 20),
          GoldButton(
            label: 'Pair now',
            icon: LucideIcons.heart,
            isLoading: state.isJoining,
            onPressed: isOnline && !state.isJoining ? onJoin : null,
          ),
        ],
      ),
    );
  }
}
