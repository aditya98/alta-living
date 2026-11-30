import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'widgets.dart';

class FlowMenu extends StatelessWidget {
  const FlowMenu({super.key, this.showLabel = false, this.unreadCount = 0});
  final bool showLabel;
  final int unreadCount;

  void open(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your workspace',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close workspace',
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Text(
                'Everything for your next chapter, in one place.',
                style: TextStyle(color: AltaColors.muted, fontSize: 12),
              ),
              for (final group in [
                (
                  'FIND & SAVE',
                  [
                    ('/explore', 'All homes', Icons.home_outlined),
                    ('/search', 'Search Alta', Icons.search),
                    ('/preferences', 'Living preferences', Icons.tune),
                    ('/collections', 'Collections', Icons.favorite_border),
                    ('/saved', 'Saved homes', Icons.favorite_border),
                  ],
                ),
                (
                  'PLAN & EXPLORE',
                  [
                    ('/plans', 'Move-in plans', Icons.checklist),
                    ('/calendar', 'My calendar', Icons.calendar_today_outlined),
                    ('/guides', 'Bengaluru guides', Icons.map_outlined),
                    ('/chats', 'Chat history', Icons.chat_bubble_outline),
                  ],
                ),
                (
                  'MANAGE',
                  [
                    (
                      '/updates',
                      unreadCount > 0 ? 'Updates ($unreadCount)' : 'Updates',
                      Icons.notifications_none,
                    ),
                    (
                      '/documents',
                      'Document tracker',
                      Icons.description_outlined,
                    ),
                    ('/settings', 'Account settings', Icons.settings_outlined),
                    ('/profile', 'Your profile', Icons.person_outline),
                    (
                      '/list-your-home',
                      'List your home with Alta',
                      Icons.add_home_outlined,
                    ),
                    (
                      '/operations',
                      'Alta staff operations',
                      Icons.admin_panel_settings_outlined,
                    ),
                    ('/how-it-works', 'How Alta works', Icons.help_outline),
                  ],
                ),
              ]) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 10),
                  child: Text(
                    group.$1,
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.5,
                      color: AltaColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, box) => Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final item in group.$2)
                        SizedBox(
                          width: box.maxWidth < 430
                              ? box.maxWidth
                              : (box.maxWidth - 10) / 2,
                          child: Material(
                            color: AltaColors.pale.withValues(alpha: .5),
                            borderRadius: BorderRadius.circular(12),
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: Icon(
                                item.$3,
                                size: 20,
                                color: AltaColors.forest,
                              ),
                              title: Text(
                                item.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap: () {
                                Navigator.pop(dialogContext);
                                context.go(item.$1);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => showLabel
      ? TextButton.icon(
          onPressed: () => open(context),
          icon: const Icon(Icons.grid_view_outlined, size: 19),
          label: const Text('Your workspace'),
        )
      : IconButton(
          tooltip: 'Your workspace',
          onPressed: () => open(context),
          icon: const Icon(Icons.grid_view_outlined),
        );
}
