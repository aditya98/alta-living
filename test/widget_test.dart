import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alta_living/app/alta_app.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';

void main() {
  Future<LivingController> setup(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    final controller = LivingController(
      DemoRepository(await SharedPreferences.getInstance()),
    );
    await controller.reload();
    await tester.pumpWidget(AltaApp(controller: controller));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      controller.dispose();
    });
    return controller;
  }

  testWidgets('desktop discovery, search, and no layout errors', (
    tester,
  ) async {
    await setup(tester, const Size(1440, 1000));
    expect(find.text('Where will you feel at home?'), findsOneWidget);
    expect(find.text('Explore homes'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'JP Nagar');
    await tester.pumpAndSettle();
    expect(find.text('1 matching homes'), findsOneWidget);
    expect(find.text('Harbour'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('mobile bottom navigation and saved empty state', (tester) async {
    await setup(tester, const Size(390, 844));
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('Keep the ones you love.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'search is a separate area with homes grouped and query handoff',
    (tester) async {
      await setup(tester, const Size(1440, 1000));
      await tester.tap(find.text('Search Alta'));
      await tester.pumpAndSettle();
      expect(find.text('Find your next chapter.'), findsOneWidget);
      expect(find.text('All homes'), findsOneWidget);
      expect(
        find.text('Harbour', findRichText: false, skipOffstage: true),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), 'Harbour');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Harbour'), findsNothing);
      await tester.tap(find.text('All homes'));
      await tester.pumpAndSettle();
      expect(find.text('1 matching homes'), findsOneWidget);
      expect(find.text('Harbour'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Ask Alta composer stays reachable on small screens with keyboard',
    (tester) async {
      await setup(tester, const Size(360, 800));
      await tester.tap(find.text('Ask Alta'));
      await tester.pumpAndSettle();
      final before = tester.getRect(find.byType(TextField));
      expect(before.bottom, lessThan(800));
      await tester.ensureVisible(find.text('Find my neighbourhood'));
      await tester.tap(find.text('Find my neighbourhood'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Help me settle into JP Nagar',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      final keyboard = tester.getRect(find.byType(TextField));
      expect(keyboard.bottom, lessThanOrEqualTo(520));
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
    },
  );
  testWidgets('tablet uses compact navigation rail and photo-led discovery', (
    tester,
  ) async {
    await setup(tester, const Size(888, 900));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Where will you feel at home?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('mobile login, booking request, and dashboard flow', (
    tester,
  ) async {
    final c = await setup(tester, const Size(390, 844));
    await tester.enterText(find.byType(TextField).first, 'Harbour');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Harbour').last);
    await tester.tap(find.text('Harbour').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Plan your stay'));
    await tester.tap(find.text('Plan your stay'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save demo booking request'));
    await tester.tap(find.text('Save demo booking request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue in demo mode'));
    await tester.pumpAndSettle();
    expect(c.bookings, hasLength(1));
    expect(c.bookings.single.status, 'pending');
    expect(find.text('Your next chapters.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('small screen with large text has no overflow', (tester) async {
    await setup(tester, const Size(360, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'around-you discovery shows attributed events without live credentials',
    (tester) async {
      await setup(tester, const Size(390, 844));
      await tester.tap(find.text('Around you'));
      await tester.pumpAndSettle();
      expect(
        find.text('Find your people.\nFind your Bengaluru.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Upcoming events'));
      await tester.tap(find.text('Upcoming events'));
      await tester.pumpAndSettle();
      expect(find.text('Coming up in the city'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unconfigured assistant is explicit and makes no simulated AI claims',
    (tester) async {
      await setup(tester, const Size(390, 844));
      await tester.tap(find.text('Ask Alta'));
      await tester.pumpAndSettle();
      expect(find.text('AI NOT CONNECTED'), findsOneWidget);
      expect(find.text('No pretend assistant replies.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
