import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const cobalt = Color(0xFF1553E8);
const blueFill = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF296DFF), Color(0xFF1041C7)],
);

ThemeData buildTheme(Brightness brightness, {Color? brand}) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF040405) : const Color(0xFFF5F6F9);
  final text = dark ? const Color(0xFFF6F6F7) : const Color(0xFF101116);
  final muted = dark ? const Color(0xFFACADB4) : const Color(0xFF606473);
  final accent =
      brand ?? (dark ? const Color(0xFF80A8FF) : const Color(0xFF0F49CB));
  final border = dark ? const Color(0xFF28282C) : const Color(0xFFDFE2EA);
  final surface = dark ? const Color(0xFF101012) : Colors.white;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: brand ?? cobalt,
        brightness: brightness,
      ).copyWith(
        primary: accent,
        onPrimary: dark ? const Color(0xFF05132D) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF12264C)
            : const Color(0xFFE6EEFF),
        onPrimaryContainer: accent,
        surface: surface,
        onSurface: text,
        onSurfaceVariant: muted,
        surfaceContainerLow: dark
            ? const Color(0xFF19191C)
            : const Color(0xFFF0F2F7),
        outlineVariant: border,
        outline: muted,
        surfaceTint: Colors.transparent,
      );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    fontFamilyFallback: const ['Roboto', 'PdfSans'],
    scaffoldBackgroundColor: background,
  );
  TextStyle headline(double size) => TextStyle(
    fontFamily: 'Manrope',
    fontSize: size,
    fontWeight: FontWeight.w600,
    height: 1.18,
    letterSpacing: -0.035 * size,
    color: text,
  );
  final type = base.textTheme
      .apply(bodyColor: text, displayColor: text)
      .copyWith(
        displaySmall: headline(34),
        headlineMedium: headline(28),
        headlineSmall: headline(24),
        titleLarge: headline(20),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          height: 1.35,
          color: text,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: text,
        ),
        bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: text),
        bodySmall: TextStyle(fontSize: 12, height: 1.45, color: muted),
      )
      .apply(
        fontFamily: 'Manrope',
        fontFamilyFallback: const ['Roboto', 'PdfSans'],
      );
  final radius = BorderRadius.circular(16);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  final buttonLabel = const TextStyle(
    fontFamily: 'Manrope',
    fontWeight: FontWeight.w700,
    fontSize: 15,
  );
  return base.copyWith(
    textTheme: type,
    appBarTheme: AppBarTheme(
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleSpacing: 20,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 68,
      backgroundColor: background,
      foregroundColor: text,
      titleTextStyle: type.headlineSmall,
    ),
    dividerTheme: DividerThemeData(space: 1, thickness: 1, color: border),
    dividerColor: border,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: buttonLabel,
        backgroundColor: brand ?? cobalt,
        foregroundColor: Colors.white,
        backgroundBuilder: (context, states, child) =>
            states.contains(WidgetState.disabled)
            ? child!
            : Ink(
                decoration: const ShapeDecoration(
                  shape: StadiumBorder(),
                  gradient: blueFill,
                ),
                child: child,
              ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: shape,
        side: BorderSide(color: border),
        textStyle: buttonLabel,
        foregroundColor: text,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: buttonLabel,
        foregroundColor: accent,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      hintStyle: TextStyle(color: muted),
      labelStyle: TextStyle(color: muted),
      border: OutlineInputBorder(borderRadius: radius),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
    popupMenuTheme: PopupMenuThemeData(shape: shape, color: surface),
  );
}
