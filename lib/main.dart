import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/controller.dart';
import 'app/alta_app.dart';
import 'data/repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  try {
    if (url.isEmpty != key.isEmpty) {
      throw StateError(
        'Provide both SUPABASE_URL and SUPABASE_ANON_KEY, or neither for demo mode.',
      );
    }
    final LivingRepository repository;
    if (url.isNotEmpty) {
      await Supabase.initialize(
        url: url,
        publishableKey: key,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      repository = SupabaseRepository(Supabase.instance.client);
    } else {
      repository = DemoRepository(await SharedPreferences.getInstance());
    }
    final controller = LivingController(repository);
    runApp(AltaApp(controller: controller));
    await controller.reload();
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Alta Living could not start. Check the Supabase URL and public key, then restart. '
                'Omit both settings to use the offline demo.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
