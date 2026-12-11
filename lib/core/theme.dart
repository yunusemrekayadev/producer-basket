import 'package:flutter/material.dart';

/// Brand tokens for Producer Basket: a farmers' market palette with leafy
/// greens, a harvest orange accent, and linen surfaces that become a quiet
/// evening market in dark mode.
@immutable
class MarketPalette extends ThemeExtension<MarketPalette> {
  const MarketPalette({
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.harvest,
    required this.onHarvest,
    required this.lowStock,
    required this.soldOut,
    required this.ticket,
  });

  final Color heroStart;
  final Color heroEnd;
  final Color onHero;
  final Color harvest;
  final Color onHarvest;
  final Color lowStock;
  final Color soldOut;
  final Color ticket;

  static const light = MarketPalette(
    heroStart: Color(0xff2f6b2a),
    heroEnd: Color(0xff6f9a2f),
    onHero: Colors.white,
    harvest: Color(0xffe07a1f),
    onHarvest: Colors.white,
    lowStock: Color(0xffb85a00),
    soldOut: Color(0xff9a3b32),
    ticket: Color(0xfffff4dc),
  );

  static const dark = MarketPalette(
    heroStart: Color(0xff21481f),
    heroEnd: Color(0xff4a6a22),
    onHero: Color(0xfff2fbe8),
    harvest: Color(0xffffa45c),
    onHarvest: Color(0xff3a1a00),
    lowStock: Color(0xffffb56b),
    soldOut: Color(0xffffa59b),
    ticket: Color(0xff2c3324),
  );

  LinearGradient get hero => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroStart, heroEnd],
  );

  @override
  MarketPalette copyWith({
    Color? heroStart,
    Color? heroEnd,
    Color? onHero,
    Color? harvest,
    Color? onHarvest,
    Color? lowStock,
    Color? soldOut,
    Color? ticket,
  }) => MarketPalette(
    heroStart: heroStart ?? this.heroStart,
    heroEnd: heroEnd ?? this.heroEnd,
    onHero: onHero ?? this.onHero,
    harvest: harvest ?? this.harvest,
    onHarvest: onHarvest ?? this.onHarvest,
    lowStock: lowStock ?? this.lowStock,
    soldOut: soldOut ?? this.soldOut,
    ticket: ticket ?? this.ticket,
  );

  @override
  MarketPalette lerp(MarketPalette? other, double t) {
    if (other == null) return this;
    return MarketPalette(
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
      harvest: Color.lerp(harvest, other.harvest, t)!,
      onHarvest: Color.lerp(onHarvest, other.onHarvest, t)!,
      lowStock: Color.lerp(lowStock, other.lowStock, t)!,
      soldOut: Color.lerp(soldOut, other.soldOut, t)!,
      ticket: Color.lerp(ticket, other.ticket, t)!,
    );
  }
}

extension MarketThemeContext on BuildContext {
  MarketPalette get market =>
      Theme.of(this).extension<MarketPalette>() ?? MarketPalette.light;
}

ThemeData buildMarketTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff3e7a2e),
        brightness: brightness,
      ).copyWith(
        surface: light ? const Color(0xfffbf9f1) : const Color(0xff141a12),
        surfaceContainerLowest: light ? Colors.white : const Color(0xff10150e),
        surfaceContainerLow: light
            ? const Color(0xfff4f2e6)
            : const Color(0xff1b2219),
        surfaceContainer: light
            ? const Color(0xffeeecdf)
            : const Color(0xff20281d),
        surfaceContainerHigh: light
            ? const Color(0xffe8e6d8)
            : const Color(0xff283124),
        surfaceContainerHighest: light
            ? const Color(0xffe1dfd0)
            : const Color(0xff313a2c),
      );
  final radius = BorderRadius.circular(16);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    brightness: brightness,
  );
  final text = base.textTheme.copyWith(
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    ),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    ),
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text,
    extensions: [light ? MarketPalette.light : MarketPalette.dark],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 22,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(colors.outlineVariant),
      enabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, 2),
      errorBorder: border(colors.error),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: colors.outline),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.labelLarge,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: colors.surfaceContainerLow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium?.copyWith(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
        ),
      ),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: light
          ? MarketPalette.light.harvest
          : MarketPalette.dark.harvest,
      textColor: light
          ? MarketPalette.light.onHarvest
          : MarketPalette.dark.onHarvest,
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Icon(Icons.check_rounded)
            : null,
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.primaryContainer,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
  );
}
