import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'ranah_theme_transition_host.dart';

const ranahFontFamily = 'packages/ranah_accessibility/PlusJakartaSans';

/// Persists and broadcasts the user's light/dark/system theme preference.
class RanahThemeController extends ChangeNotifier {
  static const _storageKey = 'ranah.theme_mode';

  ThemeMode _mode = ThemeMode.dark;
  bool _loaded = false;
  Future<void> _pendingWrite = Future.value();
  bool _hasUserSelection = false;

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
      if (!_hasUserSelection && parsed != _mode) {
        _mode = parsed;
        notifyListeners();
      }
    } catch (_) {
      _loaded = true;
    }
  }

  void setMode(ThemeMode next) {
    _hasUserSelection = true;
    if (_mode == next) return;
    _mode = next;
    _pendingWrite = _pendingWrite.then((_) => _persistMode(next));
    unawaited(_pendingWrite);
    notifyListeners();
  }

  Future<void> _persistMode(ThemeMode next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, switch (next) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });
    } catch (_) {}
  }

  void toggle(BuildContext context, {Offset? origin}) {
    final next = isDarkFor(context) ? ThemeMode.light : ThemeMode.dark;
    final host = context.getInheritedWidgetOfExactType<_ThemeTransitionScope>();
    if (host != null && identical(host.state.widget.controller, this)) {
      host.state._reveal(next, origin);
    } else {
      setMode(next);
    }
  }
}

final ranahThemeController = RanahThemeController();

/// Semantic visual tokens shared by RANAH web and mobile in both themes.
@immutable
class RanahThemeTokens extends ThemeExtension<RanahThemeTokens> {
  const RanahThemeTokens({
    required this.isDark,
    double? darkProgress,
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
  }) : darkProgress = darkProgress ?? (isDark ? 1.0 : 0.0);

  final bool isDark;
  final double darkProgress;

  double blend(double light, double dark) =>
      ui.lerpDouble(light, dark, darkProgress)!;

  Color blendColor(Color light, Color dark) =>
      Color.lerp(light, dark, darkProgress)!;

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
    headerBg: Color(0xFF091522),
    pageBg: Color(0xFF0C1B2A),
    pageBgMid: Color(0xFF0E2234),
    pageBgEnd: Color(0xFF102A3F),
    surface: Color(0xFF13263B),
    surfaceRaised: Color(0xFF1A334D),
    surfaceSubtle: Color(0xFF0F1F31),
    line: Color(0x24FFFFFF),
    lineStrong: Color(0x3DFFFFFF),
    textPrimary: Color(0xFFF0F6FA),
    textSecondary: Color(0xFFB8CAD9),
    textMuted: Color(0xFF8CA3B8),
    accent: Color(0xFF5CE1E6),
    accentWarm: Color(0xFFFFB43D),
    onAccent: Color(0xFF081420),
    accentSoft: Color(0x1E5CE1E6),
    focus: Color(0xFF5CE1E6),
    contourColor: Color(0x308CDACF),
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
    headerBg: Color(0xFFF8FAFC),
    pageBg: Color(0xFFF1F5F9),
    pageBgMid: Color(0xFFEDF3F8),
    pageBgEnd: Color(0xFFE6EEF5),
    surface: Color(0xFFF8FAFC),
    surfaceRaised: Color(0xFFE8F0F7),
    surfaceSubtle: Color(0xFFF8FAFC),
    line: Color(0xFFD1DEE9),
    lineStrong: Color(0xFF8299AE),
    textPrimary: Color(0xFF0F1E2E),
    textSecondary: Color(0xFF33485C),
    textMuted: Color(0xFF52687D),
    accent: Color(0xFF0E3B52),
    accentWarm: Color(0xFF875019),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE0EDF5),
    focus: Color(0xFF0A7281),
    contourColor: Color(0x160E3B52),
    eruption: Color(0xFFD51E25),
    eruptionBg: Color(0xFFFEECEE),
    eruptionBorder: Color(0xFFD51E25),
    eruptionText: Color(0xFF9E1117),
    watch: Color(0xFFEA580C),
    watchBg: Color(0xFFFFF1E6),
    watchBorder: Color(0xFFEA580C),
    watchText: Color(0xFF9A3412),
    warning: Color(0xFFD97706),
    warningBg: Color(0xFFFEF6E2),
    warningBorder: Color(0xFFD97706),
    warningText: Color(0xFF92400E),
    safe: Color(0xFF16A34A),
    safeBg: Color(0xFFE9F9EF),
    safeBorder: Color(0xFF16A34A),
    safeText: Color(0xFF14532D),
    info: Color(0xFF0284C7),
    infoBg: Color(0xFFE8F4FD),
    infoBorder: Color(0xFF0284C7),
    infoText: Color(0xFF075985),
    cardShadow: Color(0x0F0F1E2E),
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
      darkProgress: ui.lerpDouble(darkProgress, other.darkProgress, t),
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

