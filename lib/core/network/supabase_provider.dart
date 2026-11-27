import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final Provider<bool> supabaseInitializedProvider = Provider<bool>(
  (Ref ref) => false,
);

final Provider<SupabaseClient?> supabaseClientProvider = Provider<SupabaseClient?>(
  (Ref ref) {
    final bool initialized = ref.watch(supabaseInitializedProvider);
    if (!initialized || !SupabaseConfig.isConfigured) {
      return null;
    }
    return Supabase.instance.client;
  },
);
