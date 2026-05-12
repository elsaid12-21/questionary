import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/glow_background.dart';
import '../features/chatbot/presentation/chat_sheet.dart';
import 'bottom_nav_bar.dart';
import 'floating_ai_button.dart';

/// The main authenticated scaffold — used for Home, Quiz, Flashcards,
/// Files, Summaries. Hosts the bottom nav, ambient glow background,
/// and floating AI assistant button.
class MainShell extends ConsumerWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onTap(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlowBackground(
      indigoIntensity: 0.18,
      purpleIntensity: 0.10,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: navigationShell,
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 80),
          child: FloatingAiButton(
            onTap: () => _openChat(context),
          ),
        ),
        bottomNavigationBar: BottomNavBar(
          currentIndex: navigationShell.currentIndex,
          onTap: (i) => _onTap(context, i),
        ),
      ),
    );
  }

  void _openChat(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ChatSheet(),
    );
  }
}

// `StatefulNavigationShell` (passed in from go_router) handles which feature
// page is rendered. The previous `_AiQuickSheet` static suggestions widget
// has been replaced by the real `/chat` powered ChatSheet above.
