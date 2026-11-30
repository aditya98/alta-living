import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import '../domain/workspace.dart';
import 'widgets.dart';

class VisitImpressions extends StatelessWidget {
  const VisitImpressions({
    super.key,
    required this.controller,
    required this.home,
  });
  final LivingController controller;
  final Home home;
  @override
  Widget build(BuildContext context) {
    final record = controller
        .ofKind('review')
        .where((r) => r.data['home_id'] == home.id)
        .firstOrNull;
    return WhitePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your visit impressions',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text(
            'Private notes for your decision—not published resident reviews or a verified rating of this home.',
            style: TextStyle(
              fontSize: 12,
              color: AltaColors.muted,
              height: 1.7,
            ),
          ),
          if (record != null) ...[
            const SizedBox(height: 16),
            Text(
              '${record.data['rating']} / 5 · ${record.ids('tags').join(' · ')}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Text(
              record.data['note'] as String? ?? '',
              style: const TextStyle(height: 1.8),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              if (!await ensureSignedIn(context, controller) ||
                  !context.mounted) {
                return;
              }
              FlowRecord? full;
              try {
                full = record == null
                    ? null
                    : await controller.ensureRecord(record.id);
              } catch (e) {
                if (context.mounted) {
                  toast(context, friendlyError(e));
                }
                return;
              }
              if (!context.mounted) {
                return;
              }
              await showDialog<void>(
                context: context,
                builder: (_) => ImpressionDialog(
                  controller: controller,
                  home: home,
                  record: full,
                ),
              );
            },
            icon: const Icon(Icons.rate_review_outlined, size: 18),
            label: Text(
              record == null
                  ? 'Add private visit notes'
                  : 'Edit my visit notes',
            ),
          ),
        ],
      ),
    );
  }
}

class ImpressionDialog extends StatefulWidget {
  const ImpressionDialog({
    super.key,
    required this.controller,
    required this.home,
    this.record,
  });
  final LivingController controller;
  final Home home;
  final FlowRecord? record;
  @override
  State<ImpressionDialog> createState() => _ImpressionDialogState();
}

class _ImpressionDialogState extends State<ImpressionDialog> {
  late int rating = (widget.record?.data['rating'] as num?)?.toInt() ?? 3;
  late final tags = widget.record?.ids('tags').toSet() ?? <String>{};
  late final note = TextEditingController(
    text: widget.record?.data['note'] as String? ?? '',
  );
  bool busy = false;
  String? error;
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = {
        'home_id': widget.home.id,
        'rating': rating,
        'tags': tags.toList(),
        'note': note.text.trim(),
      };
      await widget.controller.saveRecord(
        widget.record == null
            ? FlowRecord.create(
                'review',
                '${widget.home.name}: my visit',
                data: data,
              )
            : widget.record!.copy(data: data),
      );
      if (mounted) {
        Navigator.pop(context);
        toast(context, 'Private visit notes saved.');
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
    title: Text('My impressions of ${widget.home.name}'),
    content: SizedBox(
      width: 470,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i out of 5',
                    onPressed: () => setState(() => rating = i),
                    icon: Icon(
                      i <= rating ? Icons.star : Icons.star_border,
                      color: AltaColors.forest,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                        'Light',
                        'Quiet',
                        'Good location',
                        'Well maintained',
                        'Good value',
                        'Metro access',
                      ]
                      .map(
                        (s) => FilterChip(
                          label: Text(s),
                          selected: tags.contains(s),
                          onSelected: (v) =>
                              setState(() => v ? tags.add(s) : tags.remove(s)),
                        ),
                      )
                      .toList(),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: note,
              maxLength: 2000,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'What stood out? (private)',
              ),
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
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save private notes'),
      ),
    ],
  );
}
