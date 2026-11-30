import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import '../domain/neighbourhood.dart';
import '../domain/workspace.dart';
import 'homes_map.dart';
import 'screens.dart';
import 'widgets.dart';

DateTime inBengaluru(DateTime value) =>
    value.toUtc().add(const Duration(hours: 5, minutes: 30));

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = '',
  int maxLength = 100,
  bool multiline = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPromptDialog(
    title: title,
    initial: initial,
    hint: hint,
    maxLength: maxLength,
    multiline: multiline,
  ),
);

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.maxLength,
    required this.multiline,
  });
  final String title, initial, hint;
  final int maxLength;
  final bool multiline;
  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final text = TextEditingController(text: widget.initial);
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void close([String? value]) {
    FocusScope.of(context).unfocus();
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 460,
      child: Form(
        key: form,
        child: TextFormField(
          controller: text,
          autofocus: true,
          maxLength: widget.maxLength,
          minLines: widget.multiline ? 3 : 1,
          maxLines: widget.multiline ? 6 : 1,
          decoration: InputDecoration(hintText: widget.hint),
          validator: (v) =>
              (v?.trim().isEmpty ?? true) ? 'Please enter a value.' : null,
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: close, child: const Text('Cancel')),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            close(text.text.trim());
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String message,
) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Continue'),
      ),
    ],
  ),
).then((v) => v ?? false);

Future<void> createWorkspace(
  BuildContext context,
  LivingController c,
  String kind, {
  String? homeId,
  Map<String, dynamic>? initialItem,
}) async {
  if (!await ensureSignedIn(context, c) || !context.mounted) {
    return;
  }
  final name = await askText(
    context,
    kind == 'plan'
        ? 'Name your move-in plan'
        : kind == 'guide'
        ? 'Name your Bengaluru guide'
        : 'Name your collection',
    hint: kind == 'plan'
        ? 'My next Bengaluru chapter'
        : kind == 'guide'
        ? 'A weekend around JP Nagar'
        : 'Homes near work',
  );
  if (name == null || !context.mounted) {
    return;
  }
  final data = <String, dynamic>{
    'summary': '',
    'home_ids': homeId == null ? [] : [homeId],
    'place_ids': <String>[],
    'items': <Map<String, dynamic>>[],
    'layout': 'List',
    'area': c.profile?.data['area'] ?? 'Bengaluru',
  };
  if (kind == 'plan') {
    final template = await confirmAction(
      context,
      'Start with a move-in checklist?',
      'Add six editable planning tasks. These are a personal checklist, not confirmed visits or bookings.',
    );
    data['items'] = template
        ? starterTasks.map((s) => planItem(s)).toList()
        : <Map<String, dynamic>>[];
    if (initialItem != null) {
      (data['items'] as List).add(initialItem);
    }
  }
  try {
    final record = await c.saveRecord(
      FlowRecord.create(kind, name, data: data),
    );
    if (context.mounted) {
      context.go('/workspace/${record.id}');
    }
  } catch (e) {
    if (context.mounted) {
      toast(context, friendlyError(e));
    }
  }
}

Future<void> addResourceToPlan(
  BuildContext context,
  LivingController c,
  String label,
  String type,
  String resourceId, {
  DateTime? when,
}) async {
  if (!await ensureSignedIn(context, c) || !context.mounted) {
    return;
  }
  final plans = c.ofKind('plan');
  if (plans.isEmpty) {
    await createWorkspace(
      context,
      c,
      'plan',
      homeId: type == 'home' || type == 'visit' ? resourceId : null,
      initialItem: planItem(
        label,
        type: type,
        resourceId: resourceId,
        when: when,
      ),
    );
    return;
  }
  final plan = await showDialog<FlowRecord>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Add to a move-in plan'),
      children: [
        for (final p in plans)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, p),
            child: Text(p.name),
          ),
      ],
    ),
  );
  if (plan == null) {
    return;
  }
  try {
    await c.saveRecord(
      plan.copy(
        data: {
          ...plan.data,
          'items': [
            ...plan.items,
            planItem(label, type: type, resourceId: resourceId, when: when),
          ],
        },
      ),
    );
    if (context.mounted) {
      toast(context, 'Added to ${plan.name}. This is not a reservation.');
    }
  } catch (e) {
    if (context.mounted) {
      toast(context, friendlyError(e));
    }
  }
}

Future<void> addResourceToCollection(
  BuildContext context,
  LivingController c,
  String id, {
  bool place = false,
}) async {
  if (!await ensureSignedIn(context, c) || !context.mounted) {
    return;
  }
  final collections = c.ofKind('collection');
  final picked = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Save to a collection'),
      children: [
        for (final record in collections)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, record.id),
            child: Text(record.name),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, 'new'),
          child: const Text('+ Create a collection'),
        ),
      ],
    ),
  );
  if (picked == null || !context.mounted) {
    return;
  }
  if (picked == 'new') {
    final name = await askText(context, 'Name your collection');
    if (name == null) {
      return;
    }
    try {
      await c.saveRecord(
        FlowRecord.create(
          'collection',
          name,
          data: {
            'summary': '',
            'home_ids': place ? [] : [id],
            'place_ids': place ? [id] : [],
          },
        ),
      );
      if (context.mounted) {
        toast(context, 'Saved to $name.');
      }
    } catch (e) {
      if (context.mounted) {
        toast(context, friendlyError(e));
      }
    }
    return;
  }
  final record = (await c.ensureRecord(picked))!;
  final field = place ? 'place_ids' : 'home_ids';
  try {
    await c.saveRecord(
      record.copy(
        data: {
          ...record.data,
          field: (record.ids(field).toSet()..add(id)).toList(),
        },
      ),
    );
    if (context.mounted) {
      toast(context, 'Saved to ${record.name}.');
    }
  } catch (e) {
    if (context.mounted) {
      toast(context, friendlyError(e));
    }
  }
}

