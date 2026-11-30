import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/widgets.dart';

const _sectionRoutes = {
  '/',
  '/explore',
  '/saved',
  '/stays',
  '/city',
  '/assistant',
  '/search',
  '/profile',
  '/login',
  '/collections',
  '/plans',
  '/guides',
  '/chats',
  '/settings',
  '/updates',
  '/documents',
  '/calendar',
  '/operations',
};

/// Section changes are immediate; detail pages get a short, opaque content fade.
/// The shell is not animated, and the outgoing route cannot show through text.
GoRoute altaRoute({
  required String path,
  GoRouterWidgetBuilder? builder,
  GoRouterRedirect? redirect,
}) => GoRoute(
  path: path,
  redirect: redirect,
  pageBuilder: builder == null
      ? null
      : (context, state) {
          final child = builder(context, state);
          final key = ValueKey('${state.pageKey.value}:${state.uri}');
          if (_sectionRoutes.contains(path) ||
              MediaQuery.disableAnimationsOf(context)) {
            return NoTransitionPage<void>(key: key, child: child);
          }
          return CustomTransitionPage<void>(
            key: key,
            transitionDuration: const Duration(milliseconds: 160),
            reverseTransitionDuration: const Duration(milliseconds: 120),
            child: child,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) => ColoredBox(
                  color: AltaColors.canvas,
                  child: FadeTransition(
                    opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
                    child: child,
                  ),
                ),
          );
        },
);
