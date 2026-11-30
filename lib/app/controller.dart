import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/repository.dart';
import '../data/workspace_repository.dart';
import '../domain/models.dart';
import '../domain/workspace.dart';

class LivingController extends ChangeNotifier {
  LivingController(this.repository) {
    _subscription = repository.authChanges.listen(
      (_) {
        reload();
      },
      onError: (Object _) {
        if (_disposed) return;
        loading = false;
        error = 'Sign-in could not be completed. Please try again.';
        notifyListeners();
      },
    );
  }
  final LivingRepository repository;
  late final WorkspaceRepository workspace = repository is DemoRepository
      ? WorkspaceRepository.demo((repository as DemoRepository).prefs)
      : WorkspaceRepository.live((repository as SupabaseRepository).client);
  List<FlowRecord> records = [];
  List<Map<String, dynamic>> notifications = [];
  String? _loadedIdentity;
  List<FlowRecord> ofKind(String kind) =>
      records.where((r) => r.kind == kind).toList();
  FlowRecord? get profile => ofKind('profile').firstOrNull;
  void compactRecords() {
    var full = 0;
    for (var i = 0; i < records.length; i++) {
      if (records[i].kind != 'profile' &&
          !records[i].isPartial &&
          ++full > 20) {
        records[i] = records[i].summary();
      }
    }
  }

  Future<FlowRecord?> ensureRecord(String id) async {
    final current = records.where((r) => r.id == id).firstOrNull;
    if (current != null && !current.isPartial) {
      return current;
    }
    final identity = repository.identity;
    final row = await workspace.record(id);
    if (_disposed || identity != repository.identity) {
      return null;
    }
    if (row != null) {
      records.removeWhere((r) => r.id == id);
      records.insert(0, row);
      compactRecords();
      notifyListeners();
    }
    return row;
  }

  StreamSubscription<void>? _subscription;
  List<Home> homes = [];
  List<Home> savedHomes = [];
  final Map<String, Home> homeCache = {};
  List<Home> get referenceHomes => {
    for (final h in [...homeCache.values, ...savedHomes, ...homes]) h.id: h,
  }.values.toList();
  Future<void> hydrateHomes(List<String> ids) async {
    final missing = ids
        .where((id) => !homeCache.containsKey(id))
        .take(100)
        .toList();
    if (missing.isEmpty) {
      return;
    }
    final stamp = '${dateIso(start)}:${dateIso(end)}';
    final rows = await repository.homesByIds(missing, start, end);
    if (_disposed || stamp != '${dateIso(start)}:${dateIso(end)}') {
      return;
    }
    cacheHomes(rows);
    notifyListeners();
  }

  HomeSearch homeSearch = const HomeSearch();
  bool hasMoreHomes = false, searchLoading = false, hasLoaded = false;
  String? searchError, _cachedDates;
  int _searchGeneration = 0;
  void cacheHomes(Iterable<Home> rows) {
    for (final h in rows) {
      homeCache.remove(h.id);
      homeCache[h.id] = h;
    }
    while (homeCache.length > 200) {
      homeCache.remove(homeCache.keys.first);
    }
  }

  List<Booking> bookings = [];
  Set<String> saved = {};
  DateTime start = dateOnly(DateTime.now()).add(const Duration(days: 1));
  late DateTime end = start.add(const Duration(days: 30));
  bool loading = true;
  String? error;
  int _generation = 0;
  bool _disposed = false;
  Future<void> reload() async {
    final generation = ++_generation;
    ++_searchGeneration;
    searchLoading = false;
    searchError = null;
    loading = true;
    error = null;
    if (_loadedIdentity != repository.identity) {
      records = [];
      saved = {};
      bookings = [];
      notifications = [];
      savedHomes = [];
      _loadedIdentity = repository.identity;
    }
    notifyListeners();
    try {
      final results = await Future.wait([
        repository.searchHomes(start, end, homeSearch.page(0)),
        repository.saved(),
        repository.bookings(),
        workspace.records(),
        workspace.notifications(),
      ]);
      if (_disposed || generation != _generation) {
        return;
      }
      final catalog = results[0] as List<Home>;
      homes = catalog.take(30).toList();
      hasMoreHomes = catalog.length > 30;
      homeSearch = homeSearch.page(0);
      saved = results[1] as Set<String>;
      bookings = results[2] as List<Booking>;
      final existing = {for (final r in records) r.id: r};
      records = (results[3] as List<FlowRecord>)
          .map(
            (r) =>
                existing[r.id]?.revision == r.revision &&
                    existing[r.id]?.isPartial == false
                ? existing[r.id]!
                : r,
          )
          .toList();
      compactRecords();
      notifications = results[4] as List<Map<String, dynamic>>;
      savedHomes = await repository.homesByIds(saved.toList(), start, end);
      if (_disposed || generation != _generation) {
        return;
      }
      final dates = '${dateIso(start)}:${dateIso(end)}';
      if (_cachedDates != dates) {
        homeCache.clear();
        _cachedDates = dates;
      }
      cacheHomes([...homes, ...savedHomes]);
    } catch (e) {
      if (_disposed || generation != _generation) {
        return;
      }
      error = 'Could not load Alta Living. Check your connection and Supabase setup, then retry.';
    }
    if (_disposed || generation != _generation) {
      return;
    }
    loading = false;
    hasLoaded = true;
    notifyListeners();
  }

