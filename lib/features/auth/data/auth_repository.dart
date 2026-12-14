import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/domain/user_profile.dart';

/// Indicates whether native Firebase configuration has been initialized.
final firebaseReadyProvider = Provider<bool>((ref) => Firebase.apps.isNotEmpty);

/// Tracks local nickname-based session when Firebase native config isn't linked yet
/// so users can still experience Onboarding -> QR/Code Pairing -> Couple Home locally.
class LocalSessionNotifier extends Notifier<UserProfile?> {
  @override
  UserProfile? build() => null;

  void start(String displayName) {
    final clean = displayName.trim().isEmpty ? 'You' : displayName.trim();
    state = UserProfile(
      uid: localUserId,
      displayName: clean.length > NoorConstants.maxDisplayNameLength
          ? clean.substring(0, NoorConstants.maxDisplayNameLength)
          : clean,
      createdAt: DateTime.now(),
    );
  }

  void setPairId(String? pairId) {
    final current = state;
    if (current == null) return;
    state = pairId == null
        ? current.copyWith(clearPairId: true)
        : current.copyWith(pairId: pairId);
  }

  void updateDisplayName(String displayName) {
    final current = state;
    if (current == null) return;
    final clean = displayName.trim();
    if (clean.isEmpty) return;
    state = current.copyWith(displayName: clean);
  }

  void clear() {
    state = null;
  }
}

final localSessionProvider =
    NotifierProvider<LocalSessionNotifier, UserProfile?>(
  LocalSessionNotifier.new,
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final isReady = ref.watch(firebaseReadyProvider);
  if (!isReady) {
    return AuthRepository.unconfigured();
  }
  return AuthRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

final authStateProvider = StreamProvider<User?>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return repo.authStateChanges();
});

final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final isReady = ref.watch(firebaseReadyProvider);
  if (!isReady) {
    return Stream.value(ref.watch(localSessionProvider));
  }
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchUserProfile(authUser.uid);
});

class AuthRepository {
  AuthRepository({
    required FirebaseAuth? auth,
    required FirebaseFirestore? firestore,
  }) : this._(auth, firestore);

  AuthRepository._(this._auth, this._firestore);

  factory AuthRepository.unconfigured() => AuthRepository._(null, null);

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  bool get isConfigured => _auth != null && _firestore != null;

  Stream<User?> authStateChanges() {
    if (_auth == null) return Stream.value(null);
    return _auth.authStateChanges();
  }

  User? get currentFirebaseUser => _auth?.currentUser;

  Stream<UserProfile?> watchUserProfile(String uid) {
    if (_firestore == null) return Stream.value(null);
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return UserProfile.fromMap(snap.id, data);
    });
  }

  /// Passwordless onboarding: signs into Firebase anonymously (no Google/OTP)
  /// and saves the chosen nickname into `users/{uid}` + `pairLocks/{uid}`.
  Future<UserProfile> continueWithName(String displayName) async {
    final clean = _sanitizeName(displayName);
    if (clean.isEmpty) {
      throw const AuthFailure('Tell us what they should call you.');
    }

    final auth = _auth;
    final firestore = _firestore;
    if (auth == null || firestore == null) {
      throw const AuthFailure(
        'Firebase is not linked yet. Local session is active.',
      );
    }

    try {
      var user = auth.currentUser;
      if (user == null) {
        final cred = await auth.signInAnonymously();
        user = cred.user;
      }
      if (user == null) {
        throw const AuthFailure(
          "Couldn't let you in just now. Try again in a moment.",
        );
      }

      await user.updateDisplayName(clean);
      return await _upsertUserProfile(user, fallbackName: clean);
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> updateDisplayName(String uid, String displayName) async {
    final firestore = _firestore;
    if (firestore == null) return;
    final clean = _sanitizeName(displayName);
    if (clean.isEmpty) return;

    try {
      await _auth?.currentUser?.updateDisplayName(clean);
      await firestore.collection('users').doc(uid).set(
        {'displayName': clean},
        SetOptions(merge: true),
      );

      final userDoc = await firestore.collection('users').doc(uid).get();
      final pairId = userDoc.data()?['pairId'] as String?;
      if (pairId != null && pairId.isNotEmpty) {
        final pairSnap = await firestore.collection('pairs').doc(pairId).get();
        if (pairSnap.exists && (pairSnap.data()?['isActive'] as bool? ?? false)) {
          await firestore.collection('pairs').doc(pairId).set({
            'members': {
              uid: {'displayName': clean},
            },
          }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> updateFcmToken(String uid, String token) async {
    final firestore = _firestore;
    if (firestore == null) return;
    try {
      final platform = Platform.isIOS ? 'ios' : 'android';
      await firestore.collection('users').doc(uid).set(
        {'fcmToken': token, 'platform': platform},
        SetOptions(merge: true),
      );

      // Mirror token inside active pair doc so Cloud Functions read it in 1 hop.
      final userDoc = await firestore.collection('users').doc(uid).get();
      final pairId = userDoc.data()?['pairId'] as String?;
      if (pairId != null && pairId.isNotEmpty) {
        await firestore.collection('pairs').doc(pairId).set({
          'members': {
            uid: {'fcmToken': token, 'platform': platform},
          },
        }, SetOptions(merge: true));
      }
    } catch (_) {
      // Token sync errors should not crash the UI.
    }
  }

  Future<UserProfile> _upsertUserProfile(
    User user, {
    required String fallbackName,
  }) async {
    final firestore = _firestore!;
    final docRef = firestore.collection('users').doc(user.uid);
    final snapshot = await docRef.get();
    final existing = snapshot.data();

    final resolvedName = fallbackName.isNotEmpty
        ? fallbackName
        : (user.displayName?.trim().isNotEmpty == true)
            ? user.displayName!.trim()
            : (existing?['displayName'] as String?) ?? 'You';

    final platform = Platform.isIOS ? 'ios' : 'android';
    final profile = UserProfile(
      uid: user.uid,
      displayName: resolvedName,
      pairId: existing?['pairId'] as String?,
      fcmToken: existing?['fcmToken'] as String?,
      platform: platform,
      createdAt: DateTime.now(),
    );

    await docRef.set({
      'uid': profile.uid,
      'displayName': profile.displayName,
      'platform': platform,
      if (!snapshot.exists) 'pairId': null,
      if (!snapshot.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final lockRef = firestore.collection('pairLocks').doc(user.uid);
    final lockSnap = await lockRef.get();
    if (!lockSnap.exists) {
      await lockRef.set({'pairId': profile.pairId});
    }

    return profile;
  }

  Future<void> signOut() async {
    try {
      await _auth?.signOut();
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  static String _sanitizeName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= NoorConstants.maxDisplayNameLength) return trimmed;
    return trimmed.substring(0, NoorConstants.maxDisplayNameLength);
  }
}
