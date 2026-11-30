import 'package:flutter_test/flutter_test.dart';
import 'package:alta_living/data/demo_catalog.dart';
import 'package:alta_living/data/city_repository.dart';
import 'package:alta_living/domain/models.dart';
import 'package:alta_living/domain/neighbourhood.dart';
import 'package:alta_living/ui/homes_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'each known home gets its area centre, not a guessed property address',
    () {
      for (final home in demoHomes) {
        expect(homePoint(home), areaCentres[home.area]);
        expect(hasExactPoint(home), false);
      }
    },
  );
  test('co-located homes remain accessible together in a shared pin', () {
    final groups = groupHomeMarkers(demoHomes);
    expect(groups.length, 6);
    expect(
      groups.values.firstWhere((homes) => homes.length > 1).map((h) => h.name),
      ['Lantern', 'Linden', 'Meridian'],
    );
    expect(groups.values.expand((g) => g).length, demoHomes.length);
  });
  test('supplied exact coordinates take priority over neighbourhood', () {
    final home = Home(
      id: 'exact',
      name: 'Exact',
      area: 'JP Nagar',
      description: 'Test',
      bedrooms: 1,
      squareFeet: 600,
      monthlyRent: 35000,
      image: 'assets/images/harbour.jpg',
      unitType: 'Entire home',
      availableUnits: 1,
      metro: 'Test',
      latitude: 12.91,
      longitude: 77.58,
    );
    expect(homePoint(home)!.latitude, 12.91);
    expect(hasExactPoint(home), true);
  });
  test('event times display IST and expired events are distinguishable', () {
    final event = LocalEvent(
      id: 'test',
      title: 'Test',
      source: 'BIC',
      url: 'https://example.org',
      area: 'Domlur',
      category: 'Culture',
      startsAt: DateTime.parse('2026-12-02T13:00:00Z'),
      endsAt: DateTime.parse('2026-12-02T14:30:00Z'),
      checkedAt: DateTime.now().toUtc(),
    );
    expect(event.when, '2 Dec 2026 · 18:30 IST');
    final old = LocalEvent(
      id: 'old',
      title: 'Old',
      source: 'BIC',
      url: 'https://example.org',
      area: 'Domlur',
      category: 'Culture',
      startsAt: DateTime.now().subtract(const Duration(days: 2)),
      endsAt: DateTime.now().subtract(const Duration(days: 1)),
      checkedAt: DateTime.now().subtract(const Duration(days: 3)),
    );
    expect(old.isUpcoming, false);
    expect(old.isStale, true);
  });
  test('bundled events are attributed and dates are parsed without fetching providers', () async {
    final events = await CityRepository().events();
    expect(
      events.every(
        (event) =>
            event.isUpcoming &&
            event.source == 'BIC' &&
            event.url.startsWith('https://bangaloreinternationalcentre.org/'),
      ),
      true,
    );
  });
}
