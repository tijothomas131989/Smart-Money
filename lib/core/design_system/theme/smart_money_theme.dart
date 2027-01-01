import 'package:material_ui/material_ui.dart';

/// All 10 permanent theme families from the Smart Money Constitution.
enum SmartMoneyThemeFamily {
  pureViolet('pure_violet', 'Pure Violet'),
  ivoryIndigo('ivory_indigo', 'Ivory Indigo'),
  emeraldForest('emerald_forest', 'Emerald Forest'),
  royalSapphire('royal_sapphire', 'Royal Sapphire'),
  imperialGold('imperial_gold', 'Imperial Gold'),
  crimsonRuby('crimson_ruby', 'Crimson Ruby'),
  arcticCyan('arctic_cyan', 'Arctic Cyan'),
  volcanicSunset('volcanic_sunset', 'Volcanic Sunset'),
  orchidMagenta('orchid_magenta', 'Orchid Magenta'),
  botanicalCitrus('botanical_citrus', 'Botanical Citrus');

  const SmartMoneyThemeFamily(this.id, this.displayName);
  final String id;
  final String displayName;

  static SmartMoneyThemeFamily fromId(String? id) =>
      SmartMoneyThemeFamily.values.firstWhere(
        (f) => f.id == id,
        orElse: () => SmartMoneyThemeFamily.royalSapphire,
      );
}

/// Consistent single gradient direction across the entire app.
const Alignment kSmartGradientBegin = Alignment.topLeft;
const Alignment kSmartGradientEnd = Alignment.bottomRight;

/// Authoritative semantic design tokens consumed by every screen and widget.
@immutable
class SmartMoneyTokens extends ThemeExtension<SmartMoneyTokens> {
  const SmartMoneyTokens({
    required this.family,
    required this.isDark,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.bgGradient,
    required this.chromeGradient,
    required this.fabGradient,
    required this.selectedGradient,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.onChrome,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.warning,
    required this.danger,
    required this.chartPalette,
  });

  final SmartMoneyThemeFamily family;
  final bool isDark;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final LinearGradient bgGradient;
  final LinearGradient chromeGradient;
  final LinearGradient fabGradient;
  final LinearGradient selectedGradient;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color onChrome;
  final Color income;
  final Color expense;
  final Color transfer;
  final Color warning;
  final Color danger;
  final List<Color> chartPalette;

  static SmartMoneyTokens of(BuildContext context) =>
      Theme.of(context).extension<SmartMoneyTokens>() ??
      SmartMoneyThemeEngine.tokensFor(
        SmartMoneyThemeFamily.royalSapphire,
        Brightness.light,
      );

  @override
  SmartMoneyTokens copyWith({
    SmartMoneyThemeFamily? family,
    bool? isDark,
    Color? primary,
    Color? secondary,
    Color? tertiary,
    LinearGradient? bgGradient,
    LinearGradient? chromeGradient,
    LinearGradient? fabGradient,
    LinearGradient? selectedGradient,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? onChrome,
    Color? income,
    Color? expense,
    Color? transfer,
    Color? warning,
    Color? danger,
    List<Color>? chartPalette,
  }) => SmartMoneyTokens(
    family: family ?? this.family,
    isDark: isDark ?? this.isDark,
    primary: primary ?? this.primary,
    secondary: secondary ?? this.secondary,
    tertiary: tertiary ?? this.tertiary,
    bgGradient: bgGradient ?? this.bgGradient,
    chromeGradient: chromeGradient ?? this.chromeGradient,
    fabGradient: fabGradient ?? this.fabGradient,
    selectedGradient: selectedGradient ?? this.selectedGradient,
    surface: surface ?? this.surface,
    surfaceElevated: surfaceElevated ?? this.surfaceElevated,
    border: border ?? this.border,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    onChrome: onChrome ?? this.onChrome,
    income: income ?? this.income,
    expense: expense ?? this.expense,
    transfer: transfer ?? this.transfer,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
    chartPalette: chartPalette ?? this.chartPalette,
  );

