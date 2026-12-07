import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and broadcasts the user's light/dark/system theme preference.
class RanahThemeController extends ChangeNotifier {
  static const _storageKey = 'ranah.theme_mode';

  ThemeMode _mode = ThemeMode.dark;
  bool _loaded = false;

  ThemeMode get mode => _mode;
  bool get isLoaded => _loaded;

  bool isDarkFor(BuildContext context) => switch (_mode) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    ThemeMode.system =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark,
  };

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      final parsed = switch (saved) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.dark,
      };
      _loaded = true;
      if (parsed != _mode) {
        _mode = parsed;
        notifyListeners();
      }
    } catch (_) {
      _loaded = true;
    }
  }

  Future<void> setMode(ThemeMode next) async {
    if (_mode == next) return;
    _mode = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, switch (next) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });
    } catch (_) {}
  }

  Future<void> toggle(BuildContext context) {
    final currentlyDark = isDarkFor(context);
    return setMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}

final ranahThemeController = RanahThemeController();

/// Semantic visual tokens shared by RANAH web and mobile in both themes.
@immutable
class RanahThemeTokens extends ThemeExtension<RanahThemeTokens> {
  const RanahThemeTokens({
    required this.isDark,
    required this.headerBg,
    required this.pageBg,
    required this.pageBgMid,
    required this.pageBgEnd,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSubtle,
    required this.line,
    required this.lineStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentWarm,
    required this.onAccent,
    required this.accentSoft,
    required this.focus,
    required this.contourColor,
    required this.eruption,
    required this.eruptionBg,
    required this.eruptionBorder,
    required this.eruptionText,
    required this.watch,
    required this.watchBg,
    required this.watchBorder,
    required this.watchText,
    required this.warning,
    required this.warningBg,
    required this.warningBorder,
    required this.warningText,
    required this.safe,
    required this.safeBg,
    required this.safeBorder,
    required this.safeText,
    required this.info,
    required this.infoBg,
    required this.infoBorder,
    required this.infoText,
    required this.cardShadow,
  });

  final bool isDark;
  final Color headerBg;
  final Color pageBg;
  final Color pageBgMid;
  final Color pageBgEnd;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSubtle;
  final Color line;
  final Color lineStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;

  /// Volcanic amber used for terrain, index numerals and data emphasis.
  final Color accentWarm;
  final Color onAccent;
  final Color accentSoft;
  final Color focus;
  final Color contourColor;
  final Color eruption;
  final Color eruptionBg;
  final Color eruptionBorder;
  final Color eruptionText;
  final Color watch;
  final Color watchBg;
  final Color watchBorder;
  final Color watchText;
  final Color warning;
  final Color warningBg;
  final Color warningBorder;
  final Color warningText;
  final Color safe;
  final Color safeBg;
  final Color safeBorder;
  final Color safeText;
  final Color info;
  final Color infoBg;
  final Color infoBorder;
  final Color infoText;
  final Color cardShadow;

  static const dark = RanahThemeTokens(
    isDark: true,
    headerBg: Color(0xFF070E14),
    pageBg: Color(0xFF0A1219),
    pageBgMid: Color(0xFF0C1820),
    pageBgEnd: Color(0xFF11222B),
    surface: Color(0xFF101C24),
    surfaceRaised: Color(0xFF18262E),
    surfaceSubtle: Color(0xFF0C161D),
    line: Color(0x26FFFFFF),
    lineStrong: Color(0x4DFFFFFF),
    textPrimary: Color(0xFFF2F5EF),
    textSecondary: Color(0xFFB6C2BC),
    textMuted: Color(0xFF8C9A93),
    accent: Color(0xFF5FE0D4),
    accentWarm: Color(0xFFFFB43D),
    onAccent: Color(0xFF061412),
    accentSoft: Color(0x245FE0D4),
    focus: Color(0xFF5FE0D4),
    contourColor: Color(0x2E7FC9BF),
    eruption: Color(0xFFD51E25),
    eruptionBg: Color(0xFF3B151D),
    eruptionBorder: Color(0xFFE8484E),
    eruptionText: Color(0xFFFFD5D7),
    watch: Color(0xFFEA580C),
    watchBg: Color(0xFF3A2013),
    watchBorder: Color(0xFFF07831),
    watchText: Color(0xFFFFD8BF),
    warning: Color(0xFFF39A00),
    warningBg: Color(0xFF362812),
    warningBorder: Color(0xFFF39A00),
    warningText: Color(0xFFFFE7B3),
    safe: Color(0xFF22C55E),
    safeBg: Color(0xFF112F22),
    safeBorder: Color(0xFF38A65B),
    safeText: Color(0xFFB8F2CE),
    info: Color(0xFF38BDF8),
    infoBg: Color(0xFF102B42),
    infoBorder: Color(0xFF38BDF8),
    infoText: Color(0xFFBDE7FF),
    cardShadow: Color(0x00000000),
  );

