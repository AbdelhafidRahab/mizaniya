import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/my_app.dart';

/// App entry — enforces offline typography, registers font attribution,
/// initializes dependency injection, and mounts [MyApp].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Guarantee zero outbound network requests for typography at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['plus_jakarta_sans'], license);
  });

  await setupDependencyInjection();
  runApp(const MyApp());
  unawaited(processRecurringOnStartup());
}
