import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/presentation/heart_pulse_overlay.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';
import 'package:noor/features/pairing/presentation/pairing_controller.dart';
import 'package:noor/features/pairing/presentation/qr_scanner_sheet.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Two-person pairing screen featuring an editorial QR Keepsake Pass + 6-letter key
/// and a live QR scanner / key-box entry tab.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({
    super.key,
    this.initialPartnerCode,
  });

  final String? initialPartnerCode;

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  final _codeController = TextEditingController();
  late int _tabIndex; // 0 = My Pass, 1 = Join Partner
  bool _copied = false;
  bool _celebrating = false;
  int _heartTrigger = 0;

  @override
  void initState() {
    super.initState();
    final prefilled = widget.initialPartnerCode ?? '';
    _tabIndex = prefilled.isNotEmpty ? 1 : 0;
    if (prefilled.isNotEmpty) {
      _codeController.text = InviteCodeHelper.normalize(prefilled);
    }

    Future.microtask(() {
      if (mounted) {
        ref.read(pairingControllerProvider.notifier).generateCode();
      }
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    await HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _sharePass(InviteCode invite) async {
    await HapticFeedback.lightImpact();
    final message =
        'Join me inside Noor (${invite.creatorName}): open ${invite.shareUri} or enter key ${invite.code}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: 'Your Noor Couple Pass',
        ),
      );
    } catch (_) {
      await _copyCode(invite.code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pass link & key copied to clipboard.')),
        );
      }
    }
  }

  Future<void> _openScanner() async {
    FocusScope.of(context).unfocus();
    final scannedCode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const QrScannerSheet(),
    );
    if (scannedCode == null || scannedCode.isEmpty || !mounted) return;

    _codeController.text = scannedCode;
    setState(() {});
    await _submitJoin(scannedCode);
  }

  Future<void> _submitJoin([String? overrideCode]) async {
    final code = overrideCode ?? _codeController.text;
    final ok =
        await ref.read(pairingControllerProvider.notifier).joinWithCode(code);
    if (ok && mounted) {
      await _playPairedCelebration();
    }
  }

  Future<void> _playPairedCelebration() async {
    await HapticFeedback.heavyImpact();
    if (!mounted) return;
    setState(() {
      _celebrating = true;
      _heartTrigger += 1;
    });
    await Future.delayed(const Duration(milliseconds: 950));
    if (mounted) setState(() => _celebrating = false);
  }

  Future<void> _resetIdentity() async {
    final firebaseReady = ref.read(firebaseReadyProvider);
    if (!firebaseReady) {
      ref.read(localSessionProvider.notifier).clear();
      return;
    }
    await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final pairingState = ref.watch(pairingControllerProvider);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final localProfile = ref.watch(localSessionProvider);
    final remoteProfile = ref.watch(currentUserProfileProvider).value;
    final myName = firebaseReady
        ? (remoteProfile?.displayName ??
            ref.read(authRepositoryProvider).currentFirebaseUser?.displayName ??
            'You')
        : (localProfile?.displayName ?? 'You');

    return Scaffold(
      body: JaanScaffoldBackground(
        child: Stack(
          children: [
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: palette.glassTint,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color:
                                      palette.outline.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.userCheck,
                                    size: 14,
                                    color: palette.romanticAccent,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    myName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: palette.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _resetIdentity,
                              icon: Icon(
                                LucideIcons.arrowLeft,
                                size: 15,
                                color: palette.textSecondary,
                              ),
                              label: Text(
                                'Change name',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Center(child: JaanLogoMark(size: 54)),
                        const SizedBox(height: 12),
                        Text(
                          'Find each other',
                          textAlign: TextAlign.center,
                          style: JaanTheme.serifItalic(
                            fontSize: 32,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Share your QR pass, or scan theirs.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        GlassPanel(
                          borderRadius: 999,
                          padding: const EdgeInsets.all(5),
                          child: Row(
                            children: [
                              Expanded(
                                child: _ModeTab(
                                  label: 'My QR Pass',
                                  icon: LucideIcons.qrCode,
                                  selected: _tabIndex == 0,
                                  onTap: () => setState(() {
                                    _tabIndex = 0;
                                    ref
                                        .read(pairingControllerProvider.notifier)
                                        .clearError();
                                  }),
                                ),
                              ),
                              Expanded(
                                child: _ModeTab(
                                  label: 'Join Partner',
                                  icon: LucideIcons.scanLine,
                                  selected: _tabIndex == 1,
                                  onTap: () => setState(() {
                                    _tabIndex = 1;
                                    ref
                                        .read(pairingControllerProvider.notifier)
                                        .clearError();
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: _tabIndex == 0
                              ? _MyPassTicket(
                                  key: const ValueKey('my_pass_ticket'),
                                  myName: myName,
                                  invite: pairingState.activeInvite,
                                  loading: pairingState.isGenerating,
                                  copied: _copied,
                                  firebaseReady: firebaseReady,
                                  onCopy: (c) => _copyCode(c),
                                  onShare: (inv) => _sharePass(inv),
                                  onRefresh: () => ref
                                      .read(pairingControllerProvider.notifier)
                                      .generateCode(forceRefresh: true),
                                  onSimulateJoin: firebaseReady
                                      ? null
                                      : () async {
                                          await ref
                                              .read(pairingControllerProvider
                                                  .notifier)
                                              .completeLocalDemoPair();
                                          await _playPairedCelebration();
                                        },
                                )
                              : _JoinPartnerPanel(
                                  key: const ValueKey('join_partner_panel'),
                                  controller: _codeController,
                                  isJoining: pairingState.isJoining,
                                  onChanged: () {
                                    setState(() {});
                                    if (pairingState.errorMessage != null) {
                                      ref
                                          .read(
                                              pairingControllerProvider.notifier)
                                          .clearError();
                                    }
                                  },
                                  onScanQr: _openScanner,
                                  onSubmit: () => _submitJoin(),
                                ),
                        ),
                        if (pairingState.errorMessage != null) ...[
                          const SizedBox(height: 14),
                          GlassPanel(
                            borderRadius: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            borderColor:
                                palette.romanticAccent.withValues(alpha: 0.50),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.alertCircle,
                                  size: 18,
                                  color: palette.romanticAccent,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    pairingState.errorMessage!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: palette.textPrimary),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    _codeController.clear();
                                    ref
                                        .read(pairingControllerProvider.notifier)
                                        .clearError();
                                    setState(() {});
                                  },
                                  child: const Text('Clear'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_celebrating)
              Positioned.fill(
                child: ColoredBox(
                  color: palette.bgTop.withValues(alpha: 0.94),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HeartPulseOverlay(triggerKey: _heartTrigger),
                          const SizedBox(height: 14),
                          Text(
                            "You're together.",
                            textAlign: TextAlign.center,
                            style: JaanTheme.serifItalic(
                              fontSize: 32,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your private room is open—just the two of you.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? palette.sentBubble : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color:
                        selected ? palette.onSentBubble : palette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? palette.onSentBubble
                            : palette.textSecondary,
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

class _MyPassTicket extends StatelessWidget {
  const _MyPassTicket({
    super.key,
    required this.myName,
    required this.invite,
    required this.loading,
    required this.copied,
    required this.firebaseReady,
    required this.onCopy,
    required this.onShare,
    required this.onRefresh,
    this.onSimulateJoin,
  });

  final String myName;
  final InviteCode? invite;
  final bool loading;
  final bool copied;
  final bool firebaseReady;
  final ValueChanged<String> onCopy;
  final ValueChanged<InviteCode> onShare;
  final VoidCallback onRefresh;
  final VoidCallback? onSimulateJoin;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final code = invite?.code ?? '';
    final formattedCode = code.length == 6
        ? '${code.substring(0, 3)}  ${code.substring(3)}'
        : code;

    return GlassPanel(
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NOOR PASS · $myName'.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                      color: palette.romanticAccent,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                'Valid 24h',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: loading && code.isEmpty
                ? const SizedBox(
                    height: 204,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : code.isEmpty
                    ? SizedBox(
                        height: 204,
                        child: Center(
                          child: Text(
                            'Preparing your pass...',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      )
                    : Semantics(
                        label: 'Noor QR pass for code $code',
                        image: true,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            // Always crisp cotton cream behind QR modules for reliable camera reads
                            color: const Color(0xFFFFFDF9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF1F1918)
                                  .withValues(alpha: 0.14),
                            ),
                          ),
                          child: QrImageView(
                            data: invite!.shareUri,
                            version: QrVersions.auto,
                            size: 176,
                            gapless: true,
                            backgroundColor: const Color(0xFFFFFDF9),
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.circle,
                              color: Color(0xFF1F1918),
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.circle,
                              color: Color(0xFF1F1918),
                            ),
                          ),
                        ),
                      ),
          ),
          const SizedBox(height: 18),
          _PerforatedDivider(color: palette.outline.withValues(alpha: 0.35)),
          const SizedBox(height: 16),
          Semantics(
            label: 'Your pairing key is $code',
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: palette.bgBottom,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: palette.outline.withValues(alpha: 0.30),
                ),
              ),
              child: Text(
                loading
                    ? '· · ·  · · ·'
                    : (formattedCode.isEmpty ? '------' : formattedCode),
                textAlign: TextAlign.center,
                style: JaanTheme.serifItalic(
                  fontSize: 30,
                  letterSpacing: 3.5,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (invite != null) ...[
            GoldButton(
              label: 'Share QR Pass',
              icon: LucideIcons.share2,
              onPressed: () => onShare(invite!),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GlassOutlineButton(
                    label: copied ? 'Copied' : 'Copy key',
                    icon: copied ? LucideIcons.check : LucideIcons.copy,
                    height: 48,
                    onPressed: () => onCopy(invite!.code),
                  ),
                ),
                const SizedBox(width: 10),
                GlassIconButton(
                  icon: LucideIcons.refreshCw,
                  tooltip: 'New key',
                  size: 48,
                  onPressed: loading ? null : onRefresh,
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.pineAccent,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Waiting quietly for them. Once paired, this door locks behind you.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
          if (!firebaseReady && onSimulateJoin != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: onSimulateJoin,
              icon: Icon(
                LucideIcons.heartHandshake,
                size: 16,
                color: palette.romanticAccent,
              ),
              label: Text(
                'Try local pair preview (skip waiting)',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.romanticAccent,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PerforatedDivider extends StatelessWidget {
  const _PerforatedDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        28,
        (index) => Expanded(
          child: Container(
            height: 1.2,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: index.isEven ? color : Colors.transparent,
          ),
        ),
      ),
    );
  }
}

class _JoinPartnerPanel extends StatefulWidget {
  const _JoinPartnerPanel({
    super.key,
    required this.controller,
    required this.isJoining,
    required this.onChanged,
    required this.onScanQr,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool isJoining;
  final VoidCallback onChanged;
  final VoidCallback onScanQr;
  final VoidCallback onSubmit;

  @override
  State<_JoinPartnerPanel> createState() => _JoinPartnerPanelState();
}

class _JoinPartnerPanelState extends State<_JoinPartnerPanel> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  String get _normalized {
    final extracted = InviteCodeHelper.extractCode(widget.controller.text);
    if (extracted.isNotEmpty) return extracted;
    final clean = InviteCodeHelper.normalize(widget.controller.text);
    if (clean.length <= NoorConstants.inviteCodeLength) return clean;
    return clean.substring(0, NoorConstants.inviteCodeLength);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final current = _normalized;
    final canSubmit =
        InviteCodeHelper.isValidFormat(current) && !widget.isJoining;

    return GlassPanel(
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Scan their QR pass, or type their 6-letter key.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          GoldButton(
            label: "Scan Partner's QR",
            icon: LucideIcons.qrCode,
            onPressed: widget.isJoining ? null : widget.onScanQr,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Divider(color: palette.outline.withValues(alpha: 0.28)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'or enter key',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              Expanded(
                child: Divider(color: palette.outline.withValues(alpha: 0.28)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => _focusNode.requestFocus(),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 6 discrete tactile stationery slots
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(NoorConstants.inviteCodeLength, (i) {
                    final char = i < current.length ? current[i] : '';
                    final isCurrentSlot =
                        _focusNode.hasFocus && i == current.length;
                    return Container(
                      width: 46,
                      height: 56,
                      decoration: BoxDecoration(
                        color: palette.bgBottom,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCurrentSlot
                              ? palette.romanticAccent
                              : char.isNotEmpty
                                  ? palette.outline.withValues(alpha: 0.70)
                                  : palette.outline.withValues(alpha: 0.30),
                          width: isCurrentSlot ? 1.8 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          char,
                          style: JaanTheme.serifItalic(
                            fontSize: 24,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                // Transparent overlaid TextField preserves paste, autofill & a11y
                Opacity(
                  opacity: 0.01,
                  child: TextField(
                    key: const ValueKey('noor_pair_code_input'),
                    controller: widget.controller,
                    focusNode: _focusNode,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: 64,
                    onChanged: (raw) {
                      final extracted = InviteCodeHelper.extractCode(raw);
                      if (extracted.isNotEmpty && extracted != raw) {
                        widget.controller.value = TextEditingValue(
                          text: extracted,
                          selection: TextSelection.collapsed(
                            offset: extracted.length,
                          ),
                        );
                      } else {
                        final norm = InviteCodeHelper.normalize(raw);
                        if (norm.length > NoorConstants.inviteCodeLength) {
                          final trimmed = norm.substring(
                            0,
                            NoorConstants.inviteCodeLength,
                          );
                          widget.controller.value = TextEditingValue(
                            text: trimmed,
                            selection: TextSelection.collapsed(
                              offset: trimmed.length,
                            ),
                          );
                        }
                      }
                      widget.onChanged();
                    },
                    onSubmitted: (_) {
                      if (canSubmit) widget.onSubmit();
                    },
                    decoration: const InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GlassOutlineButton(
            label: 'Join them',
            icon: LucideIcons.heart,
            isLoading: widget.isJoining,
            onPressed: canSubmit ? widget.onSubmit : null,
          ),
        ],
      ),
    );
  }
}
