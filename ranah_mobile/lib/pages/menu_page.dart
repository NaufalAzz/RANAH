import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/sample_emergency_contacts.dart';

import '../pages/contact_complaint_page.dart';
import '../pages/mitigation_page.dart';
import '../pages/volcanic_activity_page.dart';
import '../services/complaint_api.dart';
import '../services/complaint_media_picker.dart';
import '../widgets/app_background.dart';
import '../widgets/app_page_banner.dart';
import '../widgets/page_motion.dart';

enum _MenuSection { home, mitigation, contacts, volcanicActivity }

class MenuPage extends StatefulWidget {
  const MenuPage({
    this.complaintApi,
    this.mediaPicker,
    this.onOpenMap,
    super.key,
  });

  final VoidCallback? onOpenMap;
  final ComplaintApi? complaintApi;
  final ComplaintMediaPicker? mediaPicker;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  _MenuSection _section = _MenuSection.home;

  void _openSection(_MenuSection section) {
    setState(() => _section = section);
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (_section) {
      _MenuSection.home => _MenuHub(onOpen: _openSection),
      _MenuSection.mitigation => MitigationPage(
        onBackToHome: () => _openSection(_MenuSection.home),
      ),
      _MenuSection.contacts => ContactComplaintPage(
        onOpenPrivacy: () => _openSection(_MenuSection.home),
        onBack: () => _openSection(_MenuSection.home),
        complaintApi: widget.complaintApi,
        mediaPicker: widget.mediaPicker,
      ),
      _MenuSection.volcanicActivity => VolcanicActivityPage(
        onBack: () => _openSection(_MenuSection.home),
        onOpenMap: widget.onOpenMap,
      ),
    };

    return RanahPageSwitcher(
      rootPageKey: const ValueKey(_MenuSection.home),
      child: KeyedSubtree(key: ValueKey(_section), child: page),
    );
  }
}

class _MenuHub extends StatelessWidget {
  const _MenuHub({required this.onOpen});

  final ValueChanged<_MenuSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return DecoratedBox(
      decoration: AppBackground.of(context),
      child: Column(
        children: [
          AppPageBanner(
            icon: Icons.grid_view_rounded,
            eyebrow: 'Layanan RANAH',
            title: 'Panduan dan Layanan',
            subtitle:
                'Pilih panduan atau layanan kebencanaan yang Anda perlukan',
            accent: tokens.accent,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
              children: [
                _ServiceBento(onOpen: onOpen),
                const SizedBox(height: 20),
                RanahGlassBentoCard(
                  radius: 16,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Pengaturan Suara dan Privasi',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DirectCallSettings(
                        calls: DirectVoiceCall.instance,
                        repository: contactRepository,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceBento extends StatelessWidget {
  const _ServiceBento({required this.onOpen});

  final ValueChanged<_MenuSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final volcano = _BentoTile(
      index: '01',
      title: 'Aktivitas Gunung Api',
      description: 'Daftar gunung dan laporan aktivitas yang tersedia.',
      icon: Icons.landscape_rounded,
      accent: tokens.accentWarm,
      onTap: () => onOpen(_MenuSection.volcanicActivity),
    );
    final mitigation = _BentoTile(
      index: '02',
      title: 'Panduan Mitigasi',
      description: 'Langkah sebelum, saat, dan setelah erupsi.',
      icon: Icons.health_and_safety_rounded,
      accent: tokens.info,
      onTap: () => onOpen(_MenuSection.mitigation),
    );
    final contacts = _BentoTile(
      index: '03',
      title: ranahComplaintsEnabled
          ? 'Kontak Darurat & Pengaduan'
          : 'Kontak Darurat',
      description: ranahComplaintsEnabled
          ? 'Kontak resmi dan formulir masalah aplikasi.'
          : 'Daftar kontak layanan darurat resmi.',
      icon: Icons.phone_in_talk_rounded,
      accent: tokens.accent,
      onTap: () => onOpen(_MenuSection.contacts),
      wide: true,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            MediaQuery.textScalerOf(context).scale(1) >= 1.2 ||
            constraints.maxWidth < 340;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              volcano,
              const SizedBox(height: 12),
              mitigation,
              const SizedBox(height: 12),
              contacts,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: volcano),
                  const SizedBox(width: 12),
                  Expanded(child: mitigation),
                ],
              ),
            ),
            const SizedBox(height: 12),
            contacts,
          ],
        );
      },
    );
  }
}

class _BentoTile extends StatefulWidget {
  const _BentoTile({
    required this.index,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.wide = false,
  });

  final String index;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool wide;

  @override
  State<_BentoTile> createState() => _BentoTileState();
}

class _BentoTileState extends State<_BentoTile> {
  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      onTap: widget.onTap,
      radius: 16,
      padding: EdgeInsets.all(widget.wide ? 16 : 15),
      child: widget.wide ? _wideBody(tokens) : _body(tokens),
    );
  }

  Widget _badge() => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: widget.accent.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: widget.accent.withValues(alpha: .3)),
    ),
    child: Icon(widget.icon, size: 19, color: widget.accent),
  );

  Widget _index(Color tokensTextMuted) => Text(
    widget.index,
    style: TextStyle(
      color: tokensTextMuted,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: .6,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  Widget _body(RanahThemeTokens tokens) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [_badge(), const Spacer(), _index(tokens.textMuted)]),
      const SizedBox(height: 14),
      Text(
        widget.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tokens.textPrimary,
          fontSize: 15.5,
          height: 1.22,
          fontWeight: FontWeight.w700,
          letterSpacing: -.25,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        widget.description,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tokens.textSecondary,
          fontSize: 12.5,
          height: 1.4,
        ),
      ),
      const SizedBox(height: 12),
      Icon(Icons.arrow_outward_rounded, size: 16, color: widget.accent),
    ],
  );

  Widget _wideBody(RanahThemeTokens tokens) => Row(
    children: [
      _badge(),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _index(tokens.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15.5,
                      height: 1.22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.25,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 10),
      Icon(Icons.arrow_outward_rounded, size: 17, color: widget.accent),
    ],
  );
}
