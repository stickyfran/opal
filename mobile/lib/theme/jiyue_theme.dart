import 'package:flutter/material.dart';
import '../services/i18n.dart';

enum JiyueThemeId {
  ink,
  fog,
  paper,
  moss,
  graphite,
  catppuccinMocha,
  nord,
  dracula,
  gruvboxDark,
  tokyoNight,
  solarizedDark,
  oneDark,
  githubDark,
  catppuccinLatte,
  solarizedLight,
  githubLight,
}

/// Shared geometry & typography tokens synchronized from design/tokens.json.
class JiyueTokens {
  JiyueTokens._();

  static const double radiusSm = 4.0;
  static const double radiusMd = 6.0;
  static const double radiusLg = 10.0;
  static const double radiusXl = 12.0;
  static const double radiusPill = 999.0;
  static const double rowH = 28.0;
  static const double controlXs = 22.0;
  static const double controlSm = 26.0;
  static const double controlMd = 30.0;
  static const double controlLg = 36.0;
  static const double inputMd = 32.0;
  static const double fontXs = 11.0;
  static const double fontSm = 12.0;
  static const double fontBase = 13.0;
  static const double fontMd = 14.0;
  static const double fontLg = 16.0;
  static const double fontXl = 20.0;
}

class JiyueThemeColors {
  final JiyueThemeId id;
  final String name;
  final String description;
  final bool isDark;

  // Legacy core slots (retained for backward compatibility)
  final Color chrome;        // 窗口根底色 (bg/canvas)
  final Color sheet;         // 笔记卡片/正文底色 (bg/surface)
  final Color raised;        // 凸起控件/输入框底色 (bg/elevated)
  final Color border;        // 边框与分割线色 (border/default)
  final Color accent;        // 强调色 (accent/default)
  final Color textPrimary;   // 标题与主正文字色 (fg/primary)
  final Color textSecondary; // 次要说明文字 (fg/secondary)
  final Color textMuted;     // 占位/时间弱化文字 (fg/muted)
  final Color onAccent;      // 强调色上的反白/反黑文字 (accent/on_accent)

  // Full SSOT semantic slots
  final Color canvas;
  final Color panel;
  final Color surface;
  final Color elevated;
  final Color hover;
  final Color active;
  final Color selected;
  final Color scrim;
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderFocus;
  final Color textDisabled;
  final Color accentHover;
  final Color accentSoft;
  final Color ok;
  final Color okSoft;
  final Color warn;
  final Color warnSoft;
  final Color danger;
  final Color dangerSoft;
  final Color syntaxKeyword;
  final Color syntaxString;
  final Color syntaxFunction;
  final Color syntaxComment;
  final Color syntaxType;

  const JiyueThemeColors({
    required this.id,
    required this.name,
    required this.description,
    required this.isDark,
    required this.chrome,
    required this.sheet,
    required this.raised,
    required this.border,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onAccent,
    this.canvas = const Color(0xFF070A10),
    this.panel = const Color(0xFF0B0F17),
    this.surface = const Color(0xFF0F141E),
    this.elevated = const Color(0xFF161D2A),
    this.hover = const Color(0x0FAAC8FF),
    this.active = const Color(0x1AAAC8FF),
    this.selected = const Color(0x245AA9FF),
    this.scrim = const Color(0x99000000),
    this.borderSubtle = const Color(0x12A0BEFF),
    this.borderStrong = const Color(0x38A0BEFF),
    this.borderFocus = const Color(0xFF5AA9FF),
    this.textDisabled = const Color(0xFF4C586B),
    this.accentHover = const Color(0xFF74B8FF),
    this.accentSoft = const Color(0x225AA9FF),
    this.ok = const Color(0xFF5FCF8F),
    this.okSoft = const Color(0x225FCF8F),
    this.warn = const Color(0xFFE6B450),
    this.warnSoft = const Color(0x22E6B450),
    this.danger = const Color(0xFFF06A6A),
    this.dangerSoft = const Color(0x22F06A6A),
    this.syntaxKeyword = const Color(0xFF5AA9FF),
    this.syntaxString = const Color(0xFF8FD19E),
    this.syntaxFunction = const Color(0xFFE6BD70),
    this.syntaxComment = const Color(0xFF6C7A8F),
    this.syntaxType = const Color(0xFF7FD6D0),
  });

