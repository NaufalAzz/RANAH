part of 'evacuation_advisor.dart';

class EvacuationPanel extends StatelessWidget {
  const EvacuationPanel({
    required this.advisor,
    required this.onAnalyze,
    this.desktop = false,
    this.resultsOnly = false,
    super.key,
  });
  final RanahEvacuationAdvisorService advisor;
  final VoidCallback onAnalyze;
  final bool desktop;
  final bool resultsOnly;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: advisor,
    builder: (context, _) {
      final t = context.ranah;
      if (resultsOnly && !advisor._shown) return const SizedBox.shrink();
      final a = advisor._assessment, road = advisor._selected;
      final guidance = advisor._ai ?? _Guidance.local(a);
      final ai = advisor._ai, failure = advisor._failure;
      final text = TextStyle(color: t.textPrimary, fontSize: 14, height: 1.5);
      final detail = text.copyWith(color: t.textSecondary, fontSize: 13);
      final heading = text.copyWith(
        fontSize: desktop ? 19 : 17,
        fontWeight: FontWeight.w700,
        height: 1.35,
      );
      final stack =
          !desktop || MediaQuery.textScalerOf(context).scale(1) >= 1.30;
      Widget badge(String label, Color foreground, Color background) =>
          DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                label,
                style: text.copyWith(
                  color: foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
      String km(double value) =>
          '${value.toStringAsFixed(1).replaceFirst('.', ',')} km';
      Widget pill(String label, {Color? foreground, Color? background}) =>
          DecoratedBox(
            decoration: BoxDecoration(
              color: background ?? t.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.line),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Text(
                label,
                style: detail.copyWith(
                  color: foreground ?? t.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
      final action = FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: t.surface,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        onPressed: advisor._busy ? null : onAnalyze,
        icon: advisor._busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                advisor._shown ? Icons.refresh_rounded : Icons.route_outlined,
              ),
        label: Text(
          advisor._busy
              ? 'Menganalisis zona KRB & rute jalan…'
              : advisor._shown
              ? 'Perbarui Analisis'
              : 'Tampilkan Jalur Evakuasi',
        ),
      );
      final explanation = switch (failure) {
        'missing_config' ||
        'disabled' ||
        'invalid_model' => 'Panduan standar PVMBG ditampilkan.',
        'invalid_base' ||
        'invalid_endpoint' ||
        'server_http_404' ||
        'upstream_http_404' => 'Alamat layanan AI tidak tersedia.',
        'timeout' || 'upstream_timeout' =>
          'Panduan standar PVMBG ditampilkan (respons AI melambat).',
        'upstream_http_401' ||
        'upstream_http_403' => 'Akses ke layanan AI ditolak.',
        'token_limit' => 'Jawaban AI terpotong, panduan standar dipakai.',
        'invalid_schema' ||
        'invalid_json' ||
        'invalid_response' ||
        'empty_content' => 'Jawaban AI tidak dapat diverifikasi.',
        'missing_hazard_data' =>
          'Data KRB atau tingkat aktivitas belum lengkap.',
        'server_http_429' ||
        'upstream_http_429' ||
        'busy' => 'Layanan AI sedang sibuk, panduan standar dipakai.',
        _ => 'Layanan AI belum dapat dijangkau.',
      };
      Widget routeChip(_Road option, _Road selected) => _RouteChip(
        label:
            '${option.target.name.replaceFirst(' (Luar KRB)', '')} · ${km(option.km)}',
        selected: option == selected,
        onTap: () => advisor._select(option, byUser: true),
      );
      final route = road == null || a == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(road.target.name, style: heading),
                const SizedBox(height: 4),
                Text(
                  'Gunung ${a.volcano.name} · ${_levels[a.level ?? 0]} · ${km(a.km)} dari puncak',
                  style: detail,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    pill(km(road.km)),
                    pill('±${road.minutes} mnt'),
                    if (road.accessKm > 0)
                      pill(
                        'Termasuk ${km(road.accessKm)} ke jalan',
                        foreground: t.warningText,
                      ),
                    if (road.estimated)
                      pill(
                        'Estimasi arah keluar KRB (jalan OSM tidak tersedia)',
                        foreground: t.warningText,
                      ),
                  ],
                ),
                if (advisor._roads.length > 1) ...[
                  const SizedBox(height: 12),
                  if (desktop)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in advisor._roads)
                          routeChip(option, road),
                      ],
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (i, option) in advisor._roads.indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            routeChip(option, road),
                          ],
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: t.accent,
                        foregroundColor: t.surface,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => RanahGoogleMapsLauncher.open(
                        context,
                        a.origin,
                        road.points,
                        advisor._source,
                      ),
                      icon: const Icon(Icons.navigation_outlined, size: 20),
                      label: const Text(
                        'Mulai Navigasi (Google Maps) ↗',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: t.textPrimary,
                      ),
                      onPressed: () =>
                          advisor._select(road, reveal: true, byUser: true),
                      icon: const Icon(Icons.center_focus_strong_rounded),
                      label: const Text('Fokus Rute'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  advisor._source == RanahMapLocationSource.gps
                      ? 'Buka navigasi belokan langsung di Google Maps.'
                      : 'Membuka pratinjau rute aman dari titik terpilih ke Google Maps.',
                  style: detail,
                ),
                if (guidance.id == road.target.id && guidance.reason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(guidance.reason!, style: detail),
                  ),
              ],
            );
      final idle = a == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (a.simulated)
                      badge('SIMULASI', t.eruptionText, t.eruptionBg),
                    if (a.fallbackKm != null)
                      badge(
                        'RADIUS PVMBG ±${a.fallbackKm!.toStringAsFixed(1).replaceFirst('.', ',')} KM',
                        t.warningText,
                        t.surfaceSubtle,
                      )
                    else if (a.zone != null)
                      badge(
                        'DI DALAM ZONA KRB · ${_zones[a.zone!]}',
                        a.urgent ? t.eruptionText : t.warningText,
                        a.urgent ? t.eruptionBg : t.surfaceSubtle,
                      )
                    else if (a.covered)
                      badge('DI LUAR ZONA KRB', t.accent, t.accentSoft)
                    else
                      badge(
                        'KRB BELUM TERKONFIRMASI',
                        t.warningText,
                        t.surfaceSubtle,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Gunung ${a.volcano.name} · ${_levels[a.level ?? 0]}',
                  style: heading,
                ),
                const SizedBox(height: 4),
                Text('${km(a.km)} dari puncak', style: detail),
                if (a.needsRoad && !advisor._busy) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada jalur jalan yang lolos pemeriksaan dari titik ini. Minta petunjuk petugas setempat.',
                    style: text,
                  ),
                ] else if (!a.needsRoad) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Tidak ada jalur evakuasi darurat di luar KRB atau pada Level I. Panduan kesiapsiagaan tetap ditampilkan.',
                    style: text,
                  ),
                ],
              ],
            );
      final instructions = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(guidance.summary, style: heading),
          ),
          for (final (i, step) in guidance.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: text.copyWith(
                        color: t.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(step, style: text)),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Text(guidance.note, style: detail),
          if (ai == null && !advisor._busy)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(explanation, style: detail),
            ),
        ],
      );
      final header = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              resultsOnly ? 'Rute Evakuasi & Panduan AI' : 'Panduan AI',
              style: heading,
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: ai != null
                ? ai.model ?? 'Panduan AI'
                : advisor._busy
                ? 'Analisis berlangsung'
                : '$explanation (${failure ?? 'local'})',
            child: badge(
              ai != null
                  ? '✦ Panduan AI'
                  : advisor._busy
                  ? 'Panduan lokal'
                  : 'Mode Cadangan',
              ai != null ? t.accent : t.warningText,
              ai != null ? t.accentSoft : t.surfaceSubtle,
            ),
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: t.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            onPressed: advisor.clear,
            icon: const Icon(Icons.close, size: 16),
            label: const Text('Sembunyikan'),
          ),
        ],
      );
      return RanahGlassBentoCard(
        padding: EdgeInsets.all(desktop ? 24 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!advisor._shown) ...[
              if (desktop)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: action,
                )
              else
                action,
              const SizedBox(height: 8),
              Text(
                'Cek KRB dan panduan siaga AI. Di dalam KRB, koordinat dikirim ke OSRM untuk mencari jalan keluar. RANAH menerima lokasi perkiraan.',
                style: detail,
              ),
            ] else ...[
              header,
              const SizedBox(height: 16),
              if (stack) ...[
                ?route,
                if (route != null && a?.needsRoad == true) ...[
                  Divider(height: 32, color: t.line),
                  instructions,
                ] else if (route == null) ...[
                  idle,
                  if (a != null) Divider(height: 32, color: t.line),
                  instructions,
                ],
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 48, child: route ?? idle),
                    const SizedBox(width: 24),
                    Expanded(flex: 52, child: instructions),
                  ],
                ),
              Divider(height: 32, color: t.line),
              Text(
                'Rujukan: PVMBG / MAGMA Indonesia · BNPB · Jalur referensi OSM, ikuti arahan resmi petugas setempat.',
                style: detail,
              ),
              if (!resultsOnly) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: action,
                ),
              ],
            ],
          ],
        ),
      );
    },
  );
}

class _RouteChip extends StatelessWidget {
  const _RouteChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ranah;
    return Material(
      color: selected ? t.accentSoft : t.surfaceSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: selected ? t.accent : t.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            selected ? '✓ $label' : label,
            style: TextStyle(
              color: selected ? t.accent : t.textSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
