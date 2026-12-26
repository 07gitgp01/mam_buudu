import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Une palette de couleurs, reprise à l'identique des thèmes du web
/// (`src/styles.scss`, attribut `data-color` : foret, bleu, rose, ...).
@immutable
class MBPalette {
  final String name;
  final String label;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color primaryBg;
  final Color primaryBorder;
  final Color bgApp;
  final Color bgMuted;
  final Color night;

  const MBPalette({
    required this.name,
    required this.label,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.primaryBg,
    required this.primaryBorder,
    required this.bgApp,
    required this.bgMuted,
    required this.night,
  });

  /// Thème par défaut du web (« Forêt »).
  static const foret = MBPalette(
    name: 'foret', label: 'Forêt',
    primary: Color(0xFF15803D), primaryDark: Color(0xFF166534),
    primaryLight: Color(0xFF81C784), primaryBg: Color(0xFFF0FDF4),
    primaryBorder: Color(0xFFDCFCE7), bgApp: Color(0xFFF0FDF4),
    bgMuted: Color(0xFFDCFCE7), night: Color(0xFF0F2A1E),
  );

  static const bleu = MBPalette(
    name: 'bleu', label: 'Bleu',
    primary: Color(0xFF2563EB), primaryDark: Color(0xFF1D4ED8),
    primaryLight: Color(0xFF60A5FA), primaryBg: Color(0xFFEFF6FF),
    primaryBorder: Color(0xFFBFDBFE), bgApp: Color(0xFFEFF6FF),
    bgMuted: Color(0xFFDBEAFE), night: Color(0xFF1E3A8A),
  );

  static const rose = MBPalette(
    name: 'rose', label: 'Rose',
    primary: Color(0xFFDB2777), primaryDark: Color(0xFFBE185D),
    primaryLight: Color(0xFFF472B6), primaryBg: Color(0xFFFDF2F8),
    primaryBorder: Color(0xFFFBCFE8), bgApp: Color(0xFFFFF1F6),
    bgMuted: Color(0xFFFCE7F3), night: Color(0xFF3D0A1A),
  );

  static const vert = MBPalette(
    name: 'vert', label: 'Vert',
    primary: Color(0xFF059669), primaryDark: Color(0xFF047857),
    primaryLight: Color(0xFF34D399), primaryBg: Color(0xFFF0FDF9),
    primaryBorder: Color(0xFFA7F3D0), bgApp: Color(0xFFF0FDF9),
    bgMuted: Color(0xFFD1FAE5), night: Color(0xFF064E3B),
  );

  static const orange = MBPalette(
    name: 'orange', label: 'Orange',
    primary: Color(0xFFEA580C), primaryDark: Color(0xFFC2410C),
    primaryLight: Color(0xFFFB923C), primaryBg: Color(0xFFFFF7ED),
    primaryBorder: Color(0xFFFED7AA), bgApp: Color(0xFFFFF7ED),
    bgMuted: Color(0xFFFEE2C2), night: Color(0xFF431407),
  );

  static const violet = MBPalette(
    name: 'violet', label: 'Violet',
    primary: Color(0xFF7C3AED), primaryDark: Color(0xFF6D28D9),
    primaryLight: Color(0xFFA78BFA), primaryBg: Color(0xFFF5F3FF),
    primaryBorder: Color(0xFFDDD6FE), bgApp: Color(0xFFF5F3FF),
    bgMuted: Color(0xFFEDE9FE), night: Color(0xFF2E1065),
  );

  static const blanc = MBPalette(
    name: 'blanc', label: 'Blanc',
    primary: Color(0xFF2563EB), primaryDark: Color(0xFF1D4ED8),
    primaryLight: Color(0xFF3B82F6), primaryBg: Color(0xFFEFF6FF),
    primaryBorder: Color(0xFFBFDBFE), bgApp: Color(0xFFF9FAFB),
    bgMuted: Color(0xFFF1F5F9), night: Color(0xFF0F172A),
  );

  /// Même ordre que le sélecteur du web.
  static const all = [foret, blanc, bleu, rose, vert, orange, violet];

  static MBPalette byName(String? name) =>
      all.firstWhere((p) => p.name == name, orElse: () => foret);
}

