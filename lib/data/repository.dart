import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models.dart';
import '../domain/account.dart';
import 'demo_catalog.dart';

abstract class LivingRepository {
  bool get isDemo;
  String? get email;
  String? get identity => email;
  bool get isAuthenticated => identity != null;
  String? get suggestedName => null;
  DateTime? get joinedAt => null;
  bool get emailConfirmed => false;
  bool socialProviderEnabled(AltaAuthProvider provider) => false;
  Future<bool> signInWithProvider(AltaAuthProvider provider) async =>
      throw StateError('Social sign-in is not configured.');
  Stream<void> get authChanges;
  Future<List<Home>> homes(DateTime start, DateTime end);
  Future<Set<String>> saved();
  Future<void> save(String id, bool value);
  Future<List<Booking>> bookings();
  Future<StayQuote> quote(Home home, DateTime start, DateTime end);
  Future<Booking> request(
    Home home,
    DateTime start,
    DateTime end,
    String key,
    StayQuote expectedQuote,
  );
  Future<void> cancel(String id);
  Future<void> enquire(String homeId, String message);
  Future<String?> authenticate(
    String email,
    String password, {
    bool signUp = false,
  });
  Future<void> signOut();
  Future<List<Home>> searchHomes(
    DateTime start,
    DateTime end,
    HomeSearch filter,
  ) async {
    final rows = (await homes(start, end))
        .where(
          (h) =>
              '${h.name} ${h.area}'.toLowerCase().contains(
                filter.query.trim().toLowerCase(),
              ) &&
              h.monthlyRent <= filter.maxRent &&
              (filter.bedrooms == null || h.bedrooms == filter.bedrooms) &&
              (filter.unitType == null || h.unitType == filter.unitType) &&
              (!filter.onlyAvailable || h.availableUnits > 0),
        )
        .toList();
    if (filter.sort == 'price_asc') {
      rows.sort((a, b) => a.monthlyRent.compareTo(b.monthlyRent));
    }
    if (filter.sort == 'price_desc') {
      rows.sort((a, b) => b.monthlyRent.compareTo(a.monthlyRent));
    }
    return rows.skip(filter.offset).take(filter.limit).toList();
  }

  Future<List<Home>> homesByIds(
    List<String> ids,
    DateTime start,
    DateTime end,
  ) async =>
      (await homes(start, end)).where((h) => ids.contains(h.id)).toList();
}

class DemoRepository extends LivingRepository {
  DemoRepository(this.prefs);
  final SharedPreferences prefs;
  @override
  bool get isDemo => true;
  @override
  String? get email => prefs.getString('demo_email');
  @override
  Stream<void> get authChanges => const Stream.empty();
  @override
  Future<List<Home>> homes(DateTime start, DateTime end) async => demoHomes
      .map(
        (h) => h.withImages([
          if (h.id == 'harbour') ...[
            'assets/images/harbour-gallery-1.jpg',
            'assets/images/harbour-gallery-2.jpg',
          ],
          if (h.id == 'cedar') 'assets/images/cedar-gallery-1.jpg',
          if (h.id == 'lantern') 'assets/images/lantern-gallery-1.jpg',
          if (h.id == 'linden') 'assets/images/linden-gallery-1.jpg',
          if (h.id == 'skyline') ...[
            'assets/images/skyline-gallery-1.jpg',
            'assets/images/skyline-gallery-2.jpg',
          ],
        ]),
      )
      .toList();
  @override
  Future<Set<String>> saved() async =>
      (prefs.getStringList('demo_saved') ?? []).toSet();
  @override
  Future<void> save(String id, bool value) async {
    final ids = await saved();
    value ? ids.add(id) : ids.remove(id);
    await prefs.setStringList('demo_saved', ids.toList());
  }

