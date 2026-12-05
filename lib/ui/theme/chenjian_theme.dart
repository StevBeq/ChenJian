import 'package:material_ui/material_ui.dart';

/// Washi Paper & Sumi Ink Utilitarian Minimalist Theme System for ChenJian (陈笺).
/// Zero heavy shadows, crisp 1px hair-borders, calm muted tints, high contrast.
class ChenJianColors {
  // Light ("Kertas Jian")
  static const Color lightCanvas = Color(0xFFF7F5F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSidebar = Color(0xFFEFECE4);
  static const Color lightSubtle = Color(0xFFF2EFE8);
  static const Color lightBorder = Color(0xFFE4DFD3);
  static const Color lightInk = Color(0xFF191917);
  static const Color lightMuted = Color(0xFF6B675E);
  static const Color lightAccent = Color(0xFF1F3D3A);
  static const Color lightSeal = Color(0xFFB53D2A);

  // Dark ("Malam Tinta")
  static const Color darkCanvas = Color(0xFF121312);
  static const Color darkSurface = Color(0xFF191B19);
  static const Color darkSidebar = Color(0xFF151715);
  static const Color darkSubtle = Color(0xFF212421);
  static const Color darkBorder = Color(0xFF2B2E2B);
  static const Color darkInk = Color(0xFFF2EFE9);
  static const Color darkMuted = Color(0xFF9B978E);
  static const Color darkAccent = Color(0xFF82B3A5);
  static const Color darkSeal = Color(0xFFE06D58);

  // Muted Note Paper Spot Pastels (Light / Dark safe)
  static const Map<String, ({String label, Color lightBg, Color darkBg, Color dot})>
      noteTints = <String, ({String label, Color lightBg, Color darkBg, Color dot})>{
    'none': (
      label: 'Polos',
      lightBg: Color(0xFFFFFFFF),
      darkBg: Color(0xFF191B19),
      dot: Color(0xFF9B978E),
    ),
    'sand': (
      label: 'Kuning Kertas',
      lightBg: Color(0xFFFCF7E6),
      darkBg: Color(0xFF252116),
      dot: Color(0xFFC4942D),
    ),
    'sage': (
      label: 'Hijau Daun',
      lightBg: Color(0xFFEEF4EE),
      darkBg: Color(0xFF18231B),
      dot: Color(0xFF4A8256),
    ),
    'mist': (
      label: 'Biru Kabut',
      lightBg: Color(0xFFEEF4F8),
      darkBg: Color(0xFF172128),
      dot: Color(0xFF3A789E),
    ),
    'clay': (
      label: 'Merah Tanah',
      lightBg: Color(0xFFFBF0EE),
      darkBg: Color(0xFF271918),
      dot: Color(0xFFB85248),
    ),
  };

  static Color resolveNoteCardBg(String tintKey, bool isDark) {
    final entry = noteTints[tintKey] ?? noteTints['none']!;
    return isDark ? entry.darkBg : entry.lightBg;
  }
}

class ChenJianTheme {
  static const String monoFontFamily = 'Consolas';

  static ThemeData light() => _build(isDark: false);
  static ThemeData dark() => _build(isDark: true);

  static ThemeData _build({required bool isDark}) {
    final canvas = isDark ? ChenJianColors.darkCanvas : ChenJianColors.lightCanvas;
    final surface = isDark ? ChenJianColors.darkSurface : ChenJianColors.lightSurface;
    final subtle = isDark ? ChenJianColors.darkSubtle : ChenJianColors.lightSubtle;
    final border = isDark ? ChenJianColors.darkBorder : ChenJianColors.lightBorder;
    final ink = isDark ? ChenJianColors.darkInk : ChenJianColors.lightInk;
    final muted = isDark ? ChenJianColors.darkMuted : ChenJianColors.lightMuted;
    final accent = isDark ? ChenJianColors.darkAccent : ChenJianColors.lightAccent;
    final seal = isDark ? ChenJianColors.darkSeal : ChenJianColors.lightSeal;

    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: isDark ? const Color(0xFF0E1A18) : const Color(0xFFFFFFFF),
      primaryContainer: isDark ? const Color(0xFF1F3530) : const Color(0xFFDCE7E4),
      onPrimaryContainer: ink,
      secondary: muted,
      onSecondary: surface,
      secondaryContainer: subtle,
      onSecondaryContainer: ink,
      tertiary: seal,
      onTertiary: Colors.white,
      error: seal,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      surfaceContainerHighest: subtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      dividerColor: border,
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        labelStyle: TextStyle(color: muted, fontSize: 13.5),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: seal, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: seal, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: accent,
          foregroundColor: isDark ? const Color(0xFF0E1A18) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          foregroundColor: ink,
          side: BorderSide(color: border, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: scheme.primaryContainer,
        disabledColor: subtle,
        side: BorderSide(color: border, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        height: 64,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll<TextStyle>(
          TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF282C28) : const Color(0xFF1F211F),
        contentTextStyle: const TextStyle(color: Color(0xFFF5F3EE), fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