/// Shared header action sizing and colors, including over hero photography.
ButtonStyle ranahHeaderActionStyle(
  BuildContext context, {
  bool onImage = false,
  double? photoInk,
  bool selected = false,
}) => IconButton.styleFrom(
  minimumSize: const Size.square(48),
  maximumSize: const Size.square(48),
  padding: EdgeInsets.zero,
  iconSize: 22,
  foregroundColor: Color.lerp(
    context.ranah.textPrimary,
    Colors.white,
    photoInk ?? (onImage ? 1 : 0),
  ),
  backgroundColor: selected
      ? Color.lerp(
          context.ranah.accentSoft,
          Colors.white24,
          photoInk ?? (onImage ? 1 : 0),
        )
      : null,
);

/// Center navigation graphic; its parent supplies the accessible tap target.
class RanahVoiceNavIcon extends StatelessWidget {
  const RanahVoiceNavIcon({this.size = 48, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.accent,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Icon(Icons.mic_rounded, color: tokens.onAccent, size: size * .55),
    );
  }
}

/// Adds an app text-size preference without replacing system text scaling.
class RanahTextSize extends StatefulWidget {
  const RanahTextSize({required this.child, super.key});

  final Widget child;

  @override
  State<RanahTextSize> createState() => _RanahTextSizeState();
}

class _RanahTextSizeState extends State<RanahTextSize> {
  static const _storageKey = 'ranah.text_scale_percent';

  double _factor = 1;

  int get _percent => (_factor * 100).round();

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.get(_storageKey);
      final percent = stored is int ? stored : int.tryParse('$stored');
      if (percent == null) return;
      final clamped = percent.clamp(100, 150);
      if (!mounted || clamped == _percent) return;
      setState(() => _factor = clamped / 100);
    } catch (_) {
      // A broken preference must never block the app from starting.
    }
  }

  Future<void> _persist(int percent) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_storageKey, percent);
    } catch (_) {
      // Selection still applies for this session.
    }
  }

  void _select(int percent) {
    final clamped = percent.clamp(100, 150);
    if (clamped == _percent) return;
    setState(() => _factor = clamped / 100);
    _persist(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: _factor == 1
          ? media
          : media.copyWith(
              textScaler: _AppTextScaler(media.textScaler, _factor),
            ),
      child: widget.child,
    );
  }
}

@immutable
class _AppTextScaler extends TextScaler {
  const _AppTextScaler(this.system, this.factor);

  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _AppTextScaler &&
      system == other.system &&
      factor == other.factor;

  @override
  int get hashCode => Object.hash(system, factor);
}

class RanahTextSizeButton extends StatelessWidget {
  const RanahTextSizeButton({this.onImage = false, this.photoInk, super.key});

  final bool onImage;
  final double? photoInk;

  @override
  Widget build(BuildContext context) {
    final settings = context.findAncestorStateOfType<_RanahTextSizeState>();
    if (settings == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('text-size-control'),
      tooltip: 'Atur ukuran teks',
      icon: const Icon(Icons.text_fields_rounded),
      style: ranahHeaderActionStyle(
        context,
        onImage: onImage,
        photoInk: photoInk,
      ),
      onPressed: () => showRanahTextSizeSheet(
        context,
        percent: settings._percent,
        onChanged: settings._select,
      ),
    );
  }
}

/// Live text-scale control: dialog on desktop web, bottom sheet on mobile.
Future<void> showRanahTextSizeSheet(
  BuildContext context, {
  required int percent,
  required ValueChanged<int> onChanged,
}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  final body = _TextSizeSheet(initialPercent: percent, onChanged: onChanged);
  if (wide) {
    return showDialog<void>(
      context: context,
      builder: (context) {
        final tokens = context.ranah;
        return Dialog(
          backgroundColor: tokens.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: tokens.line),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: body,
            ),
          ),
        );
      },
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      final tokens = context.ranah;
      return Container(
        margin: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 48),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: tokens.line)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: body,
          ),
        ),
      );
    },
  );
}

class _TextSizeSheet extends StatefulWidget {
  const _TextSizeSheet({required this.initialPercent, required this.onChanged});

  final int initialPercent;
  final ValueChanged<int> onChanged;

  @override
  State<_TextSizeSheet> createState() => _TextSizeSheetState();
}

class _TextSizeSheetState extends State<_TextSizeSheet> {
  static const _presets = [100, 115, 130, 150];

  late int _percent = widget.initialPercent.clamp(100, 150);

