import 'dart:async';

import 'package:alta_living/app/alta_app.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';
import 'package:alta_living/domain/account.dart';
import 'package:alta_living/domain/workspace.dart';
import 'package:alta_living/ui/tutorial.dart';
import 'package:alta_living/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Deterministic launcher/session fixtures only. No provider URLs are opened.
class _SocialFixture extends DemoRepository {
  _SocialFixture(super.prefs);
  final events = StreamController<void>.broadcast();
  bool launches = true;
  int calls = 0;
  @override
  Stream<void> get authChanges => events.stream;
  @override
  bool socialProviderEnabled(AltaAuthProvider provider) =>
      provider == AltaAuthProvider.google;
  @override
  Future<bool> signInWithProvider(AltaAuthProvider provider) async {
    calls++;
    return launches;
  }

  Future<void> complete() async {
    await prefs.setString('demo_email', 'social-fixture@example.com');
    events.add(null);
  }
}

void main() {
  test('provider gates are explicit and off by default', () {
    const off = SocialAuthSettings();
    expect(AltaAuthProvider.values.every((p) => !off.enabled(p)), isTrue);
    const settings = SocialAuthSettings(google: true, apple: true);
    expect(settings.enabled(AltaAuthProvider.google), isTrue);
    expect(settings.enabled(AltaAuthProvider.apple), isTrue);
    expect(settings.enabled(AltaAuthProvider.facebook), isFalse);
  });

  test('OAuth redirects support web and native without arbitrary schemes or query tokens', () {
    const settings = SocialAuthSettings();
    expect(
      settings.redirectUrl(web: false, origin: ''),
      'in.altaliving.alta://login-callback',
    );
    expect(
      settings.redirectUrl(web: true, origin: 'https://app.altaliving.in'),
      'https://app.altaliving.in/',
    );
    expect(
      settings.redirectUrl(web: true, origin: 'http://127.0.0.1:8085'),
      'http://127.0.0.1:8085/',
    );
    for (final redirect in [
      'javascript:alert(1)',
      'http://app.altaliving.in/',
      'https://user:pass@app.altaliving.in/',
      'https://app.altaliving.in/?token=secret',
      'https://app.altaliving.in/#/profile',
    ]) {
      expect(
        () =>
            SocialAuthSettings(redirect: redirect)
                .redirectUrl(web: true, origin: ''),
        throwsStateError,
      );
    }
    expect(
      () =>
          const SocialAuthSettings(redirect: 'otherapp://login-callback')
              .redirectUrl(web: false, origin: ''),
      throwsStateError,
    );
  });

  test(
    'profile field validation bounds private text and rejects remote avatars',
    () {
      expect(
        () => validateProfileDetails({
          'bio': 'x' * 500,
          'occupation': 'Designer',
          'hometown': 'Mysuru',
          'languages': ['English', 'Kannada'],
          'avatar_style': 'forest',
        }),
        returnsNormally,
      );
      for (final data in [
        {'bio': 'x' * 501},
        {'occupation': true},
        {'hometown': 'x' * 101},
        {
          'languages': ['unsupported'],
        },
        {'languages': List.filled(7, 'English')},
        {'avatar_style': 'https://tracker.example/image'},
      ]) {
        expect(() => validateProfileDetails(data), throwsArgumentError);
      }
      expect(profileInitials('  Alex   Rao '), 'AR');
      expect(profileInitials(''), 'A');
    },
  );

  test(
    'demo cannot launch social authentication or forge an account',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = DemoRepository(await SharedPreferences.getInstance());
      expect(repo.isAuthenticated, isFalse);
      for (final provider in AltaAuthProvider.values) {
        expect(repo.socialProviderEnabled(provider), isFalse);
        await expectLater(repo.signInWithProvider(provider), throwsStateError);
      }
      expect(repo.isAuthenticated, isFalse);
    },
  );

  Future<LivingController> setup(
    WidgetTester tester, {
    bool signedIn = false,
    bool socialFixture = false,
    Size size = const Size(1440, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({
      tutorialPreferenceKey: 'dismissed',
      if (signedIn) 'demo_email': 'reader@example.com',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = socialFixture ? _SocialFixture(prefs) : DemoRepository(prefs);
    final c = LivingController(repo);
    await c.reload();
    await tester.pumpWidget(AltaApp(controller: c));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
      if (repo is _SocialFixture) await repo.events.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    return c;
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(TutorialWelcome)));

  testWidgets(
    'login exposes all three inactive providers in demo, without fake login',
    (tester) async {
      final c = await setup(tester);
      router(tester).go('/login');
      await tester.pumpAndSettle();
      for (final provider in AltaAuthProvider.values) {
        final button = find.widgetWithText(
          OutlinedButton,
          'Continue with ${provider.label}',
        );
        expect(button, findsOneWidget);
        expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
      }
      expect(c.repository.isAuthenticated, isFalse);
      await tester.tap(find.text('Continue in demo mode'));
      await tester.pumpAndSettle();
      expect(
        router(tester).routeInformationProvider.value.uri.path,
        '/profile',
      );
      expect(find.text('Your profile'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'profile edit persists details without overwriting living preferences',
    (tester) async {
      final c = await setup(tester, signedIn: true);
      await c.saveRecord(
        FlowRecord.create(
          'profile',
          'Alex',
          data: {
            'area': 'JP Nagar',
            'budget': 60000,
            'tone': 'Neutral',
            'interests': ['Art'],
          },
        ),
      );
      router(tester).go('/profile');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Preferred name'),
        'Alex Rao',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'About you (optional)'),
        'A designer discovering Bengaluru.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What you do (optional)'),
        'Designer',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Home city (optional)'),
        'Mysuru',
      );
      await tester.ensureVisible(find.widgetWithText(FilterChip, 'Kannada'));
      await tester.tap(find.widgetWithText(FilterChip, 'Kannada'));
      await tester.ensureVisible(find.text('Save profile'));
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();
      expect(c.profile!.name, 'Alex Rao');
      expect(c.profile!.data['bio'], 'A designer discovering Bengaluru.');
      expect(c.profile!.data['area'], 'JP Nagar');
      expect(c.profile!.data['budget'], 60000);
      expect(c.profile!.ids('languages'), ['Kannada']);
      await c.reload();
      await tester.pumpAndSettle();
      expect(find.text('A designer discovering Bengaluru.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile and editor fit phones with large text', (tester) async {
    await setup(tester, signedIn: true, size: const Size(360, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    router(tester).go('/profile');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit profile'));
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('OAuth launch is not sign-in; session return completes login', (
    tester,
  ) async {
    final c = await setup(tester, socialFixture: true);
    router(tester).go('/login');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(c.repository.isAuthenticated, isFalse);
    expect(find.textContaining('You are not signed in until'), findsOneWidget);
    final repo = c.repository as _SocialFixture;
    expect(repo.calls, 1);
    await repo.complete();
    await tester.pumpAndSettle();
    expect(router(tester).routeInformationProvider.value.uri.path, '/profile');
    expect(c.repository.isAuthenticated, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cancelled OAuth launch leaves browsing and email login available',
    (tester) async {
      final c = await setup(tester, socialFixture: true);
      (c.repository as _SocialFixture).launches = false;
      router(tester).go('/login');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(
        find.text('Sign-in was not opened. Please try again.'),
        findsOneWidget,
      );
      expect(c.repository.isAuthenticated, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'contextual OAuth dialog returns to the requesting property after a session, not after launch',
    (tester) async {
      final c = await setup(tester, socialFixture: true);
      router(tester).go('/homes/harbour');
      await tester.pumpAndSettle();
      final result = ensureSignedIn(
        tester.element(find.byType(TutorialWelcome)),
        c,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountDialog), findsOneWidget);
      await (c.repository as _SocialFixture).complete();
      await tester.pumpAndSettle();
      expect(await result, isTrue);
      expect(find.byType(AccountDialog), findsNothing);
      expect(
        router(tester).routeInformationProvider.value.uri.path,
        '/homes/harbour',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
