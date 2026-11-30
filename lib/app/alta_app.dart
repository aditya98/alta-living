import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../ui/screens.dart';
import '../ui/city_screens.dart';
import '../ui/widgets.dart';
import '../ui/flow_screens.dart';
import '../ui/operations_screens.dart';
import '../ui/photo_gallery.dart';
import '../ui/tutorial.dart';
import '../ui/profile_screens.dart';
import 'controller.dart';
import 'navigation.dart';

class AltaApp extends StatefulWidget {
  const AltaApp({super.key, required this.controller});
  final LivingController controller;
  @override
  State<AltaApp> createState() => _AltaAppState();
}

class _AltaAppState extends State<AltaApp> {
  Widget reactive(Widget Function() create) => AnimatedBuilder(
    animation: widget.controller,
    builder: (_, _) => create(),
  );
  late final GoRouter router = GoRouter(
    refreshListenable: widget.controller,
    initialLocation: kIsWeb && Uri.base.fragment.startsWith('/')
        ? Uri.base.fragment
        : '/explore',
    routes: [
      altaRoute(path: '/', redirect: (_, _) => '/explore'),
      ShellRoute(
        builder: (context, state, child) => TutorialHost(
          child: AltaShell(
            controller: widget.controller,
            path: state.uri.path,
            child: child,
          ),
        ),
        routes: [
          altaRoute(
            path: '/profile',
            builder: (_, _) =>
                reactive(() => ProfileScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/login',
            redirect: (_, _) => widget.controller.repository.isAuthenticated
                ? '/profile'
                : null,
            builder: (_, _) =>
                reactive(() => LoginScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/search',
            builder: (_, _) =>
                reactive(() => AltaSearchScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/explore',
            builder: (_, _) =>
                reactive(() => ExploreScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/saved',
            builder: (_, _) => reactive(
              () =>
                  ExploreScreen(controller: widget.controller, savedOnly: true),
            ),
          ),
          altaRoute(
            path: '/stays',
            builder: (_, _) =>
                reactive(() => StaysScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/how-it-works',
            builder: (_, _) => const HowItWorksScreen(),
          ),
          altaRoute(
            path: '/city',
            builder: (_, state) => reactive(
              () => CityScreen(
                key: ValueKey(state.uri.toString()),
                controller: widget.controller,
                initialArea: state.uri.queryParameters['area'] ?? 'Bengaluru',
                initialTab: state.uri.queryParameters['view'] == 'map'
                    ? 'City map'
                    : 'Things to do',
              ),
            ),
          ),
          altaRoute(
            path: '/assistant',
            builder: (_, state) => reactive(
              () => AssistantScreen(
                key: ValueKey(state.uri.toString()),
                controller: widget.controller,
                initialThreadId: state.uri.queryParameters['thread'],
              ),
            ),
          ),
          altaRoute(
            path: '/homes/:id',
            builder: (_, state) => reactive(
              () => HomeScreen(
                key: ValueKey(state.pathParameters['id']),
                controller: widget.controller,
                id: state.pathParameters['id']!,
              ),
            ),
          ),
          altaRoute(
            path: '/homes/:id/request',
            builder: (_, state) => reactive(
              () => BookingScreen(
                key: ValueKey(state.pathParameters['id']),
                controller: widget.controller,
                id: state.pathParameters['id']!,
              ),
            ),
          ),
          altaRoute(
            path: '/homes/:id/photos',
            builder: (_, s) => reactive(
              () => PhotoGalleryScreen(
                key: ValueKey(s.pathParameters['id']),
                controller: widget.controller,
                id: s.pathParameters['id']!,
              ),
            ),
          ),
          altaRoute(
            path: '/list-your-home',
            builder: (_, _) => reactive(
              () => OwnerSubmissionScreen(controller: widget.controller),
            ),
          ),
          altaRoute(
            path: '/operations',
            builder: (_, _) => OperationsScreen(controller: widget.controller),
          ),
          altaRoute(
            path: '/preferences',
            builder: (_, _) => reactive(
              () => PreferencesScreen(controller: widget.controller),
            ),
          ),
          altaRoute(
            path: '/collections',
            builder: (_, _) => reactive(
              () => WorkspaceListScreen(
                controller: widget.controller,
                kind: 'collection',
              ),
            ),
          ),
          altaRoute(
            path: '/plans',
            builder: (_, _) => reactive(
              () => WorkspaceListScreen(
                controller: widget.controller,
                kind: 'plan',
              ),
            ),
          ),
          altaRoute(
            path: '/guides',
            builder: (_, _) => reactive(
              () => WorkspaceListScreen(
                controller: widget.controller,
                kind: 'guide',
              ),
            ),
          ),
          altaRoute(
            path: '/workspace/:id',
            builder: (_, s) => reactive(
              () => WorkspaceDetailScreen(
                key: ValueKey(s.pathParameters['id']),
                controller: widget.controller,
                id: s.pathParameters['id']!,
              ),
            ),
          ),
          altaRoute(
            path: '/share/:token',
            builder: (_, s) => SharedWorkspaceScreen(
              key: ValueKey(s.pathParameters['token']),
              controller: widget.controller,
              token: s.pathParameters['token']!,
            ),
          ),
          altaRoute(
            path: '/calendar',
            builder: (_, _) =>
                reactive(() => CalendarScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/saved/compare',
            builder: (_, _) =>
                reactive(() => CompareScreen(controller: widget.controller)),
          ),
          altaRoute(path: '/compare', redirect: (_, _) => '/saved/compare'),
          altaRoute(
            path: '/updates',
            builder: (_, _) =>
                reactive(() => UpdatesScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/settings',
            builder: (_, _) =>
                reactive(() => SettingsScreen(controller: widget.controller)),
          ),
          altaRoute(
            path: '/reset-password',
            builder: (_, _) => reactive(
              () =>
                  SettingsScreen(controller: widget.controller, recovery: true),
            ),
          ),
          altaRoute(
            path: '/chats',
            builder: (_, _) => reactive(
              () => ChatHistoryScreen(controller: widget.controller),
            ),
          ),
          altaRoute(
            path: '/documents',
            builder: (_, _) => reactive(
              () => DocumentTrackerScreen(controller: widget.controller),
            ),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: EmptyState(
        icon: Icons.search_off,
        title: 'This page has moved.',
        message: 'Let’s find you a home instead.',
        action: FilledButton(
          onPressed: () => context.go('/explore'),
          child: const Text('Explore homes'),
        ),
      ),
    ),
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Alta Living · Live on your terms',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Inter',
      useMaterial3: true,
      scaffoldBackgroundColor: AltaColors.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AltaColors.forest,
        primary: AltaColors.forest,
        secondary: AltaColors.yellow,
        surface: AltaColors.canvas,
      ),
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: 'Inter',
        bodyColor: AltaColors.ink,
        displayColor: AltaColors.ink,
      ),
      dividerColor: AltaColors.line,
      appBarTheme: const AppBarTheme(
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AltaColors.pale,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: AltaColors.forest,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: AltaColors.pale,
        side: const BorderSide(color: AltaColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AltaColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AltaColors.line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 19),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    ),
    routerConfig: router,
  );
}