  static const light = RanahThemeTokens(
    isDark: false,
    headerBg: Color(0xFFF8F4EB),
    pageBg: Color(0xFFF5F1E7),
    pageBgMid: Color(0xFFF0EBDD),
    pageBgEnd: Color(0xFFE9E2D2),
    surface: Color(0xFFFFFCF5),
    surfaceRaised: Color(0xFFF0EADB),
    surfaceSubtle: Color(0xFFFAF6EC),
    line: Color(0xFFD9D1C1),
    lineStrong: Color(0xFF9A9280),
    textPrimary: Color(0xFF171B19),
    textSecondary: Color(0xFF3C433E),
    textMuted: Color(0xFF5B6058),
    accent: Color(0xFFA8431A),
    accentWarm: Color(0xFF9A4A0C),
    onAccent: Color(0xFFFFF9F1),
    accentSoft: Color(0x1FA8431A),
    focus: Color(0xFFA8431A),
    contourColor: Color(0x241B2F27),
    eruption: Color(0xFFD51E25),
    eruptionBg: Color(0xFFFBE9E7),
    eruptionBorder: Color(0xFFD51E25),
    eruptionText: Color(0xFF8F1015),
    watch: Color(0xFFEA580C),
    watchBg: Color(0xFFFBEEE0),
    watchBorder: Color(0xFFEA580C),
    watchText: Color(0xFF8A3A0C),
    warning: Color(0xFFD97706),
    warningBg: Color(0xFFFBF1DC),
    warningBorder: Color(0xFFD97706),
    warningText: Color(0xFF83480A),
    safe: Color(0xFF16A34A),
    safeBg: Color(0xFFEAF5E7),
    safeBorder: Color(0xFF16A34A),
    safeText: Color(0xFF14532D),
    info: Color(0xFF0284C7),
    infoBg: Color(0xFFE9F2F6),
    infoBorder: Color(0xFF0284C7),
    infoText: Color(0xFF0A4F6B),
    cardShadow: Color(0x0F1B241F),
  );

  LinearGradient get pageGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [pageBg, pageBgMid, pageBgEnd],
    stops: const [0, .55, 1],
  );

  List<BoxShadow> get elevation => cardShadow.a == 0
      ? const []
      : [
          BoxShadow(
            color: cardShadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];

  @override
  RanahThemeTokens copyWith({bool? isDark}) => this;

  @override
  RanahThemeTokens lerp(ThemeExtension<RanahThemeTokens>? other, double t) {
    if (other is! RanahThemeTokens) return this;
    return RanahThemeTokens(
      isDark: t < .5 ? isDark : other.isDark,
      headerBg: Color.lerp(headerBg, other.headerBg, t)!,
      pageBg: Color.lerp(pageBg, other.pageBg, t)!,
      pageBgMid: Color.lerp(pageBgMid, other.pageBgMid, t)!,
      pageBgEnd: Color.lerp(pageBgEnd, other.pageBgEnd, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentWarm: Color.lerp(accentWarm, other.accentWarm, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      contourColor: Color.lerp(contourColor, other.contourColor, t)!,
      eruption: Color.lerp(eruption, other.eruption, t)!,
      eruptionBg: Color.lerp(eruptionBg, other.eruptionBg, t)!,
      eruptionBorder: Color.lerp(eruptionBorder, other.eruptionBorder, t)!,
      eruptionText: Color.lerp(eruptionText, other.eruptionText, t)!,
      watch: Color.lerp(watch, other.watch, t)!,
      watchBg: Color.lerp(watchBg, other.watchBg, t)!,
      watchBorder: Color.lerp(watchBorder, other.watchBorder, t)!,
      watchText: Color.lerp(watchText, other.watchText, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      safe: Color.lerp(safe, other.safe, t)!,
      safeBg: Color.lerp(safeBg, other.safeBg, t)!,
      safeBorder: Color.lerp(safeBorder, other.safeBorder, t)!,
      safeText: Color.lerp(safeText, other.safeText, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      infoText: Color.lerp(infoText, other.infoText, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
    );
  }
}

extension RanahThemeContext on BuildContext {
  RanahThemeTokens get ranah {
    final ext = Theme.of(this).extension<RanahThemeTokens>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.light
        ? RanahThemeTokens.light
        : RanahThemeTokens.dark;
  }
}

/// Accessible 48x48 toggle button for switching between dark and light themes.
class RanahThemeToggle extends StatelessWidget {
  const RanahThemeToggle({
    this.controller,
    this.compact = false,
    this.onImage = false,
    super.key,
  });

  final RanahThemeController? controller;
  final bool compact;

  /// Renders light-on-photograph styling for the immersive hero header.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? ranahThemeController;
    final tokens = context.ranah;
    final dark = tokens.isDark;
    final tooltip = dark ? 'Ganti ke mode terang' : 'Ganti ke mode gelap';
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          onTap: () => ctrl.toggle(context),
          borderRadius: BorderRadius.circular(2),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: onImage ? const Color(0x4DFFFFFF) : tokens.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) => RotationTransition(
                    turns: Tween(begin: 0.85, end: 1.0).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    key: ValueKey(dark),
                    size: 19,
                    color: onImage ? Colors.white : tokens.accent,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text(
                    dark ? 'Terang' : 'Gelap',
                    style: TextStyle(
                      color: onImage ? Colors.white : tokens.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