class WorkspaceListScreen extends StatelessWidget {
  const WorkspaceListScreen({
    super.key,
    required this.controller,
    required this.kind,
  });
  final LivingController controller;
  final String kind;
  String get title => kind == 'plan'
      ? 'Your next chapter, planned.'
      : kind == 'guide'
      ? 'Your Bengaluru guides.'
      : 'Keep your favourites together.';
  @override
  Widget build(BuildContext context) {
    final records = controller.ofKind(kind);
    return PageBody(
      children: [
        const Text(
          'YOUR ALTA WORKSPACE',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.7,
            color: AltaColors.muted,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          kind == 'plan'
              ? 'Plan visits, track move-in tasks and collect places to explore. Planning never changes your booking status.'
              : kind == 'guide'
              ? 'Build a local list or day-by-day guide with places, homes, notes and source links. Private until you explicitly share a link.'
              : 'Create private, named shortlists of homes and local places. Share a read-only link only when you choose.',
          style: const TextStyle(color: AltaColors.muted, height: 1.8),
        ),
        const SizedBox(height: 23),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: () => createWorkspace(context, controller, kind),
              icon: const Icon(Icons.add),
              label: Text(
                kind == 'plan'
                    ? 'Create move-in plan'
                    : kind == 'guide'
                    ? 'Create a guide'
                    : 'Create collection',
              ),
            ),
            if (kind == 'plan')
              OutlinedButton.icon(
                onPressed: () => context.go('/calendar'),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('My calendar'),
              ),
          ],
        ),
        const SizedBox(height: 25),
        if (records.isEmpty)
          EmptyState(
            icon: kind == 'plan'
                ? Icons.checklist
                : kind == 'guide'
                ? Icons.menu_book_outlined
                : Icons.collections_bookmark_outlined,
            title: 'Start with a little inspiration.',
            message:
                'Create your first ${kind == 'plan' ? 'move-in plan' : kind}. Your changes will be saved in your Alta workspace.',
          ),
        for (final record in records)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Pill('PRIVATE WORKSPACE'),
                  const SizedBox(height: 12),
                  Text(
                    record.name,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    kind == 'collection'
                        ? '${record.homeCount} homes · ${record.placeCount} local places'
                        : '${record.itemCount} items',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AltaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/workspace/${record.id}'),
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Open workspace'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class WorkspaceDetailScreen extends StatefulWidget {
  const WorkspaceDetailScreen({
    super.key,
    required this.controller,
    required this.id,
  });
  final LivingController controller;
  final String id;
  @override
  State<WorkspaceDetailScreen> createState() => _WorkspaceDetailScreenState();
}

class _WorkspaceDetailScreenState extends State<WorkspaceDetailScreen> {
  bool busy = false, preview = false;
  bool resolving = true;
  String? resolutionError;
  @override
  void initState() {
    super.initState();
    resolve();
  }

  Future<void> resolve() async {
    try {
      final r = await widget.controller.ensureRecord(widget.id);
      if (r != null) {
        await widget.controller.hydrateHomes(r.ids('home_ids'));
      }
    } catch (e) {
      resolutionError = friendlyError(e);
    }
    if (mounted) {
      setState(() => resolving = false);
    }
  }

  FlowRecord? get record =>
      widget.controller.records.where((r) => r.id == widget.id).firstOrNull;
  Future<void> run(Future<void> Function() action) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  Future<void> update(Map<String, dynamic> data) => run(() async {
    await widget.controller.saveRecord(record!.copy(data: data));
  });
  Future<void> rename() async {
    final name = await askText(
      context,
      'Rename ${record!.kind}',
      initial: record!.name,
    );
    if (name != null) {
      await run(() async {
        await widget.controller.saveRecord(record!.copy(name: name));
      });
    }
  }

  Future<void> editSummary() async {
    final summary = await askText(
      context,
      'Edit overview',
      initial: record!.data['summary'] as String? ?? '',
      maxLength: 2000,
      multiline: true,
    );
    if (summary != null) {
      await update({...record!.data, 'summary': summary});
    }
  }

  Future<void> addItems() async {
    final next = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => PlanItemDialog(
        controller: widget.controller,
        guide: record!.kind == 'guide',
      ),
    );
    if (next != null) {
      await update({
        ...record!.data,
        'items': [...record!.items, next],
      });
    }
  }

