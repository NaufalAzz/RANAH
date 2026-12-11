import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/ranah_theme.dart';
import '../widgets/ranah_background.dart';
import '../widgets/ranah_header.dart';

class AdminPanelPage extends StatefulWidget {
  const AdminPanelPage({required this.onExit, super.key});

  final VoidCallback onExit;

  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  int _selected = 0;

  static const _sections = <_AdminSection>[
    _AdminSection(
      title: 'Data Gunung & Aktivitas',
      icon: Icons.volcano_outlined,
      requirement: 'FR-35',
      details: [
        'Status dan tanggal pembaruan',
        'Rekomendasi, koordinat, dan radius',
        'Foto serta impor daftar gunung dari CSV',
      ],
    ),
    _AdminSection(
      title: 'Titik Evakuasi, Rute & Zona',
      icon: Icons.route_outlined,
      requirement: 'FR-36',
      details: [
        'Titik evakuasi',
        'Rute evakuasi dan unggah GeoJSON',
        'Zona potensi bencana',
      ],
    ),
    _AdminSection(
      title: 'Berita',
      icon: Icons.newspaper_outlined,
      requirement: 'FR-37',
      details: ['Pengelolaan konten berita'],
    ),
    _AdminSection(
      title: 'Kontak Darurat',
      icon: Icons.contact_phone_outlined,
      requirement: 'FR-37',
      details: ['Pengelolaan kontak darurat'],
    ),
    _AdminSection(
      title: 'Panduan Mitigasi',
      icon: Icons.health_and_safety_outlined,
      requirement: 'FR-37',
      details: ['Pengelolaan konten panduan mitigasi'],
    ),
    _AdminSection(
      title: 'Log Notifikasi',
      icon: Icons.notifications_outlined,
      requirement: 'ID tidak terbaca pada ekstrak BRD',
      details: ['Melihat log notifikasi otomatis'],
    ),
    _AdminSection(
      title: 'Pengaduan',
      icon: Icons.report_problem_outlined,
      requirement: 'ID tidak terbaca pada ekstrak BRD',
      details: ['Peninjauan dan pengelolaan pengaduan'],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final section = _sections[_selected];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RanahBackground(
        child: SafeArea(
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 780;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!compact) _sidebar(),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(
                              compact ? RanahSpacing.lg : RanahSpacing.xl,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (compact) ...[
                                  _mobileSectionPicker(),
                                  const SizedBox(height: RanahSpacing.lg),
                                ],
                                Text(
                                  section.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: context.ranah.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: RanahSpacing.sm),
                                Text(
                                  'Acuan kebutuhan ${section.requirement}',
                                  style: TextStyle(
                                    color: context.ranah.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: RanahSpacing.xl),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: context.ranah.warningBg,
                                    borderRadius: BorderRadius.circular(
                                      RanahRadii.md,
                                    ),
                                    border: Border.all(
                                      color: context.ranah.warningBorder,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        color: context.ranah.warning,
                                      ),
                                      const SizedBox(width: RanahSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          'Mode pratinjau — belum terhubung ke server. Tidak ada data yang dapat diubah atau disimpan.',
                                          style: TextStyle(
                                            color: context.ranah.warningText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: RanahSpacing.xl),
                                Card(
                                  elevation: 0,
                                  color: context.ranah.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      RanahRadii.md,
                                    ),
                                    side: BorderSide(
                                      color: context.ranah.line,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(
                                      RanahSpacing.xl,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Cakupan fitur',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                color:
                                                    context.ranah.textPrimary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: RanahSpacing.lg),
                                        for (final detail in section.details)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: RanahSpacing.md,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.circle,
                                                  size: 8,
                                                  color: context.ranah.accent,
                                                ),
                                                const SizedBox(
                                                  width: RanahSpacing.md,
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    detail,
                                                    style: TextStyle(
                                                      color: context
                                                          .ranah
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        const Divider(height: 24),
                                        Text(
                                          'Aksi pengelolaan akan tersedia setelah autentikasi dan penyimpanan server diimplementasikan.',
                                          style: TextStyle(
                                            color: context.ranah.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 520;
      final tokens = context.ranah;
      return Container(
        height: 66,
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
        decoration: BoxDecoration(
          color: tokens.headerBg,
          border: Border(bottom: BorderSide(color: tokens.line)),
        ),
        child: Row(
          children: [
            const RanahBrandMark(size: 42),
            const SizedBox(width: RanahSpacing.md),
            Expanded(
              child: Text(
                'RANAH  /  Panel Admin',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: compact ? 16 : 17,
                ),
              ),
            ),
            const RanahThemeToggle(compact: true),
            const SizedBox(width: 6),
            if (compact)
              IconButton(
                tooltip: 'Keluar pratinjau',
                onPressed: widget.onExit,
                icon: Icon(Icons.logout, color: tokens.textPrimary),
              )
            else
              TextButton.icon(
                onPressed: widget.onExit,
                icon: Icon(Icons.logout, color: tokens.textPrimary),
                label: Text(
                  'Keluar pratinjau',
                  style: TextStyle(color: tokens.textPrimary),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _sidebar() {
    final tokens = context.ranah;
    return Container(
      width: 270,
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(right: BorderSide(color: tokens.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Row(
              children: [
                const RanahBrandMark(size: 42),
                const SizedBox(width: RanahSpacing.md),
                Expanded(
                  child: Text(
                    'RANAH',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Menu pengelolaan',
              style: TextStyle(
                color: tokens.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
          for (var i = 0; i < _sections.length; i++) _navItem(i),
        ],
      ),
    );
  }

  Widget _mobileSectionPicker() {
    final tokens = context.ranah;
    return DropdownButtonFormField<int>(
      key: const ValueKey('admin-section-picker'),
      initialValue: _selected,
      isExpanded: true,
      style: TextStyle(color: tokens.textPrimary),
      dropdownColor: tokens.surface,
      iconEnabledColor: tokens.textPrimary,
      iconDisabledColor: tokens.textMuted,
      decoration: InputDecoration(
        labelText: 'Menu pengelolaan',
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: tokens.surfaceRaised,
      ),
      items: [
        for (var i = 0; i < _sections.length; i++)
          DropdownMenuItem(
            value: i,
            child: Text(
              _sections[i].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _selected = value);
      },
    );
  }

  Widget _navItem(int index) {
    final section = _sections[index];
    final selected = index == _selected;
    final tokens = context.ranah;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        selected: selected,
        selectedTileColor: tokens.surfaceRaised,
        leading: Icon(
          section.icon,
          color: selected ? tokens.accent : tokens.textMuted,
        ),
        title: Text(
          section.title,
          style: TextStyle(
            color: selected ? tokens.accent : tokens.textPrimary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        onTap: () => setState(() => _selected = index),
      ),
    );
  }
}

class _AdminSection {
  const _AdminSection({
    required this.title,
    required this.icon,
    required this.requirement,
    required this.details,
  });

  final String title;
  final IconData icon;
  final String requirement;
  final List<String> details;
}
