import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/utils/connectivity_provider.dart';
import 'package:noor/core/widgets/glass_panel.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/core/widgets/jaan_logo.dart';
import 'package:noor/core/widgets/state_views.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/auth/presentation/otp_verify_sheet.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _phoneController = TextEditingController();
  bool _googleLoading = false;
  bool _phoneLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _googleLoading = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = AppFailure.from(e).message);
      }
    } finally {
      if (mounted) {
        setState(() => _googleLoading = false);
      }
    }
  }

  Future<void> _signInWithPhone() async {
    final phone = _phoneController.text.trim();
    if (!phone.startsWith('+') || phone.length < 8) {
      setState(
        () => _errorMessage =
            'Include your country code, for example +91 9876543210.',
      );
      return;
    }

    setState(() {
      _phoneLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .startPhoneVerification(phoneNumber: phone);

      if (!mounted) return;
      setState(() => _phoneLoading = false);

      if (result.autoVerifiedUser != null) return;

      final verificationId = result.verificationId;
      if (verificationId == null) {
        setState(
          () => _errorMessage = 'Could not start verification. Please retry.',
        );
        return;
      }

      await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => OtpVerifySheet(
          phoneNumber: phone,
          initialVerificationId: verificationId,
          initialResendToken: result.resendToken,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AppFailure.from(e).message;
          _phoneLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final busy = _googleLoading || _phoneLoading;

    return Scaffold(
      body: JaanScaffoldBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isOnline) ...[
                      const JaanOfflineBanner(),
                      const SizedBox(height: 16),
                    ],
                    const Center(child: JaanLogoMark(size: 74)),
                    const SizedBox(height: 16),
                    Text(
                      'Noor',
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 46,
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'One quiet space for the two of you.',
                      textAlign: TextAlign.center,
                      style: JaanTheme.serifItalic(
                        fontSize: 18,
                        color: palette.romanticAccent,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!firebaseReady) ...[
                      GlassPanel(
                        borderRadius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.sparkles,
                                  size: 18,
                                  color: palette.romanticAccent,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Firebase not linked yet',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try the full interactive app right now, or add google-services.json / GoogleService-Info.plist per SETUP.md for live two-phone sync.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 14),
                            GoldButton(
                              label: 'Explore Interactive Preview',
                              icon: LucideIcons.eye,
                              onPressed: () => ref
                                  .read(previewModeProvider.notifier)
                                  .enter(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    GlassPanel(
                      borderRadius: 28,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GoldButton(
                            label: 'Continue with Google',
                            icon: LucideIcons.sparkles,
                            isLoading: _googleLoading,
                            onPressed: busy || !isOnline || !firebaseReady
                                ? null
                                : _signInWithGoogle,
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: palette.shadowColor
                                      .withValues(alpha: 0.12),
                                  height: 1,
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'or use phone OTP',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: palette.shadowColor
                                      .withValues(alpha: 0.12),
                                  height: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [AutofillHints.telephoneNumber],
                            enabled: !busy && firebaseReady,
                            decoration: InputDecoration(
                              labelText: 'Phone number',
                              hintText: '+91 98765 43210',
                              prefixIcon: Icon(
                                LucideIcons.phone,
                                size: 18,
                                color: palette.romanticAccent,
                              ),
                            ),
                            onSubmitted: (_) => _signInWithPhone(),
                          ),
                          const SizedBox(height: 12),
                          GlassOutlineButton(
                            label: 'Send OTP code',
                            icon: LucideIcons.keyRound,
                            isLoading: _phoneLoading,
                            onPressed: busy || !isOnline || !firebaseReady
                                ? null
                                : _signInWithPhone,
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: palette.romanticAccent
                                    .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: palette.romanticAccent),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.lock,
                          size: 14,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Private by design. Strictly locked to 2 people.',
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