  Future<void> editItem(int index) async {
    final original = record!.items[index];
    final next = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => PlanItemDialog(
        controller: widget.controller,
        guide: record!.kind == 'guide',
        initial: original,
      ),
    );
    if (next != null) {
      final items = record!.items;
      items[index] = next;
      await update({...record!.data, 'items': items});
    }
  }

  Future<void> removeItem(int index) async {
    if (!await confirmAction(
      context,
      'Remove this item?',
      'Only your personal planning item is removed. No booking will change.',
    )) {
      return;
    }
    final previous = record!.items;
    final removed = previous[index];
    final items = List<Map<String, dynamic>>.from(previous)..removeAt(index);
    await update({...record!.data, 'items': items});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Item removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              final current = record;
              if (current == null) {
                return;
              }
              final next = current.items;
              next.insert(index.clamp(0, next.length), removed);
              update({...current.data, 'items': next});
            },
          ),
        ),
      );
    }
  }

  Future<void> reorder(int from, int to) async {
    final items = record!.items;
    if (to < 0 || to >= items.length) {
      return;
    }
    final item = items.removeAt(from);
    items.insert(to, item);
    await update({...record!.data, 'items': items});
  }

  Future<void> pickResources() async {
    final next = await showDialog<Map<String, List<String>>>(
      context: context,
      builder: (_) => ResourcePicker(
        controller: widget.controller,
        homeIds: record!.ids('home_ids'),
        placeIds: record!.ids('place_ids'),
      ),
    );
    if (next != null) {
      await update({...record!.data, ...next});
    }
  }

  Future<void> share() async {
    if (!await confirmAction(
      context,
      'Share a read-only link?',
      'Anyone with this link can read this collection or guide, including its title, notes and selected resources. Do not include sensitive information. Bookings, documents and your private profile are not shared.',
    )) {
      return;
    }
    await run(() async {
      const configured = String.fromEnvironment('PUBLIC_APP_URL');
      final base = configured.isNotEmpty
          ? configured
          : ['http', 'https'].contains(Uri.base.scheme)
          ? Uri.base.origin + Uri.base.path
          : '';
      if (base.isEmpty) {
        throw StateError(
          'Set PUBLIC_APP_URL to your hosted app before sharing from a mobile device.',
        );
      }
      final token = await widget.controller.workspace.share(record!);
      final link = '${base.replaceAll(RegExp(r'/$'), '')}/#/share/$token';
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Read-only link copied'),
            content: SelectableText(link),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    });
  }

  Future<void> export() async {
    final value = exportPlanCalendar(record!);
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Calendar export copied'),
          content: const Text(
            'Paste this iCalendar text into a .ics file and import it into your calendar. Only scheduled planning items are exported, each as a one-hour placeholder. No external calendar account is connected.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = record;
    if (resolving) {
      return const Center(child: CircularProgressIndicator());
    }
    if (resolutionError != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Could not load this workspace.',
        message: resolutionError!,
        action: OutlinedButton(onPressed: resolve, child: const Text('Retry')),
      );
    }
    if (r == null) {
      return EmptyState(
        icon: Icons.folder_off_outlined,
        title: 'Workspace not found.',
        message: 'Sign in to the owner account or refresh your workspace.',
        action: OutlinedButton(
          onPressed: widget.controller.reload,
          child: const Text('Refresh'),
        ),
      );
    }
    final homeIds = r.ids('home_ids');
    final selectedHomes = widget.controller.referenceHomes
        .where((h) => homeIds.contains(h.id))
        .toList();
    final selectedPlaces = cityPlaces
        .where((p) => r.ids('place_ids').contains(p.name))
        .toList();
    final cover = findHome(
      widget.controller,
      r.data['cover_home_id'] as String? ?? '',
    );
    return PageBody(
      maxWidth: 1100,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go(
              r.kind == 'plan'
                  ? '/plans'
                  : r.kind == 'guide'
                  ? '/guides'
                  : '/collections',
            ),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to workspace'),
          ),
        ),
        const SizedBox(height: 15),
        Text(
          r.name,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            const Pill('PRIVATE BY DEFAULT'),
            Pill(r.kind.toUpperCase()),
            if (widget.controller.repository.isDemo) const Pill('LOCAL DEMO'),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (!preview)
              OutlinedButton.icon(
                onPressed: busy ? null : rename,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Rename'),
              ),
            if (!preview)
              OutlinedButton(
                onPressed: busy ? null : editSummary,
                child: const Text('Edit overview'),
              ),
            OutlinedButton(
              onPressed: () => setState(() => preview = !preview),
              child: Text(preview ? 'Back to editor' : 'Preview'),
            ),
            if (r.kind != 'plan')
              OutlinedButton.icon(
                onPressed: busy ? null : share,
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share link'),
              ),
            if (r.kind != 'plan')
              TextButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await widget.controller.workspace.revokeShare(r);
                        if (mounted) {
                          toast(
                            this.context,
                            'Any shared link is now revoked.',
                          );
                        }
                      }),
                child: const Text('Revoke shared link'),
              ),
            if (r.kind == 'plan')
              OutlinedButton.icon(
                onPressed: export,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: const Text('Export calendar'),
              ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      if (await confirmAction(
                        context,
                        'Delete ${r.kind}?',
                        'This deletes the personal workspace and revokes its shared links. It does not cancel any stay.',
                      )) {
                        await widget.controller.deleteRecord(r);
                        if (mounted) {
                          this.context.go(
                            r.kind == 'plan'
                                ? '/plans'
                                : r.kind == 'guide'
                                ? '/guides'
                                : '/collections',
                          );
                        }
                      }
                    }),
              child: const Text('Delete'),
            ),
          ],
        ),
        const SizedBox(height: 23),
        if (busy) const LinearProgressIndicator(),
        if (cover != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: HomePhoto(home: cover, height: 250),
          ),
          const SizedBox(height: 20),
        ],
        if ((r.data['summary'] as String? ?? '').isNotEmpty) ...[
          Text(
            r.data['summary'] as String,
            style: const TextStyle(height: 1.8, color: AltaColors.muted),
          ),
          const SizedBox(height: 25),
        ],
        if (r.kind == 'guide' && !preview) ...[
          DropdownButtonFormField<String>(
            initialValue: r.data['layout'] as String? ?? 'List',
            decoration: const InputDecoration(labelText: 'Guide layout'),
            items: [
              'List',
              'Day by day',
              'Categorized',
            ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: busy ? null : (v) => update({...r.data, 'layout': v}),
          ),
          const SizedBox(height: 15),
          DropdownButtonFormField<String>(
            initialValue: cover?.id,
            decoration: const InputDecoration(
              labelText: 'Cover photo (Alta-owned property photo)',
            ),
            items: widget.controller.homes
                .map((h) => DropdownMenuItem(value: h.id, child: Text(h.name)))
                .toList(),
            onChanged: busy
                ? null
                : (v) => update({...r.data, 'cover_home_id': v}),
          ),
          const SizedBox(height: 24),
        ],
        if (r.kind == 'collection') ...[
          if (!preview)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: busy ? null : pickResources,
                icon: const Icon(Icons.add),
                label: const Text('Add / remove homes and places'),
              ),
            ),
          const SizedBox(height: 20),
          for (final home in selectedHomes)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: WhitePanel(
                child: Row(
                  children: [
                    SizedBox(
                      width: 80,
                      height: 80,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: HomePhoto(home: home),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            home.name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '${home.area} · ${money(home.monthlyRent)} / month',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'View ${home.name}',
                      onPressed: () => context.go('/homes/${home.id}'),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ],
                ),
              ),
            ),
          for (final place in selectedPlaces)
            Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: WhitePanel(
                child: Row(
                  children: [
                    const Icon(Icons.local_activity_outlined),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Text(
                        place.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Open official source',
                      onPressed: () => openSource(context, place.source),
                      icon: const Icon(Icons.open_in_new),
                    ),
                  ],
                ),
              ),
            ),
          if (selectedHomes.isNotEmpty)
            HomesMap(homes: selectedHomes, height: 350),
          if (selectedHomes.length != homeIds.length)
            const Text(
              'Some homes are no longer in the current published catalog.',
              style: TextStyle(fontSize: 12, color: AltaColors.muted),
            ),
        ] else ...[
          if (!preview)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: busy ? null : addItems,
                icon: const Icon(Icons.add),
                label: Text(
                  r.kind == 'guide' ? 'Add guide block' : 'Add planning item',
                ),
              ),
            ),
          const SizedBox(height: 20),
          if (r.items.isEmpty)
            const EmptyState(
              icon: Icons.notes_outlined,
              title: 'Make it your own.',
              message: 'Add a place, visit, task, source link or a note to get started.',
            ),
          for (var i = 0; i < r.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: WhitePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (r.kind == 'guide' && r.data['layout'] == 'Day by day')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Pill('DAY ${r.items[i]['day'] ?? 1}'),
                      ),
                    if (r.kind == 'guide' && r.data['layout'] == 'Categorized')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Pill(r.items[i]['type'] as String),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (r.kind == 'plan')
                          Checkbox(
                            value: r.items[i]['done'] as bool? ?? false,
                            onChanged: preview || busy
                                ? null
                                : (v) {
                                    final items = r.items;
                                    items[i] = {...items[i], 'done': v};
                                    update({...r.data, 'items': items});
                                  },
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.items[i]['label'] as String,
                                style: TextStyle(
                                  fontSize: r.items[i]['type'] == 'Heading'
                                      ? 25
                                      : 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (r.items[i]['when'] != null) ...[
                                const SizedBox(height: 7),
                                Text(
                                  '${dateLabel(inBengaluru(DateTime.parse(r.items[i]['when'] as String)))} · ${inBengaluru(DateTime.parse(r.items[i]['when'] as String)).hour.toString().padLeft(2, '0')}:${inBengaluru(DateTime.parse(r.items[i]['when'] as String)).minute.toString().padLeft(2, '0')} IST',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AltaColors.forest,
                                  ),
                                ),
                              ],
                              if ((r.items[i]['note'] as String? ?? '')
                                  .isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  r.items[i]['note'] as String,
                                  style: const TextStyle(
                                    height: 1.7,
                                    color: AltaColors.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (r.items[i]['url'] != null && r.items[i]['url'] != '')
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              openSource(context, r.items[i]['url'] as String),
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Open source link'),
                        ),
                      ),
                    if (!preview) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 5,
                        children: [
                          TextButton(
                            onPressed: busy ? null : () => editItem(i),
                            child: const Text('Edit / schedule'),
                          ),
                          IconButton(
                            tooltip: 'Move earlier',
                            onPressed: busy || i == 0
                                ? null
                                : () => reorder(i, i - 1),
                            icon: const Icon(Icons.arrow_upward, size: 19),
                          ),
                          IconButton(
                            tooltip: 'Move later',
                            onPressed: busy || i == r.items.length - 1
                                ? null
                                : () => reorder(i, i + 1),
                            icon: const Icon(Icons.arrow_downward, size: 19),
                          ),
                          TextButton(
                            onPressed: busy ? null : () => removeItem(i),
                            child: const Text('Remove'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 20),
        const Text(
          'Workspace notes and scheduled visits are personal planning records, not confirmation of availability, appointments or payments.',
          style: TextStyle(fontSize: 11, color: AltaColors.muted, height: 1.7),
        ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class ResourcePicker extends StatefulWidget {
  const ResourcePicker({
    super.key,
    required this.controller,
    required this.homeIds,
    required this.placeIds,
  });
  final LivingController controller;
  final List<String> homeIds, placeIds;
  @override
  State<ResourcePicker> createState() => _ResourcePickerState();
}

class _ResourcePickerState extends State<ResourcePicker> {
  late final homes = widget.homeIds.toSet(), places = widget.placeIds.toSet();
  String search = '';
  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 540,
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'Choose homes and places',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search homes or local places',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => search = v.toLowerCase()),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: ListView(
                  children: [
                    for (final home in widget.controller.referenceHomes.where(
                      (h) =>
                          '${h.name} ${h.area}'.toLowerCase().contains(search),
                    ))
                      CheckboxListTile(
                        value: homes.contains(home.id),
                        title: Text(home.name),
                        subtitle: Text(home.area),
                        onChanged: (v) => setState(
                          () => v! ? homes.add(home.id) : homes.remove(home.id),
                        ),
                      ),
                    for (final place in cityPlaces.where(
                      (p) => p.name.toLowerCase().contains(search),
                    ))
                      CheckboxListTile(
                        value: places.contains(place.name),
                        title: Text(place.name),
                        subtitle: Text(place.category),
                        onChanged: (v) => setState(
                          () => v!
                              ? places.add(place.name)
                              : places.remove(place.name),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'home_ids': homes.toList(),
                'place_ids': places.toList(),
              }),
              child: const Text('Save selection'),
            ),
          ],
        ),
      ),
    ),
  );
}

