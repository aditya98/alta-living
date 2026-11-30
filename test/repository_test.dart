import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alta_living/data/demo_catalog.dart';
import 'package:alta_living/data/repository.dart';
import 'package:alta_living/domain/models.dart';

void main() {
  late DemoRepository repository;
  final home = demoHomes.first;
  final start = dateOnly(DateTime.now()).add(const Duration(days: 1));
  final end = start.add(const Duration(days: 30));
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repository = DemoRepository(await SharedPreferences.getInstance());
  });
  test('saves and removes a persistent shortlist', () async {
    await repository.save(home.id, true);
    expect(await repository.saved(), {home.id});
    await repository.save(home.id, false);
    expect(await repository.saved(), isEmpty);
  });
  test('requires auth and creates idempotent pending requests', () async {
    final quote = await repository.quote(home, start, end);
    expect(
      () => repository.request(home, start, end, 'same-request-key-123', quote),
      throwsStateError,
    );
    await repository.authenticate('', '');
    final a = await repository.request(
      home,
      start,
      end,
      'same-request-key-123',
      quote,
    );
    final b = await repository.request(
      home,
      start,
      end,
      'same-request-key-123',
      quote,
    );
    expect(a.id, b.id);
    expect(a.status, 'pending');
    expect((await repository.bookings()).length, 1);
    await repository.cancel(a.id);
    expect((await repository.bookings()).single.status, 'cancelled');
  });
  test('rejects unavailable homes and changed quotes', () async {
    await repository.authenticate('', '');
    expect(
      () => repository.quote(demoHomes.last, start, end),
      throwsStateError,
    );
    final wrong = StayQuote(nights: 30, rent: 1, deposit: 1, rules: home.rules);
    expect(
      () => repository.request(home, start, end, 'wrong-quote-key-123', wrong),
      throwsStateError,
    );
  });
  test('does not allow request keys to identify different stays', () async {
    await repository.authenticate('', '');
    final quote = await repository.quote(home, start, end);
    await repository.request(home, start, end, 'existing-request-123', quote);
    expect(
      () => repository.request(
        home,
        start,
        end.add(const Duration(days: 1)),
        'existing-request-123',
        quote,
      ),
      throwsStateError,
    );
  });
}
