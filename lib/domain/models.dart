import 'package:intl/intl.dart';

String money(num value) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: value % 1 == 0 ? 0 : 2,
).format(value);
String dateLabel(DateTime value) => DateFormat('d MMM yyyy').format(value);
String dateIso(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

class HomeSearch {
  const HomeSearch({
    this.query = '',
    this.maxRent = 75000,
    this.bedrooms,
    this.unitType,
    this.onlyAvailable = false,
    this.sort = 'recommended',
    this.offset = 0,
    this.limit = 31,
  });
  final String query, sort;
  final double maxRent;
  final int? bedrooms;
  final String? unitType;
  final bool onlyAvailable;
  final int offset, limit;
  HomeSearch page(int offset) => HomeSearch(
    query: query,
    maxRent: maxRent,
    bedrooms: bedrooms,
    unitType: unitType,
    onlyAvailable: onlyAvailable,
    sort: sort,
    offset: offset,
    limit: limit,
  );
}

DateTime dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

class StayRules {
  const StayRules({
    this.minimumNights = 7,
    this.depositMonths = 1,
    this.noticeDays = 15,
    this.cancellation =
        'Draft: contact Alta before arrival; any refund requires review.',
    this.inclusions = const ['Furnished home', 'Wi-Fi', 'Housekeeping'],
    this.isDraft = true,
  });
  final int minimumNights, noticeDays;
  final double depositMonths;
  final String cancellation;
  final List<String> inclusions;
  final bool isDraft;
  factory StayRules.fromJson(Map<String, dynamic> json) => StayRules(
    minimumNights: (json['minimum_nights'] as num).toInt(),
    depositMonths: (json['deposit_months'] as num).toDouble(),
    noticeDays: (json['notice_days'] as num).toInt(),
    cancellation: json['cancellation'] as String,
    inclusions: List<String>.from(json['inclusions'] as List),
    isDraft: json['is_draft'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'minimum_nights': minimumNights,
    'deposit_months': depositMonths,
    'notice_days': noticeDays,
    'cancellation': cancellation,
    'inclusions': inclusions,
    'is_draft': isDraft,
  };
}

class Home {
  const Home({
    required this.id,
    required this.name,
    required this.area,
    required this.description,
    required this.bedrooms,
    required this.squareFeet,
    required this.monthlyRent,
    required this.image,
    required this.unitType,
    required this.availableUnits,
    required this.metro,
    this.rules = const StayRules(),
    this.latitude,
    this.longitude,
    this.images = const [],
    this.accessibilityFeatures = const [],
    this.accessibilityVerified = false,
    this.revision = 1,
  });
  final String id, name, area, description, image, unitType, metro;
  final int bedrooms, squareFeet, availableUnits;
  final double monthlyRent;
  final double? latitude, longitude;
  final List<String> images, accessibilityFeatures;
  final bool accessibilityVerified;
  final int revision;
  List<String> get gallery => {image, ...images}.toList();
  Home withImages(List<String> photos) => Home(
    id: id,
    name: name,
    area: area,
    description: description,
    bedrooms: bedrooms,
    squareFeet: squareFeet,
    monthlyRent: monthlyRent,
    image: image,
    unitType: unitType,
    availableUnits: availableUnits,
    metro: metro,
    rules: rules,
    latitude: latitude,
    longitude: longitude,
    images: photos,
    accessibilityFeatures: accessibilityFeatures,
    accessibilityVerified: accessibilityVerified,
    revision: revision,
  );
  final StayRules rules;
  factory Home.fromJson(Map<String, dynamic> json) => Home(
    id: json['id'] as String,
    name: json['name'] as String,
    area: json['area'] as String,
    description: json['description'] as String,
    bedrooms: (json['bedrooms'] as num).toInt(),
    squareFeet: (json['square_feet'] as num).toInt(),
    monthlyRent: (json['monthly_rent'] as num).toDouble(),
    image: json['image'] as String,
    unitType: json['unit_type'] as String,
    availableUnits: (json['available_units'] as num).toInt(),
    metro: json['metro'] as String,
    rules: StayRules.fromJson(Map<String, dynamic>.from(json['rules'] as Map)),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    images: List<String>.from(json['images'] as List? ?? []),
    accessibilityFeatures: List<String>.from(
      json['accessibility_features'] as List? ?? [],
    ),
    accessibilityVerified: json['accessibility_verified'] as bool? ?? false,
    revision: (json['revision'] as num?)?.toInt() ?? 1,
  );
}

class StayQuote {
  const StayQuote({
    required this.nights,
    required this.rent,
    required this.deposit,
    required this.rules,
  });
  final int nights;
  final double rent, deposit;
  final StayRules rules;
  double get total => rent + deposit;
  // Draft billing convention: every night costs 1/30 of monthly rent.
  // The live backend is authoritative; round only the final rent to paise.
  factory StayQuote.draft(Home home, DateTime start, DateTime end) {
    final nights = dateOnly(end).difference(dateOnly(start)).inDays;
    if (dateOnly(start).isBefore(dateOnly(DateTime.now()))) {
      throw ArgumentError('Move-in cannot be in the past.');
    }
    if (nights < home.rules.minimumNights || nights > 730) {
      throw ArgumentError('Choose ${home.rules.minimumNights}–730 nights.');
    }
    return StayQuote(
      nights: nights,
      rent: (home.monthlyRent * nights / 30 * 100).round() / 100,
      deposit:
          (home.monthlyRent * home.rules.depositMonths * 100).round() / 100,
      rules: home.rules,
    );
  }
  factory StayQuote.fromJson(Map<String, dynamic> json) => StayQuote(
    nights: (json['nights'] as num).toInt(),
    rent: (json['rent'] as num).toDouble(),
    deposit: (json['deposit'] as num).toDouble(),
    rules: StayRules.fromJson(Map<String, dynamic>.from(json['rules'] as Map)),
  );
  Map<String, dynamic> toJson() => {
    'nights': nights,
    'rent': rent,
    'deposit': deposit,
    'rules': rules.toJson(),
  };
}

class Booking {
  const Booking({
    required this.id,
    required this.homeId,
    required this.homeName,
    required this.start,
    required this.end,
    required this.status,
    required this.quote,
  });
  final String id, homeId, homeName, status;
  final DateTime start, end;
  final StayQuote quote;
  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
    id: json['id'] as String,
    homeId: json['home_id'] as String,
    homeName: json['home_name'] as String,
    start: DateTime.parse(json['start_date'] as String),
    end: DateTime.parse(json['end_date'] as String),
    status: json['status'] as String,
    quote: StayQuote.fromJson(Map<String, dynamic>.from(json['quote'] as Map)),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'home_id': homeId,
    'home_name': homeName,
    'start_date': dateIso(start),
    'end_date': dateIso(end),
    'status': status,
    'quote': quote.toJson(),
  };
}
