import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/auth/domain/user_profile.dart';
import 'package:noor/features/moments/data/moments_repository.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';

class PairingUiState {
  const PairingUiState({
    this.activeInvite,
    this.isGenerating = false,
    this.isJoining = false,
    this.errorMessage,
  });

  final InviteCode? activeInvite;
  final bool isGenerating;
  final bool isJoining;
  final String? errorMessage;

  PairingUiState copyWith({
    InviteCode? activeInvite,
    bool? isGenerating,
    bool? isJoining,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PairingUiState(
      activeInvite: activeInvite ?? this.activeInvite,
      isGenerating: isGenerating ?? this.isGenerating,
      isJoining: isJoining ?? this.isJoining,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final pairingControllerProvider =
    NotifierProvider<PairingController, PairingUiState>(PairingController.new);

class PairingController extends Notifier<PairingUiState> {
  @override
  PairingUiState build() => const PairingUiState();

  (String? uid, String name) _resolveIdentity() {
    final isReady = ref.read(firebaseReadyProvider);
    if (!isReady) {
      final local = ref.read(localSessionProvider);
      return (local?.uid, local?.displayName ?? 'You');
    }
    final profile = ref.read(currentUserProfileProvider).value;
    final firebaseUser = ref.read(authRepositoryProvider).currentFirebaseUser;
    final uid = profile?.uid ?? firebaseUser?.uid;
    final name = profile?.displayName ?? firebaseUser?.displayName ?? 'Partner';
    return (uid, name);
  }

  Future<void> generateCode({bool forceRefresh = false}) async {
    final (uid, name) = _resolveIdentity();

    if (uid == null) {
      state = state.copyWith(errorMessage: 'Enter your name first.');
      return;
    }

    state = state.copyWith(isGenerating: true, clearError: true);
    try {
      final invite = await ref.read(pairingRepositoryProvider).generateInviteCode(
            uid: uid,
            displayName: name,
            forceRefresh: forceRefresh,
          );
      state = state.copyWith(activeInvite: invite, isGenerating: false);
    } catch (e) {
      state = state.copyWith(
        isGenerating: false,
        errorMessage: AppFailure.from(e).message,
      );
    }
  }

  Future<bool> joinWithCode(String rawCode) async {
    final (uid, name) = _resolveIdentity();

    if (uid == null) {
      state = state.copyWith(errorMessage: 'Enter your name first.');
      return false;
    }

    final isReady = ref.read(firebaseReadyProvider);
    if (!isReady) {
      // In local offline mode, ensure demo invite exists if user tests with
      // their own generated key or any valid 6-char format after validation.
      final code = InviteCodeHelper.extractCode(rawCode);
      if (!InviteCodeHelper.isValidFormat(code)) {
        state = state.copyWith(
          errorMessage: 'Enter a valid 6-character key or scan a Noor QR pass.',
        );
        return false;
      }
      await completeLocalDemoPair(partnerName: 'Her');
      return true;
    }

    state = state.copyWith(isJoining: true, clearError: true);
    try {
      await ref.read(pairingRepositoryProvider).redeemInviteCode(
            rawCode: rawCode,
            partnerUid: uid,
            partnerName: name,
          );
      state = state.copyWith(isJoining: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isJoining: false,
        errorMessage: AppFailure.from(e).message,
      );
      return false;
    }
  }

  /// Connects a local session with a simulated partner so users without live
  /// Firebase credentials can still experience the complete Pairing -> Home flow.
  Future<void> completeLocalDemoPair({String partnerName = 'Her'}) async {
    final (uid, myName) = _resolveIdentity();
    final activeUid = uid ?? previewUserId;
    final backend = ref.read(inMemoryPairingBackendProvider);
    final now = DateTime.now();

    backend.seedUser(
      UserProfile(
        uid: activeUid,
        displayName: myName,
        pairId: previewPairId,
        createdAt: now,
      ),
    );
    backend.seedUser(
      UserProfile(
        uid: previewPartnerId,
        displayName: partnerName,
        pairId: previewPairId,
        createdAt: now,
      ),
    );
    backend.pairs[previewPairId] = PairModel(
      id: previewPairId,
      memberUids: [activeUid, previewPartnerId],
      members: {
        activeUid: PairMemberInfo(
          uid: activeUid,
          displayName: myName,
          statusEmoji: '☕',
          statusText: 'Calm',
        ),
        previewPartnerId: PairMemberInfo(
          uid: previewPartnerId,
          displayName: partnerName,
          statusEmoji: '🤍',
          statusText: 'Missing you',
          lastNudgeAt: now.subtract(const Duration(minutes: 12)),
        ),
      },
      createdAt: now.subtract(const Duration(days: 42)),
    );

    ref.read(previewBackendProvider).seedMoments(
          previewPairId,
          buildInitialPreviewMoments(),
        );
    ref.read(localSessionProvider.notifier).setPairId(previewPairId);
    state = state.copyWith(isJoining: false, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
