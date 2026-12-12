import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/auth/presentation/sign_in_screen.dart';
import 'package:noor/features/drawing/presentation/drawing_canvas_screen.dart';
import 'package:noor/features/moments/presentation/home_feed_screen.dart';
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

final routerProvider = Provider<GoRouter>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final profileAsync = ref.watch(currentUserProfileProvider);
  final inPreview = ref.watch(previewModeProvider);

  return GoRouter(
    initialLocation: JaanRoutes.auth,
    redirect: (context, state) {
      final path = state.uri.path;
      if (inPreview) {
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
        builder: (context, state) => const PairingScreen(),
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
