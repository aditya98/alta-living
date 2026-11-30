import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/neighbourhood.dart';

class CityRepository {
  CityRepository({this.client});
  final SupabaseClient? client;
  Future<List<LocalEvent>> events() async {
    final List<dynamic> rows;
    if (client == null) {
      rows = jsonDecode(
        await rootBundle.loadString('assets/data/events.json'),
      ) as List;
    } else {
      rows = await client!
          .from('local_events')
          .select(
            'id,title,source,url,area,category,status_note,starts_at,ends_at,checked_at',
          )
          .eq('published', true)
          .gte('ends_at', DateTime.now().toUtc().toIso8601String())
          .order('starts_at')
          .limit(60);
    }
    return rows
        .map((e) => LocalEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((e) => e.isUpcoming)
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  Future<String> ask(
    String message,
    String area,
    List<Map<String, String>> history,
  ) async {
    if (client == null) {
      throw StateError(
        'The AI assistant is not connected in demo mode. Explore places and provider links instead.',
      );
    }
    final result = await client!.functions.invoke(
      'living-assistant',
      body: {'message': message, 'area': area, 'history': history},
    );
    final data = Map<String, dynamic>.from(result.data as Map);
    if (data['error'] != null) {
      throw StateError(data['error'] as String);
    }
    return data['reply'] as String;
  }

  Future<Uint8List> speak(String text) async {
    if (client == null) {
      throw StateError('Voice is not connected in demo mode.');
    }
    final result = await client!.functions.invoke(
      'assistant-voice',
      body: {'text': text},
    );
    final data = Map<String, dynamic>.from(result.data as Map);
    if (data['error'] != null) {
      throw StateError(data['error'] as String);
    }
    return base64Decode(data['audio_base64'] as String);
  }
}
