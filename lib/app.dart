// File: lib/app.dart
import 'package:flutter/material.dart';
import 'features/emotion_scan/presentation/emotion_scan_screen.dart';

class EmotionScannerApp extends StatelessWidget {
  const EmotionScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Emotion Scanner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: Colors.cyanAccent,
          secondary: Colors.purpleAccent,
          surface: Color(0xFF121212),
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: Colors.cyanAccent,
          thumbColor: Colors.cyanAccent,
          overlayColor: Colors.cyanAccent.withOpacity(0.2),
          inactiveTrackColor: Colors.white24,
        ),
      ),
      home: const EmotionScanScreen(),
    );
  }
}
