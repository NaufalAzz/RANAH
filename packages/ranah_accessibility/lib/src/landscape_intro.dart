import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Dusk frame used by the dark theme.
const _heroDusk = AssetImage(
  'assets/bromo-tengger-hero.jpg',
  package: 'ranah_accessibility',
);

/// Daytime frame used by the light theme.
const _heroDay = AssetImage(
  'assets/hero_mountain_light.jpg',
  package: 'ranah_accessibility',
);

/// Editorial photographic opening. The photograph locates the service; it is
/// not a live observation.
class LandscapeIntro extends StatelessWidget {
  const LandscapeIntro({
    super.key,
    this.onMap,
    this.onGuide,
    this.topInset = 20,
  });

  final VoidCallback? onMap, onGuide;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 680;
    final inset = narrow ? 22.0 : ((size.width - 1152) / 2).clamp(28.0, 400.0);
    final ink = tokens.textPrimary;
    final softInk = tokens.textSecondary;
    return Stack(
      children: [
        Positioned.fill(
          child: Image(
            image: _heroDay,
            fit: BoxFit.cover,
            // Daytime frames put the ridge on the right so the copy stays clear.
            alignment: const Alignment(.58, .3),
            excludeFromSemantics: true,
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: tokens.darkProgress,
            child: const Image(
              image: _heroDusk,
              fit: BoxFit.cover,
              alignment: Alignment(.22, 0),
              excludeFromSemantics: true,
            ),
          ),
        ),
        // Top veil: keeps the overlay header legible against bright sky.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: _heroVeil(
                tokens,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, .09, .16, .22, .30],
                light: [.97, .90, .45, .26, 0],
                dark: [.72, .43, .20, 0, 0],
              ),
            ),
          ),
        ),
        // Editorial scrim behind the copy: left-weighted on desktop, flat on
        // phones where the copy spans the full width.
        if (narrow)
          Positioned.fill(
            child: ColoredBox(
              color: tokens.pageBg.withValues(alpha: tokens.blend(.72, .52)),
            ),
          )
        else
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: _heroVeil(
                  tokens,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: [0, .32, .34, .54, .72],
                  light: [.93, .79, .75, .34, 0],
                  dark: [.84, .54, .52, .25, 0],
                ),
              ),
            ),
          ),
        // Bottom dissolve: ends on the exact canvas colour so the hero melts
        // into the page instead of cutting off.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tokens.pageBg.withValues(alpha: 0),
                  tokens.pageBg.withValues(alpha: .14),
                  tokens.pageBg.withValues(alpha: .52),
                  tokens.pageBg.withValues(alpha: .88),
                  tokens.pageBg,
                ],
                stops: const [0, .25, .55, .82, 1],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight: (size.height * (narrow ? .64 : .78)).clamp(
              narrow ? 470.0 : 540.0,
              860.0,
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            inset,
            topInset,
            inset,
            narrow ? 30 : 48,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PLATFORM SIAGA BENCANA INDONESIA',
                style: TextStyle(
                  color: ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Satu layar untuk\nkesiapsiagaan bencana.',
                style: TextStyle(
                  fontFamily: 'Newsreader',
                  package: 'ranah_accessibility',
                  color: ink,
                  fontSize: narrow ? 44 : 78,
                  height: 1.08,
                  letterSpacing: narrow ? -1.2 : -2.2,
                ),
              ),
              SizedBox(height: narrow ? 14 : 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Text(
                  'Periksa status gunung api, cari jalur evakuasi, '
                  'dan temukan nomor darurat saat dibutuhkan.',
                  style: TextStyle(color: softInk, fontSize: 15, height: 1.55),
                ),
              ),
              SizedBox(height: narrow ? 20 : 26),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  FilledButton.icon(
                    onPressed: onMap,
                    icon: const Icon(Icons.map_outlined, size: 19),
                    label: const Text('Buka peta'),
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.blendColor(
                        RanahThemeTokens.light.accent,
                        RanahThemeTokens.dark.textPrimary,
                      ),
                      foregroundColor: tokens.blendColor(
                        RanahThemeTokens.light.onAccent,
                        RanahThemeTokens.dark.pageBg,
                      ),
                      minimumSize: const Size(48, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: onGuide,
                    icon: const Icon(Icons.arrow_outward_rounded, size: 18),
                    label: const Text('Panduan mitigasi'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ink,
                      minimumSize: const Size(48, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      side: BorderSide(color: ink.withValues(alpha: .45)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

LinearGradient _heroVeil(
  RanahThemeTokens tokens, {
  required Alignment begin,
  required Alignment end,
  required List<double> stops,
  required List<double> light,
  required List<double> dark,
}) => LinearGradient(
  begin: begin,
  end: end,
  stops: stops,
  colors: [
    for (var i = 0; i < stops.length; i++)
      tokens.pageBg.withValues(alpha: tokens.blend(light[i], dark[i])),
  ],
);
