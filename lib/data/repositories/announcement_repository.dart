import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/announcement.dart';

class AnnouncementRepository {
  final SupabaseClient _client;

  AnnouncementRepository(this._client);

  Future<List<Announcement>> getActiveAnnouncements() async {
    final response = await _client
        .from('announcements')
        .select()
        .eq('is_active', true)
        .order('created_at', ascending: false);

    return (response as List)
        .map((data) => Announcement.fromJson(data))
        .toList();
  }

  Future<void> createAnnouncement(
    String title,
    String message,
    String userId,
  ) async {
    await _client.from('announcements').insert({
      'title': title,
      'message': message,
      'created_by': userId,
      'is_active': true,
    });
  }
}
