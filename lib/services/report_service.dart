
import 'package:supabase_flutter/supabase_flutter.dart';

class ReportService {
  final SupabaseClient _client;

  ReportService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  static const List<String> reportReasons = [
    'Incorrect information',
    'Wrong location',
    'Inappropriate content',
    'Duplicate discovery',
    'Fake or misleading content',
    'Other',
  ];

  Future<void> submitReport({
    required String discoveryId,
    required String reason,
    String? details,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in before submitting a report.');
    }

    if (!reportReasons.contains(reason)) {
      throw Exception('Please select a valid report reason.');
    }

    await _client.from('community_reports').insert({
      'discovery_id': discoveryId,
      'reporter_id': user.id,
      'reason': reason,
      'details': details?.trim().isEmpty == true
          ? null
          : details?.trim(),
    });
  }
}
