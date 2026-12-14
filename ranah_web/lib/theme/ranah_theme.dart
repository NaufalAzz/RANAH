import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

/// Ink ramp: night sea navy, one hue family for every surface. Cyan is the
/// single chrome accent; volcano status colors stay reserved for meaning.
abstract final class RanahColors {
  static const headerStart = Color(0xFF0C1626);
  static const headerEnd = Color(0xFF0C1626);
  static const banner = Color(0xFF131E31);
  static const backgroundStart = RanahPalette.pageBackground;
  static const backgroundMiddle = RanahPalette.deep;
  static const primary = Color(0xFF0E3B52);
  static const cardBlue = Color(0xFF131E31);
  static const white = Colors.white;
  static const ink = Color(0xFF172742);
  static const muted = Color(0xFF596474);
  static const focus = Color(0xFF0F6C82);
  static const error = Color(0xFFB42336);
  static const headerMuted = Color(0xFFA9B6C9);
  static const eruption = Color(0xFFD51E25);
  static const shelter = Color(0xFFF39A00);
  static const aid = Color(0xFF74839A);

  /// Surfaces and text for dark (ink) pages.
  static const surface = Color(0xFF131E31);
  static const surfaceRaised = Color(0xFF1A2740);
  static const line = Color(0x1FFFFFFF);
  static const onInk = Color(0xFFEEF2F8);
  static const onInkSecondary = Color(0xFFB4C1D4);
  static const onInkMuted = Color(0xFF8B99AD);
  static const accent = Color(0xFF62D2E0);
}

abstract final class RanahLayout {
  /// Shared desktop content ceiling: wide enough for information-heavy pages
  /// while keeping long text and tables within a readable measure.
  static const maxContentWidth = 1480.0;
}

/// Shared dimensions and typography for page title bars.
abstract final class RanahPageHeaderStyle {
  static const minHeight = 88.0;
  static const horizontalPadding = 16.0;
  static const verticalPadding = 12.0;
  static const iconSize = 30.0;
  static const iconGap = 12.0;

  static const kicker = TextStyle(
    color: RanahColors.accent,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
    letterSpacing: .2,
  );
  static const title = TextStyle(
    fontSize: 24,
    letterSpacing: -.2,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );
  static const subtitle = TextStyle(
    color: RanahColors.onInkSecondary,
    fontSize: 14,
    height: 1.4,
  );

  static TextStyle kickerFor(BuildContext context) =>
      kicker.copyWith(color: context.ranah.accent);

  static TextStyle titleFor(BuildContext context) =>
      title.copyWith(color: context.ranah.textPrimary);

  static TextStyle subtitleFor(BuildContext context) =>
      subtitle.copyWith(color: context.ranah.textSecondary);
}

/// Shared map viewport sizing for page maps across responsive screen sizes.
abstract final class RanahMapLayout {
  static double heightFor({
    required double screenWidth,
    required double screenHeight,
  }) {
    final compact = screenWidth < 700;
    if (compact) return (screenHeight * .48).clamp(300.0, 440.0).toDouble();
    if (screenWidth < 1000) {
      return (screenHeight * .55).clamp(380.0, 560.0).toDouble();
    }
    return (screenHeight * .58).clamp(440.0, 680.0).toDouble();
  }
}

/// Shared spacing scale for page rhythm and component interiors.
abstract final class RanahSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 40.0;
}

/// Shared corner sizes for controls, content surfaces, and rounded badges.
abstract final class RanahRadii {
  static const xs = 4.0;
  static const sm = 2.0;
  static const md = 6.0;
  static const lg = 4.0;
  static const pill = 24.0;
}

abstract final class RanahTheme {
  static ThemeData get dark => _build(RanahThemeTokens.dark);
  static ThemeData get light => _build(RanahThemeTokens.light);

  static ThemeData _build(RanahThemeTokens tokens) {
    final brightness = tokens.isDark ? Brightness.dark : Brightness.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      tooltipTheme: RanahTooltip.theme,
      fontFamily: ranahFontFamily,
      scaffoldBackgroundColor: tokens.pageBg,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [tokens],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: tokens.accent,
        onPrimary: tokens.onAccent,
        secondary: tokens.surfaceRaised,
        onSecondary: tokens.textPrimary,
        error: tokens.eruption,
        onError: Colors.white,
        surface: tokens.surface,
        onSurface: tokens.textPrimary,
        outline: tokens.lineStrong,
        outlineVariant: tokens.line,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          color: tokens.textSecondary,
          fontSize: 14,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RanahRadii.lg),
          side: BorderSide(color: tokens.line),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(color: tokens.surface),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: tokens.textPrimary, fontSize: 16),
        bodyMedium: TextStyle(color: tokens.textPrimary, fontSize: 16),
        bodySmall: TextStyle(color: tokens.textSecondary, fontSize: 12),
        titleLarge: TextStyle(
          color: tokens.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: tokens.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        labelLarge: const TextStyle(fontSize: 16),
        labelMedium: const TextStyle(fontSize: 14),
        labelSmall: const TextStyle(fontSize: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: RanahSpacing.lg,
          vertical: RanahSpacing.md,
        ),
        hintStyle: TextStyle(color: tokens.textMuted),
        labelStyle: TextStyle(color: tokens.textSecondary),
        floatingLabelStyle: TextStyle(color: tokens.accent),
        errorStyle: TextStyle(color: tokens.eruptionText),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(RanahRadii.sm)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(RanahRadii.sm)),
          borderSide: BorderSide(color: tokens.lineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(RanahRadii.sm)),
          borderSide: BorderSide(color: tokens.focus, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(RanahRadii.sm)),
          borderSide: BorderSide(color: tokens.eruption),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(RanahRadii.sm)),
          borderSide: BorderSide(color: tokens.eruption, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RanahRadii.sm),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.accent,
          foregroundColor: tokens.onAccent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RanahRadii.sm),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          side: BorderSide(color: tokens.lineStrong),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RanahRadii.sm),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.accent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.md),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RanahRadii.sm),
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return tokens.textMuted;
          if (states.contains(WidgetState.selected)) return tokens.eruption;
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: BorderSide(color: tokens.lineStrong, width: 2),
      ),
      iconTheme: IconThemeData(color: tokens.textPrimary),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
