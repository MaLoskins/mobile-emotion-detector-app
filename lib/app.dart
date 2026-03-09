// File: lib/app.dart
import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'features/emotion_scan/presentation/emotion_scan_screen.dart';

class EmotionScannerApp extends StatelessWidget {
  const EmotionScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Emotion Scanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.materialTheme(),
      home: const EmotionScanScreen(),
    );
  }
}