  Future<void> dates(DateTime from, DateTime to) async {
    start = dateOnly(from);
    end = dateOnly(to);
    await reload();
  }

  Future<void> toggleSaved(Home home) async {
    final identity = repository.identity;
    final next = !saved.contains(home.id);
    await repository.save(home.id, next);
    if (_disposed || identity != repository.identity) {
      return;
    }
    next ? saved.add(home.id) : saved.remove(home.id);
    next
        ? savedHomes.add(home)
        : savedHomes.removeWhere((h) => h.id == home.id);
    notifyListeners();
  }

  Future<void> search(HomeSearch filter) async {
    final generation = ++_searchGeneration;
    final dataGeneration = _generation;
    homeSearch = filter;
    searchLoading = true;
    searchError = null;
    notifyListeners();
    try {
      final rows = await repository.searchHomes(start, end, filter);
      if (_disposed ||
          generation != _searchGeneration ||
          dataGeneration != _generation) {
        return;
      }
      homes = rows.take(30).toList();
      hasMoreHomes = rows.length > 30;
      cacheHomes(homes);
    } catch (e) {
      if (_disposed ||
          generation != _searchGeneration ||
          dataGeneration != _generation) {
        return;
      }
      searchError = 'Search could not load. Check your connection and retry.';
    }
    if (!_disposed && generation == _searchGeneration) {
      searchLoading = false;
      notifyListeners();
    }
  }

  Future<Home?> ensureHome(String id) async {
    if (homeCache.containsKey(id)) {
      return homeCache[id];
    }
    final stamp = '${dateIso(start)}:${dateIso(end)}';
    final rows = await repository.homesByIds([id], start, end);
    if (_disposed || stamp != '${dateIso(start)}:${dateIso(end)}') {
      return null;
    }
    cacheHomes(rows);
    notifyListeners();
    return homeCache[id];
  }

  Future<FlowRecord> saveRecord(FlowRecord record) async {
    final identity = repository.identity;
    if (record.isPartial) {
      final original = records
          .where((r) => r.id == record.id)
          .firstOrNull
          ?.summary();
      final full = await workspace.record(record.id);
      if (full == null || full.revision != record.revision) {
        throw StateError('This item changed. Refresh and retry.');
      }
      final patch = <String, dynamic>{
        for (final entry in record.data.entries)
          if (![
                '_partial',
                'items_count',
                'messages_count',
                'home_count',
                'place_count',
              ].contains(entry.key) &&
              jsonEncode(entry.value) != jsonEncode(original?.data[entry.key]))
            entry.key: entry.value,
      };
      record = full.copy(name: record.name, data: {...full.data, ...patch});
    }
    final next = await workspace.save(record);
    if (_disposed || identity != repository.identity) {
      return next;
    }
    records.removeWhere((r) => r.id == next.id);
    records.insert(0, next);
    compactRecords();
    if (!_disposed) {
      notifyListeners();
    }
    return next;
  }

  Future<void> deleteRecord(FlowRecord record) async {
    final identity = repository.identity;
    await workspace.delete(record);
    if (_disposed || identity != repository.identity) {
      return;
    }
    records.removeWhere((r) => r.id == record.id);
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
