import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/sample_emergency_contacts.dart';

import '../pages/contact_complaint_page.dart';
import '../pages/mitigation_page.dart';
import '../pages/volcanic_activity_page.dart';
import '../services/complaint_api.dart';
import '../services/complaint_media_picker.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/page_motion.dart';

enum _MenuSection { home, mitigation, contacts, volcanicActivity }

class MenuPage extends StatefulWidget {
  const MenuPage({this.complaintApi, this.mediaPicker, super.key});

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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          Row(
            children: [
              Container(width: 7, height: 7, color: tokens.accentWarm),
              const SizedBox(width: 8),
              Text(
                'Layanan RANAH',
                style: AppTypography.bannerEyebrow.copyWith(
                  color: tokens.textMuted,
                  fontSize: 10.5,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Panduan dan layanan',
            style: AppTypography.pageTitle.copyWith(
              color: tokens.textPrimary,
              fontSize: 27,
              height: 1.15,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih panduan atau layanan yang Anda perlukan.',
            style: AppTypography.bodyCompact.copyWith(
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          _MenuRow(
            index: '01',
            icon: Icons.landscape_rounded,
            title: 'Aktivitas Gunung Api',
            description:
                'Daftar gunung dan laporan aktivitas yang tersedia.',
            onTap: () => onOpen(_MenuSection.volcanicActivity),
          ),
          _MenuRow(
            index: '02',
            icon: Icons.health_and_safety_rounded,
            title: 'Panduan Mitigasi',
            description: 'Langkah sebelum, saat, dan setelah erupsi.',
            onTap: () => onOpen(_MenuSection.mitigation),
          ),
          _MenuRow(
            index: '03',
            icon: Icons.phone_in_talk_rounded,
            title: 'Kontak Darurat & Pengaduan',
            description: 'Daftar kontak dan formulir laporan kejadian.',
            onTap: () => onOpen(_MenuSection.contacts),
          ),
          const SizedBox(height: 24),
          // Material, not a coloured box: ListTile inside asserts on DecoratedBox.
          Material(
            color: tokens.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
              side: BorderSide(color: tokens.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: DirectCallSettings(
                calls: DirectVoiceCall.instance,
                repository: contactRepository,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.index,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String index;
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: tokens.accentSoft,
        highlightColor: tokens.accentSoft,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  index,
                  style: TextStyle(
                    color: tokens.accentWarm,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Icon(icon, color: tokens.accent, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.arrow_outward_rounded,
                  color: tokens.textMuted,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