  @override
  SmartMoneyTokens lerp(ThemeExtension<SmartMoneyTokens>? other, double t) {
    if (other is! SmartMoneyTokens) return this;
    return SmartMoneyTokens(
      family: t < 0.5 ? family : other.family,
      isDark: t < 0.5 ? isDark : other.isDark,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      bgGradient: LinearGradient.lerp(bgGradient, other.bgGradient, t)!,
      chromeGradient: LinearGradient.lerp(
        chromeGradient,
        other.chromeGradient,
        t,
      )!,
      fabGradient: LinearGradient.lerp(fabGradient, other.fabGradient, t)!,
      selectedGradient: LinearGradient.lerp(
        selectedGradient,
        other.selectedGradient,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      onChrome: Color.lerp(onChrome, other.onChrome, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      transfer: Color.lerp(transfer, other.transfer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

class _FamilySpec {
  const _FamilySpec({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.lightBg,
    required this.darkBg,
  });

  final Color primary;
  final Color secondary;
  final Color tertiary;
  final List<Color> lightBg;
  final List<Color> darkBg;
}

/// Centralized Global Theme Engine producing all 20 distinct appearances
/// (10 families x Light/Dark). Zero screen-local colors allowed.
class SmartMoneyThemeEngine {
  SmartMoneyThemeEngine._();

  static const Map<SmartMoneyThemeFamily, _FamilySpec> _specs = {
    SmartMoneyThemeFamily.pureViolet: _FamilySpec(
      primary: Color(0xFF6D28D9),
      secondary: Color(0xFF8B5CF6),
      tertiary: Color(0xFF4C1D95),
      lightBg: [Color(0xFFF6F1FF), Color(0xFFECE2FF), Color(0xFFE3D5FF)],
      darkBg: [Color(0xFF1A102E), Color(0xFF231542), Color(0xFF150C26)],
    ),
    SmartMoneyThemeFamily.ivoryIndigo: _FamilySpec(
      primary: Color(0xFF3730A3),
      secondary: Color(0xFF6366F1),
      tertiary: Color(0xFF1E1B4B),
      lightBg: [Color(0xFFFBF9F4), Color(0xFFEEF0FA), Color(0xFFE0E5F5)],
      darkBg: [Color(0xFF11152C), Color(0xFF192042), Color(0xFF0E1224)],
    ),
    SmartMoneyThemeFamily.emeraldForest: _FamilySpec(
      primary: Color(0xFF047857),
      secondary: Color(0xFF10B981),
      tertiary: Color(0xFF064E3B),
      lightBg: [Color(0xFFF0FDF6), Color(0xFFDDF7E8), Color(0xFFC8F0DA)],
      darkBg: [Color(0xFF0A1F18), Color(0xFF0F2F24), Color(0xFF081913)],
    ),
    SmartMoneyThemeFamily.royalSapphire: _FamilySpec(
      primary: Color(0xFF1D4ED8),
      secondary: Color(0xFF3B82F6),
      tertiary: Color(0xFF1E3A8A),
      lightBg: [Color(0xFFF0F6FF), Color(0xFFE0EDFF), Color(0xFFD0E3FF)],
      darkBg: [Color(0xFF0C1A36), Color(0xFF12264E), Color(0xFF0A152C)],
    ),
    SmartMoneyThemeFamily.imperialGold: _FamilySpec(
      primary: Color(0xFFB45309),
      secondary: Color(0xFFD97706),
      tertiary: Color(0xFF78350F),
      lightBg: [Color(0xFFFFFBF0), Color(0xFFFEF0D1), Color(0xFFFCE2AE)],
      darkBg: [Color(0xFF211709), Color(0xFF30220E), Color(0xFF1A1207)],
    ),
    SmartMoneyThemeFamily.crimsonRuby: _FamilySpec(
      primary: Color(0xFFBE123C),
      secondary: Color(0xFFF43F5E),
      tertiary: Color(0xFF881337),
      lightBg: [Color(0xFFFFF1F4), Color(0xFFFFDFE6), Color(0xFFFCCCD7)],
      darkBg: [Color(0xFF260C16), Color(0xFF381220), Color(0xFF1D0911)],
    ),
    SmartMoneyThemeFamily.arcticCyan: _FamilySpec(
      primary: Color(0xFF0E7490),
      secondary: Color(0xFF06B6D4),
      tertiary: Color(0xFF164E63),
      lightBg: [Color(0xFFECFEFF), Color(0xFFD2F7FB), Color(0xFFB8EDF4)],
      darkBg: [Color(0xFF092028), Color(0xFF0E303B), Color(0xFF071A20)],
    ),
    SmartMoneyThemeFamily.volcanicSunset: _FamilySpec(
      primary: Color(0xFFC2410C),
      secondary: Color(0xFFF97316),
      tertiary: Color(0xFF7C2D12),
      lightBg: [Color(0xFFFFF4ED), Color(0xFFFFE4D1), Color(0xFFFDD0B3)],
      darkBg: [Color(0xFF26120B), Color(0xFF3A1B10), Color(0xFF1D0D08)],
    ),
    SmartMoneyThemeFamily.orchidMagenta: _FamilySpec(
      primary: Color(0xFFA21CAF),
      secondary: Color(0xFFD946EF),
      tertiary: Color(0xFF701A75),
      lightBg: [Color(0xFFFDF2FF), Color(0xFFF6DDFE), Color(0xFFEDC2FC)],
      darkBg: [Color(0xFF240D29), Color(0xFF35133C), Color(0xFF1B0A1F)],
    ),
    SmartMoneyThemeFamily.botanicalCitrus: _FamilySpec(
      primary: Color(0xFF4D7C0F),
      secondary: Color(0xFF84CC16),
      tertiary: Color(0xFF365314),
      lightBg: [Color(0xFFF7FEE7), Color(0xFFEAF8C8), Color(0xFFD9F0A6)],
      darkBg: [Color(0xFF16210B), Color(0xFF203010), Color(0xFF111A08)],
    ),
  };

  static SmartMoneyTokens tokensFor(
    SmartMoneyThemeFamily family,
    Brightness brightness,
  ) {
    final spec = _specs[family]!;
    final isDark = brightness == Brightness.dark;

    final bgGradient = LinearGradient(
      begin: kSmartGradientBegin,
      end: kSmartGradientEnd,
      colors: isDark ? spec.darkBg : spec.lightBg,
      stops: const [0.0, 0.5, 1.0],
    );

    final chromeGradient = LinearGradient(
      begin: kSmartGradientBegin,
      end: kSmartGradientEnd,
      colors: isDark
          ? [
              Color.lerp(spec.darkBg[1], spec.tertiary, 0.55)!,
              Color.lerp(spec.tertiary, spec.primary, 0.35)!,
              spec.darkBg[2],
            ]
          : [spec.tertiary, spec.primary, spec.secondary],
      stops: const [0.0, 0.5, 1.0],
    );

    final fabGradient = LinearGradient(
      begin: kSmartGradientBegin,
      end: kSmartGradientEnd,
      colors: [spec.secondary, spec.primary, spec.tertiary],
      stops: const [0.0, 0.5, 1.0],
    );

    final selectedGradient = LinearGradient(
      begin: kSmartGradientBegin,
      end: kSmartGradientEnd,
      colors: isDark
          ? [
              spec.primary.withValues(alpha: 0.42),
              spec.secondary.withValues(alpha: 0.28),
              spec.tertiary.withValues(alpha: 0.42),
            ]
          : [
              spec.primary.withValues(alpha: 0.16),
              spec.secondary.withValues(alpha: 0.12),
              spec.tertiary.withValues(alpha: 0.18),
            ],
      stops: const [0.0, 0.5, 1.0],
    );

    final surface = isDark
        ? Color.lerp(spec.darkBg[1], Colors.white, 0.06)!
        : Colors.white.withValues(alpha: 0.88);
    final surfaceElevated = isDark
        ? Color.lerp(spec.darkBg[1], spec.primary, 0.14)!
        : Colors.white.withValues(alpha: 0.96);
    final border = isDark
        ? Color.lerp(
            spec.secondary,
            Colors.white,
            0.16,
          )!.withValues(alpha: 0.24)
        : spec.primary.withValues(alpha: 0.16);

    final textPrimary = isDark
        ? const Color(0xFFF5F7FB)
        : const Color(0xFF111827);
    final textSecondary = isDark
        ? const Color(0xFFB8C1D1)
        : const Color(0xFF4B5563);

    return SmartMoneyTokens(
      family: family,
      isDark: isDark,
      primary: spec.primary,
      secondary: spec.secondary,
      tertiary: spec.tertiary,
      bgGradient: bgGradient,
      chromeGradient: chromeGradient,
      fabGradient: fabGradient,
      selectedGradient: selectedGradient,
      surface: surface,
      surfaceElevated: surfaceElevated,
      border: border,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      onChrome: Colors.white,
      income: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
      expense: isDark ? const Color(0xFFFB7185) : const Color(0xFFBE123C),
      transfer: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
      warning: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
      danger: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
      chartPalette: [
        spec.primary,
        const Color(0xFF0EA5E9),
        const Color(0xFF10B981),
        const Color(0xFFF59E0B),
        const Color(0xFF8B5CF6),
        const Color(0xFFEC4899),
        const Color(0xFF14B8A6),
        const Color(0xFFF97316),
      ],
    );
  }

  static ThemeData buildTheme(
    SmartMoneyThemeFamily family,
    Brightness brightness,
  ) {
    final tokens = tokensFor(family, brightness);
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: tokens.primary,
      onPrimary: Colors.white,
      secondary: tokens.secondary,
      onSecondary: Colors.white,
      tertiary: tokens.tertiary,
      onTertiary: Colors.white,
      error: tokens.danger,
      onError: Colors.white,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      outline: tokens.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      extensions: [tokens],
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 0.75,
        space: 1,
      ),
      textTheme: TextTheme(
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        bodyMedium: TextStyle(fontSize: 13, color: tokens.textPrimary),
        bodySmall: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        labelMedium: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: tokens.textSecondary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: tokens.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: tokens.primary, width: 1.5),
        ),
        labelStyle: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
        hintStyle: TextStyle(
          fontSize: 12.5,
          color: tokens.textSecondary.withValues(alpha: 0.7),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? tokens.bgGradient.colors.first : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? tokens.bgGradient.colors[1] : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        showDragHandle: true,
      ),
      chipTheme: ChipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        labelStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        backgroundColor: tokens.surface,
        selectedColor: tokens.primary.withValues(alpha: isDark ? 0.42 : 0.16),
        side: BorderSide(color: tokens.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          side: BorderSide(color: tokens.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
