import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

/// Typed domain failure with calm, human-crafted messaging.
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
        'Connection dipped. Check Wi-Fi or data and try again.',
        cause: error,
      );
    }

    if (error is FirebaseAuthException) {
      return AuthFailure(_mapFirebaseAuthCode(error.code), cause: error);
    }

    if (error is FirebaseException) {
      if (error.code == 'unavailable' ||
          error.code == 'network-request-failed') {
        return NetworkFailure(
          "Can't reach Noor right now. We'll send this once you're back.",
          cause: error,
        );
      }
      if (error.code == 'permission-denied') {
        return const PairingFailure(
          'This room is locked to the two of you.',
        );
      }
      return StorageFailure(
        error.message ?? "Couldn't save that just now. Try once more.",
        cause: error,
      );
    }

    return UnknownFailure(
      'Something quiet went sideways. Try again in a moment.',
      cause: error,
    );
  }

  static String _mapFirebaseAuthCode(String code) {
    return switch (code) {
      'too-many-requests' =>
        'Too many attempts right now. Wait a quiet minute and try again.',
      'network-request-failed' =>
        'Connection dipped. Check Wi-Fi or data and try again.',
      'operation-not-allowed' =>
        'Anonymous access needs to be turned on in Firebase Authentication.',
      'user-disabled' => 'This session has been paused.',
      _ => "Couldn't let you in just now. Try again in a moment.",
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
