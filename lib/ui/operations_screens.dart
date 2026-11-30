import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/controller.dart';
import '../data/operations_repository.dart';
import '../data/repository.dart';
import '../domain/models.dart';
import '../domain/workspace.dart';
import '../domain/neighbourhood.dart';
import 'flow_screens.dart';
import 'widgets.dart';

class OwnerSubmissionScreen extends StatefulWidget {
  const OwnerSubmissionScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<OwnerSubmissionScreen> createState() => _OwnerSubmissionScreenState();
}

class _OwnerSubmissionScreenState extends State<OwnerSubmissionScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      description = TextEditingController(),
      rent = TextEditingController(),
      units = TextEditingController(text: '1'),
      feet = TextEditingController(),
      image = TextEditingController();
  String area = 'JP Nagar', unitType = 'Entire home';
  int bedrooms = 1;
  bool rights = false, busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in [name, description, rent, units, feet, image]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || !rights) {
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
      await widget.controller.saveRecord(
        FlowRecord.create(
          'service_request',
          'Property submission: ${name.text.trim()}'.substring(
            0,
            ('Property submission: ${name.text.trim()}').length.clamp(0, 100),
          ),
          data: {
            'category': 'Owner submission',
            'status': 'pending',
            'created_at': DateTime.now().toUtc().toIso8601String(),
            'message': description.text.trim(),
            'home': {
              'name': name.text.trim(),
              'area': area,
              'description': description.text.trim(),
              'bedrooms': bedrooms,
              'square_feet': int.parse(feet.text),
              'monthly_rent': double.parse(rent.text),
              'unit_count': int.parse(units.text),
              'unit_type': unitType,
              'image': image.text.trim(),
              'rules': const StayRules().toJson(),
            },
            'rights_confirmed': true,
          },
        ),
      );
      if (mounted) {
        context.go('/settings');
        toast(
          context,
          widget.controller.repository.isDemo
              ? 'Submission saved locally; no home published.'
              : 'Submission recorded for Alta review. No home published.',
        );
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
    maxWidth: 1000,
    children: [
      const Pill('ALTA-MANAGED HOMES', color: AltaColors.yellow),
      const SizedBox(height: 22),
      const Text(
        'A home worth sharing?',
        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 14),
      const Text(
        'Tell Alta about your property. This is a private application—not permission to publish a listing, accept guests or collect payments. Alta reviews inventory, photography and conditions before listing.',
        style: TextStyle(color: AltaColors.muted, height: 1.8),
      ),
      const SizedBox(height: 26),
      WhitePanel(
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: name,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Property name'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Enter a name.' : null,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: area,
                decoration: const InputDecoration(labelText: 'Area'),
                items: areaCentres.keys
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => area = v!,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: unitType,
                decoration: const InputDecoration(labelText: 'What is rented?'),
                items: ['Entire home', 'Private room']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => unitType = v!,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<int>(
                initialValue: bedrooms,
                decoration: const InputDecoration(
                  labelText: 'Bedrooms in the home',
                ),
                items: List.generate(
                  10,
                  (i) => DropdownMenuItem(
                    value: i + 1,
                    child: Text('${i + 1} BHK'),
                  ),
                ),
                onChanged: (v) => bedrooms = v!,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: units,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of separately rentable units',
                ),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 1 || n > 1000
                      ? 'Enter 1–1000 units.'
                      : null;
                },
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: feet,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Home area (square feet)',
                ),
                validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                    ? 'Enter a positive area.'
                    : null,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: rent,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Proposed monthly rent per rentable unit (INR)',
                ),
                validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                    ? 'Enter a positive rent.'
                    : null,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: image,
                decoration: const InputDecoration(
                  labelText: 'Authorized HTTPS property photo link (optional)',
                ),
                validator: (v) =>
                    v == null ||
                        v.trim().isEmpty ||
                        Uri.tryParse(v.trim())?.scheme == 'https'
                    ? null
                    : 'Use an HTTPS link.',
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: description,
                maxLength: 2000,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'About the property and proposed conditions',
                ),
                validator: (v) => (v?.trim().length ?? 0) < 20
                    ? 'Add at least 20 characters.'
                    : null,
              ),
              const SizedBox(height: 18),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: rights,
                onChanged: (v) => setState(() => rights = v!),
                title: const Text(
                  'I am authorized to submit this property and any provided photography. I understand that Alta must review it.',
                  style: TextStyle(fontSize: 13, height: 1.7),
                ),
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy || !rights ? null : submit,
                child: Text(busy ? 'Saving…' : 'Submit for Alta review'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 25),
    ],
  );
}

