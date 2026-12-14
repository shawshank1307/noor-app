import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';

/// Modal bottom sheet with live camera viewfinder for scanning a partner's Noor QR Pass.
class QrScannerSheet extends StatefulWidget {
  const QrScannerSheet({super.key});

  @override
  State<QrScannerSheet> createState() => _QrScannerSheetState();
}

class _QrScannerSheetState extends State<QrScannerSheet> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _handled = false;
  bool _torchOn = false;
  String? _statusHint;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue ?? barcode.displayValue ?? '';
      final extracted = InviteCodeHelper.extractCode(raw);
      if (extracted.isNotEmpty) {
        _handled = true;
        HapticFeedback.mediumImpact();
        if (mounted) {
          Navigator.of(context).pop(extracted);
        }
        return;
      }
    }
    if (mounted) {
      setState(() {
        _statusHint = 'That QR is not a Noor Pass. Point at their pass card.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final height = (MediaQuery.sizeOf(context).height * 0.72).clamp(420.0, 620.0);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: palette.bgTop,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: palette.outline.withValues(alpha: 0.25),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outline.withValues(alpha: 0.40),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  GlassIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Close scanner',
                    size: 44,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      "Scan partner's pass",
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 22,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  GlassIconButton(
                    icon: _torchOn ? LucideIcons.flashlightOff : LucideIcons.flashlight,
                    tooltip: _torchOn ? 'Turn off light' : 'Turn on light',
                    size: 44,
                    iconColor: _torchOn ? palette.romanticAccent : palette.textPrimary,
                    onPressed: () async {
                      try {
                        await _controller.toggleTorch();
                        if (mounted) setState(() => _torchOn = !_torchOn);
                      } catch (_) {}
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _controller,
                        onDetect: _onBarcodeDetect,
                        errorBuilder: (context, error) {
                          return _CameraUnavailableView(
                            message: error.errorDetails?.message ??
                                'Camera access is paused or unavailable on this device.',
                            onTypeInstead: () => Navigator.of(context).pop(),
                          );
                        },
                      ),
                      // Sculpted viewfinder corners
                      IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: palette.accentStart.withValues(alpha: 0.92),
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: palette.pillBackground,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _statusHint ??
                                'Center their Noor QR code inside the golden frame',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GlassOutlineButton(
                label: 'Type 6-letter key instead',
                icon: LucideIcons.keyboard,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraUnavailableView extends StatelessWidget {
  const _CameraUnavailableView({
    required this.message,
    required this.onTypeInstead,
  });

  final String message;
  final VoidCallback onTypeInstead;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    return Container(
      color: palette.bgBottom,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.cameraOff,
              size: 38,
              color: palette.romanticAccent,
            ),
            const SizedBox(height: 12),
            Text(
              'Camera unavailable',
              style: JaanTheme.serifItalic(
                fontSize: 21,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            GoldButton(
              label: 'Enter key manually',
              icon: LucideIcons.keyboard,
              onPressed: onTypeInstead,
            ),
          ],
        ),
      ),
    );
  }
}
