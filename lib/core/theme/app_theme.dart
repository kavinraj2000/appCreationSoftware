import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// "#E53935" -> Color. Returns the fallback for anything invalid.
Color hexColor(String hex, Color fallback) {
  final h = hex.replaceFirst('#', '');
  final value = h.length == 6 ? int.tryParse('FF$h', radix: 16) : null;
  return value == null ? fallback : Color(value);
}

/// Black or white, whichever is readable on this color.
Color readableOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : Colors.black;

ThemeMode themeModeOf(ThemeConfig t) => switch (t.mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// Fonts that exist on every Android phone, so nothing has to be downloaded.
String? fontFamilyOf(ThemeConfig t) => switch (t.font) {
      'serif' => 'serif',
      'mono' => 'monospace',
      'condensed' => 'sans-serif-condensed',
      'casual' => 'casual',
      _ => null,
    };

OutlinedBorder buttonShapeOf(ThemeConfig t) => switch (t.buttonShape) {
      'pill' => const StadiumBorder(),
      'square' => const RoundedRectangleBorder(),
      _ =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radius)),
    };

double buttonHeightOf(ThemeConfig t) => switch (t.buttonSize) {
      'small' => 38,
      'large' => 56,
      _ => 48,
    };

ThemeData buildTheme(ThemeConfig t, Brightness brightness) {
  final primary = hexColor(t.primary, Colors.blue);
  final secondary = hexColor(t.secondary, primary);
  final light = brightness == Brightness.light;

  // Light mode uses the exact brand color. Dark mode uses a lighter shade
  // of it that Material works out, so text stays readable.
  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: brightness,
    primary: light ? primary : null,
    onPrimary: light ? readableOn(primary) : null,
    secondary: secondary,
    onSecondary: readableOn(secondary),
  );
  final shape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radius));

  final buttonShape = buttonShapeOf(t);
  final buttonSize = Size(64, buttonHeightOf(t));

  return ThemeData(
    colorScheme: scheme,
    fontFamily: fontFamilyOf(t),
    appBarTheme: AppBarTheme(
      backgroundColor: light ? scheme.primary : scheme.surface,
      foregroundColor: light ? scheme.onPrimary : scheme.onSurface,
    ),
    cardTheme: CardThemeData(shape: shape, clipBehavior: Clip.antiAlias),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(shape: buttonShape, minimumSize: buttonSize),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(shape: buttonShape, minimumSize: buttonSize),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style:
          ElevatedButton.styleFrom(shape: buttonShape, minimumSize: buttonSize),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: buttonShape),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(t.radius)),
    ),
  );
}
