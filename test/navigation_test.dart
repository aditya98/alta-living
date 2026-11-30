import 'package:alta_living/app/alta_app.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';
import 'package:alta_living/ui/tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<LivingController> setup(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({
      tutorialPreferenceKey: 'dismissed',
    });
    final c = LivingController(
      DemoRepository(await SharedPreferences.getInstance()),
    );
    await c.reload();
    await tester.pumpWidget(AltaApp(controller: c));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    return c;
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(TutorialWelcome)));
  Page<dynamic> current(WidgetTester tester) =>
      tester.widget<Navigator>(find.byType(Navigator).last).pages.last;

  testWidgets(
    'section navigation is immediate and rapid changes settle without stale routes',
    (tester) async {
      final c = await setup(tester);
      for (final path in [
        '/search',
        '/saved',
        '/city',
        '/assistant',
        '/profile',
        '/explore',
      ]) {
        router(tester).go(path);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(current(tester), isA<NoTransitionPage<void>>());
      }
      await c.reload();
      await tester.pumpAndSettle();
      expect(find.text('Where will you feel at home?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'detail push/back preserves filtered discovery and uses stable page keys',
    (tester) async {
      await setup(tester);
      await tester.enterText(find.byType(TextField).first, 'JP Nagar');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Harbour'));
      await tester.tap(find.text('Harbour'));
      await tester.pumpAndSettle();
      expect(router(tester).canPop(), isTrue);
      expect(current(tester), isA<CustomTransitionPage<void>>());
      await tester.tap(find.text('All homes').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'JP Nagar',
      );
      expect(find.text('1 matching homes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('reduced motion disables detail-page transitions', (
    tester,
  ) async {
    await setup(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    router(tester).go('/homes/harbour');
    await tester.pumpAndSettle();
    expect(current(tester), isA<NoTransitionPage<void>>());
    expect(tester.takeException(), isNull);
  });
}