  @override
  Future<List<Booking>> bookings() async =>
      (prefs.getStringList('demo_bookings') ?? [])
          .map((v) => Booking.fromJson(jsonDecode(v) as Map<String, dynamic>))
          .toList();
  @override
  Future<StayQuote> quote(Home home, DateTime start, DateTime end) async {
    if (home.availableUnits == 0) {
      throw StateError('No demo units available for this home.');
    }
    return StayQuote.draft(home, start, end);
  }

  @override
  Future<Booking> request(
    Home home,
    DateTime start,
    DateTime end,
    String key,
    StayQuote expectedQuote,
  ) async {
    if (email == null) {
      throw StateError('Sign in before requesting a stay.');
    }
    final items = await bookings();
    for (final item in items) {
      if (item.id == key) {
        if (item.homeId != home.id ||
            dateIso(item.start) != dateIso(start) ||
            dateIso(item.end) != dateIso(end)) {
          throw StateError('Request key already used for another stay.');
        }
        return item;
      }
    }
    final currentQuote = await quote(home, start, end);
    if (jsonEncode(currentQuote.toJson()) !=
        jsonEncode(expectedQuote.toJson())) {
      throw StateError('The quote changed. Refresh and review it again.');
    }
    final item = Booking(
      id: key,
      homeId: home.id,
      homeName: home.name,
      start: start,
      end: end,
      status: 'pending',
      quote: currentQuote,
    );
    await prefs.setStringList('demo_bookings', [
      jsonEncode(item.toJson()),
      ...items.map((b) => jsonEncode(b.toJson())),
    ]);
    return item;
  }

  @override
  Future<void> cancel(String id) async {
    final items = await bookings();
    await prefs.setStringList(
      'demo_bookings',
      items.map((b) {
        final json = b.toJson();
        if (b.id == id && b.status == 'pending') {
          json['status'] = 'cancelled';
        }
        return jsonEncode(json);
      }).toList(),
    );
  }

  @override
  Future<void> enquire(String homeId, String message) async {
    final items = prefs.getStringList('demo_enquiries') ?? [];
    await prefs.setStringList('demo_enquiries', [
      ...items,
      jsonEncode({'home_id': homeId, 'message': message}),
    ]);
  }

  @override
  Future<String?> authenticate(
    String email,
    String password, {
    bool signUp = false,
  }) async {
    await prefs.setString('demo_email', 'demo@altaliving.local');
    return null;
  }

  @override
  Future<void> signOut() async {
    await prefs.remove('demo_email');
  }
}

class SupabaseRepository extends LivingRepository {
  SupabaseRepository(
    this.client, {
    this.socialAuth = const SocialAuthSettings(),
  });
  final SupabaseClient client;
  final SocialAuthSettings socialAuth;
  @override
  String? get identity => client.auth.currentUser?.id;
  @override
  String? get suggestedName {
    final data = client.auth.currentUser?.userMetadata;
    final name = data?['full_name'] ?? data?['name'];
    return name is String && name.trim().isNotEmpty
        ? name.trim().substring(0, name.trim().length.clamp(0, 100))
        : null;
  }

