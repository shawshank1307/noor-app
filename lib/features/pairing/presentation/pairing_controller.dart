import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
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

  Future<void> generateCode({bool forceRefresh = false}) async {
    final profile = ref.read(currentUserProfileProvider).value;
    final firebaseUser = ref.read(authRepositoryProvider).currentFirebaseUser;
    final uid = profile?.uid ?? firebaseUser?.uid;
    final name = profile?.displayName ?? firebaseUser?.displayName ?? 'Partner';

    if (uid == null) {
      state = state.copyWith(errorMessage: 'Please sign in first.');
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
    final profile = ref.read(currentUserProfileProvider).value;
    final firebaseUser = ref.read(authRepositoryProvider).currentFirebaseUser;
    final uid = profile?.uid ?? firebaseUser?.uid;
    final name = profile?.displayName ?? firebaseUser?.displayName ?? 'Partner';

    if (uid == null) {
      state = state.copyWith(errorMessage: 'Please sign in first.');
      return false;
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

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
