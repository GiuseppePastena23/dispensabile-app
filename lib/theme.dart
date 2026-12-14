import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class Palette {
  const Palette(this.name, this.accent, this.secondary);
  final String name;
  final Color accent;
  final Color secondary;
}

const palettes = <Palette>[
  // Esistenti
  Palette('Oliva', Color(0xFF5F6F2A), Color(0xFF8A6D3B)),
  Palette('Terracotta', Color(0xFFB4562D), Color(0xFF7A4B5E)),
  Palette('Blu', Color(0xFF2F5D7C), Color(0xFF5B8C5A)),
  Palette('Viola', Color(0xFF6A4C93), Color(0xFFB4552D)),
  Palette('Rosa', Color(0xFFA64B6B), Color(0xFF4E6E58)),
  Palette('Teal', Color(0xFF2E6F63), Color(0xFF6B5B95)),
  // Pastello
  Palette('Rosa pastello', Color(0xFFE8A2AF), Color(0xFFB8C5E8)),
  Palette('Menta', Color(0xFF9FD8C5), Color(0xFFE8B4C8)),
  Palette('Lavanda', Color(0xFFC5B4E8), Color(0xFFE8D4A2)),
  Palette('Pesca', Color(0xFFE8C4A2), Color(0xFFA2C8E8)),
  Palette('Cielo', Color(0xFFA2C8E8), Color(0xFFE8A2B4)),
  Palette('Limone', Color(0xFFE8E0A2), Color(0xFFA2E8C8)),
  Palette('Corallo', Color(0xFFE8A2A2), Color(0xFFA2D8E8)),
  // Catppuccin
  Palette('Catppuccin Latte', Color(0xFF8839EF), Color(0xFF179299)),
  Palette('Catppuccin Frappe', Color(0xFFCA9EE6), Color(0xFF81C8BE)),
  Palette('Catppuccin Macchiato', Color(0xFFC6A0F6), Color(0xFF8BD5CA)),
  Palette('Catppuccin Mocha', Color(0xFFCBA6F7), Color(0xFF94E2D5)),
];

/// Font disponibili. 'system' usa il font di default del telefono.
const appFonts = <String>['system', 'Nunito', 'Quicksand', 'Poppins', 'Inter', 'Lato', 'Roboto'];

TextStyle? _fontStyle(String font) {
  switch (font) {
    case 'Nunito':
      return GoogleFonts.nunito();
    case 'Quicksand':
      return GoogleFonts.quicksand();
    case 'Poppins':
      return GoogleFonts.poppins();
    case 'Inter':
      return GoogleFonts.inter();
    case 'Lato':
      return GoogleFonts.lato();
    case 'Roboto':
      return GoogleFonts.roboto();
    default:
      return null;
  }
}

Color _onColor(Color color) => color.computeLuminance() > 0.45 ? Colors.black87 : Colors.white;

ThemeData buildAppTheme({
  required bool dark,
  required Palette palette,
  required bool autoSecondary,
  String font = 'system',
  double textScale = 1.0,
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

  final base = ThemeData(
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

  final fontStyle = _fontStyle(font);
  final textTheme = fontStyle == null
      ? base.textTheme
      : base.textTheme.apply(fontFamily: fontStyle.fontFamily);
  return base.copyWith(
    textTheme: textTheme,
    primaryTextTheme: textTheme,
  );
}
