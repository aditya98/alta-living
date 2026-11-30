import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models.dart';

class OperationsRepository {
  const OperationsRepository(this.client);
  final SupabaseClient? client;
  Future<bool> authorized() async =>
      client != null && client!.auth.currentUser != null
      ? await client!.rpc('is_alta_staff') as bool
      : false;
  Future<List<Map<String, dynamic>>> bookings() async =>
      (await client!.rpc('staff_booking_queue') as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  Future<List<Map<String, dynamic>>> submissions() async =>
      (await client!.rpc('staff_submission_queue') as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  Future<void> review(String id, String action, String note) async {
    await client!.rpc(
      'staff_review_booking',
      params: {'p_id': id, 'p_action': action, 'p_note': note},
    );
  }

  Future<void> updateHome(
    Home home,
    double rent,
    StayRules rules,
    bool published, {
    String? image,
  }) async {
    await client!.rpc(
      'staff_update_home',
      params: {
        'p_id': home.id,
        'p_monthly_rent': rent,
        'p_rules': rules.toJson(),
        'p_published': published,
        'p_expected_revision': home.revision,
        'p_image': image,
      },
    );
  }

  Future<List<Map<String, dynamic>>> homes() async =>
      (await client!.rpc('staff_home_catalog') as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  Future<String> createDraft(
    Map<String, dynamic> home, {
    String? submissionId,
  }) async => await client!.rpc(
    'staff_create_draft_home',
    params: {'p_home': home, 'p_submission_id': submissionId},
  ) as String;
}
