import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Typed domain failure with user-friendly messaging.
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;

  static AppFailure from(Object error) {
    if (error is AppFailure) return error;

    if (error is SocketException || error is TimeoutException) {
      return NetworkFailure(
        'Connection looks weak right now. Please check your internet and try again.',
        cause: error,
      );
    }

    if (error is GoogleSignInException) {
      return switch (error.code) {
        GoogleSignInExceptionCode.canceled => const AuthFailure(
            'Google sign-in was cancelled.',
          ),
        GoogleSignInExceptionCode.interrupted => const AuthFailure(
            'Sign-in was interrupted. Please try again.',
          ),
        _ => AuthFailure(
            'Unable to sign in with Google right now. Please try again.',
            cause: error,
          ),
      };
    }

    if (error is FirebaseAuthException) {
      return AuthFailure(_mapFirebaseAuthCode(error.code), cause: error);
    }

    if (error is FirebaseException) {
      if (error.code == 'unavailable' || error.code == 'network-request-failed') {
        return NetworkFailure(
          'Unable to reach Jaan servers. Your action will retry when online.',
          cause: error,
        );
      }
      if (error.code == 'permission-denied') {
        return const PairingFailure(
          'You do not have permission for this pair.',
        );
      }
      return StorageFailure(
        error.message ?? 'Something went wrong while syncing with Firebase.',
        cause: error,
      );
    }

    return UnknownFailure(
      'Something unexpected happened. Please try again.',
      cause: error,
    );
  }

  static String _mapFirebaseAuthCode(String code) {
    return switch (code) {
      'invalid-phone-number' =>
        'Please enter a valid phone number with country code (e.g. +91...).',
      'invalid-verification-code' =>
        'That verification code does not match. Please double-check and try again.',
      'session-expired' =>
        'This verification code has expired. Request a fresh one.',
      'too-many-requests' =>
        'Too many attempts right now. Please wait a minute before trying again.',
      'network-request-failed' =>
        'Network error during sign-in. Check your connection and try again.',
      'user-disabled' => 'This account has been disabled.',
      'account-exists-with-different-credential' =>
        'An account already exists with a different sign-in method.',
      _ => 'Sign-in could not be completed. Please try again.',
    };
  }
}

class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {super.cause});
}

class AuthFailure extends AppFailure {
  const AuthFailure(super.message, {super.cause});
}

class PairingFailure extends AppFailure {
  const PairingFailure(super.message, {super.cause});
}

class StorageFailure extends AppFailure {
  const StorageFailure(super.message, {super.cause});
}

class PermissionFailure extends AppFailure {
  const PermissionFailure(super.message, {super.cause});
}

class UnknownFailure extends AppFailure {
  const UnknownFailure(super.message, {super.cause});
}