/// Couleurs neutres et d'accent communes à toutes les palettes
/// (variables `--text-*`, `--border`, `--success`... du web), plus l'accent
/// « terre » (ocre / terre cuite) de la maquette mobile.
class MBColors {
  MBColors._();

  static const white = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textMuted = Color(0xFF9CA3AF);
  static const border = Color(0xFFE5E7EB);
  static const borderLight = Color(0xFFF3F4F6);
  static const bgNeutral = Color(0xFFF3F4F6);

  static const success = Color(0xFF10B981);
  static const successBg = Color(0xFFECFDF5);
  static const warning = Color(0xFFF59E0B);
  static const warningBg = Color(0xFFFFFBEB);
  static const error = Color(0xFFEF4444);
  static const errorBg = Color(0xFFFEF2F2);
  static const pink = Color(0xFFEC4899);
  static const pinkBg = Color(0xFFFDF2F8);

  /// Accent « terre » de la maquette (badges, souvenirs, événements).
  static const terre = Color(0xFF934B19);
  static const terreBg = Color(0xFFFFDCC3);
  static const terreSoft = Color(0xFFFFF1E6);
  /// Terre claire du logo sur fond sombre : mots mis en avant, bouton principal.
  static const terreClaire = Color(0xFFF3B27A);
}

/// Rayons repris du web (`--radius-*`), avec les grandes cartes de la maquette.
class MBRadius {
  MBRadius._();
  static const double xs = 4;
  static const double sm = 6;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 20;
  static const double card = 16;
  static const double hero = 28;
  static const double full = 999;
}

class MBSpace {
  MBSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Marge horizontale des écrans (maquette : 16 px).
  static const double page = 16;
}

/// Ombres du web (`--shadow-*`).
class MBShadow {
  MBShadow._();
  static const xs = [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))];
  static const sm = [
    BoxShadow(color: Color(0x12000000), blurRadius: 4, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
  ];
  static const md = [
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x0A000000), blurRadius: 3, offset: Offset(0, 1)),
  ];
  static const lg = [
    BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0A000000), blurRadius: 6, offset: Offset(0, 2)),
  ];
}

/// Typographie : Poppins, comme le web (`body { font-family: 'Poppins' }`).
class MBText {
  MBText._();
  static TextStyle _p(double size, FontWeight w, {double? height, double? ls, Color? color}) =>
      GoogleFonts.poppins(
        fontSize: size, fontWeight: w, height: height,
        letterSpacing: ls, color: color ?? MBColors.textPrimary,
      );

  /// Titre d'écran / salutation (« Bonjour, Aminata »).
  static TextStyle get display => _p(26, FontWeight.w700, height: 1.25, ls: -0.5);
  static TextStyle get h1 => _p(22, FontWeight.w700, height: 1.3, ls: -0.3);
  static TextStyle get h2 => _p(18, FontWeight.w600, height: 1.35);
  static TextStyle get h3 => _p(16, FontWeight.w600, height: 1.4);
  static TextStyle get title => _p(14, FontWeight.w600, height: 1.4);
  static TextStyle get body => _p(14, FontWeight.w400, height: 1.5);
  static TextStyle get bodySmall => _p(12, FontWeight.w400, height: 1.45, color: MBColors.textSecondary);
  static TextStyle get label => _p(12, FontWeight.w600, height: 1.3);
  /// Sur-titre en capitales (« GÉNÉRATION 1 », « ARBRE FAMILIAL »).
  static TextStyle get overline => _p(11, FontWeight.w700, height: 1.3, ls: 0.6);
  static TextStyle get stat => _p(26, FontWeight.w700, height: 1.1, ls: -0.5);
}

/// Accès à la palette courante depuis n'importe quel widget :
/// `context.mb.primary`.
class MBThemeColors extends ThemeExtension<MBThemeColors> {
  final MBPalette palette;
  const MBThemeColors(this.palette);

  Color get primary => palette.primary;
  Color get primaryDark => palette.primaryDark;
  Color get primaryLight => palette.primaryLight;
  Color get primaryBg => palette.primaryBg;
  Color get primaryBorder => palette.primaryBorder;
  Color get bgApp => palette.bgApp;
  Color get bgMuted => palette.bgMuted;
  Color get night => palette.night;

  @override
  MBThemeColors copyWith({MBPalette? palette}) => MBThemeColors(palette ?? this.palette);

