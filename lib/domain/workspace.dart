import 'package:uuid/uuid.dart';

import 'dart:convert';

String newFlowId() => const Uuid().v4();

class FlowRecord {
  const FlowRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.data,
    this.revision = 0,
  });
  final String id, kind, name;
  final Map<String, dynamic> data;
  final int revision;
  bool get isPartial => data['_partial'] == true;
  int get itemCount => (data['items_count'] as num?)?.toInt() ?? items.length;
  int get messageCount =>
      (data['messages_count'] as num?)?.toInt() ??
      (data['messages'] as List? ?? []).length;
  int get homeCount =>
      (data['home_count'] as num?)?.toInt() ?? ids('home_ids').length;
  int get placeCount =>
      (data['place_count'] as num?)?.toInt() ?? ids('place_ids').length;
  FlowRecord summary() {
    if (kind == 'profile' || isPartial) {
      return this;
    }
    return copy(
      data: {
        '_partial': true,
        'items_count': itemCount,
        'messages_count': messageCount,
        'home_count': homeCount,
        'place_count': placeCount,
        for (final key in [
          'area',
          'layout',
          'cover_home_id',
          'home_id',
          'rating',
          'tags',
          'type',
          'status',
          'booking_name',
          'amount',
          'url',
          'draft',
        ])
          if (data.containsKey(key)) key: data[key],
        for (final key in ['summary', 'note', 'message'])
          if (data[key] is String)
            key: (data[key] as String).substring(
              0,
              (data[key] as String).length.clamp(0, 300),
            ),
      },
    );
  }

  List<Map<String, dynamic>> get items => (data['items'] as List? ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
  List<String> ids(String field) =>
      List<String>.from(data[field] as List? ?? []);
  FlowRecord copy({String? name, Map<String, dynamic>? data, int? revision}) =>
      FlowRecord(
        id: id,
        kind: kind,
        name: name ?? this.name,
        data: data ?? this.data,
        revision: revision ?? this.revision,
      );
  factory FlowRecord.create(
    String kind,
    String name, {
    Map<String, dynamic> data = const {},
  }) => FlowRecord(id: newFlowId(), kind: kind, name: name, data: Map.of(data));
  factory FlowRecord.fromJson(Map<String, dynamic> json) => FlowRecord(
    id: json['id'] as String,
    kind: json['kind'] as String,
    name: json['name'] as String,
    data: Map<String, dynamic>.from(json['data'] as Map),
    revision: (json['revision'] as num).toInt(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'name': name,
    'data': data,
    'revision': revision,
  };
}

Map<String, dynamic> planItem(
  String label, {
  String type = 'task',
  String? resourceId,
  DateTime? when,
  String note = '',
}) => {
  'id': newFlowId(),
  'label': label,
  'type': type,
  'resource_id': resourceId,
  'when': when?.toIso8601String(),
  'note': note,
  'done': false,
};

const onboardingInterests = [
  'Outdoors',
  'Culture',
  'Food',
  'Technology',
  'Community',
  'Fitness',
];
const guideBlockTypes = ['Heading', 'Note', 'Place', 'Home', 'Link', 'Quote'];
const starterTasks = [
  'Review rental terms and inclusions',
  'Ask about availability for my dates',
  'Arrange a property visit',
  'Compare rent and deposit',
  'Request a stay for review',
  'Confirm move-in arrangements with Alta',
];

String escapeCalendar(String value) => value
    .replaceAll('\r', '')
    .replaceAll('\\', '\\\\')
    .replaceAll('\n', r'\n')
    .replaceAll(',', '\\,')
    .replaceAll(';', '\\;');
String calendarStamp(DateTime value) =>
    '${value.toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first.replaceAll('Z', '')}Z';
String foldCalendarLine(String line) {
  final output = <String>[];
  var current = '', length = 0;
  for (final rune in line.runes) {
    final text = String.fromCharCode(rune), bytes = utf8.encode(text).length;
    if (length + bytes > 75) {
      output.add(current);
      current = ' ';
      length = 1;
    }
    current += text;
    length += bytes;
  }
  output.add(current);
  return output.join('\r\n');
}

String exportPlanCalendar(FlowRecord plan) {
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Alta Living//Move-in planner//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
  ];
  for (final item in plan.items) {
    final when = DateTime.tryParse(item['when'] as String? ?? '');
    if (when == null) {
      continue;
    }
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:${item['id']}@altaliving.in',
      'DTSTAMP:${calendarStamp(DateTime.now())}',
      'DTSTART:${calendarStamp(when)}',
      'DTEND:${calendarStamp(when.add(const Duration(hours: 1)))}',
      'SUMMARY:${escapeCalendar(item['label'] as String)}',
      'DESCRIPTION:${escapeCalendar('Personal planning item, not a confirmed booking. ${item['note'] ?? ''}')}',
      'END:VEVENT',
    ]);
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(foldCalendarLine).join('\r\n')}\r\n';
}
