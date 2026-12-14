import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/app/router.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/soft_bubble.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/data/moments_repository.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';

/// Bottom sheet allowing Camera, Gallery, or Drawing input with a <=60 char caption.
class SendMomentSheet extends ConsumerStatefulWidget {
  const SendMomentSheet({
    super.key,
    this.initialDrawingBytes,
    this.replyToMomentId,
    this.replyPreview,
  });

  final Uint8List? initialDrawingBytes;
  final String? replyToMomentId;
  final String? replyPreview;

  @override
  ConsumerState<SendMomentSheet> createState() => _SendMomentSheetState();
}

class _SendMomentSheetState extends ConsumerState<SendMomentSheet> {
  final _picker = ImagePicker();
  final _captionController = TextEditingController();

  Uint8List? _selectedBytes;
  MomentType _selectedType = MomentType.photo;
  String? _errorMessage;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialDrawingBytes != null) {
      _selectedBytes = widget.initialDrawingBytes;
      _selectedType = MomentType.drawing;
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _picking = true;
      _errorMessage = null;
    });
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 2160,
        maxHeight: 2160,
        imageQuality: 95,
      );
      if (file == null) {
        if (mounted) setState(() => _picking = false);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedBytes = bytes;
        _selectedType = MomentType.photo;
        _picking = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _picking = false;
        _errorMessage = e.message ??
            'Permission needed to access ${source == ImageSource.camera ? 'camera' : 'photos'}.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _picking = false;
        _errorMessage = 'Could not load that image. Please try another.';
      });
    }
  }

  Future<void> _openDrawingCanvas() async {
    final result = await context.push<Uint8List>(JaanRoutes.draw);
    if (!mounted || result == null) return;
    setState(() {
      _selectedBytes = result;
      _selectedType = MomentType.drawing;
      _errorMessage = null;
    });
  }

  Future<void> _send() async {
    final bytes = _selectedBytes;
    if (bytes == null) {
      setState(() => _errorMessage = 'Choose a photo or draw something first.');
      return;
    }
    final inPreview = ref.read(previewModeProvider);
    final isReady = ref.read(firebaseReadyProvider);
    final localProfile = ref.read(localSessionProvider);
    final activePair = ref.read(activePairProvider).value;

    final pairId = inPreview
        ? (activePair?.id ?? previewPairId)
        : (activePair?.id ?? '');
    final uid = inPreview
        ? previewUserId
        : isReady
            ? (ref.read(currentUserProfileProvider).value?.uid ??
                ref.read(authStateProvider).value?.uid ??
                '')
            : (localProfile?.uid ?? previewUserId);
    final senderName = inPreview
        ? previewUserProfile.displayName
        : isReady
            ? (ref.read(currentUserProfileProvider).value?.displayName ?? 'You')
            : (localProfile?.displayName ?? 'You');

    if (pairId.isEmpty || uid.isEmpty) {
      setState(() => _errorMessage = 'Pair with your partner first to send.');
      return;
    }

    await HapticFeedback.mediumImpact();
    final caption = _captionController.text.trim();

    final future = ref.read(momentUploadControllerProvider.notifier).send(
          pairId: pairId,
          senderUid: uid,
          senderName: senderName,
          rawBytes: bytes,
          caption: caption,
          type: _selectedType,
          replyToMomentId: widget.replyToMomentId,
          replyPreview: widget.replyPreview,
        );

    if (mounted) Navigator.of(context).pop(true);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final captionLength = _captionController.text.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 12, 12, bottomInset + 16),
      child: GlassPanel(
        borderRadius: 28,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Update partner widget',
                      style: JaanTheme.serifItalic(
                        fontSize: 22,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  GlassIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _SourceTile(
                      icon: LucideIcons.camera,
                      label: 'Camera',
                      selected: _selectedBytes != null &&
                          _selectedType == MomentType.photo,
                      onTap: _picking
                          ? null
                          : () => _pickImage(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SourceTile(
                      icon: LucideIcons.image,
                      label: 'Gallery',
                      selected: false,
                      onTap: _picking
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SourceTile(
                      icon: LucideIcons.penTool,
                      label: 'Draw',
                      selected: _selectedBytes != null &&
                          _selectedType == MomentType.drawing,
                      onTap: _picking ? null : _openDrawingCanvas,
                    ),
                  ),
                ],
              ),
              if (_picking) ...[
                const SizedBox(height: 18),
                Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(palette.romanticAccent),
                  ),
                ),
              ],
              if (_selectedBytes != null) ...[
                const SizedBox(height: 16),
                SoftMediaBubble(
                  fullWidth: true,
                  height: 260,
                  isMine: true,
                  timestampLabel: 'Just now',
                  media: Image.memory(
                    _selectedBytes!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _captionController,
                maxLength: NoorConstants.maxCaptionLength,
                onChanged: (_) => setState(() {}),
                style: JaanTheme.serifItalic(
                  fontSize: 17,
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w400,
                ),
                decoration: InputDecoration(
                  labelText: 'Widget caption (optional)',
                  hintText: 'A short line on their widget...',
                  counterText:
                      '$captionLength/${NoorConstants.maxCaptionLength}',
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.romanticAccent,
                      ),
                ),
              ],
              const SizedBox(height: 14),
              GoldButton(
                label: 'Send to partner',
                icon: LucideIcons.send,
                onPressed: _selectedBytes != null && !_picking ? _send : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Semantics(
      button: true,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 70),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? palette.romanticAccent.withValues(alpha: 0.12)
                : palette.receivedBubble,
            borderRadius: BorderRadius.circular(23),
            boxShadow: BubbleStyleTokens.softShadow(palette.shadowColor),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(23),
            child: InkWell(
              borderRadius: BorderRadius.circular(23),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 22, color: palette.romanticAccent),
                    const SizedBox(height: 6),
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
        ),
      ),
    );
  }
}
