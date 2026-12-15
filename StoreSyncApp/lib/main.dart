import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/prefs/app_prefs.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Manrope vem empacotada em assets/google_fonts: o app abre sem internet.
  GoogleFonts.config.allowRuntimeFetching = false;

  Intl.defaultLocale = 'pt_BR';
  await initializeDateFormatting('pt_BR');

  final prefs = AppPrefs(await SharedPreferences.getInstance());

  runApp(ProviderScope(
    retry: semRetentativa,
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: const StoreSyncApp(),
  ));
}
