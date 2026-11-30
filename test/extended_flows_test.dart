import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alta_living/app/alta_app.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';

void main() {
  Future<LivingController> setup(
    WidgetTester tester, {
    bool signedIn = true,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    final repository = DemoRepository(await SharedPreferences.getInstance());
    if (signedIn) {
      await repository.authenticate('', '');
    }
    final c = LivingController(repository);
    await c.reload();
    await tester.pumpWidget(AltaApp(controller: c));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      c.dispose();
    });
    return c;
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Your workspace'));
    await tester.pumpAndSettle();
    final target = find.widgetWithText(ListTile, item);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('move-in plan creation and checklist editing persist', (
    tester,
  ) async {
    final c = await setup(tester);
    await menu(tester, 'Move-in plans');
    await tester.tap(find.text('Create move-in plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'My move-in');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(c.ofKind('plan'), hasLength(1));
    expect(c.ofKind('plan').single.itemCount, 6);
    await tester.ensureVisible(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(c.ofKind('plan').single.items.first['done'], true);
    expect(tester.takeException(), isNull);
  });
  testWidgets('guide create, block edit and preview do not fake publishing', (
    tester,
  ) async {
    final c = await setup(tester);
    await menu(tester, 'Bengaluru guides');
    await tester.tap(find.text('Create a guide'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'My local guide');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add guide block'));
    await tester.tap(find.text('Add guide block'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'A gentle first weekend',
    );
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();
    expect(c.ofKind('guide').single.itemCount, 1);
    await tester.ensureVisible(find.text('Preview'));
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.text('A gentle first weekend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'shared ${platform.name} presentation has preferences and no staff self-grant',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          await setup(tester);
          await menu(tester, 'Living preferences');
          expect(find.text('Let’s find your kind of living.'), findsOneWidget);
          await menu(tester, 'Alta staff operations');
          expect(find.text('Alta staff access only.'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  }
  testWidgets('save a question without inventing an AI answer', (tester) async {
    final c = await setup(tester);
    await tester.tap(find.text('Ask Alta'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Where should I live?');
    await tester.ensureVisible(
      find.text('Save question for later (no AI call)'),
    );
    await tester.tap(find.text('Save question for later (no AI call)'));
    await tester.pumpAndSettle();
    expect(c.ofKind('thread'), hasLength(1));
    expect(c.ofKind('thread').single.data['draft'], true);
    expect(c.ofKind('thread').single.messageCount, 1);
    expect(tester.takeException(), isNull);
  });
}
