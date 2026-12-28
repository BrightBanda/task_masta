import 'package:material_ui/material_ui.dart';

/// Warm cream palette from the "01 Tasks Today" design.
///
/// Light values are the verified design hexes. Dark values are derived
/// warm greys (no verified dark hexes exist yet) so other screens keep
/// separating surfaces without a redesign pass.
/// Deeper cream background (#EDE8E1) under brighter warm-paper cards
/// (#FFFCF7) gives clear tonal separation instead of a near-white wash.
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int night) => Color(dark ? night : light);

  final text = pick(0xFF191817, 0xFFF2EFE9);
  final muted = pick(0xFF5F5A55, 0xFFB8B0A6);
  final background = pick(0xFFEDE8E1, 0xFF171512);
  final card = pick(0xFFFFFCF7, 0xFF292522);
  // Burnt-orange tint surface in light mode; warm brown-grey in dark.
  final secondary = pick(0xFFFBEEDD, 0xFF3A2F24);
  // Very subtle hairline so dark surfaces still separate; the design
  // itself is borderless tonal.
  final border = pick(0xFFE2DDD5, 0xFF3E3832);
  final primary = pick(0xFF111110, 0xFFF2EFE9);
  final onPrimary = pick(0xFFFFFFFF, 0xFF171512);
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
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: touch,
      ),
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
