import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';
import 'widgets.dart';

const tutorialPreferenceKey = 'alta.app_tutorial.v1';

/// Optional, device-local education; unrelated to profile onboarding or consent.
class TutorialHost extends StatefulWidget {
  const TutorialHost({super.key, required this.child});
  final Widget child;
  @override
  State<TutorialHost> createState() => _TutorialHostState();
}

class _TutorialHostState extends State<TutorialHost> {
  bool welcome = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(
          () => welcome = prefs.getString(tutorialPreferenceKey) == null,
        );
      }
    } catch (_) {
      // Storage restrictions must never prevent access to the app or help.
      if (mounted) setState(() => welcome = true);
    }
  }

  Future<void> dismiss(String status) async {
    if (mounted) setState(() => welcome = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(tutorialPreferenceKey, status);
    } catch (_) {
      // Remains dismissed for this session if device storage is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) =>
      _TutorialScope(welcome: welcome, dismiss: dismiss, child: widget.child);
}

class _TutorialScope extends InheritedWidget {
  const _TutorialScope({
    required this.welcome,
    required this.dismiss,
    required super.child,
  });
  final bool welcome;
  final Future<void> Function(String) dismiss;
  @override
  bool updateShouldNotify(_TutorialScope oldWidget) =>
      welcome != oldWidget.welcome;
}

Future<void> openAltaTutorial(BuildContext context, {Home? home}) async {
  final scope = context.dependOnInheritedWidgetOfExactType<_TutorialScope>();
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _TutorialDialog(home: home),
  );
  if (home == null && result != null) await scope?.dismiss(result);
}

class TutorialHelpButton extends StatelessWidget {
  const TutorialHelpButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'App tutorial & help',
    onPressed: () => openAltaTutorial(context),
    icon: const Icon(Icons.help_outline, size: 21),
  );
}

class TutorialWelcome extends StatelessWidget {
  const TutorialWelcome({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TutorialScope>();
    if (scope?.welcome != true) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: AltaColors.yellow.withValues(alpha: .25),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final intro = Row(
            children: [
              const Icon(
                Icons.waving_hand_outlined,
                size: 20,
                color: AltaColors.forest,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'New to Alta? Take a quick, optional tour.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
          final actions = Wrap(
            children: [
              TextButton(
                onPressed: () => openAltaTutorial(context),
                child: const Text('Take a tour'),
              ),
              TextButton(
                onPressed: () => scope!.dismiss('dismissed'),
                child: const Text('Not now'),
              ),
            ],
          );
          return box.maxWidth < 600
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [intro, actions],
                )
              : Row(
                  children: [
                    Expanded(child: intro),
                    actions,
                  ],
                );
        },
      ),
    );
  }
}

typedef _Lesson = ({
  String title,
  String body,
  IconData icon,
  List<String> examples,
});

