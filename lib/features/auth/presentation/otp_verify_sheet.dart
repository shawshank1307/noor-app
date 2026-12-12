import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Modal bottom sheet to enter a 6-digit SMS OTP and optional display name.
class OtpVerifySheet extends ConsumerStatefulWidget {
  const OtpVerifySheet({
    super.key,
    required this.phoneNumber,
    required this.initialVerificationId,
    this.initialResendToken,
  });

  final String phoneNumber;
  final String initialVerificationId;
  final int? initialResendToken;

  @override
  ConsumerState<OtpVerifySheet> createState() => _OtpVerifySheetState();
}

class _OtpVerifySheetState extends ConsumerState<OtpVerifySheet> {
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();

  late String _verificationId;
  int? _resendToken;
  bool _submitting = false;
  String? _errorMessage;
  int _resendCooldown = 45;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _verificationId = widget.initialVerificationId;
    _resendToken = widget.initialResendToken;
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _resendCooldown = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      setState(() => _errorMessage = 'Enter the 6-digit code sent to you.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authRepositoryProvider).verifySmsCode(
            verificationId: _verificationId,
            smsCode: code,
            preferredName: _nameController.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AppFailure.from(e).message;
          _submitting = false;
        });
      }
    }
  }

  Future<void> _resend() async {
    if (_resendCooldown > 0 || _submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final res = await ref.read(authRepositoryProvider).startPhoneVerification(
            phoneNumber: widget.phoneNumber,
            forceResendingToken: _resendToken,
          );
      if (!mounted) return;
      if (res.autoVerifiedUser != null) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        if (res.verificationId != null) {
          _verificationId = res.verificationId!;
        }
        _resendToken = res.resendToken ?? _resendToken;
        _submitting = false;
      });
      _startCooldown();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AppFailure.from(e).message;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 20),
      child: GlassPanel(
        borderRadius: 32,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Enter verification code',
                    style: JaanTheme.serifItalic(
                      fontSize: 24,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                GlassIconButton(
                  icon: LucideIcons.x,
                  tooltip: 'Close',
                  onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Sent via SMS to ${widget.phoneNumber}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontFamily: JaanTheme.bodyFontFamily,
                    fontStyle: FontStyle.normal,
                    letterSpacing: 8,
                  ),
              decoration: const InputDecoration(
                labelText: '6-digit code',
                hintText: '123456',
              ),
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              decoration: const InputDecoration(
                labelText: 'Your first name (shown to partner)',
                hintText: 'e.g. Her or Shashank',
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.romanticAccent,
                    ),
              ),
            ],
            const SizedBox(height: 20),
            GoldButton(
              label: 'Verify & Continue',
              icon: LucideIcons.shieldCheck,
              isLoading: _submitting,
              onPressed: _verify,
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: _resendCooldown == 0 && !_submitting ? _resend : null,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: palette.accentStart,
                ),
                child: Text(
                  _resendCooldown == 0
                      ? 'Resend code'
                      : 'Resend code in ${_resendCooldown}s',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
