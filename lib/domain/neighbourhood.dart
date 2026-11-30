import 'package:latlong2/latlong.dart';

import 'models.dart';

// Approximate, editable neighbourhood reference points, NOT property locations
// or surveyed administrative centroids. No per-user geocoding requests needed.
const areaCentres = <String, LatLng>{
  'JP Nagar': LatLng(12.9063, 77.5857),
  'Hulimavu': LatLng(12.8800, 77.6028),
  'Vasanthapura': LatLng(12.8974, 77.5527),
  'Bellandur': LatLng(12.9304, 77.6784),
  'Yelachenahalli': LatLng(12.8979, 77.5708),
  'Bilekahalli': LatLng(12.9009, 77.6098),
};
LatLng? homePoint(Home home) => home.latitude != null && home.longitude != null
    ? LatLng(home.latitude!, home.longitude!)
    : areaCentres[home.area];
bool hasExactPoint(Home home) =>
    home.latitude != null && home.longitude != null;

class LocalEvent {
  const LocalEvent({
    required this.id,
    required this.title,
    required this.source,
    required this.url,
    required this.area,
    required this.startsAt,
    required this.endsAt,
    required this.checkedAt,
    required this.category,
    this.statusNote = 'Confirm details and tickets with the organizer.',
  });
  final String id, title, source, url, area, category, statusNote;
  final DateTime startsAt, endsAt, checkedAt;
  bool get isUpcoming => endsAt.isAfter(DateTime.now().toUtc());
  bool get isStale =>
      DateTime.now().toUtc().difference(checkedAt).inHours >= 24;
  // Display in Bengaluru's timezone, independently of device timezone.
  String get when =>
      '${dateLabel(startsAt.toUtc().add(const Duration(hours: 5, minutes: 30)))} · '
      '${startsAt.toUtc().add(const Duration(hours: 5, minutes: 30)).hour.toString().padLeft(2, '0')}:'
      '${startsAt.toUtc().add(const Duration(hours: 5, minutes: 30)).minute.toString().padLeft(2, '0')} IST';
  factory LocalEvent.fromJson(Map<String, dynamic> json) => LocalEvent(
    id: json['id'] as String,
    title: json['title'] as String,
    source: json['source'] as String,
    url: json['url'] as String,
    area: json['area'] as String,
    category: json['category'] as String,
    statusNote:
        json['status_note'] as String? ??
        'Confirm details and tickets with the organizer.',
    startsAt: DateTime.parse(json['starts_at'] as String),
    endsAt: DateTime.parse(json['ends_at'] as String),
    checkedAt: DateTime.parse(json['checked_at'] as String),
  );
}

class CityPlace {
  const CityPlace(
    this.name,
    this.area,
    this.category,
    this.description,
    this.point,
    this.source,
  );
  final String name, area, category, description, source;
  final LatLng point;
}

const cityPlaces = [
  CityPlace(
    'Lalbagh Botanical Garden',
    'Mavalli',
    'Outdoors',
    'Green paths, a lake, and the historic glasshouse. Verify opening hours and entry rules.',
    LatLng(12.9507, 77.5848),
    'https://karnatakatourism.org/tour-item/lalbagh-botanical-garden/',
  ),
  CityPlace(
    'Cubbon Park',
    'Central Bengaluru',
    'Outdoors',
    'An easy introduction to Bengaluru’s green heart, with shaded paths and heritage buildings.',
    LatLng(12.9763, 77.5929),
    'https://karnatakatourism.org/en/attractions/cubbon-park/',
  ),
  CityPlace(
    'Bangalore International Centre',
    'Domlur',
    'Culture',
    'Public talks, film screenings, books, music and a library. Check the event calendar before heading out.',
    LatLng(12.9636, 77.6365),
    'https://bangaloreinternationalcentre.org/events/',
  ),
  CityPlace(
    'Visvesvaraya Museum',
    'Central Bengaluru',
    'Culture',
    'A hands-on science and technology museum near Cubbon Park. Tickets and hours are set by the museum.',
    LatLng(12.9753, 77.5963),
    'https://vismuseum.gov.in/',
  ),
  CityPlace(
    'Ranga Shankara',
    'JP Nagar',
    'Culture',
    'A neighbourhood theatre for discovering local and touring performances. Check show language and tickets.',
    LatLng(12.9112, 77.5869),
    'https://www.rangashankara.org/',
  ),
  CityPlace(
    'Dosa trails in Bengaluru',
    'Across the city',
    'Food',
    'Get to know the city through its breakfast culture. Start with BIC’s local dosa guide.',
    LatLng(12.9458, 77.5670),
    'https://bangaloreinternationalcentre.org/blore/dosas-of-bengaluru-b%c2%b7lore-by-bic/',
  ),
];
const eventProviders = [
  ('Luma', 'Tech, creators & community', 'https://luma.com/bengaluru'),
  (
    'Meetup',
    'Meet people with shared interests',
    'https://www.meetup.com/find/?location=in--Bangalore&source=EVENTS',
  ),
  (
    'BIC',
    'Talks, arts, culture & books',
    'https://bangaloreinternationalcentre.org/events/',
  ),
  (
    'BookMyShow',
    'Comedy, music & ticketed experiences',
    'https://in.bookmyshow.com/explore/events-bengaluru',
  ),
];
