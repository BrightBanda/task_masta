import 'package:material_ui/material_ui.dart';

/// Colours and shapes carried over from the web prototype's design tokens.
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int night) => Color(dark ? night : light);

  final text = pick(0xFF1A1A1A, 0xFFEAEAEA);
  final muted = pick(0xFF5C5C5C, 0xFFB9B9B9);
  final background = pick(0xFFFAFAFA, 0xFF1A1A1A);
  final card = pick(0xFFFFFFFF, 0xFF242424);
  final secondary = pick(0xFFF4F4F4, 0xFF2E2E2E);
  final border = pick(0xFFD4D4D4, 0xFF3A3A3A);
  final primary = pick(0xFF000000, 0xFFFFFFFF);
  final onPrimary = pick(0xFFFFFFFF, 0xFF1A1A1A);
  final danger = pick(0xFFC62828, 0xFFFF5F56);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: primary,
    onPrimary: onPrimary,
    secondary: primary,
    onSecondary: onPrimary,
    secondaryContainer: secondary,
    onSecondaryContainer: text,
    error: danger,
    onError: onPrimary,
    surface: background,
    onSurface: text,
    onSurfaceVariant: muted,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    surfaceContainerHighest: secondary,
    outline: border,
    outlineVariant: border,
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
  const touch = Size(44, 48);

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: border)),
      titleTextStyle: TextStyle(
        color: primary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape, minimumSize: touch),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: touch,
        foregroundColor: text,
        side: BorderSide(color: border),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: background,
      indicatorColor: secondary,
      height: 64,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: onPrimary,
      shape: const CircleBorder(),
    ),
  );
}
