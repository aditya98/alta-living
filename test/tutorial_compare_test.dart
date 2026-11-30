import 'package:alta_living/app/alta_app.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';
import 'package:alta_living/domain/models.dart';
import 'package:alta_living/ui/tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<LivingController> setup(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues(prefs);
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

  testWidgets(
    'first visit offers a nonblocking tour; dismissal persists and help replays',
    (tester) async {
      await setup(tester);
      expect(find.text('Take a tour'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Take a tour'), findsNothing);
      expect(
        (await SharedPreferences.getInstance()).getString(
          tutorialPreferenceKey,
        ),
        'dismissed',
      );
      await tester.tap(find.byTooltip('App tutorial & help'));
      await tester.pumpAndSettle();
      expect(find.text('Find your way around Alta'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Search without the clutter'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Find your way around Alta'), findsOneWidget);
      await tester.tap(find.text('Skip tour'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('completed tour does not prompt again and can be replayed', (
    tester,
  ) async {
    await setup(tester, prefs: {tutorialPreferenceKey: 'completed'});
    expect(find.text('Take a tour'), findsNothing);
    await tester.tap(find.byTooltip('App tutorial & help'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Know what happens next'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString(tutorialPreferenceKey),
      'completed',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'property tutorial uses real listing data and retains draft warnings',
    (tester) async {
      await setup(tester);
      GoRouter.of(tester.element(find.byType(TutorialWelcome)))
          .go('/homes/harbour');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Help with this home'));
      await tester.pumpAndSettle();
      expect(find.text('Get to know Harbour'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Draft terms · cannot confirm a stay'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Ask, save, then request'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      // Property education is not completion of the app tour.
      expect(
        (await SharedPreferences.getInstance()).getString(
          tutorialPreferenceKey,
        ),
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tutorial fits small screens with large text', (tester) async {
    await setup(tester, size: const Size(360, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('App tutorial & help'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'comparison is a Saved Homes subfeature with only saved choices and a three-home cap',
    (tester) async {
      final c = await setup(
        tester,
        prefs: {
          'demo_email': 'reader@example.com',
          'demo_saved': ['harbour', 'lantern', 'cedar', 'wren'],
          tutorialPreferenceKey: 'dismissed',
        },
        size: const Size(1440, 1000),
      );
      expect(find.byTooltip('Compare homes'), findsNothing);
      await tester.tap(find.text('Saved homes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compare saved homes'));
      await tester.pumpAndSettle();
      expect(find.text('Back to Saved Homes'), findsOneWidget);
      expect(find.widgetWithText(CheckboxListTile, 'Linden'), findsNothing);
      for (final name in ['Cedar', 'Harbour', 'Lantern']) {
        await tester.tap(find.widgetWithText(CheckboxListTile, name));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(TextField), 'Wren');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Wren'),
            )
            .onChanged,
        isNull,
      );
      // A removed favourite cannot remain selected from the catalogue cache.
      await c.toggleSaved(c.savedHomes.firstWhere((h) => h.id == 'harbour'));
      await tester.pumpAndSettle();
      expect(find.text('Harbour'), findsNothing);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Wren'),
            )
            .onChanged,
        isNotNull,
      );
      expect(find.text('3 saved homes · 2 of 3 selected'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'legacy comparison route uses Saved Homes and empty state has no catalogue choices',
    (tester) async {
      await setup(tester, prefs: {tutorialPreferenceKey: 'dismissed'});
      final router = GoRouter.of(tester.element(find.byType(TutorialWelcome)));
      router.go('/compare');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/saved/compare');
      expect(find.text('Save a few homes first.'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(find.text('Harbour'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '200 cached catalogue units do not pollute saved-only comparison',
    (tester) async {
      final c = await setup(
        tester,
        prefs: {
          'demo_email': 'reader@example.com',
          'demo_saved': ['harbour', 'lantern'],
          tutorialPreferenceKey: 'dismissed',
        },
      );
      final inventory = List.generate(
        200,
        (i) => Home(
          id: 'unit-$i',
          name: 'Inventory unit $i',
          area: 'Bengaluru',
          description: 'Test unit',
          bedrooms: 1,
          squareFeet: 600,
          monthlyRent: 50000,
          image: 'assets/images/lantern.jpg',
          unitType: 'Entire home',
          availableUnits: 1,
          metro: 'Test',
        ),
      );
      c.homes = inventory.take(30).toList();
      c.cacheHomes(inventory);
      GoRouter.of(tester.element(find.byType(TutorialWelcome)))
          .go('/saved/compare');
      await tester.pumpAndSettle();
      expect(c.homeCache.length, 200);
      expect(find.text('2 saved homes · 0 of 3 selected'), findsOneWidget);
      expect(find.widgetWithText(CheckboxListTile, 'Harbour'), findsOneWidget);
      expect(find.widgetWithText(CheckboxListTile, 'Lantern'), findsOneWidget);
      expect(find.textContaining('Inventory unit'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Saved Homes does not silently hide favourites above the default catalogue budget',
    (tester) async {
      final c = await setup(
        tester,
        prefs: {
          'demo_email': 'reader@example.com',
          tutorialPreferenceKey: 'dismissed',
        },
      );
      const expensive = Home(
        id: 'high-rent',
        name: 'Saved premium home',
        area: 'Bengaluru',
        description: 'Test home',
        bedrooms: 2,
        squareFeet: 1200,
        monthlyRent: 120000,
        image: 'assets/images/lantern.jpg',
        unitType: 'Entire home',
        availableUnits: 1,
        metro: 'Test',
      );
      c.saved.add(expensive.id);
      c.savedHomes.add(expensive);
      GoRouter.of(tester.element(find.byType(TutorialWelcome))).go('/saved');
      await tester.pumpAndSettle();
      expect(find.text('1 saved homes'), findsOneWidget);
      expect(find.text('Saved premium home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
