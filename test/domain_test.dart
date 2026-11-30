import 'package:flutter_test/flutter_test.dart';
import 'package:alta_living/data/demo_catalog.dart';
import 'package:alta_living/domain/models.dart';

void main() {
  final start = dateOnly(DateTime.now()).add(const Duration(days: 1));
  test('30 nights equal monthly rent, with a separate deposit', () {
    final quote = StayQuote.draft(
      demoHomes.first,
      start,
      start.add(const Duration(days: 30)),
    );
    expect(quote.rent, 35000);
    expect(quote.deposit, 35000);
    expect(quote.total, 70000);
    expect(quote.rules.isDraft, true);
  });
  test('prorates to paise, excludes checkout and roundtrips quote', () {
    final quote = StayQuote.draft(
      demoHomes.first,
      start,
      start.add(const Duration(days: 7)),
    );
    expect(quote.rent, 8166.67);
    expect(quote.nights, 7);
    expect(StayQuote.fromJson(quote.toJson()).toJson(), quote.toJson());
  });
  test('rejects invalid minimum, reversed, past and excessive stays', () {
    for (final nights in [-1, 0, 6, 731]) {
      expect(
        () => StayQuote.draft(
          demoHomes.first,
          start,
          start.add(Duration(days: nights)),
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => StayQuote.draft(
        demoHomes.first,
        start.subtract(const Duration(days: 3)),
        start.add(const Duration(days: 30)),
      ),
      throwsArgumentError,
    );
  });
  test('date arithmetic is independent of time and daylight saving', () {
    expect(
      dateOnly(DateTime(2027, 3, 29, 23))
          .difference(dateOnly(DateTime(2027, 3, 28, 1)))
          .inDays,
      1,
    );
    expect(dateIso(DateTime(2027, 1, 2)), '2027-01-02');
    expect(money(35000), contains('35,000'));
  });
}
