import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/profile_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/files/files_page.dart';
import '../../features/flashcards/flashcards_page.dart';
import '../../features/flashcards/presentation/flashcard_review_page.dart';
import '../../features/home/home_page.dart';
import '../../features/quiz/presentation/quiz_exam_page.dart';
import '../../features/quiz/quiz_page.dart';
import '../../features/splash/splash_page.dart';
import '../../features/summaries/presentation/summary_detail_page.dart';
import '../../features/summaries/summaries_page.dart';
import '../../shell/main_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // Listenable that bumps on every auth state change — go_router uses it to
  // re-evaluate `redirect` whenever auth status / user / loading changes.
  final refreshNotifier = ValueNotifier<int>(0);
  ref.onDispose(refreshNotifier.dispose);
  ref.listen<AuthState>(
    authControllerProvider,
    (_, __) => refreshNotifier.value++,
    fireImmediately: false,
  );

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      final isOnSplash = loc == '/splash';
      final isOnAuthPage = loc == '/login' || loc == '/register';

      // Bootstrap not finished yet — pin to splash so we don't flash auth.
      if (auth.status == AuthStatus.unknown) {
        return isOnSplash ? null : '/splash';
      }

      if (auth.status == AuthStatus.unauthenticated) {
        if (isOnAuthPage) return null;
        return '/login';
      }

      // Authenticated: never let users sit on /splash, /login, /register.
      if (isOnSplash || isOnAuthPage) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      // Full-screen profile / settings page. Sits OUTSIDE the shell so it
      // gets a dedicated header + back button and the bottom nav is hidden.
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfilePage(),
      ),
      // Full-screen quiz/exam — sits OUTSIDE the bottom-nav shell so the
      // tab bar is hidden during the exam. Authenticated only via the
      // top-level redirect logic above.
      GoRoute(
        path: '/quiz/:setId/play',
        builder: (context, state) {
          final setId = state.pathParameters['setId']!;
          return QuizExamPage(setId: setId);
        },
      ),
      // Full-screen flashcard review for one deck. Same pattern as the
      // quiz/exam route — outside the shell so the bottom nav is hidden.
      GoRoute(
        path: '/flashcards/:deckId/review',
        builder: (context, state) {
          final deckId = state.pathParameters['deckId']!;
          // Title may be passed via `extra` for an instant header without
          // an extra round-trip; the page still loads cards from the API.
          final title = state.extra is String ? state.extra as String : null;
          return FlashcardReviewPage(deckId: deckId, deckTitle: title);
        },
      ),
      // Full-screen summary reader. Kept outside the shell so the reader
      // has maximum vertical space.
      GoRoute(
        path: '/summaries/:summaryId',
        builder: (context, state) {
          final summaryId = state.pathParameters['summaryId']!;
          final title = state.extra is String ? state.extra as String : null;
          return SummaryDetailPage(summaryId: summaryId, initialTitle: title);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/quiz',
                builder: (context, state) => const QuizPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/flashcards',
                builder: (context, state) => const FlashcardsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/files',
                builder: (context, state) => const FilesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/summaries',
                builder: (context, state) => const SummariesPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
