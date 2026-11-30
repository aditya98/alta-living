import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/controller.dart';
import '../domain/account.dart';
import '../domain/models.dart';
import '../domain/workspace.dart';
import 'widgets.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  Widget build(BuildContext context) => controller.repository.isAuthenticated
      ? ProfileScreen(controller: controller)
      : AccountDialog(
          controller: controller,
          onAuthenticated: () => context.go('/profile'),
          onDismiss: () => context.go('/explore'),
        );
}

Color avatarColour(String style) => switch (style) {
  'yellow' => AltaColors.yellow,
  'pale' => AltaColors.pale,
  'ink' => AltaColors.ink,
  _ => AltaColors.forest,
};

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (!c.repository.isAuthenticated) {
      return PageBody(
        maxWidth: 900,
        children: [
          const Text(
            'Your next chapter starts here.',
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          const Text(
            'Create your private Alta profile, keep a shortlist and manage your stays. Browse without an account whenever you like.',
            style: TextStyle(height: 1.7, color: AltaColors.muted),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: () => context.go('/login'),
              child: const Text('Log in or sign up'),
            ),
          ),
        ],
      );
    }
    final profile = c.profile;
    final data = profile?.data ?? <String, dynamic>{};
    final name =
        profile?.name ?? c.repository.suggestedName ?? 'Your Alta profile';
    final style = data['avatar_style'] as String? ?? 'forest';
    final languages = profile?.ids('languages') ?? <String>[];
    final interests = profile?.ids('interests') ?? <String>[];
    final about = data['bio'] as String? ?? '';
    final occupation = data['occupation'] as String? ?? '';
    final hometown = data['hometown'] as String? ?? '';
    Future<void> edit() => showDialog<void>(
      context: context,
      builder: (_) => _EditProfileDialog(controller: c, profile: profile),
    );
    final card = WhitePanel(
      child: Column(
        children: [
          const SizedBox(height: 10),
          CircleAvatar(
            radius: 54,
            backgroundColor: avatarColour(style),
            child: Text(
              profileInitials(name),
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w700,
                color: ['yellow', 'pale'].contains(style)
                    ? AltaColors.forest
                    : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -.6,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Alta Living member',
            style: TextStyle(fontSize: 12, color: AltaColors.muted),
          ),
          const SizedBox(height: 20),
          Pill(c.repository.isDemo ? 'DEVICE-LOCAL DEMO' : 'PRIVATE PROFILE'),
          if (c.repository.joinedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Joined ${c.repository.joinedAt!.year}',
                style: const TextStyle(fontSize: 12, color: AltaColors.muted),
              ),
            ),
          const SizedBox(height: 22),
          OutlinedButton.icon(
            onPressed: edit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit profile'),
          ),
        ],
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'About you',
          style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          about.isEmpty
              ? 'A little about you makes your Alta workspace feel more personal. Add a short introduction—only you can view this profile.'
              : about,
          style: const TextStyle(
            fontSize: 14,
            height: 1.8,
            color: AltaColors.muted,
          ),
        ),
        const SizedBox(height: 24),
        for (final fact in [
          (Icons.work_outline, 'What you do', occupation),
          (Icons.location_on_outlined, 'Home city', hometown),
          (Icons.translate, 'Languages', languages.join(', ')),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(fact.$1, size: 22, color: AltaColors.forest),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fact.$2,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AltaColors.muted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        fact.$3.isEmpty ? 'Not added yet' : fact.$3,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 32),
        const Text(
          'Your kind of living',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        if (interests.isEmpty)
          const Text(
            'Add interests, a preferred neighbourhood and budget in living preferences.',
            style: TextStyle(
              fontSize: 12,
              color: AltaColors.muted,
              height: 1.6,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: interests.map((s) => Chip(label: Text(s))).toList(),
          ),
        if (data['area'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '${data['area']} · up to ${money(data['budget'] as num? ?? 75000)} / month',
              style: const TextStyle(fontSize: 12, color: AltaColors.muted),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/preferences'),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Living preferences'),
          ),
        ),
        const Divider(height: 32),
        const Text(
          'Login & account',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          c.repository.email ?? 'Email not supplied by your sign-in provider',
          style: const TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 8),
        Text(
          c.repository.isDemo
              ? 'Demo account—not a verified email or identity.'
              : c.repository.emailConfirmed
              ? 'Email confirmed by the authentication service. Identity is not verified.'
              : 'Email confirmation is not available. Identity is not verified.',
          style: const TextStyle(
            fontSize: 11,
            height: 1.6,
            color: AltaColors.muted,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => context.go('/settings'),
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('Account settings'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/saved'),
              icon: const Icon(Icons.favorite_border, size: 18),
              label: const Text('Saved homes'),
            ),
            TextButton(
              onPressed: () async {
                try {
                  await c.repository.signOut();
                  await c.reload();
                  if (context.mounted) context.go('/profile');
                } catch (e) {
                  if (context.mounted) toast(context, friendlyError(e));
                }
              },
              child: const Text('Log out'),
            ),
          ],
        ),
      ],
    );
    return PageBody(
      maxWidth: 1160,
      children: [
        const Text(
          'Your profile',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'A little more you. A little less life admin.',
          style: TextStyle(color: AltaColors.muted),
        ),
        const SizedBox(height: 28),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < 760
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [card, const SizedBox(height: 28), details],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 320, child: card),
                    const SizedBox(width: 48),
                    Expanded(child: details),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Profile details are private, optional and not a public review, identity check or booking requirement. Avatar colours are local initials, not uploaded photographs.',
          style: TextStyle(fontSize: 11, height: 1.6, color: AltaColors.muted),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.controller, this.profile});
  final LivingController controller;
  final FlowRecord? profile;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text:
        widget.profile?.name ??
        widget.controller.repository.suggestedName ??
        '',
  );
  late final bio = TextEditingController(
    text: widget.profile?.data['bio'] as String? ?? '',
  );
  late final occupation = TextEditingController(
    text: widget.profile?.data['occupation'] as String? ?? '',
  );
  late final hometown = TextEditingController(
    text: widget.profile?.data['hometown'] as String? ?? '',
  );
  late String style =
      widget.profile?.data['avatar_style'] as String? ?? 'forest';
  late final languages = (widget.profile?.ids('languages') ?? <String>[])
      .toSet();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    occupation.dispose();
    hometown.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || busy) return;
    if (!await ensureSignedIn(context, widget.controller) || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = {
        ...?widget.profile?.data,
        'bio': bio.text.trim(),
        'occupation': occupation.text.trim(),
        'hometown': hometown.text.trim(),
        'languages': languages.toList(),
        'avatar_style': style,
      };
      validateProfileDetails(data);
      await widget.controller.saveRecord(
        widget.profile == null
            ? FlowRecord.create('profile', name.text.trim(), data: data)
            : widget.profile!.copy(name: name.text.trim(), data: data),
      );
      if (mounted) Navigator.pop(context);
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
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Edit your profile',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close profile editor',
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'No IDs, birth date or exact address needed. Details stay private to your Alta account.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AltaColors.muted,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: name,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Preferred name'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Add a preferred name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: bio,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'About you (optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: occupation,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'What you do (optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: hometown,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Home city (optional)',
                  hintText: 'City only, not your address',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Languages (optional)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: profileLanguages
                    .map(
                      (s) => FilterChip(
                        label: Text(s),
                        selected: languages.contains(s),
                        onSelected: busy
                            ? null
                            : (v) => setState(() {
                                v ? languages.add(s) : languages.remove(s);
                              }),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
              const Text(
                'Initials avatar colour',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: profileAvatarStyles
                    .map(
                      (s) => ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: avatarColour(s)),
                        label: Text(s),
                        selected: style == s,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => style = s),
                      ),
                    )
                    .toList(),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : save,
                child: Text(busy ? 'Saving…' : 'Save profile'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
