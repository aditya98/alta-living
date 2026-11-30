import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/workspace.dart';
import '../domain/account.dart';

// Entity-level revision checks prevent overwriting edits from another device.
// Private data is never silently substituted with local demo data in live mode.
class WorkspaceRepository {
  WorkspaceRepository.demo(this.prefs) : client = null;
  WorkspaceRepository.live(this.client) : prefs = null;
  final SharedPreferences? prefs;
  final SupabaseClient? client;
  bool get isDemo => prefs != null;
  Future<List<FlowRecord>> records() async {
    if (isDemo) {
      return (prefs!.getStringList('flow_records') ?? [])
          .map(
            (s) => FlowRecord.fromJson(jsonDecode(s) as Map<String, dynamic>),
          )
          .toList();
    }
    if (client!.auth.currentUser == null) {
      return [];
    }
    final rows = await client!.rpc('flow_catalog');
    return (rows as List)
        .map((v) => FlowRecord.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  Future<FlowRecord?> record(String id) async {
    if (isDemo) {
      return (await records()).where((r) => r.id == id).firstOrNull;
    }
    final row = await client!.rpc('get_flow_record', params: {'p_id': id});
    return row == null
        ? null
        : FlowRecord.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<FlowRecord> save(FlowRecord record) async {
    if (record.kind == 'profile') validateProfileDetails(record.data);
    if (record.name.trim().isEmpty ||
        record.name.length > 100 ||
        jsonEncode(record.data).length > 100000) {
      throw ArgumentError(
        'Use a name under 100 characters and a smaller document.',
      );
    }
    if (isDemo) {
      final rows = await records();
      final index = rows.indexWhere((r) => r.id == record.id);
      if (index >= 0 && rows[index].revision != record.revision ||
          index < 0 && record.revision != 0) {
        throw StateError('This item changed. Refresh before saving.');
      }
      if (index < 0 && rows.length >= 200) {
        throw StateError('You have reached the 200-item workspace limit.');
      }
      if (record.kind == 'profile' &&
          rows.any((r) => r.kind == 'profile' && r.id != record.id)) {
        throw StateError('A profile already exists.');
      }
      final next = record.copy(
        name: record.name.trim(),
        revision: record.revision + 1,
      );
      if (index < 0) {
        rows.insert(0, next);
      } else {
        rows[index] = next;
      }
      await prefs!.setStringList(
        'flow_records',
        rows.map((r) => jsonEncode(r.toJson())).toList(),
      );
      return next;
    }
    return FlowRecord.fromJson(
      Map<String, dynamic>.from(
        await client!.rpc(
          'write_flow_record',
          params: {
            'p_id': record.id,
            'p_kind': record.kind,
            'p_name': record.name.trim(),
            'p_data': record.data,
            'p_expected_revision': record.revision,
          },
        ) as Map,
      ),
    );
  }

  Future<void> delete(FlowRecord record) async {
    if (isDemo) {
      final rows = await records();
      final found = rows.where((r) => r.id == record.id).firstOrNull;
      if (found == null || found.revision != record.revision) {
        throw StateError('This item changed. Refresh before deleting.');
      }
      rows.removeWhere((r) => r.id == record.id);
      await prefs!.setStringList(
        'flow_records',
        rows.map((r) => jsonEncode(r.toJson())).toList(),
      );
      await prefs!.remove('flow_share_${record.id}');
      return;
    }
    await client!.rpc(
      'delete_flow_record',
      params: {'p_id': record.id, 'p_expected_revision': record.revision},
    );
  }

  Future<String> share(FlowRecord record) async {
    if (!['collection', 'guide'].contains(record.kind)) {
      throw StateError('Only a collection or guide can be shared.');
    }
    if (isDemo) {
      throw StateError(
        'Public sharing needs Supabase. Local demo records cannot be shared across devices.',
      );
    }
    return await client!.rpc('share_flow_record', params: {'p_id': record.id})
        as String;
  }

  Future<void> revokeShare(FlowRecord record) async {
    if (isDemo) {
      return;
    }
    await client!.rpc('revoke_flow_share', params: {'p_id': record.id});
  }

  Future<FlowRecord?> shared(String token) async {
    if (isDemo) {
      return null;
    }
    final row = await client!.rpc(
      'read_flow_share',
      params: {'p_token': token},
    );
    if (row == null) {
      return null;
    }
    return FlowRecord.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<void> resetPassword(String email) async {
    if (isDemo) {
      throw StateError('Password recovery needs a real Supabase account.');
    }
    await client!.auth.resetPasswordForEmail(
      email,
      redirectTo: const String.fromEnvironment('AUTH_REDIRECT_URL').isEmpty
          ? null
          : const String.fromEnvironment('AUTH_REDIRECT_URL'),
    );
  }

  Future<void> changePassword(String password) async {
    if (password.length < 8) {
      throw ArgumentError('Use at least eight characters.');
    }
    if (isDemo) {
      throw StateError('The demo has no real password.');
    }
    await client!.auth.updateUser(UserAttributes(password: password));
  }

  Future<List<Map<String, dynamic>>> notifications() async {
    if (isDemo) {
      final read = (prefs!.getStringList('flow_read_notifications') ?? [])
          .toSet();
      return (prefs!.getStringList('demo_bookings') ?? []).map((s) {
        final b = jsonDecode(s) as Map<String, dynamic>;
        return <String, dynamic>{
          'id': b['id'],
          'booking_id': b['id'],
          'title': '${b['home_name']}: ${b['status']}',
          'message': 'Local demo request status. No real unit is reserved.',
          'read_at': read.contains(b['id']) ? 'read' : null,
        };
      }).toList();
    }
    if (client!.auth.currentUser == null) {
      return [];
    }
    return await client!
        .from('flow_notifications')
        .select('id,booking_id,title,message,read_at,created_at')
        .order('created_at', ascending: false)
        .limit(100);
  }

  Future<void> markNotification(String id) async {
    if (isDemo) {
      final read =
          (prefs!.getStringList('flow_read_notifications') ?? []).toSet()
            ..add(id);
      await prefs!.setStringList('flow_read_notifications', read.toList());
      return;
    }
    await client!
        .from('flow_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }
}