  // Ink
  static JiyueThemeColors get ink => JiyueThemeColors(
    id: JiyueThemeId.ink,
    name: tr('Tinta (Ink)', 'Ink'),
    description: tr('Negro profundo y azul hielo · Ideal OLED', 'Deep black & ice blue · OLED night mode'),
    isDark: true,
    chrome: Color(0xFF070A10),
    sheet: Color(0xFF0F141E),
    raised: Color(0xFF161D2A),
    border: Color(0x1FA0BEFF),
    accent: Color(0xFF5AA9FF),
    textPrimary: Color(0xFFE2E8F1),
    textSecondary: Color(0xFF9BA8BB),
    textMuted: Color(0xFF728197),
    onAccent: Color(0xFF041326),
    canvas: Color(0xFF070A10),
    panel: Color(0xFF0B0F17),
    surface: Color(0xFF0F141E),
    elevated: Color(0xFF161D2A),
    hover: Color(0x0FAAC8FF),
    active: Color(0x1AAAC8FF),
    selected: Color(0x245AA9FF),
    scrim: Color(0x99000000),
    borderSubtle: Color(0x12A0BEFF),
    borderStrong: Color(0x38A0BEFF),
    borderFocus: Color(0xFF5AA9FF),
    textDisabled: Color(0xFF4C586B),
    accentHover: Color(0xFF74B8FF),
    accentSoft: Color(0x225AA9FF),
    ok: Color(0xFF5FCF8F),
    okSoft: Color(0x225FCF8F),
    warn: Color(0xFFE6B450),
    warnSoft: Color(0x22E6B450),
    danger: Color(0xFFF06A6A),
    dangerSoft: Color(0x22F06A6A),
    syntaxKeyword: Color(0xFF5AA9FF),
    syntaxString: Color(0xFF8FD19E),
    syntaxFunction: Color(0xFFE6BD70),
    syntaxComment: Color(0xFF6C7A8F),
    syntaxType: Color(0xFF7FD6D0),
  );

