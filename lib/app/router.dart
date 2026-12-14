import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/auth/presentation/sign_in_screen.dart';
import 'package:noor/features/drawing/presentation/drawing_canvas_screen.dart';
import 'package:noor/features/moments/presentation/home_feed_screen.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';
import 'package:noor/features/pairing/presentation/pairing_screen.dart';
import 'package:noor/features/settings/settings_screen.dart';

class JaanRoutes {
  const JaanRoutes._();

  static const String auth = '/auth';
  static const String pair = '/pair';
  static const String home = '/home';
  static const String draw = '/draw';
  static const String settings = '/settings';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen(firebaseReadyProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(authStateProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(currentUserProfileProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(localSessionProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(previewModeProvider, (_, _) => refreshNotifier.refresh());

  return GoRouter(
    initialLocation: JaanRoutes.auth,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final isFirebaseReady = ref.read(firebaseReadyProvider);
      final authAsync = ref.read(authStateProvider);
      final profileAsync = ref.read(currentUserProfileProvider);
      final localSession = ref.read(localSessionProvider);
      final inPreview = ref.read(previewModeProvider);

      // Support deep links of form noor://pair?code=XXXXXX
      final deepLinkCode =
          state.uri.scheme == 'noor' && state.uri.host == 'pair'
              ? InviteCodeHelper.extractCode(state.uri.toString())
              : '';

      if (inPreview) {
        if (path == JaanRoutes.auth || path == JaanRoutes.pair) {
          return JaanRoutes.home;
        }
        return null;
      }

      if (!isFirebaseReady) {
        if (localSession == null) {
          return path == JaanRoutes.auth ? null : JaanRoutes.auth;
        }
        if (!localSession.isPaired) {
          if (deepLinkCode.isNotEmpty) {
            return '${JaanRoutes.pair}?code=$deepLinkCode';
          }
          return path == JaanRoutes.pair ? null : JaanRoutes.pair;
        }
        if (path == JaanRoutes.auth || path == JaanRoutes.pair) {
          return JaanRoutes.home;
        }
        return null;
      }

      final isAuthLoading = authAsync.isLoading;
      if (isAuthLoading) return null;

      final user = authAsync.value;
      if (user == null) {
        return path == JaanRoutes.auth ? null : JaanRoutes.auth;
      }

      if (profileAsync.isLoading) return null;
      final profile = profileAsync.value;
      final isPaired = profile?.isPaired ?? false;

      if (!isPaired) {
        if (deepLinkCode.isNotEmpty) {
          return '${JaanRoutes.pair}?code=$deepLinkCode';
        }
        return path == JaanRoutes.pair ? null : JaanRoutes.pair;
      }

      if (path == JaanRoutes.auth || path == JaanRoutes.pair) {
        return JaanRoutes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: JaanRoutes.auth,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: JaanRoutes.pair,
        builder: (context, state) {
          final rawCode = state.uri.queryParameters['code'] ?? '';
          final extracted = InviteCodeHelper.extractCode(rawCode);
          return PairingScreen(
            initialPartnerCode: extracted.isNotEmpty ? extracted : null,
          );
        },
      ),
      GoRoute(
        path: JaanRoutes.home,
        builder: (context, state) => const HomeFeedScreen(),
      ),
      GoRoute(
        path: JaanRoutes.draw,
        builder: (context, state) => const DrawingCanvasScreen(),
      ),
      GoRoute(
        path: JaanRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