class _TutorialDialog extends StatefulWidget {
  const _TutorialDialog({this.home});
  final Home? home;
  @override
  State<_TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<_TutorialDialog> {
  int step = 0;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  List<_Lesson> get lessons {
    final home = widget.home;
    if (home != null) {
      return [
        (
          title: 'Get to know ${home.name}',
          icon: Icons.photo_library_outlined,
          body: 'Tap the photo mosaic to open all photos and zoom. Check the rent basis and neighbourhood before choosing a stay. Map pins use approximate area centres unless exact coordinates are supplied.',
          examples: [
            home.area,
            '${home.bedrooms} BHK · ${home.unitType}',
            '${home.gallery.length} Alta-source photos',
          ],
        ),
        (
          title: 'Understand the price & terms',
          icon: Icons.receipt_long_outlined,
          body: 'Monthly rent is a reference price, not your final total. Plan your stay for a dated quote with rent and a separate deposit. Read inclusions, notice and cancellation terms before proceeding.',
          examples: [
            '${money(home.monthlyRent)} / month · ${home.unitType}',
            'Minimum stay: ${home.rules.minimumNights} nights',
            home.rules.isDraft
                ? 'Draft terms · cannot confirm a stay'
                : 'Published terms · review the dated quote',
          ],
        ),
        (
          title: 'Ask, save, then request',
          icon: Icons.fact_check_outlined,
          body: 'Save this home, add a visit to your move-in plan or contact Alta through the enquiry action on the listing. A booking request is pending review: it does not hold inventory or confirm a reservation. Ask Alta gives guidance only when connected, not official property decisions.',
          examples: [
            'Heart → your saved homes',
            'Add a visit → your move-in plan',
            'Plan your stay → review quote → request',
          ],
        ),
      ];
    }
    return [
      (
        title: 'Find your way around Alta',
        icon: Icons.explore_outlined,
        body: 'A home, a new neighbourhood and your next chapter—all in one workspace. This tour is optional. Use the Help icon to replay it whenever you need a hand; no sign-in is required.',
        examples: [
          'Explore → browse homes',
          'Your workspace → saved things & plans',
          'Help → replay this tour anytime',
        ],
      ),
      (
        title: 'Search without the clutter',
        icon: Icons.search,
        body: 'Open Search Alta from the search icon or desktop sidebar. Houses are grouped under All homes. Enter a home name or neighbourhood, then open All homes to see the matching catalogue. Refine dates, budget, bedrooms or rent basis there.',
        examples: [
          'Search Alta → “JP Nagar”',
          'All homes → matching listings',
          'Filters & stay dates → refine your choice',
        ],
      ),
      (
        title: 'Read a home with confidence',
        icon: Icons.home_outlined,
        body: 'Open a listing for photos, room type, inclusions, rent and stay rules. Use “Help with this home” for a guide based on that listing. Availability depends on dates; map locations may be approximate.',
        examples: [
          'Photos → view & zoom',
          'Rent basis → private room or entire home',
          'Help with this home → listing-specific guide',
        ],
      ),
      (
        title: 'Keep your next chapter together',
        icon: Icons.favorite_border,
        body: 'Save homes, organise collections, compare options and add visits to a move-in plan. Preferences are optional and separate from this tour. Signing in is required for private workspace actions; demo data stays on your device.',
        examples: [
          'Saved homes & collections',
          'Saved Homes → compare up to three saved homes',
          'Around you → local places and events',
        ],
      ),
      (
        title: 'Know what happens next',
        icon: Icons.chat_bubble_outline,
        body: 'Ask Alta can help with neighbourhoods and planning when AI is configured and you consent. Otherwise, save a question without an AI reply. Booking requests need Alta approval: pending requests neither hold inventory nor confirm a stay. Draft terms cannot be confirmed.',
        examples: [
          'AI disconnected → save questions, no pretend replies',
          'Plan your stay → dated quote & separate deposit',
          'Pending request ≠ confirmed reservation',
        ],
      ),
    ];
  }

  void move(int next) {
    setState(() => step = next);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = lessons;
    final lesson = pages[step];
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 580,
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.home == null
                          ? 'ALTA QUICK TOUR'
                          : 'YOUR PROPERTY GUIDE',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        color: AltaColors.forest,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close tutorial',
                    onPressed: () => Navigator.pop(context, 'dismissed'),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Semantics(
                label: 'Step ${step + 1} of ${pages.length}',
                child: LinearProgressIndicator(
                  value: (step + 1) / pages.length,
                  color: AltaColors.forest,
                  backgroundColor: AltaColors.pale,
                ),
              ),
              const SizedBox(height: 18),
              Flexible(
                child: SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AltaColors.pale,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: AltaColors.yellow,
                              radius: 26,
                              child: Icon(
                                lesson.icon,
                                color: AltaColors.forest,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 18),
                            for (final example in lesson.examples)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline,
                                      color: AltaColors.forest,
                                      size: 17,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        example,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          height: 1.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Semantics(
                        header: true,
                        liveRegion: true,
                        child: Text(
                          lesson.title,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        lesson.body,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.7,
                          color: AltaColors.muted,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${step + 1} / ${pages.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AltaColors.muted,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, 'dismissed'),
                    child: const Text('Skip tour'),
                  ),
                  if (step > 0)
                    OutlinedButton(
                      onPressed: () => move(step - 1),
                      child: const Text('Back'),
                    ),
                  FilledButton(
                    onPressed: () => step == pages.length - 1
                        ? Navigator.pop(context, 'completed')
                        : move(step + 1),
                    child: Text(step == pages.length - 1 ? 'Got it' : 'Next'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
