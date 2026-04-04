import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserRepository {
  final SupabaseClient _client;

  UserRepository(this._client);

  Future<Map<String, dynamic>?> getProfile(String userId) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return response;
  }

  Future<void> updateProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? address,
    String? avatarUrl,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final payload = <String, dynamic>{
      'id': userId,
      'email': user.email,
    };
    if (fullName != null && fullName.isNotEmpty) payload['full_name'] = fullName;
    if (phone != null && phone.isNotEmpty) payload['phone'] = phone;
    if (address != null) payload['address'] = address;
    if (avatarUrl != null) payload['avatar_url'] = avatarUrl;

    await _client.from('profiles').upsert(payload, onConflict: 'id');

    await _client.auth.updateUser(
      UserAttributes(
        data: {
          if (fullName != null && fullName.isNotEmpty) 'full_name': fullName,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
        },
      ),
    );
  }

  /// Upload avatar image to Supabase Storage and return its public URL
  Future<String> uploadAvatar(String userId, File imageFile) async {
    final fileExt = imageFile.path.split('.').last.toLowerCase();
    final filePath = '$userId/avatar.$fileExt';

    // Upload (overwrite if exists)
    await _client.storage.from('avatars').upload(
      filePath,
      imageFile,
      fileOptions: const FileOptions(upsert: true),
    );

    // Get public URL
    final publicUrl = _client.storage.from('avatars').getPublicUrl(filePath);

    // Save URL to profile
    await _client.from('profiles').upsert({
      'id': userId,
      'avatar_url': '$publicUrl?t=${DateTime.now().millisecondsSinceEpoch}',
    }, onConflict: 'id');

    return publicUrl;
  }

  Future<List<Map<String, dynamic>>> getNotifications(String userId) async {
    final response = await _client
        .from('app_notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  /// Mark all unread notifications as read for a given user.
  /// Returns the list of updated notifications so the stream picks up changes.
  Future<void> markAllNotificationsAsRead(String userId) async {
    await _client
        .from('app_notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  // For Admin: Get all users with their active subscription
  Future<List<Map<String, dynamic>>> getAllUsersWithSubscriptions() async {
    final response = await _client
        .from('profiles')
        .select('''
      *,
      subscriptions(
        id,
        status,
        start_date,
        end_date,
        leave_days_extended,
        tiffin_packages(name, type)
      )
    ''')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }
}