  // Fog
  static JiyueThemeColors get fog => JiyueThemeColors(
    id: JiyueThemeId.fog,
    name: tr('Niebla (Fog)', 'Fog'),
    description: tr('Blanco frío y azul eléctrico · Lectura diurna', 'Crisp light white & electric blue'),
    isDark: false,
    chrome: Color(0xFFEEF2F8),
    sheet: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    border: Color(0x1F1E326E),
    accent: Color(0xFF2563EB),
    textPrimary: Color(0xFF172033),
    textSecondary: Color(0xFF4F5B73),
    textMuted: Color(0xFF6B7890),
    onAccent: Color(0xFFFFFFFF),
    canvas: Color(0xFFEEF2F8),
    panel: Color(0xFFF5F7FB),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFFFFFFF),
    hover: Color(0x0E1E326E),
    active: Color(0x181E326E),
    selected: Color(0x1A2563EB),
    scrim: Color(0x590F172A),
    borderSubtle: Color(0x121E326E),
    borderStrong: Color(0x381E326E),
    borderFocus: Color(0xFF2563EB),
    textDisabled: Color(0xFF9BA5B7),
    accentHover: Color(0xFF1D4ED8),
    accentSoft: Color(0x182563EB),
    ok: Color(0xFF1F8A4C),
    okSoft: Color(0x1A1F8A4C),
    warn: Color(0xFFC97A16),
    warnSoft: Color(0x1AC97A16),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0x1ADC2626),
    syntaxKeyword: Color(0xFF2563EB),
    syntaxString: Color(0xFFB4531A),
    syntaxFunction: Color(0xFF7A3FB8),
    syntaxComment: Color(0xFF8793A8),
    syntaxType: Color(0xFF0F7F8A),
  );

  // Paper
  static JiyueThemeColors get paper => JiyueThemeColors(
    id: JiyueThemeId.paper,
    name: tr('Papel (Paper)', 'Paper'),
    description: tr('Papel cálido y verde pino · Lectura larga', 'Warm paper & pine green'),
    isDark: false,
    chrome: Color(0xFFEAE4D8),
    sheet: Color(0xFFFAF8F3),
    raised: Color(0xFFFFFFFF),
    border: Color(0x1F2B2823),
    accent: Color(0xFF1B7566),
    textPrimary: Color(0xFF2B2823),
    textSecondary: Color(0xFF5F5A50),
    textMuted: Color(0xFF7A7469),
    onAccent: Color(0xFFFFFFFF),
    canvas: Color(0xFFEAE4D8),
    panel: Color(0xFFF2EDE3),
    surface: Color(0xFFFAF8F3),
    elevated: Color(0xFFFFFFFF),
    hover: Color(0x0E2B2823),
    active: Color(0x182B2823),
    selected: Color(0x1C1B7566),
    scrim: Color(0x592B2823),
    borderSubtle: Color(0x122B2823),
    borderStrong: Color(0x382B2823),
    borderFocus: Color(0xFF1B7566),
    textDisabled: Color(0xFFA59E92),
    accentHover: Color(0xFF155D51),
    accentSoft: Color(0x1A1B7566),
    ok: Color(0xFF2F7D4F),
    okSoft: Color(0x1C2F7D4F),
    warn: Color(0xFFB86B19),
    warnSoft: Color(0x1CB86B19),
    danger: Color(0xFFC83E3B),
    dangerSoft: Color(0x1CC83E3B),
    syntaxKeyword: Color(0xFF1B7566),
    syntaxString: Color(0xFFA8581A),
    syntaxFunction: Color(0xFF2F5F9E),
    syntaxComment: Color(0xFF8B857A),
    syntaxType: Color(0xFF8A5A2C),
  );

  // Moss
  static JiyueThemeColors get moss => JiyueThemeColors(
    id: JiyueThemeId.moss,
    name: tr('Musgo (Moss)', 'Moss'),
    description: tr('Verde bosque oscuro · Descanso visual', 'Forest dark moss & soft teal'),
    isDark: true,
    chrome: Color(0xFF0B100E),
    sheet: Color(0xFF141D19),
    raised: Color(0xFF1B2722),
    border: Color(0x1FD5F5E3),
    accent: Color(0xFF72CCA0),
    textPrimary: Color(0xFFDFE7E1),
    textSecondary: Color(0xFF9FB0A5),
    textMuted: Color(0xFF75877B),
    onAccent: Color(0xFF06170E),
    canvas: Color(0xFF0B100E),
    panel: Color(0xFF101714),
    surface: Color(0xFF141D19),
    elevated: Color(0xFF1B2722),
    hover: Color(0x0ED5F5E3),
    active: Color(0x18D5F5E3),
    selected: Color(0x2472CCA0),
    scrim: Color(0x99000000),
    borderSubtle: Color(0x12D5F5E3),
    borderStrong: Color(0x36D5F5E3),
    borderFocus: Color(0xFF72CCA0),
    textDisabled: Color(0xFF516156),
    accentHover: Color(0xFF8AD7B2),
    accentSoft: Color(0x2172CCA0),
    ok: Color(0xFF72CCA0),
    okSoft: Color(0x2172CCA0),
    warn: Color(0xFFE0C27A),
    warnSoft: Color(0x21E0C27A),
    danger: Color(0xFFE57373),
    dangerSoft: Color(0x21E57373),
    syntaxKeyword: Color(0xFF72CCA0),
    syntaxString: Color(0xFFE0C27A),
    syntaxFunction: Color(0xFF8FC4E8),
    syntaxComment: Color(0xFF6D7D72),
    syntaxType: Color(0xFFE39B7B),
  );

  // Graphite
  static JiyueThemeColors get graphite => JiyueThemeColors(
    id: JiyueThemeId.graphite,
    name: tr('Grafito (Graphite)', 'Graphite'),
    description: tr('Grafito oscuro y ámbar cálido', 'Dark graphite & warm amber'),
    isDark: true,
    chrome: Color(0xFF0E0E0F),
    sheet: Color(0xFF19191C),
    raised: Color(0xFF222226),
    border: Color(0x1FFFFFFF),
    accent: Color(0xFFFF7A59),
    textPrimary: Color(0xFFECECEC),
    textSecondary: Color(0xFFA3A3A3),
    textMuted: Color(0xFF7D7D7D),
    onAccent: Color(0xFF1D0A04),
    canvas: Color(0xFF0E0E0F),
    panel: Color(0xFF141416),
    surface: Color(0xFF19191C),
    elevated: Color(0xFF222226),
    hover: Color(0x0EFFFFFF),
    active: Color(0x18FFFFFF),
    selected: Color(0x24FF7A59),
    scrim: Color(0x99000000),
    borderSubtle: Color(0x12FFFFFF),
    borderStrong: Color(0x36FFFFFF),
    borderFocus: Color(0xFFFF7A59),
    textDisabled: Color(0xFF555555),
    accentHover: Color(0xFFFF9175),
    accentSoft: Color(0x24FF7A59),
    ok: Color(0xFF6FD08C),
    okSoft: Color(0x216FD08C),
    warn: Color(0xFFE5C07B),
    warnSoft: Color(0x21E5C07B),
    danger: Color(0xFFEF6461),
    dangerSoft: Color(0x21EF6461),
    syntaxKeyword: Color(0xFFFF7A59),
    syntaxString: Color(0xFFE5C07B),
    syntaxFunction: Color(0xFF7CB7F0),
    syntaxComment: Color(0xFF767676),
    syntaxType: Color(0xFF6FD0C0),
  );

  static JiyueThemeColors _simple({
    required JiyueThemeId id,
    required String name,
    required String description,
    required bool isDark,
    required Color canvas,
    required Color panel,
    required Color surface,
    required Color elevated,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color textMuted,
    required Color onAccent,
  }) =>
      JiyueThemeColors(
        id: id,
        name: name,
        description: description,
        isDark: isDark,
        chrome: canvas,
        sheet: surface,
        raised: elevated,
        border: isDark ? const Color(0x1FFFFFFF) : const Color(0x1F000000),
        accent: accent,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        textMuted: textMuted,
        onAccent: onAccent,
        canvas: canvas,
        panel: panel,
        surface: surface,
        elevated: elevated,
        hover: isDark ? const Color(0x12FFFFFF) : const Color(0x0D000000),
        active: isDark ? const Color(0x1DFFFFFF) : const Color(0x16000000),
        selected: accent.withAlpha(40),
        scrim: isDark ? const Color(0x99000000) : const Color(0x55000000),
        borderSubtle: isDark ? const Color(0x14FFFFFF) : const Color(0x12000000),
        borderStrong: isDark ? const Color(0x36FFFFFF) : const Color(0x30000000),
        borderFocus: accent,
        textDisabled: textMuted,
        accentHover: accent,
        accentSoft: accent.withAlpha(32),
      );

  static JiyueThemeColors get catppuccinMocha => _simple(
        id: JiyueThemeId.catppuccinMocha,
        name: 'Catppuccin Mocha',
        description: tr('Tema oscuro pastel popular', 'Popular pastel dark theme'),
        isDark: true,
        canvas: const Color(0xFF11111B),
        panel: const Color(0xFF181825),
        surface: const Color(0xFF1E1E2E),
        elevated: const Color(0xFF313244),
        accent: const Color(0xFF89B4FA),
        textPrimary: const Color(0xFFCDD6F4),
        textSecondary: const Color(0xFFBAC2DE),
        textMuted: const Color(0xFF9399B2),
        onAccent: const Color(0xFF11111B),
      );

  static JiyueThemeColors get nord => _simple(
        id: JiyueThemeId.nord,
        name: 'Nord',
        description: tr('Ártico azul-grisáceo oscuro', 'Arctic blue-grey dark palette'),
        isDark: true,
        canvas: const Color(0xFF242933),
        panel: const Color(0xFF292E39),
        surface: const Color(0xFF2E3440),
        elevated: const Color(0xFF3B4252),
        accent: const Color(0xFF88C0D0),
        textPrimary: const Color(0xFFECEFF4),
        textSecondary: const Color(0xFFD8DEE9),
        textMuted: const Color(0xFF9AA5B8),
        onAccent: const Color(0xFF242933),
      );

  static JiyueThemeColors get dracula => _simple(
        id: JiyueThemeId.dracula,
        name: 'Dracula',
        description: tr('Oscuro violeta de alto contraste', 'High-contrast violet dark theme'),
        isDark: true,
        canvas: const Color(0xFF1E1F29),
        panel: const Color(0xFF21222C),
        surface: const Color(0xFF282A36),
        elevated: const Color(0xFF343746),
        accent: const Color(0xFFBD93F9),
        textPrimary: const Color(0xFFF8F8F2),
        textSecondary: const Color(0xFFE2E2DC),
        textMuted: const Color(0xFF9CA3C4),
        onAccent: const Color(0xFF1E1F29),
      );

  static JiyueThemeColors get gruvboxDark => _simple(
        id: JiyueThemeId.gruvboxDark,
        name: 'Gruvbox Dark',
        description: tr('Retro cálido con acento naranja', 'Warm retro with orange accent'),
        isDark: true,
        canvas: const Color(0xFF1D2021),
        panel: const Color(0xFF242424),
        surface: const Color(0xFF282828),
        elevated: const Color(0xFF3C3836),
        accent: const Color(0xFFFE8019),
        textPrimary: const Color(0xFFEBDBB2),
        textSecondary: const Color(0xFFD5C4A1),
        textMuted: const Color(0xFFA89984),
        onAccent: const Color(0xFF1D2021),
      );

  static JiyueThemeColors get tokyoNight => _simple(
        id: JiyueThemeId.tokyoNight,
        name: 'Tokyo Night',
        description: tr('Azul nocturno moderno', 'Modern night-blue palette'),
        isDark: true,
        canvas: const Color(0xFF16161E),
        panel: const Color(0xFF1A1B26),
        surface: const Color(0xFF1F2335),
        elevated: const Color(0xFF292E42),
        accent: const Color(0xFF7AA2F7),
        textPrimary: const Color(0xFFC0CAF5),
        textSecondary: const Color(0xFFA9B1D6),
        textMuted: const Color(0xFF787C99),
        onAccent: const Color(0xFF16161E),
      );

  static JiyueThemeColors get solarizedDark => _simple(
        id: JiyueThemeId.solarizedDark,
        name: 'Solarized Dark',
        description: tr('Clásico azul petróleo oscuro', 'Classic deep teal dark theme'),
        isDark: true,
        canvas: const Color(0xFF002028),
        panel: const Color(0xFF00252E),
        surface: const Color(0xFF002B36),
        elevated: const Color(0xFF073642),
        accent: const Color(0xFF268BD2),
        textPrimary: const Color(0xFFEEE8D5),
        textSecondary: const Color(0xFF93A1A1),
        textMuted: const Color(0xFF839496),
        onAccent: const Color(0xFFFDF6E3),
      );

  static JiyueThemeColors get oneDark => _simple(
        id: JiyueThemeId.oneDark,
        name: 'One Dark',
        description: tr('Tema clásico de editor Atom', 'Classic Atom editor dark theme'),
        isDark: true,
        canvas: const Color(0xFF1F2329),
        panel: const Color(0xFF21252B),
        surface: const Color(0xFF282C34),
        elevated: const Color(0xFF313640),
        accent: const Color(0xFF61AFEF),
        textPrimary: const Color(0xFFABB2BF),
        textSecondary: const Color(0xFF9DA5B4),
        textMuted: const Color(0xFF7F848E),
        onAccent: const Color(0xFF1F2329),
      );

  static JiyueThemeColors get githubDark => _simple(
        id: JiyueThemeId.githubDark,
        name: 'GitHub Dark',
        description: tr('Oscuro limpio estilo GitHub', 'Clean GitHub dark palette'),
        isDark: true,
        canvas: const Color(0xFF010409),
        panel: const Color(0xFF090D13),
        surface: const Color(0xFF0D1117),
        elevated: const Color(0xFF161B22),
        accent: const Color(0xFF58A6FF),
        textPrimary: const Color(0xFFE6EDF3),
        textSecondary: const Color(0xFFC9D1D9),
        textMuted: const Color(0xFF8B949E),
        onAccent: const Color(0xFF0D1117),
      );

  static JiyueThemeColors get catppuccinLatte => _simple(
        id: JiyueThemeId.catppuccinLatte,
        name: 'Catppuccin Latte',
        description: tr('Tema claro pastel suave', 'Soft pastel light theme'),
        isDark: false,
        canvas: const Color(0xFFDCE0E8),
        panel: const Color(0xFFE6E9EF),
        surface: const Color(0xFFEFF1F5),
        elevated: const Color(0xFFFFFFFF),
        accent: const Color(0xFF1E66F5),
        textPrimary: const Color(0xFF4C4F69),
        textSecondary: const Color(0xFF5C5F77),
        textMuted: const Color(0xFF6C6F85),
        onAccent: const Color(0xFFFFFFFF),
      );

  static JiyueThemeColors get solarizedLight => _simple(
        id: JiyueThemeId.solarizedLight,
        name: 'Solarized Light',
        description: tr('Crema cálida clásica', 'Classic warm cream light theme'),
        isDark: false,
        canvas: const Color(0xFFEEE8D5),
        panel: const Color(0xFFF5EFE0),
        surface: const Color(0xFFFDF6E3),
        elevated: const Color(0xFFFFFDF5),
        accent: const Color(0xFF268BD2),
        textPrimary: const Color(0xFF073642),
        textSecondary: const Color(0xFF586E75),
        textMuted: const Color(0xFF657B83),
        onAccent: const Color(0xFFFDF6E3),
      );

  static JiyueThemeColors get githubLight => _simple(
        id: JiyueThemeId.githubLight,
        name: 'GitHub Light',
        description: tr('Blanco limpio estilo GitHub', 'Clean GitHub light palette'),
        isDark: false,
        canvas: const Color(0xFFEAEEF2),
        panel: const Color(0xFFF6F8FA),
        surface: const Color(0xFFFFFFFF),
        elevated: const Color(0xFFF6F8FA),
        accent: const Color(0xFF0969DA),
        textPrimary: const Color(0xFF1F2328),
        textSecondary: const Color(0xFF424A53),
        textMuted: const Color(0xFF656D76),
        onAccent: const Color(0xFFFFFFFF),
      );

  static const List<(String, Color)> presetAccents = [
    ('Blue', Color(0xFF89B4FA)),
    ('Lavender', Color(0xFFB4BEFE)),
    ('Green', Color(0xFFA6E3A1)),
    ('Teal', Color(0xFF94E2D5)),
    ('Peach', Color(0xFFFAB387)),
    ('Rose', Color(0xFFF38BA8)),
    ('Yellow', Color(0xFFF9E2AF)),
    ('Mauve', Color(0xFFCBA6F7)),
  ];

  JiyueThemeColors copyWithAccent(Color newAccent) => JiyueThemeColors(
        id: id,
        name: name,
        description: description,
        isDark: isDark,
        chrome: chrome,
        sheet: sheet,
        raised: raised,
        border: border,
        accent: newAccent,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        textMuted: textMuted,
        onAccent: onAccent,
        canvas: canvas,
        panel: panel,
        surface: surface,
        elevated: elevated,
        hover: hover,
        active: active,
        selected: newAccent.withAlpha(40),
        scrim: scrim,
        borderSubtle: borderSubtle,
        borderStrong: borderStrong,
        borderFocus: newAccent,
        textDisabled: textDisabled,
        accentHover: newAccent,
        accentSoft: newAccent.withAlpha(34),
        ok: ok,
        okSoft: okSoft,
        warn: warn,
        warnSoft: warnSoft,
        danger: danger,
        dangerSoft: dangerSoft,
        syntaxKeyword: syntaxKeyword,
        syntaxString: syntaxString,
        syntaxFunction: syntaxFunction,
        syntaxComment: syntaxComment,
        syntaxType: syntaxType,
      );

  static List<JiyueThemeColors> get allThemes => [
        ink,
        fog,
        paper,
        moss,
        graphite,
        catppuccinMocha,
        nord,
        dracula,
        gruvboxDark,
        tokyoNight,
        solarizedDark,
        oneDark,
        githubDark,
        catppuccinLatte,
        solarizedLight,
        githubLight,
      ];

  static JiyueThemeColors fromId(JiyueThemeId id) {
    return switch (id) {
      JiyueThemeId.ink => ink,
      JiyueThemeId.fog => fog,
      JiyueThemeId.paper => paper,
      JiyueThemeId.moss => moss,
      JiyueThemeId.graphite => graphite,
      JiyueThemeId.catppuccinMocha => catppuccinMocha,
      JiyueThemeId.nord => nord,
      JiyueThemeId.dracula => dracula,
      JiyueThemeId.gruvboxDark => gruvboxDark,
      JiyueThemeId.tokyoNight => tokyoNight,
      JiyueThemeId.solarizedDark => solarizedDark,
      JiyueThemeId.oneDark => oneDark,
      JiyueThemeId.githubDark => githubDark,
      JiyueThemeId.catppuccinLatte => catppuccinLatte,
      JiyueThemeId.solarizedLight => solarizedLight,
      JiyueThemeId.githubLight => githubLight,
    };
  }
}
