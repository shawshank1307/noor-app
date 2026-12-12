import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Streams whether the device appears to have any active network interface.
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  try {
    final initial = await connectivity.checkConnectivity();
    yield initial.any((r) => r != ConnectivityResult.none);
    await for (final results in connectivity.onConnectivityChanged) {
      yield results.any((r) => r != ConnectivityResult.none);
    }
  } catch (_) {
    // Fallback to online if platform plugin is unavailable (e.g. unit/widget tests).
    yield true;
  }
});
