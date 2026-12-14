import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  const AppTheme(this.name, this.scheme, {this.font = 'system'});
  final String name;
  final ColorScheme scheme;
  final String font;
}

/// Temi completi: ognuno ha i suoi colori di sfondo, superficie, accento e secondario.
const appThemes = <AppTheme>[
  // --- Chiari ---
  AppTheme('Latte (Catppuccin)', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF8839EF),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF179299),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFFEA76CB),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFE6E9EF),
    onSurface: Color(0xFF4C4F69),
    surfaceContainerHighest: Color(0xFFDCE0E8),
    outline: Color(0xFF9CA0B0),
    outlineVariant: Color(0xFFBCC0CC),
  )),
  AppTheme('Rosa pastello', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFD4748A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF7B9EC9),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFFB89EC9),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFDF0F2),
    onSurface: Color(0xFF4A3A3F),
    surfaceContainerHighest: Color(0xFFF4E0E4),
    outline: Color(0xFFC9A8AF),
    outlineVariant: Color(0xFFE8D0D6),
  )),
  AppTheme('Menta', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF5FA88A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFD48A7B),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF8AA8D4),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF0F7F4),
    onSurface: Color(0xFF3A4A42),
    surfaceContainerHighest: Color(0xFFE0EEE8),
    outline: Color(0xFFA8C9BA),
    outlineVariant: Color(0xFFD0E4DC),
  )),
  AppTheme('Lavanda', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF8A7BC9),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFD4A87B),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF7BC9B8),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF4F0F9),
    onSurface: Color(0xFF3F3A4A),
    surfaceContainerHighest: Color(0xFFE8E0F2),
    outline: Color(0xFFB8A8C9),
    outlineVariant: Color(0xFFD8D0E8),
  )),
  AppTheme('Pesca', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFD48A7B),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF7BC9B8),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF8AA8D4),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF9F0EC),
    onSurface: Color(0xFF4A3A35),
    surfaceContainerHighest: Color(0xFFF2E0D8),
    outline: Color(0xFFC9A898),
    outlineVariant: Color(0xFFE8D0C8),
  )),
  AppTheme('Cielo', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6B9EC9),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFD48A9A),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF9EC97B),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF0F5F9),
    onSurface: Color(0xFF353F4A),
    surfaceContainerHighest: Color(0xFFE0EAF2),
    outline: Color(0xFFA8BCC9),
    outlineVariant: Color(0xFFD0DEE8),
  )),
  AppTheme('Minimal chiaro', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF5A5A5A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF8A8A8A),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF7A7A7A),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF5F5F5),
    onSurface: Color(0xFF2A2A2A),
    surfaceContainerHighest: Color(0xFFE8E8E8),
    outline: Color(0xFFB0B0B0),
    outlineVariant: Color(0xFFD8D8D8),
  )),
  AppTheme('Oliva chiaro', ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF5F6F2A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF8A6D3B),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF6B5B95),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFD20F39),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF4F5EE),
    onSurface: Color(0xFF2F3A1E),
    surfaceContainerHighest: Color(0xFFE8EADF),
    outline: Color(0xFFA8B08A),
    outlineVariant: Color(0xFFD0D6C0),
  )),
  // --- Scuri ---
  AppTheme('Mocha (Catppuccin)', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFCBA6F7),
    onPrimary: Color(0xFF1E1E2E),
    secondary: Color(0xFF94E2D5),
    onSecondary: Color(0xFF1E1E2E),
    tertiary: Color(0xFFF5C2E7),
    onTertiary: Color(0xFF1E1E2E),
    error: Color(0xFFF38BA8),
    onError: Color(0xFF1E1E2E),
    surface: Color(0xFF181825),
    onSurface: Color(0xFFCDD6F4),
    surfaceContainerHighest: Color(0xFF313244),
    outline: Color(0xFF6C7086),
    outlineVariant: Color(0xFF45475A),
  )),
  AppTheme('Macchiato (Catppuccin)', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFC6A0F6),
    onPrimary: Color(0xFF24273A),
    secondary: Color(0xFF8BD5CA),
    onSecondary: Color(0xFF24273A),
    tertiary: Color(0xFFF5BDE6),
    onTertiary: Color(0xFF24273A),
    error: Color(0xFFED8796),
    onError: Color(0xFF24273A),
    surface: Color(0xFF1E2030),
    onSurface: Color(0xFFCAD3F5),
    surfaceContainerHighest: Color(0xFF363A4F),
    outline: Color(0xFF6E738D),
    outlineVariant: Color(0xFF494D64),
  )),
  AppTheme('Frappé (Catppuccin)', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFCA9EE6),
    onPrimary: Color(0xFF303446),
    secondary: Color(0xFF81C8BE),
    onSecondary: Color(0xFF303446),
    tertiary: Color(0xFFF4B8E4),
    onTertiary: Color(0xFF303446),
    error: Color(0xFFE78284),
    onError: Color(0xFF303446),
    surface: Color(0xFF292C3C),
    onSurface: Color(0xFFC6D0F5),
    surfaceContainerHighest: Color(0xFF414559),
    outline: Color(0xFF737994),
    outlineVariant: Color(0xFF51576D),
  )),
  AppTheme('Notte', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF7B9EC9),
    onPrimary: Color(0xFF1A1F2E),
    secondary: Color(0xFFD48A9A),
    onSecondary: Color(0xFF1A1F2E),
    tertiary: Color(0xFF9EC97B),
    onTertiary: Color(0xFF1A1F2E),
    error: Color(0xFFF38BA8),
    onError: Color(0xFF1A1F2E),
    surface: Color(0xFF1A1F2E),
    onSurface: Color(0xFFD0D8E8),
    surfaceContainerHighest: Color(0xFF2A3244),
    outline: Color(0xFF6B7A99),
    outlineVariant: Color(0xFF3A4560),
  )),
  AppTheme('Minimal scuro', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF9A9A9A),
    onPrimary: Color(0xFF1A1A1A),
    secondary: Color(0xFF7A7A7A),
    onSecondary: Color(0xFF1A1A1A),
    tertiary: Color(0xFF8A8A8A),
    onTertiary: Color(0xFF1A1A1A),
    error: Color(0xFFF38BA8),
    onError: Color(0xFF1A1A1A),
    surface: Color(0xFF1A1A1A),
    onSurface: Color(0xFFE0E0E0),
    surfaceContainerHighest: Color(0xFF2A2A2A),
    outline: Color(0xFF6A6A6A),
    outlineVariant: Color(0xFF3A3A3A),
  )),
  AppTheme('Oliva scuro', ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8A9A5A),
    onPrimary: Color(0xFF1E2418),
    secondary: Color(0xFFB09060),
    onSecondary: Color(0xFF1E2418),
    tertiary: Color(0xFF9A8AB0),
    onTertiary: Color(0xFF1E2418),
    error: Color(0xFFF38BA8),
    onError: Color(0xFF1E2418),
    surface: Color(0xFF1E2418),
    onSurface: Color(0xFFD8E0C8),
    surfaceContainerHighest: Color(0xFF2E3824),
    outline: Color(0xFF7A8A60),
    outlineVariant: Color(0xFF3E4E30),
  )),
];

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

ThemeData buildAppTheme({
  required AppTheme theme,
  String font = 'system',
  double textScale = 1.0,
}) {
  final scheme = theme.scheme;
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
