import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';

/// Desktop Panduan dan Layanan: two-zone editorial bento beside the voice and
/// privacy panel. Complements the thumb-first mobile composition.
class MenuPage extends StatelessWidget {
  const MenuPage({
    required this.onActivity,
    required this.onMitigation,
    required this.onContacts,
    required this.onOpenVoice,
    this.volcanoCount,
    super.key,
  });

  final VoidCallback onActivity;
  final VoidCallback onMitigation;
  final VoidCallback onContacts;
  final VoidCallback onOpenVoice;
  final int? volcanoCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > RanahLayout.maxContentWidth
            ? RanahLayout.maxContentWidth
            : constraints.maxWidth;
        return RanahPageScrollLayout(
          maxContentWidth: maxWidth,
          horizontalInset: RanahSpacing.lg,
          title: _MenuBanner(maxContentWidth: maxWidth),
          content: Padding(
            padding: const EdgeInsets.only(top: RanahSpacing.xl),
            child: LayoutBuilder(
              builder: (context, body) {
                final wide = body.maxWidth >= 1024;
                final bento = _ServiceBento(
                  onActivity: onActivity,
                  onMitigation: onMitigation,
                  onContacts: onContacts,
                  volcanoCount: volcanoCount,
                );
                final panel = _VoicePrivacyPanel(onOpenVoice: onOpenVoice);
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      bento,
                      const SizedBox(height: RanahSpacing.lg),
                      panel,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 62, child: bento),
                    const SizedBox(width: RanahSpacing.lg),
                    Expanded(flex: 38, child: panel),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _MenuBanner extends StatelessWidget {
  const _MenuBanner({this.maxContentWidth});

  final double? maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return RanahFullWidthTitleBackground(
          color: tokens.surfaceRaised,
          maxContentWidth: maxContentWidth,
          bottomBorder: BorderSide(color: tokens.line),
          showContours: false,
          child: RanahFeatureHeader(
            icon: Icons.grid_view_rounded,
            eyebrow: 'Layanan RANAH',
            title: 'Panduan dan Layanan',
            subtitle:
                'Pilih panduan atau layanan kebencanaan yang Anda perlukan',
            background: tokens.surfaceRaised,
            borderRadius: BorderRadius.zero,
            border: Border(bottom: BorderSide(color: tokens.line)),
            minHeight: RanahPageHeaderStyle.minHeight,
            compact: compact,
            padding: const EdgeInsets.symmetric(
              horizontal: RanahPageHeaderStyle.horizontalPadding,
              vertical: RanahPageHeaderStyle.verticalPadding,
            ),
            iconSize: RanahPageHeaderStyle.iconSize + 14,
            iconGap: RanahPageHeaderStyle.iconGap,
            eyebrowStyle: RanahPageHeaderStyle.kickerFor(context),
            titleStyle: RanahPageHeaderStyle.titleFor(context),
            subtitleStyle: RanahPageHeaderStyle.subtitleFor(context),
          ),
        );
      },
    );
  }
}

class _ServiceBento extends StatelessWidget {
  const _ServiceBento({
    required this.onActivity,
    required this.onMitigation,
    required this.onContacts,
    this.volcanoCount,
  });

  final VoidCallback onActivity;
  final VoidCallback onMitigation;
  final VoidCallback onContacts;
  final int? volcanoCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            constraints.maxWidth < 640 ||
            MediaQuery.textScalerOf(context).scale(16) > 19.2;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _activityTile(context, tall: false),
              const SizedBox(height: RanahSpacing.md),
              _mitigationTile(context),
              const SizedBox(height: RanahSpacing.md),
              _contactsTile(context),
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: _activityTile(context, tall: true)),
              const SizedBox(width: RanahSpacing.md),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _mitigationTile(context),
                    const SizedBox(height: RanahSpacing.md),
                    _contactsTile(context),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _activityTile(BuildContext context, {required bool tall}) =>
      _BentoTile(
        index: '01',
        icon: Icons.landscape_outlined,
        accent: context.ranah.accentWarm,
        title: 'Aktivitas Gunung Api',
        description: 'Daftar gunung dan laporan aktivitas yang tersedia.',
        meta: volcanoCount == null ? null : '$volcanoCount gunung dipantau',
        action: 'Buka pemantauan',
        onTap: onActivity,
        tall: tall,
      );

