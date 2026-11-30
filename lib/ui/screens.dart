import 'dart:math';
import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import 'widgets.dart';
import 'flow_screens.dart';
import 'impressions.dart';
import 'design_widgets.dart';
import 'tutorial.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.controller,
    this.savedOnly = false,
  });
  final LivingController controller;
  final bool savedOnly;
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final search = TextEditingController();
  int? bedrooms;
  double budget = 75000;
  bool available = false;
  bool limitSavedBudget = false;
  bool mapView = false;
  String sort = 'Recommended';
  String? unitType;
  Timer? _debounce;
  @override
  void initState() {
    super.initState();
    if (!widget.savedOnly) {
      final f = widget.controller.homeSearch;
      search.text = f.query;
      bedrooms = f.bedrooms;
      budget = f.maxRent;
      available = f.onlyAvailable;
      unitType = f.unitType;
      sort = f.sort == 'price_asc'
          ? 'Price: low to high'
          : f.sort == 'price_desc'
          ? 'Price: high to low'
          : 'Recommended';
    }
  }

  void syncSearch({bool debounce = false}) {
    _debounce?.cancel();
    if (widget.savedOnly) {
      return;
    }
    void run() {
      if (mounted) {
        widget.controller.search(
          HomeSearch(
            query: search.text.trim(),
            maxRent: budget,
            bedrooms: bedrooms,
            unitType: unitType,
            onlyAvailable: available,
            sort: sort == 'Price: low to high'
                ? 'price_asc'
                : sort == 'Price: high to low'
                ? 'price_desc'
                : 'recommended',
          ),
        );
      }
    }

    if (debounce && !widget.controller.repository.isDemo) {
      _debounce = Timer(const Duration(milliseconds: 300), run);
    } else {
      run();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  void reset() {
    setState(() {
      search.clear();
      bedrooms = null;
      budget = 75000;
      limitSavedBudget = false;
      available = false;
      sort = 'Recommended';
      unitType = null;
    });
    syncSearch();
  }

  Future<void> filters() async {
    int? nextBedrooms = bedrooms;
    var nextBudget = budget, nextAvailable = available;
    var nextLimitSavedBudget = limitSavedBudget;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 540),
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Find your kind of home',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 24),
                  const Text('Home size (private-room prices remain per room)'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [null, 1, 2, 3])
                        ChoiceChip(
                          label: Text(n == null ? 'Any' : '$n BHK'),
                          selected: nextBedrooms == n,
                          onSelected: (_) => update(() => nextBedrooms = n),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (widget.savedOnly)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Filter saved homes by budget'),
                      value: nextLimitSavedBudget,
                      onChanged: (v) => update(() => nextLimitSavedBudget = v),
                    ),
                  Text('Monthly budget · up to ${money(nextBudget)}'),
                  Slider(
                    value: nextBudget,
                    min: 35000,
                    max: 100000,
                    divisions: 13,
                    label: money(nextBudget),
                    onChanged: widget.savedOnly && !nextLimitSavedBudget
                        ? null
                        : (v) => update(() => nextBudget = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Available for my dates only'),
                    value: nextAvailable,
                    onChanged: (v) => update(() => nextAvailable = v),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Show matching homes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      setState(() {
        bedrooms = nextBedrooms;
        budget = nextBudget;
        limitSavedBudget = nextLimitSavedBudget;
        available = nextAvailable;
      });
      syncSearch();
    }
  }

  Future<void> dates() async {
    final c = widget.controller;
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: c.start, end: c.end),
      firstDate: dateOnly(DateTime.now()),
      lastDate: dateOnly(DateTime.now()).add(const Duration(days: 1460)),
      helpText: 'Move-in and move-out · checkout day is not billed',
      saveText: 'Apply dates',
    );
    if (range == null || !mounted) {
      return;
    }
    final nights = dateOnly(range.end).difference(dateOnly(range.start)).inDays;
    if (nights < 1 || nights > 730) {
      toast(
        context,
        'Choose 1–730 nights. Each home has its own minimum stay.',
      );
      return;
    }
    await c.dates(range.start, range.end);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final query = search.text.trim().toLowerCase();
    final homes = (widget.savedOnly ? c.savedHomes : c.homes)
        .where(
          (h) =>
              (!widget.savedOnly || c.saved.contains(h.id)) &&
              '${h.name} ${h.area}'.toLowerCase().contains(query) &&
              (bedrooms == null || h.bedrooms == bedrooms) &&
              ((widget.savedOnly && !limitSavedBudget) ||
                  h.monthlyRent <= budget) &&
              (unitType == null || h.unitType == unitType) &&
              (!available || h.availableUnits > 0),
        )
        .toList();
    if (sort == 'Price: low to high') {
      homes.sort((a, b) => a.monthlyRent.compareTo(b.monthlyRent));
    }
    if (sort == 'Price: high to low') {
      homes.sort((a, b) => b.monthlyRent.compareTo(a.monthlyRent));
    }
    return PageBody(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.savedOnly
                        ? 'YOUR NEXT CHAPTER'
                        : 'FLEXIBLE HOMES. THOUGHTFULLY CHOSEN.',
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.8,
                      color: AltaColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    widget.savedOnly
                        ? 'Your little shortlist.'
                        : 'Where will you feel at home?',
                    style: TextStyle(
                      fontSize: MediaQuery.sizeOf(context).width < 600
                          ? 27
                          : 31,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.1,
                    ),
                  ),
                ],
              ),
            ),
            if (MediaQuery.sizeOf(context).width >= 700)
              const Pill('Bengaluru', color: Colors.white),
          ],
        ),
        const SizedBox(height: 24),
        DiscoverySearchBar(
          search: search,
          start: c.start,
          end: c.end,
          onChanged: (_) {
            setState(() {});
            syncSearch(debounce: true);
          },
          onClear: () {
            setState(() => search.clear());
            syncSearch();
          },
          onDates: dates,
          onFilters: filters,
          filtersActive:
              bedrooms != null ||
              (widget.savedOnly ? limitSavedBudget : budget != 75000) ||
              available,
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final n in [null, 1, 2, 3])
                DiscoveryCategory(
                  label: n == null ? 'All homes' : '$n BHK',
                  icon: n == null
                      ? Icons.home_outlined
                      : n == 1
                      ? Icons.bed_outlined
                      : Icons.apartment_outlined,
                  selected: bedrooms == n,
                  onTap: () {
                    setState(() => bedrooms = n);
                    syncSearch();
                  },
                ),
              Container(
                width: 1,
                height: 35,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: AltaColors.line,
              ),
              for (final type in [null, 'Private room', 'Entire home'])
                DiscoveryCategory(
                  label: type == null
                      ? 'Any rent basis'
                      : type == 'Private room'
                      ? 'Private rooms'
                      : 'Entire homes',
                  icon: type == 'Private room'
                      ? Icons.meeting_room_outlined
                      : Icons.other_houses_outlined,
                  selected: unitType == type,
                  onTap: () {
                    setState(() => unitType = type);
                    syncSearch();
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 20,
          runSpacing: 8,
          children: [
            Text(
              '${homes.length} ${widget.savedOnly ? 'saved' : 'matching'} homes',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.savedOnly)
                  OutlinedButton.icon(
                    onPressed: () => context.go('/saved/compare'),
                    icon: const Icon(Icons.compare_arrows, size: 20),
                    label: const Text('Compare saved homes'),
                  ),
                IconButton(
                  tooltip: 'Living preferences',
                  onPressed: () => context.go('/preferences'),
                  icon: const Icon(Icons.tune, size: 20),
                ),
                if (widget.savedOnly)
                  TextButton(
                    onPressed: () => context.go('/collections'),
                    child: const Text('My collections'),
                  ),
                if (c.profile != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        search.text = c.profile!.data['area'] as String? ?? '';
                        limitSavedBudget = true;
                        budget =
                            (c.profile!.data['budget'] as num?)?.toDouble() ??
                            75000;
                      });
                      syncSearch();
                    },
                    child: const Text('Apply my preferences'),
                  ),
              ],
            ),
            SizedBox(
              width: 200,
              child: DropdownButton<String>(
                isExpanded: true,
                value: sort,
                underline: const SizedBox.shrink(),
                style: const TextStyle(fontSize: 12, color: AltaColors.muted),
                items:
                    ['Recommended', 'Price: low to high', 'Price: high to low']
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                onChanged: (v) {
                  setState(() => sort = v!);
                  syncSearch();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (c.searchLoading && !widget.savedOnly)
          const LinearProgressIndicator(),
        if (c.searchError != null && !widget.savedOnly)
          WhitePanel(
            child: Column(
              children: [
                Text(c.searchError!),
                TextButton(
                  onPressed: syncSearch,
                  child: const Text('Retry search'),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Homes list'),
                icon: Icon(Icons.grid_view_outlined),
              ),
              ButtonSegment(
                value: true,
                label: Text('Map view'),
                icon: Icon(Icons.map_outlined),
              ),
            ],
            selected: {mapView},
            onSelectionChanged: (v) => setState(() => mapView = v.first),
          ),
        ),
        const SizedBox(height: 22),
        if (mapView) ListingMapSplit(homes: homes, controller: c),
        if (!mapView && homes.isEmpty)
          EmptyState(
            icon: widget.savedOnly ? Icons.favorite_border : Icons.search_off,
            title: widget.savedOnly && c.saved.isEmpty
                ? 'Keep the ones you love.'
                : 'No homes match just yet.',
            message: widget.savedOnly && c.saved.isEmpty
                ? 'Tap the heart on a home to start your shortlist.'
                : 'Try another neighbourhood, budget, or home size.',
            action: OutlinedButton(
              onPressed: widget.savedOnly && c.saved.isEmpty
                  ? () => context.go('/explore')
                  : reset,
              child: Text(
                widget.savedOnly && c.saved.isEmpty
                    ? 'Explore homes'
                    : 'Clear filters',
              ),
            ),
          )
        else if (!mapView)
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 1160
                  ? 4
                  : box.maxWidth >= 900
                  ? 3
                  : box.maxWidth >= 620
                  ? 2
                  : 1;
              final width = (box.maxWidth - (columns - 1) * 22) / columns;
              return Wrap(
                spacing: 22,
                runSpacing: 22,
                children: homes
                    .map(
                      (h) => SizedBox(
                        width: width,
                        child: HomeCard(
                          key: ValueKey(h.id),
                          home: h,
                          controller: c,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        if (!widget.savedOnly && !mapView) ...[
          const SizedBox(height: 26),
          const AltaIntroBanner(),
        ],
        if (!widget.savedOnly)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Wrap(
              spacing: 15,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: c.homeSearch.offset == 0 || c.searchLoading
                      ? null
                      : () => c.search(
                          c.homeSearch.page(
                            (c.homeSearch.offset - 30).clamp(0, 100000),
                          ),
                        ),
                  child: const Text('Previous page'),
                ),
                Text(
                  'Page ${c.homeSearch.offset ~/ 30 + 1}',
                  style: const TextStyle(fontSize: 12, color: AltaColors.muted),
                ),
                OutlinedButton(
                  onPressed: !c.hasMoreHomes || c.searchLoading
                      ? null
                      : () => c.search(
                          c.homeSearch.page(c.homeSearch.offset + 30),
                        ),
                  child: const Text('Next page'),
                ),
              ],
            ),
          ),
        if (mapView)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Map shows this results page. Refine the search or change pages to explore more homes.',
              style: TextStyle(fontSize: 11, color: AltaColors.muted),
            ),
          ),
        const SizedBox(height: 30),
        const Text(
          'A note on flexibility',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 7),
        const Text(
          'Minimum stay, deposit, inclusions and notice periods vary by home. Check the property’s terms—not just the starting rent.',
          style: TextStyle(fontSize: 12, color: AltaColors.muted, height: 1.7),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class DiscoveryHero extends StatelessWidget {
  const DiscoveryHero({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 680;
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AltaColors.yellow,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Padding(
                padding: EdgeInsets.all(compact ? 25 : 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Pill(
                      'ROOM FOR YOUR NEXT CHAPTER',
                      color: Color(0xFFF9E9AD),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Move in.\nLive on your terms.',
                      style: TextStyle(
                        fontSize: compact ? 33 : 43,
                        height: 1.08,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.6,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Furnished spaces. Flexible stays.\nA little less life admin.',
                      style: TextStyle(fontSize: 13, height: 1.6),
                    ),
                    const SizedBox(height: 17),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: AltaColors.ink,
                      ),
                      onPressed: () => context.go('/how-it-works'),
                      label: const Text(
                        'Meet a different way to live',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      icon: const Icon(Icons.arrow_forward, size: 17),
                      iconAlignment: IconAlignment.end,
                    ),
                  ],
                ),
              ),
            ),
            if (!compact)
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 303,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/lantern.jpg',
                        fit: BoxFit.cover,
                      ),
                      Positioned(
                        bottom: 22,
                        left: 22,
                        right: 22,
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .94),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.home_outlined,
                                color: AltaColors.forest,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'A softer landing in Bengaluru',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Lantern · Hulimavu',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AltaColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

Home? findHome(LivingController c, String id) {
  if (c.homeCache.containsKey(id)) {
    return c.homeCache[id];
  }
  for (final home in c.homes) {
    if (home.id == id) {
      return home;
    }
  }
  return null;
}

Widget missingHome(BuildContext context) => EmptyState(
  icon: Icons.home_outlined,
  title: 'Home not found.',
  message: 'This home may no longer be listed.',
  action: FilledButton(
    onPressed: () => context.go('/explore'),
    child: const Text('Explore homes'),
  ),
);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller, required this.id});
  final LivingController controller;
  final String id;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool saving = false;
  bool resolving = true;
  String? resolutionError;
  @override
  void initState() {
    super.initState();
    resolve();
  }

  Future<void> resolve() async {
    try {
      await widget.controller.ensureHome(widget.id);
    } catch (e) {
      resolutionError = friendlyError(e);
    }
    if (mounted) {
      setState(() => resolving = false);
    }
  }

  Future<void> enquire(Home home) async {
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => EnquiryDialog(controller: widget.controller, home: home),
    );
  }

  Future<void> save(Home home) async {
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    setState(() => saving = true);
    try {
      await widget.controller.toggleSaved(home);
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = findHome(widget.controller, widget.id);
    if (resolving) {
      return const Center(child: CircularProgressIndicator());
    }
    if (resolutionError != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Could not load this home.',
        message: resolutionError!,
        action: OutlinedButton(
          onPressed: () {
            setState(() => resolving = true);
            resolve();
          },
          child: const Text('Retry'),
        ),
      );
    }
    if (home == null) {
      return missingHome(context);
    }
    final rules = home.rules;
    return PageBody(
      children: [
        Row(
          children: [
            TextButton.icon(
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/explore'),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('All homes'),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Help with this home',
              onPressed: () => openAltaTutorial(context, home: home),
              icon: const Icon(Icons.help_outline),
            ),
            IconButton(
              tooltip: 'Save home',
              onPressed: saving ? null : () => save(home),
              icon: Icon(
                widget.controller.saved.contains(home.id)
                    ? Icons.favorite
                    : Icons.favorite_border,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          home.name,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          '${home.area}, Bengaluru · ${home.metro}',
          style: const TextStyle(color: AltaColors.muted, height: 1.5),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            TextButton.icon(
              onPressed: () => context.go(
                Uri(
                  path: '/city',
                  queryParameters: {'area': home.area},
                ).toString(),
              ),
              icon: const Icon(Icons.local_activity_outlined, size: 18),
              label: const Text('Discover this neighbourhood'),
            ),
            TextButton.icon(
              onPressed: () => context.go(
                Uri(
                  path: '/city',
                  queryParameters: {'area': home.area, 'view': 'map'},
                ).toString(),
              ),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('View on Bengaluru map'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        PropertyMosaic(home: home),
        const SizedBox(height: 10),
        const Text(
          'Photo from Alta Living’s current listing.',
          style: TextStyle(fontSize: 11, color: AltaColors.muted),
        ),
        const SizedBox(height: 28),
        LayoutBuilder(
          builder: (context, box) {
            final content = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    Pill(home.unitType),
                    Pill('${home.bedrooms} BHK home'),
                    Pill('${home.squareFeet} sq ft'),
                    const Pill('Furnished'),
                  ],
                ),
                const SizedBox(height: 25),
                const Text(
                  'A place for your everyday.',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  home.description,
                  style: const TextStyle(height: 1.8, color: AltaColors.muted),
                ),
                const SizedBox(height: 28),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    OutlinedButton(
                      onPressed: () => addResourceToCollection(
                        context,
                        widget.controller,
                        home.id,
                      ),
                      child: const Text('Save to collection'),
                    ),
                    OutlinedButton(
                      onPressed: () => addResourceToPlan(
                        context,
                        widget.controller,
                        'Visit ${home.name}',
                        'visit',
                        home.id,
                      ),
                      child: const Text('Add a visit to my plan'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                VisitImpressions(controller: widget.controller, home: home),
                const SizedBox(height: 22),
                RulesPanel(rules: rules),
                const SizedBox(height: 22),
                const Text(
                  'What’s included',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 20,
                  runSpacing: 14,
                  children: rules.inclusions
                      .map(
                        (s) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              size: 20,
                              color: AltaColors.forest,
                            ),
                            const SizedBox(width: 8),
                            Text(s),
                          ],
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Draft inclusions must be verified. Utilities, taxes and additional charges are not assumed to be included.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: AltaColors.muted,
                  ),
                ),
              ],
            );
            final booking = WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    money(home.monthlyRent),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    home.unitType == 'Private room'
                        ? '/ month · per private room'
                        : '/ month · entire home',
                    style: const TextStyle(
                      color: AltaColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '${dateLabel(widget.controller.start)} —\n${dateLabel(widget.controller.end)}',
                    style: const TextStyle(height: 1.7),
                  ),
                  const SizedBox(height: 16),
                  Pill(
                    home.availableUnits > 0
                        ? '${home.availableUnits} unit(s) available for these dates'
                        : 'No units available for these dates',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: home.availableUnits > 0
                        ? () => context.go('/homes/${home.id}/request')
                        : null,
                    child: const Text('Plan your stay'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => enquire(home),
                    child: const Text('Ask about this home'),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'No payment now. Requests are reviewed by Alta and do not reserve a unit.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.7,
                      color: AltaColors.muted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
            return box.maxWidth < 800
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [booking, const SizedBox(height: 28), content],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: content),
                      const SizedBox(width: 36),
                      SizedBox(width: 330, child: booking),
                    ],
                  );
          },
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class RulesPanel extends StatelessWidget {
  const RulesPanel({super.key, required this.rules});
  final StayRules rules;
  @override
  Widget build(BuildContext context) => WhitePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Flexibility, in plain English.',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            if (rules.isDraft)
              const Pill('DRAFT TERMS', color: AltaColors.yellow),
          ],
        ),
        const SizedBox(height: 20),
        Text('Minimum stay  ·  ${rules.minimumNights} nights'),
        const SizedBox(height: 14),
        Text(
          'Refundable deposit  ·  ${rules.depositMonths.toStringAsFixed(1)} month(s) of rent',
        ),
        const SizedBox(height: 14),
        Text('Notice period  ·  ${rules.noticeDays} days'),
        const SizedBox(height: 18),
        const Divider(),
        const SizedBox(height: 12),
        const Text(
          'Cancellation',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          rules.cancellation,
          style: const TextStyle(
            fontSize: 13,
            height: 1.7,
            color: AltaColors.muted,
          ),
        ),
        if (rules.isDraft) ...[
          const SizedBox(height: 14),
          const Text(
            'Illustrative conditions only—not Alta Living’s official policies.',
            style: TextStyle(
              color: AltaColors.forest,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    ),
  );
}

class EnquiryDialog extends StatefulWidget {
  const EnquiryDialog({
    super.key,
    required this.controller,
    required this.home,
  });
  final LivingController controller;
  final Home home;
  @override
  State<EnquiryDialog> createState() => _EnquiryDialogState();
}

class _EnquiryDialogState extends State<EnquiryDialog> {
  final text = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.controller.repository.enquire(
        widget.home.id,
        text.text.trim(),
      );
      if (mounted) {
        Navigator.pop(context);
        toast(
          context,
          widget.controller.repository.isDemo
              ? 'Enquiry saved locally. Nothing was sent to Alta.'
              : 'Enquiry received. Alta can review it in the backend.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Ask about ${widget.home.name}'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: text,
              maxLines: 5,
              maxLength: 2000,
              decoration: const InputDecoration(
                hintText: 'What would you like to know?',
              ),
              validator: (v) => (v?.trim().length ?? 0) < 10
                  ? 'Please write at least 10 characters.'
                  : null,
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Not now'),
      ),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(
          busy
              ? 'Saving…'
              : widget.controller.repository.isDemo
              ? 'Save demo enquiry'
              : 'Send enquiry',
        ),
      ),
    ],
  );
}

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.controller, required this.id});
  final LivingController controller;
  final String id;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTime start = widget.controller.start, end = widget.controller.end;
  StayQuote? quote;
  bool quoting = true, submitting = false, accepted = false;
  String? error;
  String requestKey = newRequestKey();
  int generation = 0;
  static String newRequestKey() => List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  @override
  void initState() {
    super.initState();
    loadQuote();
  }

  Future<void> loadQuote() async {
    final current = ++generation;
    try {
      await widget.controller.ensureHome(widget.id);
    } catch (e) {
      if (mounted && current == generation) {
        setState(() {
          error = friendlyError(e);
          quoting = false;
        });
      }
      return;
    }
    final home = findHome(widget.controller, widget.id);
    if (home == null) {
      if (mounted) {
        setState(() => quoting = false);
      }
      return;
    }
    setState(() {
      quoting = true;
      error = null;
      quote = null;
      accepted = false;
    });
    try {
      final next = await widget.controller.repository.quote(home, start, end);
      if (mounted && current == generation) {
        setState(() {
          quote = next;
          quoting = false;
        });
      }
    } catch (e) {
      if (mounted && current == generation) {
        setState(() {
          error = friendlyError(e);
          quoting = false;
        });
      }
    }
  }

  Future<void> dates() async {
    final next = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: start, end: end),
      firstDate: dateOnly(DateTime.now()),
      lastDate: dateOnly(DateTime.now()).add(const Duration(days: 1460)),
      helpText: 'Choose your move-in and move-out dates',
    );
    if (next == null || !mounted) {
      return;
    }
    setState(() {
      start = dateOnly(next.start);
      end = dateOnly(next.end);
      requestKey = newRequestKey();
    });
    await loadQuote();
  }

  Future<void> submit(Home home) async {
    if (quote == null || !accepted || submitting) {
      return;
    }
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      // Recheck authoritative quote immediately before submitting. If changed,
      // ask for renewed acceptance; RPC recalculates again inside its transaction.
      final latest = await widget.controller.repository.quote(home, start, end);
      if (jsonEncode(latest.toJson()) != jsonEncode(quote!.toJson())) {
        if (mounted) {
          setState(() {
            quote = latest;
            accepted = false;
            submitting = false;
            error =
                'The quote changed. Review the updated terms and accept again.';
          });
        }
        return;
      }
      await widget.controller.repository.request(
        home,
        start,
        end,
        requestKey,
        quote!,
      );
      await widget.controller.reload();
      if (mounted) {
        context.go('/stays');
        toast(
          context,
          widget.controller.repository.isDemo
              ? 'Demo request saved locally—no home reserved.'
              : 'Request received. It is pending review, not yet reserved.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = findHome(widget.controller, widget.id);
    if (home == null) {
      return missingHome(context);
    }
    return PageBody(
      maxWidth: 1100,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: submitting
                ? null
                : () => context.go('/homes/${home.id}'),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Back to home'),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Make room for your next chapter.',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Review your dates and conditions. No payment is collected here.',
          style: TextStyle(color: AltaColors.muted, height: 1.7),
        ),
        const SizedBox(height: 30),
        LayoutBuilder(
          builder: (context, box) {
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WhitePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '01  Your stay',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '${dateLabel(start)} — ${dateLabel(end)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${dateOnly(end).difference(dateOnly(start)).inDays} nights · move-out day excluded',
                        style: const TextStyle(
                          color: AltaColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: submitting ? null : dates,
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        label: const Text('Change dates'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                RulesPanel(rules: quote?.rules ?? home.rules),
                const SizedBox(height: 20),
                WhitePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '02  Review & request',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          quote?.rules.isDraft == true
                              ? 'I understand these are draft terms and this request does not reserve a home.'
                              : 'I have reviewed the stay conditions and understand that Alta must approve this request.',
                          style: const TextStyle(fontSize: 13, height: 1.6),
                        ),
                        value: accepted,
                        onChanged: quote == null || submitting
                            ? null
                            : (v) => setState(() => accepted = v!),
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          child: Text(
                            error!,
                            style: const TextStyle(
                              color: Colors.red,
                              height: 1.5,
                            ),
                          ),
                        ),
                      FilledButton(
                        onPressed:
                            quoting || quote == null || !accepted || submitting
                            ? null
                            : () => submit(home),
                        child: Text(
                          submitting
                              ? 'Submitting…'
                              : widget.controller.repository.isDemo
                              ? 'Save demo booking request'
                              : 'Request this stay',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Pending requests are not reservations. Confirmation is subject to availability and final terms.',
                        style: TextStyle(
                          color: AltaColors.muted,
                          fontSize: 11,
                          height: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
            final summary = WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: HomePhoto(home: home, height: 180),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    home.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${home.area} · ${home.unitType}',
                    style: const TextStyle(
                      color: AltaColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your stay estimate',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                  const SizedBox(height: 10),
                  if (quoting)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (quote != null) ...[
                    PriceRow('Rent · ${quote!.nights} nights', quote!.rent),
                    PriceRow('Refundable deposit', quote!.deposit),
                    const Divider(),
                    PriceRow('Estimated total', quote!.total, bold: true),
                    const SizedBox(height: 12),
                    const Text(
                      'Draft billing: monthly rent ÷ 30 × nights. Deposit is separate. Taxes, utilities or other charges need verification before confirmation.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AltaColors.muted,
                        height: 1.8,
                      ),
                    ),
                  ] else ...[
                    const Text('Choose valid, available dates to see a quote.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: loadQuote,
                      child: const Text('Retry quote'),
                    ),
                  ],
                ],
              ),
            );
            return box.maxWidth < 760
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [summary, const SizedBox(height: 24), details],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 28),
                      SizedBox(width: 340, child: summary),
                    ],
                  );
          },
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}

