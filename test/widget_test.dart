import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mizaniya/core/database/app_database.dart';
import 'package:mizaniya/core/di/dependency_injection.dart';
import 'package:mizaniya/core/routing/routes.dart';
import 'package:mizaniya/my_app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    await getIt.reset();
    await setupDependencyInjection(
      database: AppDatabase.forTesting(NativeDatabase.memory()),
      initialLocation: AppRoutes.dashboard,
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('launches into Overview dashboard with navigation shell', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsWidgets);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('0.00 DA'), findsNWidgets(3));
    expect(find.text('100% Local & Private'), findsOneWidget);

    // Unmount the widget tree and drain Drift's 0ms stream cleanup timer.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('desktop shortcut Ctrl+5 navigates from Overview to Settings', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Export Transactions (CSV)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