  Widget _mitigationTile(BuildContext context) => _BentoTile(
    index: '02',
    icon: Icons.health_and_safety_outlined,
    accent: context.ranah.info,
    title: 'Panduan Mitigasi',
    description: 'Langkah sebelum, saat, dan setelah erupsi.',
    action: 'Buka panduan',
    onTap: onMitigation,
  );

  Widget _contactsTile(BuildContext context) => _BentoTile(
    index: '03',
    icon: Icons.phone_in_talk_outlined,
    accent: context.ranah.accent,
    title: ranahComplaintsEnabled
        ? 'Kontak Darurat & Pengaduan'
        : 'Kontak Darurat',
    description: ranahComplaintsEnabled
        ? 'Kontak resmi dan formulir masalah aplikasi.'
        : 'Daftar kontak layanan darurat resmi.',
    action: 'Buka kontak',
    onTap: onContacts,
  );
}

class _BentoTile extends StatefulWidget {
  const _BentoTile({
    required this.index,
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
    required this.action,
    required this.onTap,
    this.meta,
    this.tall = false,
  });

  final String index;
  final IconData icon;
  final Color accent;
  final String title;
  final String description;
  final String action;
  final VoidCallback onTap;
  final String? meta;
  final bool tall;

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
      padding: const EdgeInsets.all(RanahSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: widget.accent.withValues(alpha: .3),
                      ),
                    ),
                    child: Icon(widget.icon, size: 21, color: widget.accent),
                  ),
                  const Spacer(),
                  Text(
                    widget.index,
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .8,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: RanahSpacing.md),
              Text(
                widget.title,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: widget.tall ? 20 : 17,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.description,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              if (widget.meta case final meta?) ...[
                const SizedBox(height: 10),
                Text(
                  meta,
                  style: TextStyle(
                    color: widget.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          Padding(
            padding: EdgeInsets.only(
              top: widget.tall ? RanahSpacing.xl : RanahSpacing.md,
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    widget.action,
                    style: TextStyle(
                      color: tokens.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: tokens.accent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VoicePrivacyPanel extends StatelessWidget {
  const _VoicePrivacyPanel({required this.onOpenVoice});

  final VoidCallback onOpenVoice;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      radius: 16,
      padding: const EdgeInsets.all(RanahSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pengaturan Suara dan Privasi',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 18,
              height: 1.2,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
          const SizedBox(height: RanahSpacing.md),
          _heading(tokens, 'Navigasi suara'),
          _body(
            tokens,
            'Mikrofon hanya aktif setelah Anda menekan tombol Suara. Browser meminta izin mikrofon saat pertama dipakai, dan RANAH tidak menyimpan rekaman suara.',
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onOpenVoice,
            icon: const Icon(Icons.mic_none_rounded, size: 18),
            label: const Text('Buka navigasi suara'),
            style: TextButton.styleFrom(
              foregroundColor: tokens.accent,
              minimumSize: const Size(48, 44),
              padding: EdgeInsets.zero,
              textStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: RanahSpacing.md),
          _heading(tokens, 'Privasi kontak'),
          _body(
            tokens,
            'Kontak pribadi dan bantuan daerah tambahan hanya tersimpan pada perangkat atau profil browser ini. RANAH tidak mengirim atau menyinkronkan kontak tersebut ke server.',
          ),
          const SizedBox(height: 8),
          _body(
            tokens,
            'Orang yang memakai perangkat atau profil browser yang sama mungkin dapat melihat kontak Anda. Menghapus data browser dapat menghilangkan kontak tanpa pemulihan. Audio/transkripsi pengenalan suara dapat diproses layanan OS atau browser sesuai izin mikrofon.',
          ),
        ],
      ),
    );
  }

  Widget _heading(RanahThemeTokens tokens, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        color: tokens.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _body(RanahThemeTokens tokens, String text) => Text(
    text,
    style: TextStyle(color: tokens.textSecondary, fontSize: 13.5, height: 1.55),
  );
}
