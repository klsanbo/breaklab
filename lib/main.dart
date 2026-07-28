import 'package:flutter/material.dart';

import 'features/record_test/record_test_screen.dart';
import 'services/storage/capture_repository.dart';
import 'widgets/app_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final captureRepository = CaptureRepository();
  await captureRepository.initialize();

  runApp(BreakSpeedTesterApp(captureRepository: captureRepository));
}

class BreakSpeedTesterApp extends StatelessWidget {
  const BreakSpeedTesterApp({super.key, required this.captureRepository});

  final CaptureRepository captureRepository;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF126C64),
      brightness: Brightness.light,
    );

    return AppScope(
      captureRepository: captureRepository,
      child: MaterialApp(
        title: 'Break Speed Tester',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: colorScheme,
          scaffoldBackgroundColor: colorScheme.surface,
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
          ),
          cardTheme: const CardThemeData(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
        ),
        home: const RecordTestScreen(),
      ),
    );
  }
}
