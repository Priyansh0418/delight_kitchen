import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/tiffin_package.dart';

class TiffinRepository {
  final SupabaseClient _client;

  TiffinRepository(this._client);

  Future<List<TiffinPackage>> getActiveTiffinPackages() async {
    final response = await _client
        .from('tiffin_packages')
        .select()
        .eq('is_active', true)
        .order('price_full', ascending: true);

    return (response as List)
        .map((data) => TiffinPackage.fromJson(data))
        .toList();
  }
}
