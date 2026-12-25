import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = await initLocalDependencies();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(deps.db),
        sharedPreferencesProvider.overrideWithValue(deps.prefs),
      ],
      child: const ZhizhidiandianApp(),
    ),
  );
}
