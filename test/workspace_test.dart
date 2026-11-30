import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alta_living/app/controller.dart';
import 'package:alta_living/data/repository.dart';
import 'package:alta_living/data/workspace_repository.dart';
import 'package:alta_living/domain/models.dart';
import 'package:alta_living/domain/workspace.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late WorkspaceRepository repository;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repository = WorkspaceRepository.demo(
      await SharedPreferences.getInstance(),
    );
  });
  test('workspace CRUD and stale revisions cannot overwrite changes', () async {
    final original = await repository.save(
      FlowRecord.create(
        'collection',
        'My shortlist',
        data: {
          'home_ids': ['harbour'],
          'place_ids': [],
        },
      ),
    );
    final updated = await repository.save(original.copy(name: 'Near work'));
    expect(updated.revision, 2);
    expect(
      () => repository.save(original.copy(name: 'Stale')),
      throwsStateError,
    );
    expect(() => repository.delete(original), throwsStateError);
    await repository.delete(updated);
    expect(await repository.records(), isEmpty);
  });
  test('one profile and local demo cannot pretend to share publicly', () async {
    await repository.save(
      FlowRecord.create(
        'profile',
        'Alex',
        data: {'area': 'JP Nagar', 'budget': 75000},
      ),
    );
    expect(
      () => repository.save(FlowRecord.create('profile', 'Second')),
      throwsStateError,
    );
    final c = await repository.save(FlowRecord.create('collection', 'Private'));
    expect(() => repository.share(c), throwsStateError);
  });
  test('calendar preserves UTC/IST time, escapes text and folds UTF-8', () {
    final plan = FlowRecord.create(
      'plan',
      'Move in',
      data: {
        'items': [
          planItem(
            'Visit, review; and decide',
            when: DateTime.parse('2026-12-05T04:30:00Z'),
            note: 'ಬೆಂಗಳೂರು ' * 40,
          ),
        ],
      },
    );
    final ics = exportPlanCalendar(plan);
    expect(ics, contains('DTSTART:20261205T043000Z'));
    expect(ics, contains('SUMMARY:Visit\\, review\\; and decide'));
    expect(ics, contains('not a confirmed booking'));
    expect(
      ics.split('\r\n').every((line) => utf8.encode(line).length <= 75),
      true,
    );
    expect(escapeCalendar('a\r\nBEGIN:VEVENT'), r'a\nBEGIN:VEVENT');
  });
  test('summaries keep counts, not private transcripts or full plans', () {
    final r = FlowRecord.create(
      'thread',
      'Chat',
      data: {
        'messages': [
          {'role': 'user', 'content': 'Private question'},
        ],
        'area': 'JP Nagar',
      },
    );
    final summary = r.summary();
    expect(summary.isPartial, true);
    expect(summary.messageCount, 1);
    expect(summary.data.containsKey('messages'), false);
    expect(FlowRecord.fromJson(r.toJson()).toJson(), r.toJson());
  });
  test('pagination contract stays bounded in demo', () async {
    final living = DemoRepository(await SharedPreferences.getInstance());
    final start = dateOnly(DateTime.now()).add(const Duration(days: 1)),
        end = dateOnly(DateTime.now()).add(const Duration(days: 31));
    final first = await living.searchHomes(
      start,
      end,
      const HomeSearch(limit: 3),
    );
    final next = await living.searchHomes(
      start,
      end,
      const HomeSearch(limit: 3, offset: 3),
    );
    expect(first, hasLength(3));
    expect(next, hasLength(3));
    expect(
      first
          .map((h) => h.id)
          .toSet()
          .intersection(next.map((h) => h.id).toSet()),
      isEmpty,
    );
    expect(
      (await living.homesByIds(['harbour'], start, end)).single.id,
      'harbour',
    );
  });
  test('metadata edits hydrate and preserve full content', () async {
    final c = LivingController(
      DemoRepository(await SharedPreferences.getInstance()),
    );
    await c.reload();
    final full = await c.saveRecord(
      FlowRecord.create(
        'guide',
        'Private guide',
        data: {
          'summary': 'x' * 500,
          'items': [
            planItem('First block', type: 'Note', note: 'Full original text'),
          ],
        },
      ),
    );
    c.records = [full.summary()];
    final renamed = await c.saveRecord(c.records.single.copy(name: 'Renamed'));
    expect(renamed.name, 'Renamed');
    expect(renamed.data['summary'], hasLength(500));
    expect(renamed.items.single['note'], 'Full original text');
    c.dispose();
  });
}
