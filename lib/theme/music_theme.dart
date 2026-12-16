import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/theme/page_transitions.dart';
import 'package:mornye/theme/app_tokens.dart';
import 'package:mornye/utils/desktop_platform.dart';

extension MusicThemeStyle on AppThemeStyle {
  MusicTheme? get musicTheme => switch (this) {
    AppThemeStyle.material || AppThemeStyle.mornye => null,
    AppThemeStyle.spotify => const MusicTheme._(
      style: AppThemeStyle.spotify,
      accent: Color(0xff1ed760),
      surface: Color(0xff101211),
      highlight: Color(0xff15533b),
      cardRadius: 14,
      coverRadius: 10,
    ),
    AppThemeStyle.tidal => const MusicTheme._(
      style: AppThemeStyle.tidal,
      accent: Colors.white,
      surface: Colors.black,
      highlight: Color(0xff292929),
      cardRadius: 8,
      coverRadius: 4,
    ),
    AppThemeStyle.deezer => const MusicTheme._(
      style: AppThemeStyle.deezer,
      accent: Color(0xffd4a1ff),
      surface: Color(0xff110d20),
      highlight: Color(0xff842677),
      cardRadius: 26,
      coverRadius: 20,
    ),
  };
}

extension MusicThemeContext on BuildContext {
  MusicTheme? get music => Theme.of(this).extension<MusicTheme>();
}

/// The active music style survives nested artwork scopes and route changes.
class MusicTheme extends ThemeExtension<MusicTheme> {
  const MusicTheme._({
    required this.style,
    required this.accent,
    required this.surface,
    required this.highlight,
    required this.cardRadius,
    required this.coverRadius,
  });

  final AppThemeStyle style;
  final Color accent;
  final Color surface;
  final Color highlight;
  final double cardRadius;
  final double coverRadius;

  bool get spotify => style == AppThemeStyle.spotify;
  bool get tidal => style == AppThemeStyle.tidal;
  bool get deezer => style == AppThemeStyle.deezer;

  Color get playFill => spotify ? accent : Colors.white;
  Color get selected => deezer ? const Color(0xffff70ef) : accent;

  Gradient playerGradient(ColorScheme scheme) {
    if (deezer) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff51167f), Color(0xff25103f), Color(0xff68104f)],
      );
    }
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [tidal ? Colors.black : scheme.surfaceContainerHighest, surface],
      stops: const [0, .76],
    );
  }

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [highlight, surface],
  );

  static final _cache = <Object, ThemeData>{};

  ThemeData build({required bool useSystemFont, String? fontFamily}) {
    final family = fontFamily ?? (useSystemFont ? null : 'Inter');
    final key = (this, isDesktopPlatform, defaultTargetPlatform, family);
    final cached = _cache[key];
    if (cached != null) return cached;

    final monochrome = style == AppThemeStyle.tidal;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          dynamicSchemeVariant: monochrome
              ? DynamicSchemeVariant.monochrome
              : DynamicSchemeVariant.tonalSpot,
        ).copyWith(
          primary: accent,
          onPrimary: Colors.black,
          surface: surface,
          surfaceDim: surface,
          surfaceContainerLowest: monochrome ? Colors.black : null,
          surfaceTint: Colors.transparent,
        );
    final tokens = (isDesktopPlatform ? AppTokens.desktop : AppTokens.standard)
        .copyWith(
          radiusCard: cardRadius,
          radiusSheet: tidal
              ? 10
              : deezer
              ? 30
              : 18,
          radiusCover: coverRadius,
          radiusThumb: coverRadius * 0.7,
        );
    final heading = TextStyle(
      fontWeight: tidal ? FontWeight.w600 : FontWeight.w800,
      letterSpacing: tidal ? -.35 : -.9,
    );
    final theme = ThemeData(
      extensions: [tokens, this],
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      fontFamily: family,
      pageTransitionsTheme: materialPageTransitionsTheme,
      textTheme: TextTheme(
        headlineLarge: heading,
        headlineMedium: heading,
        headlineSmall: heading,
        titleLarge: heading,
      ),
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tidal
            ? const Color(0xff141414)
            : spotify
            ? const Color(0xff242424)
            : const Color(0xff251938),
        shape: tokens.sheetShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: tidal
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))
              : const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: family,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelPadding: const EdgeInsets.symmetric(horizontal: 15),
        labelColor: spotify ? Colors.black : Colors.white,
        unselectedLabelColor: Colors.white70,
        labelStyle: TextStyle(
          fontFamily: family,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        indicator: tidal
            ? const UnderlineTabIndicator(
                borderSide: BorderSide(width: 2, color: Colors.white),
              )
            : BoxDecoration(
                color: accent,
                gradient: deezer
                    ? const LinearGradient(
                        colors: [Color(0xff7121cb), Color(0xffa7177e)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(spotify ? 32 : 12),
              ),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: tokens.borderRadiusCard),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: tidal ? Colors.white38 : Colors.transparent),
        backgroundColor: Colors.white10,
        selectedColor: selected.withValues(alpha: .25),
        shape: tidal
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))
            : const StadiumBorder(),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: tokens.borderRadiusCard),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: spotify
            ? const CircleBorder()
            : RoundedRectangleBorder(borderRadius: tokens.borderRadiusCard),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
    );
    if (_cache.length >= 12) _cache.remove(_cache.keys.first);
    return _cache[key] = theme;
  }

  @override
  MusicTheme copyWith({
    Color? accent,
    Color? surface,
    Color? highlight,
    double? cardRadius,
    double? coverRadius,
  }) => MusicTheme._(
    style: style,
    accent: accent ?? this.accent,
    surface: surface ?? this.surface,
    highlight: highlight ?? this.highlight,
    cardRadius: cardRadius ?? this.cardRadius,
    coverRadius: coverRadius ?? this.coverRadius,
  );

  @override
  MusicTheme lerp(covariant MusicTheme? other, double t) {
    if (other == null || identical(other, this)) return this;
    return MusicTheme._(
      style: t < 0.5 ? style : other.style,
      accent: Color.lerp(accent, other.accent, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      cardRadius: AppTokens.lerpDouble(cardRadius, other.cardRadius, t),
      coverRadius: AppTokens.lerpDouble(coverRadius, other.coverRadius, t),
    );
  }
}
