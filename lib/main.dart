import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/app.dart';
import 'package:kom/core/network/supabase_config.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(
    const <DeviceOrientation>[DeviceOrientation.portraitUp],
  );

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.bgNightSky,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  bool supabaseReady = false;
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.supabaseUrl,
        publishableKey: SupabaseConfig.supabaseAnonKey,
      );
      supabaseReady = true;
    } on Object {
      supabaseReady = false;
    }
  }

  runApp(
    ProviderScope(
      overrides: <Override>[
        supabaseInitializedProvider.overrideWithValue(supabaseReady),
      ],
      child: const KomApp(),
    ),
  );
}
