import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../app/controller.dart';
import '../data/city_repository.dart';
import '../data/repository.dart';
import '../domain/models.dart';
import '../domain/neighbourhood.dart';
import '../domain/workspace.dart';
import 'homes_map.dart';
import 'widgets.dart';
import 'flow_screens.dart';

CityRepository cityRepository(LivingController controller) {
  final repository = controller.repository;
  return CityRepository(
    client: repository is SupabaseRepository ? repository.client : null,
  );
}

class CityScreen extends StatefulWidget {
  const CityScreen({
    super.key,
    required this.controller,
    this.initialArea = 'Bengaluru',
    this.initialTab = 'Things to do',
  });
  final LivingController controller;
  final String initialArea, initialTab;
  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen> {
  late final repository = cityRepository(widget.controller);
  List<LocalEvent> events = [];
  List<Home>? mapCatalog;
  bool mapLoading = false;
  String? mapError;
  Future<void> loadMap() async {
    setState(() => mapLoading = true);
    try {
      final rows = await widget.controller.repository.searchHomes(
        widget.controller.start,
        widget.controller.end,
        const HomeSearch(maxRent: 10000000, limit: 100),
      );
      if (mounted) {
        setState(() {
          mapCatalog = rows;
          mapLoading = false;
          mapError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          mapLoading = false;
          mapError = 'Could not load the map catalog. Try again.';
        });
      }
    }
  }

  bool loading = true;
  String? error;
  String tab = 'Things to do', category = 'All', area = 'Bengaluru';
  @override
  void initState() {
    super.initState();
    if (areaCentres.containsKey(widget.initialArea)) {
      area = widget.initialArea;
    }
    if ([
      'Things to do',
      'Upcoming events',
      'City map',
    ].contains(widget.initialTab)) {
      tab = widget.initialTab;
    }
    load();
    if (tab == 'City map') {
      loadMap();
    }
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final next = await repository.events();
      if (mounted) {
        setState(() {
          events = next;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Events could not load. Try again, or browse the organizer links below.';
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = cityPlaces
        .where((p) => category == 'All' || p.category == category)
        .toList();
    final centre = areaCentres[area];
    if (centre != null) {
      places.sort(
        (a, b) => const Distance()(
          centre,
          a.point,
        ).compareTo(const Distance()(centre, b.point)),
      );
    }
    return PageBody(
      children: [
        const Text(
          'GET TO KNOW YOUR NEW CITY',
          style: TextStyle(
            fontSize: 10,
            color: AltaColors.muted,
            letterSpacing: 1.8,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Find your people.\nFind your Bengaluru.',
          style: TextStyle(
            fontSize: 31,
            fontWeight: FontWeight.w700,
            height: 1.12,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'A little neighbourhood knowledge goes a long way. Discover green spaces, culture and communities around your next home.',
          style: TextStyle(color: AltaColors.muted, height: 1.8),
        ),
        const SizedBox(height: 25),
        WhitePanel(
          child: Wrap(
            spacing: 24,
            runSpacing: 18,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Your home base',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(
                width: 210,
                child: DropdownButtonFormField<String>(
                  initialValue: area,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Neighbourhood'),
                  items: ['Bengaluru', ...areaCentres.keys]
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(s, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => area = v!),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.go('/assistant'),
                icon: const Icon(Icons.auto_awesome_outlined, size: 20),
                label: const Text('Ask Alta about settling in'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final value in ['Things to do', 'Upcoming events', 'City map'])
              ChoiceChip(
                label: Text(value),
                selected: tab == value,
                onSelected: (_) {
                  setState(() => tab = value);
                  if (value == 'City map' &&
                      mapCatalog == null &&
                      !mapLoading) {
                    loadMap();
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (tab == 'City map' && mapLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          ),
        if (tab == 'City map' && mapError != null)
          WhitePanel(
            child: Column(
              children: [
                Text(mapError!),
                TextButton(
                  onPressed: loadMap,
                  child: const Text('Retry map catalog'),
                ),
              ],
            ),
          ),
        if (tab == 'City map' && !mapLoading && mapError == null)
          HomesMap(homes: mapCatalog ?? [], height: 540, showPlaces: true),
        if (tab == 'City map')
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Up to 100 date-matched homes are shown independently of your listing search filters. Exact inventory is rechecked when requesting a stay.',
              style: TextStyle(fontSize: 11, color: AltaColors.muted),
            ),
          ),
        if (tab == 'Things to do') ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final value in ['All', 'Outdoors', 'Culture', 'Food'])
                FilterChip(
                  label: Text(value),
                  selected: category == value,
                  onSelected: (_) => setState(() => category = value),
                ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 1000
                  ? 3
                  : box.maxWidth >= 620
                  ? 2
                  : 1;
              return Wrap(
                spacing: 20,
                runSpacing: 20,
                children: places
                    .map(
                      (place) => SizedBox(
                        width: (box.maxWidth - (columns - 1) * 20) / columns,
                        child: WhitePanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                height: 90,
                                decoration: BoxDecoration(
                                  color: place.category == 'Outdoors'
                                      ? AltaColors.pale
                                      : AltaColors.yellow.withValues(alpha: .5),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  place.category == 'Outdoors'
                                      ? Icons.park_outlined
                                      : place.category == 'Food'
                                      ? Icons.ramen_dining_outlined
                                      : Icons.theater_comedy_outlined,
                                  size: 40,
                                  color: AltaColors.forest,
                                ),
                              ),
                              const SizedBox(height: 17),
                              Text(
                                place.name,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${place.area} · ${place.category}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AltaColors.muted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                place.description,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.7,
                                  color: AltaColors.muted,
                                ),
                              ),
                              if (centre != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  '~${(const Distance()(centre, place.point) / 1000).toStringAsFixed(1)} km straight-line from area centre',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AltaColors.forest,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 17),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    openSource(context, place.source),
                                icon: const Icon(Icons.open_in_new, size: 16),
                                label: const Text('Explore official source'),
                              ),
                              TextButton(
                                onPressed: () => addResourceToCollection(
                                  context,
                                  widget.controller,
                                  place.name,
                                  place: true,
                                ),
                                child: const Text('Save to collection'),
                              ),
                              TextButton(
                                onPressed: () => addResourceToPlan(
                                  context,
                                  widget.controller,
                                  place.name,
                                  'place',
                                  place.name,
                                ),
                                child: const Text('Add to my plan'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text(
            'Distances are approximate straight-line estimates, not commute times. Places are editorial suggestions, not current events. Verify hours, tickets and access with the venue.',
            style: TextStyle(
              fontSize: 11,
              color: AltaColors.muted,
              height: 1.7,
            ),
          ),
        ],
        if (tab == 'Upcoming events') ...[
          const Text(
            'Coming up in the city',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            widget.controller.repository.isDemo
                ? 'Public BIC calendar snapshot checked on 30 Nov 2026. It is not a live ticket feed; expired events are hidden.'
                : 'Source-attributed upcoming events. Refresh time is shown on each card; always confirm with the organizer.',
            style: const TextStyle(
              fontSize: 12,
              color: AltaColors.muted,
              height: 1.8,
            ),
          ),
          if (area != 'Bengaluru')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Events shown city-wide, not necessarily within walking distance of $area.',
                style: const TextStyle(fontSize: 12, color: AltaColors.forest),
              ),
            ),
          const SizedBox(height: 20),
          if (loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: CircularProgressIndicator(),
              ),
            )
          else if (error != null)
            WhitePanel(
              child: Column(
                children: [
                  Text(error!),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: load,
                    child: const Text('Retry events'),
                  ),
                ],
              ),
            )
          else if (events.isEmpty)
            const WhitePanel(
              child: Text(
                'No current events in this feed. Browse Luma, Meetup or the other providers below for their latest listings.',
              ),
            )
          else
            for (final event in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: WhitePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          Pill(event.source, color: AltaColors.yellow),
                          Pill(event.category),
                          if (event.isStale) const Pill('CHECK FOR UPDATES'),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Text(
                        event.title,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${event.when} · ${event.area}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        event.statusNote,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AltaColors.muted,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Last checked: ${dateLabel(event.checkedAt.toUtc().add(const Duration(hours: 5, minutes: 30)))}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AltaColors.muted,
                        ),
                      ),
                      const SizedBox(height: 15),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () => openSource(context, event.url),
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: Text('View on ${event.source}'),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => addResourceToPlan(
                            context,
                            widget.controller,
                            event.title,
                            'event',
                            event.id,
                            when: event.startsAt,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add to my plan (not an RSVP)'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: loading ? null : load,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh available feed data'),
            ),
          ),
        ],
        const SizedBox(height: 32),
        const Text(
          'More ways to find your people',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        const Text(
          'These open the provider’s current Bengaluru discovery page. Registration, ticketing and organizer approval happen there—not inside Alta.',
          style: TextStyle(fontSize: 12, color: AltaColors.muted, height: 1.8),
        ),
        const SizedBox(height: 20),
        for (final provider in eventProviders)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: WhitePanel(
              child: Row(
                children: [
                  const Icon(
                    Icons.local_activity_outlined,
                    color: AltaColors.forest,
                  ),
                  const SizedBox(width: 17),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.$1,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          provider.$2,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AltaColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Browse ${provider.$1}',
                    onPressed: () => openSource(context, provider.$3),
                    icon: const Icon(Icons.open_in_new),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.controller,
    this.initialThreadId,
  });
  final LivingController controller;
  final String? initialThreadId;
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  late final repository = cityRepository(widget.controller);
  final message = TextEditingController();
  final composerFocus = FocusNode();
  final conversationScroll = ScrollController();
  void scrollToLatest() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && conversationScroll.hasClients) {
      conversationScroll.animateTo(
        conversationScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  });
  AudioPlayer? _player;
  AudioPlayer get player => _player ??= AudioPlayer();
  final history = <Map<String, String>>[];
  bool consent = false, busy = false, voiceBusy = false, playing = false;
  String area = 'Bengaluru';
  String? error;
  String? activeThreadId;
  bool restoring = false;
  Future<void> restoreThread() async {
    try {
      final row = await widget.controller.ensureRecord(activeThreadId!);
      if (!mounted) {
        return;
      }
      if (row == null || row.kind != 'thread') {
        error = 'This private conversation is not available.';
        activeThreadId = null;
      } else {
        history.clear();
        history.addAll(
          (row.data['messages'] as List? ?? []).map(
            (v) => Map<String, String>.from(v as Map),
          ),
        );
        final selectedArea = row.data['area'] as String? ?? 'Bengaluru';
        area = areaCentres.containsKey(selectedArea)
            ? selectedArea
            : 'Bengaluru';
      }
    } catch (e) {
      if (mounted) {
        error = friendlyError(e);
      }
    }
    if (mounted) {
      setState(() => restoring = false);
      scrollToLatest();
    }
  }

  Future<void> persist({bool draft = false}) async {
    final old = widget.controller.records
        .where((r) => r.id == activeThreadId && r.kind == 'thread')
        .firstOrNull;
    final transcript = history.length > 20
        ? history.sublist(history.length - 20)
        : history.toList();
    final data = {'messages': transcript, 'area': area, 'draft': draft};
    final first = transcript.firstOrNull?['content'] ?? 'New conversation';
    final next = await widget.controller.saveRecord(
      old == null
          ? FlowRecord.create(
              'thread',
              first.substring(0, first.length.clamp(0, 80)),
              data: data,
            )
          : old.copy(data: data),
    );
    activeThreadId = next.id;
  }

  Future<void> saveDraft() async {
    final text = message.text.trim();
    if (text.isEmpty || text.length > 2000 || busy) {
      return;
    }
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      history.add({'role': 'user', 'content': text});
      await persist(draft: true);
      if (mounted) {
        setState(() => message.clear());
        toast(context, 'Question saved for later. No AI reply was generated.');
        scrollToLatest();
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = friendlyError(e));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  bool get aiEnabled =>
      !widget.controller.repository.isDemo &&
      const bool.fromEnvironment('ENABLE_AI');
  bool get voiceEnabled =>
      aiEnabled && const bool.fromEnvironment('ENABLE_VOICE');
  @override
  void initState() {
    super.initState();
    activeThreadId = widget.initialThreadId;
    if (activeThreadId != null) {
      restoring = true;
      restoreThread();
    }
    if (voiceEnabled) {
      player.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() => playing = false);
        }
      });
    }
  }

  @override
  void dispose() {
    message.dispose();
    composerFocus.dispose();
    conversationScroll.dispose();
    _player?.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = message.text.trim();
    if (text.isEmpty || text.length > 2000 || busy || !consent || !aiEnabled) {
      return;
    }
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    final previous = history.length > 6
        ? history.sublist(history.length - 6)
        : history.toList();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final reply = await repository.ask(text, area, previous);
      if (mounted) {
        setState(() {
          history.addAll([
            {'role': 'user', 'content': text},
            {'role': 'assistant', 'content': reply},
          ]);
          message.clear();
          busy = false;
        });
        scrollToLatest();
      }
      await persist();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  Future<void> speak(String text) async {
    if (voiceBusy || !voiceEnabled) {
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Listen to this answer?'),
        content: const Text(
          'This sends up to 2,000 characters of the answer to ElevenLabs to generate speech. Do not include sensitive information. Voice usage may be billed to Alta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Generate voice'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) {
      return;
    }
    setState(() {
      voiceBusy = true;
      error = null;
    });
    try {
      final audio = await repository.speak(
        text.length > 2000 ? text.substring(0, 2000) : text,
      );
      if (!mounted) {
        return;
      }
      await player.play(BytesSource(audio, mimeType: 'audio/mpeg'));
      if (mounted) {
        setState(() {
          voiceBusy = false;
          playing = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          voiceBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => restoring
      ? const Center(child: CircularProgressIndicator())
      : LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 700;
            final tight = box.maxHeight < 520;
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 18 : 32,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_outlined,
                        color: AltaColors.forest,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Your Bengaluru companion',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'New conversation',
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                history.clear();
                                activeThreadId = null;
                                message.clear();
                                error = null;
                              }),
                        icon: const Icon(Icons.add_comment_outlined, size: 20),
                      ),
                      IconButton(
                        tooltip: 'Open chat history',
                        onPressed: () => context.go('/chats'),
                        icon: const Icon(Icons.history, size: 21),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: conversationScroll,
                    padding: EdgeInsets.fromLTRB(
                      compact ? 18 : 36,
                      12,
                      compact ? 18 : 36,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1050),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (history.isEmpty) ...[
                                    const SizedBox(height: 28),
                                    const Align(
                                      alignment: Alignment.centerLeft,
                                      child: CircleAvatar(
                                        radius: 28,
                                        backgroundColor: AltaColors.yellow,
                                        child: Icon(
                                          Icons.auto_awesome,
                                          color: AltaColors.forest,
                                          size: 26,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      'A new city.\nA place to call yours.',
                                      style: TextStyle(
                                        fontSize: compact ? 30 : 42,
                                        height: 1.12,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -1.5,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Let’s make Bengaluru feel like home. Start with a neighbourhood, a weekend plan, or your next move.',
                                      style: TextStyle(
                                        color: AltaColors.muted,
                                        fontSize: 14,
                                        height: 1.7,
                                      ),
                                    ),
                                    const SizedBox(height: 26),
                                    for (final prompt in [
                                      (
                                        'Find my neighbourhood',
                                        'Help me settle into JP Nagar',
                                        Icons.location_on_outlined,
                                      ),
                                      (
                                        'Plan a Bengaluru weekend',
                                        'What can I do in Bengaluru this weekend?',
                                        Icons.wb_sunny_outlined,
                                      ),
                                      (
                                        'Make sense of my stay',
                                        'Explain the flexible-stay conditions',
                                        Icons.key_outlined,
                                      ),
                                    ])
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        child: Material(
                                          color: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            side: const BorderSide(
                                              color: AltaColors.line,
                                            ),
                                          ),
                                          child: ListTile(
                                            leading: Icon(
                                              prompt.$3,
                                              color: AltaColors.forest,
                                            ),
                                            title: Text(
                                              prompt.$1,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            subtitle: Text(
                                              prompt.$2,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AltaColors.muted,
                                              ),
                                            ),
                                            trailing: const Icon(
                                              Icons.north_east,
                                              size: 17,
                                            ),
                                            onTap: busy
                                                ? null
                                                : () {
                                                    setState(
                                                      () => message.text =
                                                          prompt.$2,
                                                    );
                                                    composerFocus
                                                        .requestFocus();
                                                  },
                                          ),
                                        ),
                                      ),
                                  ],
                                  for (final item in history)
                                    Align(
                                      alignment: item['role'] == 'user'
                                          ? Alignment.centerRight
                                          : Alignment.centerLeft,
                                      child: Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 18,
                                        ),
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: item['role'] == 'user'
                                              ? AltaColors.pale
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['role'] == 'user'
                                                  ? 'YOU'
                                                  : 'ALTA · AI GUIDANCE',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: AltaColors.forest,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            SelectableText(
                                              item['content']!,
                                              style: const TextStyle(
                                                height: 1.7,
                                                fontSize: 14,
                                              ),
                                            ),
                                            if (item['role'] == 'assistant' &&
                                                voiceEnabled)
                                              TextButton.icon(
                                                onPressed: voiceBusy
                                                    ? null
                                                    : () => speak(
                                                        item['content']!,
                                                      ),
                                                icon: const Icon(
                                                  Icons.volume_up_outlined,
                                                ),
                                                label: Text(
                                                  voiceBusy
                                                      ? 'Preparing voice…'
                                                      : 'Listen to this answer',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (busy)
                                    const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Text('Thinking…'),
                                    ),
                                  if (!aiEnabled)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 20),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Pill(
                                            'AI NOT CONNECTED',
                                            color: AltaColors.yellow,
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'No pretend assistant replies.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          const Text(
                                            'You can save questions or explore without AI. Chat requires the configured Supabase/OpenAI integration; usage may be billed. Voice needs an optional licence-approved ElevenLabs account.',
                                            style: TextStyle(
                                              fontSize: 11,
                                              height: 1.6,
                                              color: AltaColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (compact) ...[
                                    const SizedBox(height: 16),
                                    contextCards(),
                                  ],
                                  const SizedBox(height: 18),
                                  const Text(
                                    'AI guidance is not verified availability or an official booking decision. The last 20 messages are private in your Alta workspace (device-local in demo). OpenAI store:false is requested; provider retention policies apply. No microphone recording or automatic booking.',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AltaColors.muted,
                                      height: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!compact) ...[
                              const SizedBox(width: 36),
                              SizedBox(width: 260, child: contextCards()),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (playing)
                  TextButton.icon(
                    onPressed: () async {
                      await player.stop();
                      if (mounted) setState(() => playing = false);
                    },
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop voice'),
                  ),
                // Bounded, independently scrollable composer stays reachable with the keyboard open.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: box.maxHeight * (tight ? .55 : .46),
                  ),
                  child: SingleChildScrollView(
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: AltaColors.line)),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        compact ? 16 : 32,
                        12,
                        compact ? 16 : 32,
                        12,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1000),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!aiEnabled)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    'AI not connected · save a question or browse directly',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AltaColors.muted,
                                    ),
                                  ),
                                ),
                              if (aiEnabled)
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: consent,
                                  onChanged: busy
                                      ? null
                                      : (v) => setState(() => consent = v!),
                                  title: const Text(
                                    'I agree to send messages and my neighbourhood to OpenAI. No IDs, payment details or sensitive data.',
                                    style: TextStyle(fontSize: 11, height: 1.5),
                                  ),
                                ),
                              TextField(
                                controller: message,
                                focusNode: composerFocus,
                                maxLength: 2000,
                                minLines: 1,
                                maxLines: tight ? 2 : 3,
                                decoration: const InputDecoration(
                                  hintText: 'What would help you feel at home?',
                                  counterText: '',
                                  contentPadding: EdgeInsets.all(16),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 175,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: area,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                      ),
                                      items: ['Bengaluru', ...areaCentres.keys]
                                          .map(
                                            (s) => DropdownMenuItem(
                                              value: s,
                                              child: Text(
                                                s,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: busy
                                          ? null
                                          : (v) => setState(() => area = v!),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: busy ? null : saveDraft,
                                    child: const Text(
                                      'Save question for later (no AI call)',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: aiEnabled && consent && !busy
                                        ? send
                                        : null,
                                    icon: const Icon(
                                      Icons.arrow_upward,
                                      size: 18,
                                    ),
                                    label: Text(busy ? 'Thinking…' : 'Send'),
                                  ),
                                ],
                              ),
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    error!,
                                    style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );

  Widget contextCards() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'MAKE IT YOURS',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
          color: AltaColors.muted,
        ),
      ),
      const SizedBox(height: 14),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.asset(
          'assets/images/lantern.jpg',
          height: 155,
          fit: BoxFit.cover,
        ),
      ),
      const SizedBox(height: 14),
      for (final card in [
        (
          '/explore',
          'All homes',
          'Find a furnished place to land',
          Icons.home_outlined,
        ),
        (
          '/city',
          'Explore Bengaluru',
          'Local places, events and community',
          Icons.map_outlined,
        ),
        (
          '/plans',
          'Your move-in plan',
          'Bring the next chapter together',
          Icons.checklist,
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              leading: Icon(card.$4, color: AltaColors.forest, size: 21),
              title: Text(
                card.$2,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              subtitle: Text(
                card.$3,
                style: const TextStyle(fontSize: 10, height: 1.5),
              ),
              onTap: () => context.go(card.$1),
            ),
          ),
        ),
      const Text(
        'Browse directly · not AI recommendations',
        style: TextStyle(fontSize: 10, height: 1.5, color: AltaColors.muted),
      ),
    ],
  );
}