  @override
  DateTime? get joinedAt =>
      DateTime.tryParse(client.auth.currentUser?.createdAt ?? '');
  @override
  bool get emailConfirmed => client.auth.currentUser?.emailConfirmedAt != null;
  @override
  bool socialProviderEnabled(AltaAuthProvider provider) =>
      socialAuth.enabled(provider);
  @override
  Future<bool> signInWithProvider(AltaAuthProvider provider) {
    if (!socialProviderEnabled(provider)) {
      throw StateError('${provider.label} sign-in is not configured.');
    }
    final oauth = switch (provider) {
      AltaAuthProvider.google => OAuthProvider.google,
      AltaAuthProvider.apple => OAuthProvider.apple,
      AltaAuthProvider.facebook => OAuthProvider.facebook,
    };
    return client.auth.signInWithOAuth(
      oauth,
      redirectTo: socialAuth.redirectUrl(
        web: kIsWeb,
        origin: kIsWeb ? Uri.base.origin : '',
      ),
      scopes: provider == AltaAuthProvider.facebook ? 'email' : null,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
  }

  @override
  Future<List<Home>> searchHomes(
    DateTime start,
    DateTime end,
    HomeSearch filter,
  ) async {
    final rows = await client.rpc(
      'search_homes',
      params: {
        'p_start': dateIso(start),
        'p_end': dateIso(end),
        'p_search': filter.query.trim(),
        'p_max_rent': filter.maxRent,
        'p_bedrooms': filter.bedrooms,
        'p_unit_type': filter.unitType,
        'p_only_available': filter.onlyAvailable,
        'p_sort': filter.sort,
        'p_limit': filter.limit,
        'p_offset': filter.offset,
      },
    );
    return (rows as List)
        .map((v) => Home.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  @override
  Future<List<Home>> homesByIds(
    List<String> ids,
    DateTime start,
    DateTime end,
  ) async {
    if (ids.isEmpty) {
      return [];
    }
    final rows = await client.rpc(
      'get_homes_by_ids',
      params: {
        'p_ids': ids.take(100).toList(),
        'p_start': dateIso(start),
        'p_end': dateIso(end),
      },
    );
    return (rows as List)
        .map((v) => Home.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  @override
  bool get isDemo => false;
  @override
  String? get email => client.auth.currentUser?.email;
  @override
  Stream<void> get authChanges => client.auth.onAuthStateChange.map((_) {});
  @override
  Future<List<Home>> homes(DateTime start, DateTime end) async {
    final rows = await client.rpc(
      'search_homes',
      params: {'p_start': dateIso(start), 'p_end': dateIso(end)},
    );
    return (rows as List)
        .map((r) => Home.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<Set<String>> saved() async {
    if (email == null) {
      return {};
    }
    final rows = await client.from('saved_homes').select('home_id');
    return rows.map((r) => r['home_id'] as String).toSet();
  }

  @override
  Future<void> save(String id, bool value) async {
    await client.rpc(
      'set_saved_home',
      params: {'p_home_id': id, 'p_value': value},
    );
  }

  @override
  Future<List<Booking>> bookings() async {
    if (email == null) {
      return [];
    }
    final rows = await client
        .from('bookings')
        .select('id,home_id,home_name,start_date,end_date,status,quote')
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(Booking.fromJson).toList();
  }

  @override
  Future<StayQuote> quote(Home home, DateTime start, DateTime end) async =>
      StayQuote.fromJson(
        Map<String, dynamic>.from(
          await client.rpc(
            'quote_stay',
            params: {
              'p_home_id': home.id,
              'p_start': dateIso(start),
              'p_end': dateIso(end),
            },
          ) as Map,
        ),
      );
  @override
  Future<Booking> request(
    Home home,
    DateTime start,
    DateTime end,
    String key,
    StayQuote expectedQuote,
  ) async => Booking.fromJson(
    Map<String, dynamic>.from(
      await client.rpc(
        'request_booking',
        params: {
          'p_home_id': home.id,
          'p_start': dateIso(start),
          'p_end': dateIso(end),
          'p_request_key': key,
          'p_expected_quote': expectedQuote.toJson(),
        },
      ) as Map,
    ),
  );
  @override
  Future<void> cancel(String id) async {
    await client.rpc('cancel_booking_request', params: {'p_id': id});
  }

  @override
  Future<void> enquire(String homeId, String message) async {
    await client.from('enquiries').insert({
      'user_id': client.auth.currentUser!.id,
      'home_id': homeId,
      'message': message,
    });
  }

  @override
  Future<String?> authenticate(
    String email,
    String password, {
    bool signUp = false,
  }) async {
    if (signUp) {
      final result = await client.auth.signUp(email: email, password: password);
      if (result.session == null) {
        return 'Check your email to confirm your account, then sign in.';
      }
    } else {
      await client.auth.signInWithPassword(email: email, password: password);
    }
    return null;
  }

  @override
  Future<void> signOut() => client.auth.signOut();
}