  @override
  MBThemeColors lerp(ThemeExtension<MBThemeColors>? other, double t) =>
      other is MBThemeColors && t >= 0.5 ? other : this;
}

extension MBContext on BuildContext {
  MBThemeColors get mb =>
      Theme.of(this).extension<MBThemeColors>() ?? const MBThemeColors(MBPalette.foret);
}

/// Palette choisie par l'utilisateur, enregistrée sous la même clé que
/// le web (`mb_color`). Défaut : Forêt.
class MBThemeController extends ValueNotifier<MBPalette> {
  MBThemeController._() : super(MBPalette.foret);
  static final MBThemeController instance = MBThemeController._();
  static const _key = 'mb_color';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value = MBPalette.byName(prefs.getString(_key));
  }

  Future<void> select(MBPalette palette) async {
    value = palette;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, palette.name);
  }
}

class MBTheme {
  MBTheme._();

  static ThemeData light(MBPalette p) {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final text = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: MBColors.textPrimary,
      displayColor: MBColors.textPrimary,
    );
    final scheme = ColorScheme.light(
      primary: p.primary,
      onPrimary: Colors.white,
      primaryContainer: p.bgMuted,
      onPrimaryContainer: p.primaryDark,
      secondary: MBColors.terre,
      onSecondary: Colors.white,
      secondaryContainer: MBColors.terreBg,
      onSecondaryContainer: MBColors.terre,
      tertiary: p.primaryLight,
      surface: MBColors.surface,
      onSurface: MBColors.textPrimary,
      onSurfaceVariant: MBColors.textSecondary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: p.primaryBg,
      surfaceContainer: p.bgMuted,
      surfaceContainerHigh: p.bgMuted,
      outline: MBColors.border,
      outlineVariant: MBColors.borderLight,
      error: MBColors.error,
    );

    final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(MBRadius.full));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bgApp,
      textTheme: text,
      primaryColor: p.primary,
      extensions: [MBThemeColors(p)],
      appBarTheme: AppBarTheme(
        backgroundColor: p.bgApp,
        foregroundColor: MBColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: MBText.h2,
      ),
      // Sélection dans la couleur principale (sinon Material prend
      // secondaryContainer, l'accent terre).
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: p.bgMuted,
          selectedForegroundColor: p.primaryDark,
          backgroundColor: MBColors.surface,
          foregroundColor: MBColors.textSecondary,
          side: const BorderSide(color: MBColors.border),
          textStyle: MBText.title,
        ),
      ),
      cardTheme: CardThemeData(
        color: MBColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MBRadius.card),
          side: const BorderSide(color: MBColors.borderLight),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: pill,
          textStyle: MBText.title,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: pill,
          textStyle: MBText.title,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.primary,
          minimumSize: const Size(64, 48),
          side: BorderSide(color: p.primaryBorder, width: 1.5),
          shape: pill,
          textStyle: MBText.title,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.primary, textStyle: MBText.label),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: MBText.body.copyWith(color: MBColors.textMuted),
        labelStyle: MBText.body.copyWith(color: MBColors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          borderSide: const BorderSide(color: MBColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          borderSide: const BorderSide(color: MBColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          borderSide: BorderSide(color: p.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          borderSide: const BorderSide(color: MBColors.error),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: p.primary,
        labelStyle: MBText.label,
        secondaryLabelStyle: MBText.label.copyWith(color: Colors.white),
        checkmarkColor: Colors.white,
        side: const BorderSide(color: MBColors.border),
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: pill,
        extendedTextStyle: MBText.title.copyWith(color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.bgMuted,
        height: 68,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => MBText.label.copyWith(
              fontSize: 11,
              color: s.contains(WidgetState.selected) ? p.primary : MBColors.textSecondary,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected) ? p.primary : MBColors.textSecondary,
            )),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(MBRadius.hero)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MBRadius.xl)),
        titleTextStyle: MBText.h2,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.night,
        contentTextStyle: MBText.body.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MBRadius.lg)),
      ),
      dividerTheme: const DividerThemeData(color: MBColors.borderLight, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: p.primary,
        titleTextStyle: MBText.title,
        subtitleTextStyle: MBText.bodySmall,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.primary : null),
      ),
    );
  }
}