class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key, required this.controller});
  final LivingController controller;
  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> {
  late final repository = OperationsRepository(
    widget.controller.repository is SupabaseRepository
        ? (widget.controller.repository as SupabaseRepository).client
        : null,
  );
  bool loading = true, allowed = false, busy = false;
  String? error;
  List<Map<String, dynamic>> requests = [], submissions = [], homes = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final authorized = await repository.authorized();
      if (!authorized) {
        if (mounted) {
          setState(() {
            loading = false;
            allowed = false;
          });
        }
        return;
      }
      final results = await Future.wait([
        repository.bookings(),
        repository.submissions(),
        repository.homes(),
      ]);
      if (mounted) {
        setState(() {
          allowed = true;
          requests = results[0];
          submissions = results[1];
          homes = results[2];
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = friendlyError(e);
        });
      }
    }
  }

  Future<void> review(Map<String, dynamic> row, String action) async {
    final note = await askText(
      context,
      action == 'approve' ? 'Approval note' : 'Decline reason',
      maxLength: 2000,
      multiline: true,
    );
    if (note == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await repository.review(row['id'] as String, action, note);
      await load();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  Future<void> draft(Map<String, dynamic> submission) async {
    final data = Map<String, dynamic>.from(submission['data'] as Map);
    if (data['home'] == null) {
      return;
    }
    if (!await confirmAction(
      context,
      'Create a private draft listing?',
      'Alta must verify the applicant, photography, inventory and official terms before publishing. This does not approve the submission or reserve any unit.',
    )) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      final id = await repository.createDraft(
        Map<String, dynamic>.from(data['home'] as Map),
        submissionId: submission['id'] as String,
      );
      await load();
      if (mounted) {
        toast(
          context,
          'Draft created: $id. Finalize policies before publishing.',
        );
      }
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!allowed) {
      return EmptyState(
        icon: Icons.admin_panel_settings_outlined,
        title: 'Alta staff access only.',
        message: error ?? 'Staff roles are provisioned by an authorized administrator in Supabase. Signing up or opening this page does not grant staff permissions. The local demo has no staff account.',
        action: OutlinedButton(
          onPressed: load,
          child: const Text('Retry authorization'),
        ),
      );
    }
    return PageBody(
      maxWidth: 1100,
      children: [
        const Pill('AUTHORIZED ALTA OPERATIONS'),
        const SizedBox(height: 22),
        const Text(
          'Review. Verify. Then confirm.',
          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        const Text(
          'Approval-first operations. Draft terms cannot be confirmed; the database prevents overlapping confirmed stays. Review notes are audited. This queue shows up to 100 records per section.',
          style: TextStyle(height: 1.8, color: AltaColors.muted),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh queues'),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          '${requests.length} pending stay requests',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        for (final row in requests)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    row['home_name'] as String,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('${row['start_date']} — ${row['end_date']}'),
                  const SizedBox(height: 12),
                  Text(
                    'Request ${row['id']}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AltaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    children: [
                      FilledButton(
                        onPressed: busy ? null : () => review(row, 'approve'),
                        child: const Text('Approve final terms'),
                      ),
                      OutlinedButton(
                        onPressed: busy ? null : () => review(row, 'decline'),
                        child: const Text('Decline'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        const Text(
          'Owner and support submissions',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        for (final row in submissions)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    row['name'] as String,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    (row['data'] as Map)['message'] as String? ?? '',
                    style: const TextStyle(height: 1.7),
                  ),
                  if ((row['data'] as Map)['home'] != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: busy ? null : () => draft(row),
                        child: const Text(
                          'Create private draft from submission',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        const Text(
          'Property policies and publishing',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        for (final row in homes)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: WhitePanel(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${row['name']} · ${row['published'] == true ? 'Published' : 'Private draft'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => HomePolicyDialog(
                                home: Home.fromJson(row),
                                published: row['published'] as bool,
                                repository: repository,
                              ),
                            );
                            await load();
                          },
                    child: const Text('Edit policies'),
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

class HomePolicyDialog extends StatefulWidget {
  const HomePolicyDialog({
    super.key,
    required this.home,
    required this.published,
    required this.repository,
  });
  final Home home;
  final bool published;
  final OperationsRepository repository;
  @override
  State<HomePolicyDialog> createState() => _HomePolicyDialogState();
}

class _HomePolicyDialogState extends State<HomePolicyDialog> {
  final form = GlobalKey<FormState>();
  late final image = TextEditingController(text: widget.home.image);
  late final rent = TextEditingController(
        text: widget.home.monthlyRent.toStringAsFixed(0),
      ),
      minimum = TextEditingController(
        text: '${widget.home.rules.minimumNights}',
      ),
      deposit = TextEditingController(
        text: '${widget.home.rules.depositMonths}',
      ),
      notice = TextEditingController(text: '${widget.home.rules.noticeDays}'),
      cancellation = TextEditingController(
        text: widget.home.rules.cancellation,
      );
  late bool draft = widget.home.rules.isDraft, published = widget.published;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in [rent, minimum, deposit, notice, cancellation, image]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.repository.updateHome(
        widget.home,
        double.parse(rent.text),
        StayRules(
          minimumNights: int.parse(minimum.text),
          depositMonths: double.parse(deposit.text),
          noticeDays: int.parse(notice.text),
          cancellation: cancellation.text.trim(),
          inclusions: widget.home.rules.inclusions,
          isDraft: draft,
        ),
        published,
        image: image.text.trim() == widget.home.image
            ? null
            : image.text.trim(),
      );
      if (mounted) {
        Navigator.pop(context);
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
    title: Text('${widget.home.name}: policies'),
    content: SizedBox(
      width: 500,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            children: [
              TextFormField(
                controller: rent,
                decoration: const InputDecoration(
                  labelText: 'Monthly rent per rentable unit',
                ),
                keyboardType: TextInputType.number,
                validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0
                    ? null
                    : 'Use a positive rent.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: minimum,
                decoration: const InputDecoration(
                  labelText: 'Minimum nights (1–730)',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n != null && n >= 1 && n <= 730
                      ? null
                      : 'Use 1–730 nights.';
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: deposit,
                decoration: const InputDecoration(
                  labelText: 'Deposit in months (0–12)',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = double.tryParse(v ?? '');
                  return n != null && n >= 0 && n <= 12
                      ? null
                      : 'Use 0–12 months.';
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: notice,
                decoration: const InputDecoration(
                  labelText: 'Notice days (0–365)',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n != null && n >= 0 && n <= 365
                      ? null
                      : 'Use 0–365 days.';
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: cancellation,
                decoration: const InputDecoration(
                  labelText: 'Cancellation policy',
                ),
                minLines: 3,
                maxLines: 6,
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Enter an approved policy.'
                    : null,
              ),
              TextFormField(
                controller: image,
                decoration: const InputDecoration(
                  labelText: 'Approved primary photo URL',
                ),
                validator: (v) =>
                    v == widget.home.image ||
                        Uri.tryParse(v ?? '')?.scheme == 'https'
                    ? null
                    : 'Use an approved HTTPS photo URL.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Terms are still draft'),
                value: draft,
                onChanged: (v) => setState(() => draft = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Published listing'),
                subtitle: const Text(
                  'Requires finalized policies and approved photography.',
                ),
                value: published,
                onChanged: (v) => setState(() => published = v),
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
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
        child: Text(busy ? 'Saving…' : 'Save policies'),
      ),
    ],
  );
}