  void _set(int percent) {
    final clamped = percent.clamp(100, 150);
    if (clamped == _percent) return;
    setState(() => _percent = clamped);
    widget.onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ukuran Teks (TT)',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tutup',
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(Icons.close_rounded, color: tokens.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '$_percent%',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 42,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          'Skala Teks Saat Ini',
          textAlign: TextAlign.center,
          style: TextStyle(color: tokens.textMuted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _StepButton(
              key: const ValueKey('text-size-decrease'),
              label: '− 1%',
              onPressed: _percent > 100 ? () => _set(_percent - 1) : null,
            ),
            Expanded(
              child: Slider(
                key: const ValueKey('text-size-slider'),
                value: _percent.toDouble(),
                min: 100,
                max: 150,
                divisions: 50,
                label: '$_percent%',
                semanticFormatterCallback: (value) => '${value.round()} persen',
                onChanged: (value) => _set(value.round()),
              ),
            ),
            _StepButton(
              key: const ValueKey('text-size-increase'),
              label: '+ 1%',
              onPressed: _percent < 150 ? () => _set(_percent + 1) : null,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in _presets)
              _PresetButton(
                key: ValueKey('text-size-preset-$preset'),
                label: '$preset%',
                selected: preset == _percent,
                onTap: () => _set(preset),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pratinjau Teks ($_percent%)',
                style: TextStyle(
                  color: tokens.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Informasi bencana dan evakuasi tepat waktu',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (_percent != 100)
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () => _set(100),
              child: const Text('Kembali ke 100%'),
            ),
          ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.label, this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.textPrimary,
        minimumSize: const Size(62, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        side: BorderSide(color: tokens.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      child: Text(label, maxLines: 1),
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: selected ? tokens.accent : tokens.surface,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? tokens.accent : tokens.line),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? tokens.onAccent : tokens.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Accessible 48x48 toggle button for switching between dark and light themes.
class RanahThemeToggle extends StatefulWidget {
  const RanahThemeToggle({
    this.controller,
    this.compact = false,
    this.onImage = false,
    this.photoInk,
    super.key,
  });

  final RanahThemeController? controller;
  final bool compact;

  /// Renders light-on-photograph styling for the immersive hero header.
  final bool onImage;
  final double? photoInk;

  @override
  State<RanahThemeToggle> createState() => _RanahThemeToggleState();
}

class _RanahThemeToggleState extends State<RanahThemeToggle> {
  final _buttonKey = GlobalKey();
  Timer? _pulseTimer;
  bool _pulse = false;
  double get _photoInk => widget.photoInk ?? (widget.onImage ? 1 : 0);

  void _toggle() {
    final controller = widget.controller ?? ranahThemeController;
    final box = _buttonKey.currentContext?.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(box.size.center(Offset.zero))
        : null;
    controller.toggle(context, origin: origin);
    _pulseTimer?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _pulse = true);
    _pulseTimer = Timer(const Duration(milliseconds: 180), () {
      setState(() => _pulse = false);
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    super.dispose();
  }

  Widget _icon(BuildContext context, bool dark, {double size = 20}) {
    final tokens = context.ranah;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final accent = Color.lerp(tokens.accent, Colors.white, _photoInk);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 320);
    return SizedBox(
      width: size + 16,
      height: size + 16,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: AnimatedScale(
              scale: _pulse ? 1 : .35,
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _pulse && !reduced ? .35 : 0,
                duration: reduced
                    ? Duration.zero
                    : Duration(milliseconds: _pulse ? 95 : 180),
                child: Container(
                  width: size + 10,
                  height: size + 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.lerp(
                      tokens.accentSoft,
                      Colors.white24,
                      _photoInk,
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: RotationTransition(
                  turns: Tween(begin: -.12, end: 0.0).animate(animation),
                  child: ScaleTransition(
                    scale: Tween(begin: .86, end: 1.0).animate(animation),
                    child: child,
                  ),
                ),
              );
            },
            child: Icon(
              dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              key: ValueKey(dark),
              size: size,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller ?? ranahThemeController;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _button(context, controller.isDarkFor(context)),
    );
  }

  Widget _button(BuildContext context, bool dark) {
    final tokens = context.ranah;
    final tooltip = dark ? 'Ganti ke mode terang' : 'Ganti ke mode gelap';
    if (widget.compact) {
      return IconButton(
        key: _buttonKey,
        tooltip: tooltip,
        onPressed: _toggle,
        style: ranahHeaderActionStyle(context, photoInk: _photoInk),
        icon: _icon(context, dark),
      );
    }
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          key: _buttonKey,
          onTap: _toggle,
          borderRadius: BorderRadius.circular(2),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: const EdgeInsets.only(left: 8, right: 12),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: Color.lerp(
                  tokens.line,
                  const Color(0x4DFFFFFF),
                  _photoInk,
                )!,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _icon(context, dark, size: 19),
                const SizedBox(width: 2),
                Text(
                  dark ? 'Terang' : 'Gelap',
                  style: TextStyle(
                    color: Color.lerp(
                      tokens.textPrimary,
                      Colors.white,
                      _photoInk,
                    ),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
