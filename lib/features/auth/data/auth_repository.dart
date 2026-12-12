import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/domain/user_profile.dart';

/// Indicates whether native Firebase configuration has been initialized.
final firebaseReadyProvider = Provider<bool>((ref) => Firebase.apps.isNotEmpty);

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
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchUserProfile(authUser.uid);
});

/// Phone verification state callback result.
class PhoneVerificationResult {
  const PhoneVerificationResult({
    this.verificationId,
    this.resendToken,
    this.autoVerifiedUser,
  });

  final String? verificationId;
  final int? resendToken;
  final UserProfile? autoVerifiedUser;
}

class AuthRepository {
  AuthRepository({
    required FirebaseAuth? auth,
    required FirebaseFirestore? firestore,
  }) : this._(auth, firestore);

  AuthRepository._(this._auth, this._firestore);

  factory AuthRepository.unconfigured() => AuthRepository._(null, null);

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;
  bool _googleInitialized = false;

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

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  /// Signs in with Google via `google_sign_in` v7 and ensures a Firestore profile exists.
  Future<UserProfile> signInWithGoogle() async {
    final auth = _auth;
    final firestore = _firestore;
    if (auth == null || firestore == null) {
      throw const AuthFailure(
        'Firebase is not configured yet. Follow SETUP.md to link your project.',
      );
    }

    try {
      await _ensureGoogleInitialized();
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(
          'Google sign-in did not return an identity token. Check OAuth client setup.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCred = await auth.signInWithCredential(credential);
      final user = userCred.user;
      if (user == null) {
        throw const AuthFailure('Could not load signed-in account.');
      }
      return await _upsertUserProfile(user);
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  /// Starts Firebase phone OTP verification and resolves once SMS code is dispatched
  /// or instant verification completes.
  Future<PhoneVerificationResult> startPhoneVerification({
    required String phoneNumber,
    int? forceResendingToken,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw const AuthFailure(
        'Firebase is not configured yet. Follow SETUP.md to link your project.',
      );
    }

    final completer = Completer<PhoneVerificationResult>();

    try {
      await auth.verifyPhoneNumber(
        phoneNumber: phoneNumber.trim(),
        forceResendingToken: forceResendingToken,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            final userCred = await auth.signInWithCredential(credential);
            final user = userCred.user;
            if (user != null) {
              final profile = await _upsertUserProfile(user);
              if (!completer.isCompleted) {
                completer.complete(
                  PhoneVerificationResult(autoVerifiedUser: profile),
                );
              }
            }
          } catch (e) {
            if (!completer.isCompleted) {
              completer.completeError(AppFailure.from(e));
            }
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!completer.isCompleted) {
            completer.completeError(AppFailure.from(e));
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneVerificationResult(
                verificationId: verificationId,
                resendToken: resendToken,
              ),
            );
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneVerificationResult(verificationId: verificationId),
            );
          }
        },
      );
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(AppFailure.from(e));
      }
    }

    return completer.future;
  }

  /// Completes phone sign-in using a 6-digit SMS code.
  Future<UserProfile> verifySmsCode({
    required String verificationId,
    required String smsCode,
    String? preferredName,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw const AuthFailure('Firebase is not configured yet.');
    }

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode.trim(),
      );
      final userCred = await auth.signInWithCredential(credential);
      final user = userCred.user;
      if (user == null) {
        throw const AuthFailure('Verification succeeded, but user was missing.');
      }
      if (preferredName != null && preferredName.trim().isNotEmpty) {
        await user.updateDisplayName(preferredName.trim());
      }
      return await _upsertUserProfile(user, fallbackName: preferredName);
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> updateDisplayName(String uid, String displayName) async {
    final firestore = _firestore;
    if (firestore == null) return;
    final clean = displayName.trim();
    if (clean.isEmpty) return;

    try {
      await _auth?.currentUser?.updateDisplayName(clean);
      await firestore.collection('users').doc(uid).set(
        {'displayName': clean},
        SetOptions(merge: true),
      );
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
    String? fallbackName,
  }) async {
    final firestore = _firestore!;
    final docRef = firestore.collection('users').doc(user.uid);
    final snapshot = await docRef.get();
    final existing = snapshot.data();

    final resolvedName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (fallbackName?.trim().isNotEmpty == true)
            ? fallbackName!.trim()
            : (existing?['displayName'] as String?) ?? 'You';

    final platform = Platform.isIOS ? 'ios' : 'android';
    final profile = UserProfile(
      uid: user.uid,
      displayName: resolvedName,
      email: user.email,
      phoneNumber: user.phoneNumber,
      photoUrl: user.photoURL,
      pairId: existing?['pairId'] as String?,
      fcmToken: existing?['fcmToken'] as String?,
      platform: platform,
      createdAt: DateTime.now(),
    );

    await docRef.set({
      'uid': profile.uid,
      'displayName': profile.displayName,
      if (profile.email != null) 'email': profile.email,
      if (profile.phoneNumber != null) 'phoneNumber': profile.phoneNumber,
      if (profile.photoUrl != null) 'photoUrl': profile.photoUrl,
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
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (e) {
      throw AppFailure.from(e);
    }
  }
}
