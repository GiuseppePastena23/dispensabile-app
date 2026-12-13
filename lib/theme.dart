import 'package:flutter/material.dart';

class Palette {
  const Palette(this.name, this.accent, this.secondary);
  final String name;
  final Color accent;
  final Color secondary;
}

const palettes = <Palette>[
  Palette('Oliva', Color(0xFF5F6F2A), Color(0xFF8A6D3B)),
  Palette('Terracotta', Color(0xFFB4562D), Color(0xFF7A4B5E)),
  Palette('Blu', Color(0xFF2F5D7C), Color(0xFF5B8C5A)),
  Palette('Viola', Color(0xFF6A4C93), Color(0xFFB4552D)),
  Palette('Rosa', Color(0xFFA64B6B), Color(0xFF4E6E58)),
  Palette('Teal', Color(0xFF2E6F63), Color(0xFF6B5B95)),
];

Color _onColor(Color color) => color.computeLuminance() > 0.45 ? Colors.black87 : Colors.white;

ThemeData buildAppTheme({
  required bool dark,
  required Palette palette,
  required bool autoSecondary,
}) {
  final brightness = dark ? Brightness.dark : Brightness.light;
  var scheme = ColorScheme.fromSeed(seedColor: palette.accent, brightness: brightness);

  if (!autoSecondary) {
    scheme = scheme.copyWith(
      secondary: palette.secondary,
      onSecondary: _onColor(palette.secondary),
      secondaryContainer: Color.alphaBlend(palette.secondary.withValues(alpha: 0.18), scheme.surface),
      onSecondaryContainer: scheme.onSurface,
    );
  }

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      isDense: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      circularTrackColor: scheme.surfaceContainerHighest,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
  );
}