class PlanItemDialog extends StatefulWidget {
  const PlanItemDialog({
    super.key,
    required this.controller,
    this.guide = false,
    this.initial,
  });
  final LivingController controller;
  final bool guide;
  final Map<String, dynamic>? initial;
  @override
  State<PlanItemDialog> createState() => _PlanItemDialogState();
}

class _PlanItemDialogState extends State<PlanItemDialog> {
  final form = GlobalKey<FormState>();
  late final label = TextEditingController(
    text: widget.initial?['label'] as String? ?? '',
  );
  late final note = TextEditingController(
        text: widget.initial?['note'] as String? ?? '',
      ),
      url = TextEditingController(
        text: widget.initial?['url'] as String? ?? '',
      );
  late String type =
      widget.initial?['type'] as String? ?? (widget.guide ? 'Note' : 'task');
  late int day = (widget.initial?['day'] as num?)?.toInt() ?? 1;
  late DateTime? when = DateTime.tryParse(
    widget.initial?['when'] as String? ?? '',
  );
  String? resourceId;
  @override
  void dispose() {
    label.dispose();
    note.dispose();
    url.dispose();
    super.dispose();
  }

  Future<void> schedule() async {
    final date = await showDatePicker(
      context: context,
      initialDate: when == null ? widget.controller.start : inBengaluru(when!),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (date == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time != null && mounted) {
      setState(
        () => when = DateTime.utc(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ).subtract(const Duration(hours: 5, minutes: 30)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Add an item' : 'Edit item'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Type'),
                items:
                    (widget.guide
                            ? guideBlockTypes
                            : [
                                'task',
                                'visit',
                                'event',
                                'place',
                                'home',
                                'custom',
                              ])
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                onChanged: (v) => setState(() => type = v!),
              ),
              const SizedBox(height: 16),
              if (type.toLowerCase() == 'home') ...[
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Home'),
                  items: widget.controller.referenceHomes
                      .map(
                        (h) =>
                            DropdownMenuItem(value: h.id, child: Text(h.name)),
                      )
                      .toList(),
                  onChanged: (v) {
                    resourceId = v;
                    label.text = widget.controller.referenceHomes
                        .firstWhere((h) => h.id == v)
                        .name;
                  },
                ),
                const SizedBox(height: 16),
              ],
              if (type.toLowerCase() == 'place') ...[
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Local place'),
                  items: cityPlaces
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.name,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  isExpanded: true,
                  onChanged: (v) {
                    resourceId = v;
                    final p = cityPlaces.firstWhere((p) => p.name == v);
                    label.text = p.name;
                    url.text = p.source;
                  },
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: label,
                maxLength: 150,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Enter a title.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: note,
                maxLength: 2000,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: type == 'Quote'
                      ? 'Quote and attribution'
                      : 'Notes / description',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: url,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Source link (optional HTTPS)',
                ),
                validator: (v) =>
                    v == null ||
                        v.trim().isEmpty ||
                        Uri.tryParse(v.trim())?.scheme == 'https'
                    ? null
                    : 'Use an HTTPS source URL.',
              ),
              const SizedBox(height: 12),
              if (widget.guide)
                DropdownButtonFormField<int>(
                  initialValue: day,
                  decoration: const InputDecoration(labelText: 'Guide day'),
                  items: List.generate(
                    14,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text('Day ${i + 1}'),
                    ),
                  ),
                  onChanged: (v) => day = v!,
                ),
              if (!widget.guide)
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: schedule,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(
                        when == null
                            ? 'Schedule (IST)'
                            : dateLabel(inBengaluru(when!)),
                      ),
                    ),
                    if (when != null)
                      TextButton(
                        onPressed: () => setState(() => when = null),
                        child: const Text('Clear time'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, {
              ...planItem(
                label.text.trim(),
                type: type,
                resourceId: resourceId,
                when: when,
                note: note.text.trim(),
              ),
              'id': widget.initial?['id'] ?? newFlowId(),
              'done': widget.initial?['done'] ?? false,
              'url': url.text.trim(),
              'day': day,
            });
          }
        },
        child: const Text('Save item'),
      ),
    ],
  );
}

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late final name = TextEditingController(
    text: widget.controller.profile?.name ?? '',
  );
  late String area =
      widget.controller.profile?.data['area'] as String? ?? 'JP Nagar';
  late String tone =
      widget.controller.profile?.data['tone'] as String? ?? 'Neutral';
  late double budget =
      (widget.controller.profile?.data['budget'] as num?)?.toDouble() ?? 75000;
  late final interests =
      widget.controller.profile?.ids('interests').toSet() ?? <String>{};
  int step = 0;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final old = widget.controller.profile;
      final data = {
        ...old?.data ?? {},
        'area': area,
        'budget': budget,
        'tone': tone,
        'interests': interests.toList(),
        'onboarding_complete': true,
      };
      await widget.controller.saveRecord(
        old == null
            ? FlowRecord.create('profile', name.text.trim(), data: data)
            : old.copy(name: name.text.trim(), data: data),
      );
      if (mounted) {
        context.go('/explore');
        toast(context, 'Living preferences saved. You can edit them anytime.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PageBody(
    maxWidth: 960,
    children: [
      const Pill('MAKE ALTA MORE YOU', color: AltaColors.yellow),
      const SizedBox(height: 22),
      const Text(
        'Let’s find your kind of living.',
        style: TextStyle(
          fontSize: 35,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'A few optional preferences help you find homes and things to do. No identity documents or exact home/work address are required.',
        style: TextStyle(color: AltaColors.muted, height: 1.8),
      ),
      const SizedBox(height: 26),
      LinearProgressIndicator(value: (step + 1) / 4),
      const SizedBox(height: 26),
      WhitePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                '01  A little introduction',
                '02  Your neighbourhood and budget',
                '03  What makes you feel at home?',
                '04  Your next chapter',
              ][step],
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 24),
            if (step == 0)
              TextField(
                controller: name,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'What should we call you?',
                  hintText: 'First name or preferred name',
                ),
              ),
            if (step == 1) ...[
              DropdownButtonFormField<String>(
                initialValue: area,
                decoration: const InputDecoration(labelText: 'Preferred area'),
                items: areaCentres.keys
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => area = v!),
              ),
              const SizedBox(height: 24),
              Text('Monthly budget: ${money(budget)}'),
              Slider(
                value: budget.clamp(35000, 100000),
                min: 35000,
                max: 100000,
                divisions: 13,
                label: money(budget),
                onChanged: (v) => setState(() => budget = v),
              ),
              const Text(
                'Private-room and entire-home prices are different. Final availability and terms are checked for your exact dates.',
                style: TextStyle(
                  fontSize: 12,
                  color: AltaColors.muted,
                  height: 1.7,
                ),
              ),
            ],
            if (step == 2) ...[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: onboardingInterests
                    .map(
                      (s) => FilterChip(
                        label: Text(s),
                        selected: interests.contains(s),
                        onSelected: (v) => setState(
                          () => v ? interests.add(s) : interests.remove(s),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                initialValue: tone,
                decoration: const InputDecoration(labelText: 'Assistant style'),
                items: ['Neutral', 'Casual', 'Professional']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => tone = v!),
              ),
              const SizedBox(height: 12),
              const Text(
                'A style preference—not a connection to an AI provider. Voice is optional and configured separately.',
                style: TextStyle(
                  fontSize: 12,
                  color: AltaColors.muted,
                  height: 1.7,
                ),
              ),
            ],
            if (step == 3) ...[
              Text(
                'Hi ${name.text.trim()}.',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text('$area · up to ${money(budget)} / month'),
              const SizedBox(height: 14),
              Text(
                interests.isEmpty
                    ? 'Keep discovering your interests.'
                    : interests.join(' · '),
              ),
              const SizedBox(height: 14),
              const Text(
                'You’re in control. Search, compare, plan, then request your stay. Your preferences do not commit you to a booking.',
                style: TextStyle(height: 1.8, color: AltaColors.muted),
              ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 28),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (step > 0)
                  OutlinedButton(
                    onPressed: busy ? null : () => setState(() => step--),
                    child: const Text('Back'),
                  ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () {
                          if (name.text.trim().isEmpty) {
                            toast(
                              context,
                              'Enter a preferred name to continue.',
                            );
                            return;
                          }
                          if (step < 3) {
                            setState(() => step++);
                          } else {
                            finish();
                          }
                        },
                  child: Text(
                    busy
                        ? 'Saving…'
                        : step == 3
                        ? 'Save living preferences'
                        : 'Continue',
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : () => context.go('/explore'),
                  child: const Text('Skip for now'),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 25),
    ],
  );
}

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final selected = <String>{};
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shortlist =
        widget.controller.savedHomes
            .where((h) => widget.controller.saved.contains(h.id))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    selected.retainAll(shortlist.map((h) => h.id).toSet());
    final matches = shortlist
        .where(
          (h) => '${h.name} ${h.area} ${h.unitType}'.toLowerCase().contains(
            search.text.trim().toLowerCase(),
          ),
        )
        .toList();
    final homes = shortlist.where((h) => selected.contains(h.id)).toList();
    return PageBody(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/saved'),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Back to Saved Homes'),
          ),
        ),
        const SizedBox(height: 12),
        const Pill('SAVED HOMES · COMPARE', color: AltaColors.pale),
        const SizedBox(height: 16),
        const Text(
          'A little clarity before you commit.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        const Text(
          'Choose up to three homes from your saved shortlist. Rent is labelled by room or entire home; terms and deposits are shown separately. Removing a saved home removes it from comparison.',
          style: TextStyle(height: 1.8, color: AltaColors.muted),
        ),
        const SizedBox(height: 24),
        if (shortlist.isNotEmpty)
          WhitePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${shortlist.length} saved homes · ${selected.length} of 3 selected',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (selected.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(selected.clear),
                        child: const Text('Clear selection'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search your saved homes',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear shortlist search',
                            onPressed: () => setState(search.clear),
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (matches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No saved homes match this search.'),
                  )
                else
                  SizedBox(
                    height: (matches.length * 80.0).clamp(80.0, 280.0),
                    child: ListView.builder(
                      itemCount: matches.length,
                      itemExtent: 80,
                      itemBuilder: (context, i) {
                        final h = matches[i];
                        final checked = selected.contains(h.id);
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: checked,
                          onChanged: !checked && selected.length == 3
                              ? null
                              : (v) => setState(() {
                                  v == true
                                      ? selected.add(h.id)
                                      : selected.remove(h.id);
                                }),
                          title: Text(
                            h.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${h.area} · ${h.unitType} · ${money(h.monthlyRent)}/month',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          secondary: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: SizedBox(
                              width: 54,
                              height: 54,
                              child: HomePhoto(home: h),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Only saved homes appear here. Select up to three; deselect one to choose another.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AltaColors.muted,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 25),
        if (homes.isEmpty)
          EmptyState(
            icon: Icons.compare_arrows,
            title: shortlist.isEmpty
                ? 'Save a few homes first.'
                : 'Choose from your shortlist.',
            message: shortlist.isEmpty
                ? 'Tap the heart on homes you like, then return to Saved Homes to compare them.'
                : 'Select two or three saved homes above for a side-by-side comparison.',
            action: shortlist.isEmpty
                ? OutlinedButton(
                    onPressed: () => context.go('/explore'),
                    child: const Text('Explore homes'),
                  )
                : null,
          ),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 20,
            runSpacing: 20,
            children: homes
                .map(
                  (h) => SizedBox(
                    width: box.maxWidth < 700
                        ? box.maxWidth
                        : (box.maxWidth - 20 * (homes.length - 1)) /
                              homes.length,
                    child: WhitePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: HomePhoto(home: h, height: 190),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            h.name,
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text('${h.area} · ${h.unitType}'),
                          const SizedBox(height: 15),
                          PriceRow('Starting monthly rent', h.monthlyRent),
                          PriceRow(
                            h.rules.isDraft
                                ? 'Draft deposit'
                                : 'Deposit reference',
                            h.monthlyRent * h.rules.depositMonths,
                          ),
                          const Divider(),
                          Text(
                            'Minimum stay: ${h.rules.minimumNights} nights\nNotice: ${h.rules.noticeDays} days\n${h.bedrooms} BHK · ${h.squareFeet} sq ft',
                            style: const TextStyle(height: 2),
                          ),
                          const SizedBox(height: 14),
                          Pill(
                            h.availableUnits > 0
                                ? 'Available for selected dates'
                                : 'Unavailable for selected dates',
                          ),
                          const SizedBox(height: 14),
                          Text(
                            h.rules.cancellation,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.7,
                              color: AltaColors.muted,
                            ),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton(
                            onPressed: () => context.go('/homes/${h.id}'),
                            child: const Text('View home and terms'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime selected = dateOnly(DateTime.now());
  late DateTime month = DateTime.utc(selected.year, selected.month);
  String view = 'Month';
  List<Map<String, dynamic>> get entries => [
    for (final booking in widget.controller.bookings.where(
      (b) => ['pending', 'confirmed'].contains(b.status),
    ))
      {
        'date': booking.start,
        'label':
            '${booking.homeName}: ${booking.status == 'confirmed' ? 'confirmed move-in' : 'requested move-in'}',
        'route': '/stays',
      },
    for (final plan in widget.controller.ofKind('plan'))
      for (final item in plan.items.where((i) => i['when'] != null))
        {
          'date': dateOnly(inBengaluru(DateTime.parse(item['when'] as String))),
          'label': '${item['label']} · personal plan',
          'route': '/workspace/${plan.id}',
        },
  ];
  @override
  Widget build(BuildContext context) {
    final rows = entries
        .where((e) => dateOnly(e['date'] as DateTime) == selected)
        .toList();
    final first = month.subtract(Duration(days: month.weekday % 7));
    return PageBody(
      maxWidth: 1100,
      children: [
        const Text(
          'Your next chapter, on the calendar.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'Personal plans and requested/confirmed move-ins. Calendar entries never change availability or confirm an appointment.',
          style: TextStyle(color: AltaColors.muted, height: 1.8),
        ),
        const SizedBox(height: 23),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(
                () => month = DateTime.utc(month.year, month.month - 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${month.year} · ${month.month.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => setState(
                () => month = DateTime.utc(month.year, month.month + 1),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
            ChoiceChip(
              label: const Text('Month'),
              selected: view == 'Month',
              onSelected: (_) => setState(() => view = 'Month'),
            ),
            ChoiceChip(
              label: const Text('Agenda'),
              selected: view == 'Agenda',
              onSelected: (_) => setState(() => view = 'Agenda'),
            ),
            OutlinedButton(
              onPressed: () => context.go('/plans'),
              child: const Text('Manage plans'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (view == 'Month')
          WhitePanel(
            child: Column(
              children: [
                Row(
                  children: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                      .map(
                        (s) => Expanded(
                          child: Center(
                            child: Text(
                              s,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 42,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisExtent: 62,
                  ),
                  itemBuilder: (context, index) {
                    final date = first.add(Duration(days: index));
                    final count = entries
                        .where((e) => dateOnly(e['date'] as DateTime) == date)
                        .length;
                    return Semantics(
                      button: true,
                      label: '${dateLabel(date)}, $count planned entries',
                      child: InkWell(
                        onTap: () => setState(() => selected = date),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          margin: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: selected == date
                                ? AltaColors.yellow
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${date.day}',
                                style: TextStyle(
                                  color: date.month == month.month
                                      ? AltaColors.ink
                                      : AltaColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (count > 0)
                                Text(
                                  '● $count',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: AltaColors.forest,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        if (view == 'Month') ...[
          Text(
            dateLabel(selected),
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          if (rows.isEmpty)
            const WhitePanel(
              child: Text(
                'No entries on this day. Add a visit or task from a move-in plan.',
              ),
            ),
          for (final entry in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: WhitePanel(
                child: Row(
                  children: [
                    Expanded(child: Text(entry['label'] as String)),
                    IconButton(
                      tooltip: 'Open planning entry',
                      onPressed: () => context.go(entry['route'] as String),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ],
                ),
              ),
            ),
        ] else ...[
          for (final entry
              in entries..sort(
                (a, b) =>
                    (a['date'] as DateTime).compareTo(b['date'] as DateTime),
              ))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: WhitePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      dateLabel(entry['date'] as DateTime),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AltaColors.forest,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      entry['label'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => context.go(entry['route'] as String),
                        child: const Text('Open entry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (entries.isEmpty)
            const EmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'Room for a new plan.',
              message: 'Scheduled visits and move-ins will appear here.',
            ),
        ],
        const SizedBox(height: 25),
      ],
    );
  }
}

class SharedWorkspaceScreen extends StatefulWidget {
  const SharedWorkspaceScreen({
    super.key,
    required this.controller,
    required this.token,
  });
  final LivingController controller;
  final String token;
  @override
  State<SharedWorkspaceScreen> createState() => _SharedWorkspaceScreenState();
}

class _SharedWorkspaceScreenState extends State<SharedWorkspaceScreen> {
  FlowRecord? record;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final next = await widget.controller.workspace.shared(widget.token);
      if (next != null) {
        await widget.controller.hydrateHomes(next.ids('home_ids'));
      }
      if (mounted) {
        setState(() {
          record = next;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'The shared workspace could not load.';
          loading = false;
        });
      }
    }
  }

  Future<void> copy() async {
    if (!await ensureSignedIn(context, widget.controller) ||
        !mounted ||
        record == null) {
      return;
    }
    try {
      final next = await widget.controller.saveRecord(
        FlowRecord.create(
          record!.kind,
          'Copy of ${record!.name}'.substring(
            0,
            (record!.name.length + 8).clamp(0, 100),
          ),
          data: jsonDecode(jsonEncode(record!.data)) as Map<String, dynamic>,
        ),
      );
      if (mounted) {
        context.go('/workspace/${next.id}');
      }
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (record == null) {
      return EmptyState(
        icon: Icons.link_off,
        title: 'This link is not available.',
        message: error ?? 'It may be revoked, deleted, or require a connected Supabase project.',
        action: OutlinedButton(
          onPressed: () => context.go('/explore'),
          child: const Text('Explore Alta'),
        ),
      );
    }
    final r = record!;
    return PageBody(
      maxWidth: 1000,
      children: [
        const Pill('SHARED · READ ONLY', color: AltaColors.yellow),
        const SizedBox(height: 22),
        Text(
          r.name,
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Text(
          r.data['summary'] as String? ?? '',
          style: const TextStyle(height: 1.8),
        ),
        const SizedBox(height: 22),
        for (final h in widget.controller.referenceHomes.where(
          (h) => r.ids('home_ids').contains(h.id),
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: HomeCard(home: h, controller: widget.controller),
          ),
        for (final name in r.ids('place_ids'))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: WhitePanel(child: Text(name)),
          ),
        for (final item in r.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item['label'] as String,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item['note'] as String? ?? '',
                    style: const TextStyle(height: 1.8),
                  ),
                  if ((item['url'] as String? ?? '').isNotEmpty)
                    TextButton(
                      onPressed: () =>
                          openSource(context, item['url'] as String),
                      child: const Text('Open source link'),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 23),
        FilledButton(onPressed: copy, child: const Text('Save a private copy')),
        const SizedBox(height: 15),
        const Text(
          'This link does not expose the owner’s bookings, documents, private profile or chats.',
          style: TextStyle(fontSize: 11, color: AltaColors.muted),
        ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class UpdatesScreen extends StatefulWidget {
  const UpdatesScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends State<UpdatesScreen> {
  bool unreadOnly = false;
  Future<void> mark(String id) async {
    try {
      await widget.controller.workspace.markNotification(id);
      await widget.controller.reload();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.controller.notifications
        .where((n) => !unreadOnly || n['read_at'] == null)
        .toList();
    return PageBody(
      maxWidth: 1000,
      children: [
        const Text(
          'Your Alta updates.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'Actual request status changes—not simulated availability alerts. Email and push notifications are not connected yet.',
          style: TextStyle(color: AltaColors.muted, height: 1.8),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Unread only'),
            selected: unreadOnly,
            onSelected: (v) => setState(() => unreadOnly = v),
          ),
        ),
        const SizedBox(height: 20),
        for (final n in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (n['read_at'] == null)
                    const Pill('NEW', color: AltaColors.yellow),
                  const SizedBox(height: 10),
                  Text(
                    n['title'] as String,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    n['message'] as String,
                    style: const TextStyle(height: 1.7),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: () => context.go('/stays'),
                        child: const Text('View my stays'),
                      ),
                      if (n['read_at'] == null)
                        TextButton(
                          onPressed: () => mark(n['id'] as String),
                          child: const Text('Mark as read'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (rows.isEmpty)
          const EmptyState(
            icon: Icons.notifications_none,
            title: 'All quiet for now.',
            message: 'Your booking-request updates will appear here.',
          ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    this.recovery = false,
  });
  final LivingController controller;
  final bool recovery;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> password() async {
    await showDialog<void>(
      context: context,
      builder: (_) => PasswordDialog(controller: widget.controller),
    );
  }

  Future<void> request(String category) async {
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    final message = await askText(
      context,
      category == 'Account deletion'
          ? 'Request account deletion'
          : 'Tell Alta what you need',
      hint: 'Give a little context. Do not include sensitive IDs or card information.',
      maxLength: 2000,
      multiline: true,
    );
    if (message == null) {
      return;
    }
    try {
      await widget.controller.saveRecord(
        FlowRecord.create(
          'service_request',
          category,
          data: {
            'message': message,
            'status': 'pending',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          },
        ),
      );
      if (mounted) {
        toast(
          context,
          widget.controller.repository.isDemo
              ? 'Request saved locally. Nothing sent to Alta.'
              : 'Request recorded for operator review; no email was sent.',
        );
      }
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.repository.isAuthenticated) {
      return EmptyState(
        icon: Icons.person_outline,
        title: 'Make yourself at home.',
        message: 'Sign in to manage preferences and account security.',
        action: FilledButton(
          onPressed: () => ensureSignedIn(context, c),
          child: const Text('Sign in'),
        ),
      );
    }
    return PageBody(
      maxWidth: 1000,
      children: [
        const Text(
          'Your account, your preferences.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 24),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                c.profile?.name ?? 'Welcome to Alta',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(c.repository.email ?? 'Signed in with a social account'),
              const SizedBox(height: 18),
              if (c.profile != null)
                Text(
                  '${c.profile!.data['area']} · ${money(c.profile!.data['budget'] as num? ?? 75000)} monthly budget',
                ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: () => context.go('/preferences'),
                child: const Text('Edit living preferences'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: password,
                child: Text(
                  widget.recovery ? 'Set a new password' : 'Change password',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'In-app preferences',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show unread booking updates'),
                subtitle: const Text(
                  'In-app only; this does not enable email or push.',
                ),
                value: c.profile?.data['show_updates'] as bool? ?? true,
                onChanged: (v) async {
                  final old = c.profile;
                  if (old == null) {
                    context.go('/preferences');
                    return;
                  }
                  try {
                    await c.saveRecord(
                      old.copy(data: {...old.data, 'show_updates': v}),
                    );
                  } catch (e) {
                    if (context.mounted) {
                      toast(context, friendlyError(e));
                    }
                  }
                },
              ),
              const Text(
                'No marketing consent, payment information or device permissions are collected by this switch.',
                style: TextStyle(
                  fontSize: 12,
                  color: AltaColors.muted,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Need a little help?',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => request('Support'),
                child: const Text('Create a support request'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => request('Account deletion'),
                child: const Text('Request account deletion review'),
              ),
              const Text(
                'Deletion requests are reviewed by Alta because bookings and consent records may have retention obligations. This is not instant deletion.',
                style: TextStyle(
                  fontSize: 12,
                  color: AltaColors.muted,
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () async {
            try {
              await c.repository.signOut();
              await c.reload();
              if (context.mounted) {
                context.go('/explore');
              }
            } catch (e) {
              if (context.mounted) {
                toast(context, friendlyError(e));
              }
            }
          },
          child: const Text('Sign out'),
        ),
        const SizedBox(height: 20),
        for (final request in c.ofKind('service_request'))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: WhitePanel(
              child: Text(
                '${request.name} · ${request.data['status']}\n${request.data['message']}',
                style: const TextStyle(height: 1.8),
              ),
            ),
          ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class PasswordDialog extends StatefulWidget {
  const PasswordDialog({super.key, required this.controller});
  final LivingController controller;
  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final form = GlobalKey<FormState>(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.controller.workspace.changePassword(password.text);
      if (mounted) {
        Navigator.pop(context);
        toast(context, 'Password updated.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set your password'),
    content: SizedBox(
      width: 430,
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
              validator: (v) => (v?.length ?? 0) < 8
                  ? 'Use at least eight characters.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              validator: (v) =>
                  v != password.text ? 'Passwords must match.' : null,
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Update password'),
      ),
    ],
  );
}

Future<void> openCommandSearch(BuildContext context, LivingController c) async {
  context.go('/search');
}

class AltaSearchScreen extends StatefulWidget {
  const AltaSearchScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<AltaSearchScreen> createState() => _AltaSearchScreenState();
}

class _AltaSearchScreenState extends State<AltaSearchScreen> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final rows =
        <({String title, String route})>[
              (title: 'All homes', route: '/explore'),
              (title: 'Ask Alta', route: '/assistant'),
              (title: 'Around you', route: '/city'),
              (title: 'Saved homes', route: '/saved'),
              (title: 'Collections', route: '/collections'),
              (title: 'Move-in plans', route: '/plans'),
              (title: 'Calendar', route: '/calendar'),
              (title: 'My stays', route: '/stays'),
              (title: 'Bengaluru guides', route: '/guides'),
              (title: 'Chat history', route: '/chats'),
              (title: 'Updates', route: '/updates'),
              (title: 'Account settings', route: '/settings'),
              (title: 'Your profile', route: '/profile'),
              for (final r in widget.controller.records.where(
                (r) => ['collection', 'plan', 'guide'].contains(r.kind),
              ))
                (title: r.name, route: '/workspace/${r.id}'),
            ]
            .where((r) => r.title.toLowerCase().contains(query.toLowerCase()))
            .toList();
    return PageBody(
      maxWidth: 1000,
      children: [
        const Text(
          'Find your next chapter.',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Search your workspace, or browse homes together in one place.',
          style: TextStyle(color: AltaColors.muted, height: 1.6),
        ),
        const SizedBox(height: 28),
        TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search places, homes or your workspace',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 16),
        WhitePanel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: AltaColors.pale,
              child: Icon(Icons.home_outlined, color: AltaColors.forest),
            ),
            title: const Text(
              'All homes',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              query.trim().isEmpty
                  ? 'Browse every Alta home · filter by area, dates and budget'
                  : 'Find homes matching “${query.trim()}”',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () {
              widget.controller.search(HomeSearch(query: query.trim()));
              context.go('/explore');
            },
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'WORKSPACE & DISCOVERY',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            color: AltaColors.muted,
          ),
        ),
        const SizedBox(height: 12),
        for (final row in rows)
          if (row.route != '/explore')
            ListTile(
              title: Text(row.title),
              leading: Icon(
                row.route == '/assistant'
                    ? Icons.auto_awesome_outlined
                    : Icons.folder_outlined,
                size: 20,
                color: AltaColors.forest,
              ),
              trailing: const Icon(Icons.arrow_forward, size: 18),
              onTap: () {
                context.go(row.route);
              },
            ),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'No workspace matches. Use All homes to search the property catalogue.',
            ),
          ),
      ],
    );
  }
}

class ChatHistoryScreen extends StatelessWidget {
  const ChatHistoryScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  Widget build(BuildContext context) {
    final threads = controller.ofKind('thread');
    return PageBody(
      maxWidth: 1000,
      children: [
        const Text(
          'Pick up where you left off.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        const Text(
          'Your private housing conversations and saved questions. Draft questions have no simulated AI replies.',
          style: TextStyle(height: 1.8, color: AltaColors.muted),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => context.go('/assistant'),
            icon: const Icon(Icons.add),
            label: const Text('New conversation'),
          ),
        ),
        const SizedBox(height: 24),
        if (threads.isEmpty)
          const EmptyState(
            icon: Icons.chat_bubble_outline,
            title: 'A little guidance goes a long way.',
            message: 'Ask Alta a question or save one for later. Your conversation history will appear here.',
          ),
        for (final thread in threads)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Pill(
                    thread.data['draft'] == true
                        ? 'SAVED QUESTION · NO AI REPLY'
                        : 'PRIVATE CONVERSATION',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    thread.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${thread.messageCount} saved messages · ${thread.data['area']}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AltaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => context.go(
                          Uri(
                            path: '/assistant',
                            queryParameters: {'thread': thread.id},
                          ).toString(),
                        ),
                        child: const Text('Continue conversation'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final name = await askText(
                            context,
                            'Rename conversation',
                            initial: thread.name,
                          );
                          if (name != null) {
                            try {
                              await controller.saveRecord(
                                thread.copy(name: name),
                              );
                            } catch (e) {
                              if (context.mounted) {
                                toast(context, friendlyError(e));
                              }
                            }
                          }
                        },
                        child: const Text('Rename'),
                      ),
                      TextButton(
                        onPressed: () async {
                          if (await confirmAction(
                            context,
                            'Delete conversation?',
                            'This deletes the saved Alta transcript. It does not delete provider logs or a booking.',
                          )) {
                            try {
                              await controller.deleteRecord(thread);
                            } catch (e) {
                              if (context.mounted) {
                                toast(context, friendlyError(e));
                              }
                            }
                          }
                        },
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 25),
      ],
    );
  }
}

class DocumentTrackerScreen extends StatelessWidget {
  const DocumentTrackerScreen({super.key, required this.controller});
  final LivingController controller;
  Future<void> add(BuildContext context) async {
    if (!await ensureSignedIn(context, controller) || !context.mounted) {
      return;
    }
    final result = await showDialog<FlowRecord>(
      context: context,
      builder: (_) => DocumentRecordDialog(controller: controller),
    );
    if (result != null) {
      try {
        await controller.saveRecord(result);
      } catch (e) {
        if (context.mounted) {
          toast(context, friendlyError(e));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => PageBody(
    maxWidth: 1000,
    children: [
      const Text(
        'Keep the paperwork in view.',
        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 14),
      const Text(
        'A private manual tracker for receipts and lease paperwork. This does not upload files, process email, extract receipts with AI, or verify that a payment was made.',
        style: TextStyle(height: 1.8, color: AltaColors.muted),
      ),
      const SizedBox(height: 24),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add document record'),
        ),
      ),
      const SizedBox(height: 24),
      for (final record in controller.ofKind('document'))
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: WhitePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Pill(record.data['type'] as String? ?? 'Document'),
                const SizedBox(height: 13),
                Text(
                  record.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${record.data['status']} · ${record.data['booking_name'] ?? 'Unassigned'}',
                  style: const TextStyle(fontSize: 12, color: AltaColors.muted),
                ),
                if (record.data['amount'] != null)
                  PriceRow(
                    'User-entered amount (unverified)',
                    (record.data['amount'] as num).toDouble(),
                  ),
                const SizedBox(height: 12),
                Text(
                  record.data['note'] as String? ?? '',
                  style: const TextStyle(height: 1.7),
                ),
                if ((record.data['url'] as String? ?? '').isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        openSource(context, record.data['url'] as String),
                    child: const Text('Open your external document link'),
                  ),
                TextButton(
                  onPressed: () async {
                    if (await confirmAction(
                      context,
                      'Remove document record?',
                      'This removes the tracker entry, not a file on another service.',
                    )) {
                      try {
                        await controller.deleteRecord(record);
                      } catch (e) {
                        if (context.mounted) {
                          toast(context, friendlyError(e));
                        }
                      }
                    }
                  },
                  child: const Text('Remove record'),
                ),
              ],
            ),
          ),
        ),
      if (controller.ofKind('document').isEmpty)
        const EmptyState(
          icon: Icons.description_outlined,
          title: 'A clear place for your paperwork.',
          message: 'Add a manual receipt or document record. Sensitive file uploads need a separately secured document service.',
        ),
      const SizedBox(height: 25),
    ],
  );
}

class DocumentRecordDialog extends StatefulWidget {
  const DocumentRecordDialog({super.key, required this.controller});
  final LivingController controller;
  @override
  State<DocumentRecordDialog> createState() => _DocumentRecordDialogState();
}

class _DocumentRecordDialogState extends State<DocumentRecordDialog> {
  final form = GlobalKey<FormState>(),
      name = TextEditingController(),
      amount = TextEditingController(),
      note = TextEditingController(),
      url = TextEditingController();
  String type = 'Rent receipt', status = 'Needs review';
  Booking? booking;
  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    note.dispose();
    url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add a manual document record'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Document name'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Enter a name.' : null,
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Type'),
                items:
                    [
                          'Rent receipt',
                          'Deposit receipt',
                          'Lease paperwork',
                          'Other document',
                        ]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                onChanged: (v) => type = v!,
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<Booking>(
                decoration: const InputDecoration(
                  labelText: 'Assign to a stay (optional)',
                ),
                isExpanded: true,
                items: widget.controller.bookings
                    .map(
                      (b) => DropdownMenuItem(
                        value: b,
                        child: Text(
                          '${b.homeName} · ${dateLabel(b.start)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => booking = v,
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount in INR (optional, unverified)',
                ),
                validator: (v) =>
                    v == null ||
                        v.isEmpty ||
                        double.tryParse(v) != null && double.parse(v) >= 0
                    ? null
                    : 'Enter a non-negative amount.',
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: url,
                decoration: const InputDecoration(
                  labelText: 'External HTTPS document link (optional)',
                ),
                validator: (v) =>
                    v == null || v.isEmpty || Uri.tryParse(v)?.scheme == 'https'
                    ? null
                    : 'Use an HTTPS link.',
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: note,
                maxLength: 2000,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Notes (avoid sensitive IDs / card details)',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(
              context,
              FlowRecord.create(
                'document',
                name.text.trim(),
                data: {
                  'type': type,
                  'status': status,
                  'booking_id': booking?.id,
                  'booking_name': booking?.homeName,
                  'amount': double.tryParse(amount.text),
                  'url': url.text.trim(),
                  'note': note.text.trim(),
                },
              ),
            );
          }
        },
        child: const Text('Save record'),
      ),
    ],
  );
}
