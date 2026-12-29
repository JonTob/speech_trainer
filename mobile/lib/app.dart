import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'features/home/home_screen.dart';

class SpeechTrainerApp extends StatelessWidget {
  const SpeechTrainerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sprechraum',
    debugShowCheckedModeBanner: false,
    theme: appTheme,
    home: const HomeScreen(),
  );
}

final appTheme = _buildTheme();

ThemeData _buildTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return ThemeData(
    colorScheme: const ColorScheme.light(
      primary: AppColors.ink,
      secondary: AppColors.ink,
      secondaryContainer: AppColors.selected,
      onSecondaryContainer: AppColors.ink,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.muted,
      outlineVariant: AppColors.line,
      error: AppColors.red,
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
    ),
    chipTheme: ChipThemeData(shape: shape),
    dialogTheme: DialogThemeData(shape: shape),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      alignLabelWithHint: true,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: shape),
    ),
  );
}
