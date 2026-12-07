import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Editorial photographic opening. The photograph locates the service; it is
/// not a live observation.
class LandscapeIntro extends StatelessWidget {
  const LandscapeIntro({
    super.key,
    this.onMap,
    this.onGuide,
    this.onAlerts,
    this.alertCount = 0,
    this.topInset = 20,
  });

  final VoidCallback? onMap, onGuide, onAlerts;

  /// Real unread count from the notification feed; never a placeholder number.
  final int alertCount;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 680;
    final inset = narrow ? 22.0 : 64.0;
    return Stack(
      children: [
        const Positioned.fill(
          child: Image(
            image: AssetImage(
              'assets/bromo-tengger.jpg',
              package: 'ranah_accessibility',
            ),
            fit: BoxFit.cover,
            alignment: Alignment(.32, .35),
            excludeFromSemantics: true,
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xB3070F16),
                  const Color(0x1A070F16),
                  const Color(0xCC071019),
                  tokens.pageBg,
                ],
                stops: const [0, .34, .82, 1],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight: (size.height * (narrow ? .64 : .78)).clamp(
              narrow ? 430.0 : 520.0,
              860.0,
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            inset,
            topInset,
            inset,
            narrow ? 26 : 44,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: _AlertPill(
                  count: alertCount,
                  onPressed: onAlerts,
                  narrow: narrow,
                ),
              ),
              const SizedBox(height: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(width: 8, height: 8, color: tokens.accentWarm),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'TAMAN NASIONAL BROMO TENGGER SEMERU',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xE6FFFFFF),
                            fontSize: 11,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: narrow ? 16 : 22),
                  Text(
                    'Peta bencana\ndan evakuasi',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontFamilyFallback: const ['serif'],
                      color: Colors.white,
                      fontSize: narrow ? 44 : 78,
                      height: 1.0,
                      letterSpacing: narrow ? -1.2 : -2.2,
                    ),
                  ),
                  SizedBox(height: narrow ? 14 : 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: Text(
                      'Status gunung api, jalur evakuasi, dan kontak darurat '
                      'dalam satu lembar siaga — dari data resmi, untuk '
                      'kondisi darurat.',
                      style: const TextStyle(
                        color: Color(0xE3FFFFFF),
                        fontSize: 15,
                        height: 1.55,
                      ),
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
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF101A20),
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
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 50),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          side: const BorderSide(color: Color(0x8CFFFFFF)),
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
            ],
          ),
        ),
      ],
    );
  }
}

class _AlertPill extends StatelessWidget {
  const _AlertPill({
    required this.count,
    required this.onPressed,
    required this.narrow,
  });

  final int count;
  final VoidCallback? onPressed;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Semantics(
      button: true,
      label: count > 0
          ? 'Notifikasi bencana, $count belum dibaca'
          : 'Notifikasi bencana',
      excludeSemantics: true,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: const Color(0xCC0B141B),
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: const BorderSide(color: Color(0x4DFFFFFF)),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.notifications_none_rounded, size: 19),
            if (!narrow) ...[
              const SizedBox(width: 8),
              const Text('Notifikasi bencana'),
            ],
            if (count > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: tokens.eruption,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