class StaysScreen extends StatefulWidget {
  const StaysScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<StaysScreen> createState() => _StaysScreenState();
}

class _StaysScreenState extends State<StaysScreen> {
  final busy = <String>{};
  Future<void> cancel(Booking booking) async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw this request?'),
        content: const Text(
          'This only withdraws a pending request. It does not cancel a confirmed stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) {
      return;
    }
    setState(() => busy.add(booking.id));
    try {
      await widget.controller.repository.cancel(booking.id);
      await widget.controller.reload();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => busy.remove(booking.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.repository.isAuthenticated) {
      return EmptyState(
        icon: Icons.work_outline,
        title: 'Your stays, all together.',
        message: 'Sign in to see booking requests and confirmed stays.',
        action: FilledButton(
          onPressed: () => ensureSignedIn(context, c),
          child: const Text('Sign in'),
        ),
      );
    }
    return PageBody(
      maxWidth: 1060,
      children: [
        const Text(
          'Your next chapters.',
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Booking requests, confirmed stays, and the terms you agreed to.',
          style: TextStyle(color: AltaColors.muted, height: 1.7),
        ),
        const SizedBox(height: 26),
        if (c.bookings.isEmpty)
          EmptyState(
            icon: Icons.work_outline,
            title: 'A new chapter starts here.',
            message: 'Find a home, choose your dates and request your stay.',
            action: FilledButton(
              onPressed: () => context.go('/explore'),
              child: const Text('Find a home'),
            ),
          ),
        for (final booking in c.bookings)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          booking.homeName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Pill(
                        booking.status.toUpperCase(),
                        color: booking.status == 'pending'
                            ? AltaColors.yellow
                            : AltaColors.pale,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${dateLabel(booking.start)} — ${dateLabel(booking.end)} · ${booking.quote.nights} nights',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Rent ${money(booking.quote.rent)} + deposit ${money(booking.quote.deposit)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    booking.status == 'pending'
                        ? 'Awaiting review. No home is reserved and no payment has been taken.'
                        : booking.status == 'confirmed'
                        ? 'Confirmed stay. Contact Alta to request changes or cancellation.'
                        : 'This request is no longer active.',
                    style: const TextStyle(
                      color: AltaColors.muted,
                      fontSize: 12,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Your quoted conditions',
                      style: TextStyle(fontSize: 13),
                    ),
                    children: [
                      RulesPanel(rules: booking.quote.rules),
                      const SizedBox(height: 12),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: () => context.go('/homes/${booking.homeId}'),
                        child: const Text('View home'),
                      ),
                      if (booking.status == 'pending')
                        TextButton(
                          onPressed: busy.contains(booking.id)
                              ? null
                              : () => cancel(booking),
                          child: const Text('Withdraw request'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});
  @override
  Widget build(BuildContext context) => PageBody(
    maxWidth: 1000,
    children: [
      const Pill('A LITTLE LESS LIFE ADMIN', color: AltaColors.yellow),
      const SizedBox(height: 24),
      const Text(
        'A home that fits your life.\nNot the other way around.',
        style: TextStyle(
          fontSize: 38,
          height: 1.15,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
      ),
      const SizedBox(height: 20),
      const Text(
        'Discover furnished homes in Bengaluru and understand the conditions before you commit.',
        style: TextStyle(fontSize: 16, height: 1.8, color: AltaColors.muted),
      ),
      const SizedBox(height: 32),
      for (final step in [
        (
          '01',
          'Find your neighbourhood',
          'Search by area, home size and monthly budget. Private-room and entire-home prices are labelled separately.',
        ),
        (
          '02',
          'Make flexibility concrete',
          'Choose move-in and move-out dates. Review the minimum stay, deposit, inclusions, notice period and cancellation conditions.',
        ),
        (
          '03',
          'Request, then review',
          'Submit a booking request. It does not hold inventory. Alta reviews availability and final terms before confirmation.',
        ),
        (
          '04',
          'Keep everything together',
          'Track requests and confirmed stays from My stays. Each request keeps a snapshot of its quoted conditions.',
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: WhitePanel(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.$1,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AltaColors.forest,
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.$2,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        step.$3,
                        style: const TextStyle(
                          color: AltaColors.muted,
                          height: 1.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      const Text(
        'Prototype boundary',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      const Text(
        'Draft terms are illustrative. This MVP does not collect payments, perform KYC, sign leases, send notifications, or automatically approve stays.',
        style: TextStyle(fontSize: 13, height: 1.8, color: AltaColors.muted),
      ),
      const SizedBox(height: 24),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          onPressed: () => context.go('/explore'),
          child: const Text('Explore Alta homes'),
        ),
      ),
      const SizedBox(height: 28),
    ],
  );
}
