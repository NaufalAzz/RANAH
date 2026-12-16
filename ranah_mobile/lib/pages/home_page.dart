import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../services/notifications_repository.dart';
import '../services/api_service.dart';

import '../data/sample_emergency_contacts.dart';
import '../models/emergency_contact.dart';
import '../models/news_item.dart';
import '../models/weather_forecast.dart';

/// Verified, cache-first ADM4 forecast shared by the Home bar and the app-bar
/// area selector so Home never fetches the same payload twice.
Future<HomeForecast> loadHomeForecast(
  NotificationsRepository repository,
) async {
  final areas = await repository.loadWeatherAreas();
  if (areas.isEmpty) {
    return const HomeForecast.notice('Belum ada wilayah prakiraan BMKG.');
  }
  final savedArea = await readSelectedWeatherArea();
  final area = areas.firstWhere(
    (value) => value.adm4 == savedArea,
    orElse: () => areas.first,
  );
  final forecast = await repository.loadWeatherForecast(area.adm4);
  final location = '${area.village}, ${area.city}';
  final areaLabel = _areaLabel(area);
  if (forecast.intervals.isEmpty) {
    return HomeForecast.notice(
      '$location \u00b7 ${forecast.status == 'prakiraan_kedaluwarsa' ? 'Prakiraan kedaluwarsa' : 'Prakiraan belum tersedia'}',
    );
  }
  final now = DateTime.now();
  final intervals =
      forecast.intervals.where((value) => value.utcTime.isAfter(now)).toList()
        ..sort((a, b) => a.utcTime.compareTo(b.utcTime));
  if (intervals.isEmpty) {
    return HomeForecast.notice('$location \u00b7 Prakiraan kedaluwarsa');
  }
  final interval = intervals.first;
  final next = intervals.skip(1).firstOrNull;
  final periods = <HomeForecastPeriod>[
    for (final value in intervals)
      (
        time: value.localTime,
        condition: value.condition,
        temperature: value.temperature,
      ),
  ];
  return HomeForecast(
    location: location,
    condition: interval.condition,
    temperature: interval.temperature,
    humidity: interval.humidity,
    windSpeed: interval.windSpeed,
    nextTime: next?.localTime,
    nextCondition: next?.condition,
    nextTemperature: next?.temperature,
    updatedAt: forecast.analysisAt,
    isStale: forecast.isStale,
    areaLabel: areaLabel,
    days: homeForecastDays(periods),
    periods: periods,
  );
}

String _areaLabel(WeatherArea area) {
  final city = area.city.replaceFirst(
    RegExp(r'^(Kota|Kabupaten|Kab\.)\s+', caseSensitive: false),
    '',
  );
  final province = area.province.toLowerCase() == 'sumatera barat'
      ? 'Sumbar'
      : area.province;
  return '$city, $province';
}

class HomePage extends StatefulWidget {
  const HomePage({
    required this.forecast,
    required this.onOpenNews,
    this.onOpenContacts,
    this.onAllNews,
    this.onMap,
    this.onActivity,
    this.onWeather,
    this.onReloadForecast,
    this.onPickLocation,
    this.volcanoes,
    this.items = const [],
    this.isUsingFallback = false,
    this.isFromCache = false,
    this.loadError,
    this.isLoading = false,
    this.onRetry,
    super.key,
  });

  final Future<HomeForecast> forecast;
  final VoidCallback? onMap, onActivity, onWeather, onReloadForecast;
  final VoidCallback? onPickLocation;
  final Future<List<dynamic>>? volcanoes;
  final VoidCallback? onAllNews;
  final VoidCallback? onOpenContacts;

  final ValueChanged<NewsItem> onOpenNews;
  final List<NewsItem> items;
  final bool isUsingFallback;
  final bool isFromCache;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<List<dynamic>>? _volcanoes =
      widget.volcanoes ??
      (widget.onActivity == null ? null : ApiService().getGunung());

  @override
  Widget build(BuildContext context) => Material(
    color: context.ranah.pageBg,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        _WeatherBar(
          forecast: widget.forecast,
          onTap: widget.onWeather,
          onReload: widget.onReloadForecast,
          onPickLocation: widget.onPickLocation,
        ),
        const SizedBox(height: 14),
        _MapTile(onTap: widget.onMap),
        const SizedBox(height: 14),
        _BentoTiles(
          volcanoes: _volcanoes,
          onActivity: widget.onActivity,
          onOpenContacts: widget.onOpenContacts,
        ),
        const SizedBox(height: 22),
        _NewsHeader(
          onAllNews: widget.onAllNews,
          showAll: widget.items.isNotEmpty,
        ),
        const SizedBox(height: 10),
        if (widget.isFromCache)
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('Berita tersimpan'),
          ),
        if (widget.items.every((item) => item.edition != NewsEdition.latest))
          _NoPublishedNews(
            hasOtherEditions: widget.items.isNotEmpty,
            loadError: widget.loadError,
            isLoading: widget.isLoading,
            onRetry: widget.onRetry,
          )
        else
          for (final (index, item)
              in widget.items
                  .where((item) => item.edition == NewsEdition.latest)
                  .take(3)
                  .indexed) ...[
            if (index > 0) const SizedBox(height: 10),
            _NewsCard(item: item, onTap: widget.onOpenNews),
          ],
        const SizedBox(height: 14),
        const _SafetyNote(),
        const SizedBox(height: 8),
        Text(
          'Garis pantai: Natural Earth · Data: BMKG, PVMBG, MAGMA Indonesia.',
          style: TextStyle(
            color: context.ranah.textMuted,
            fontSize: 10.5,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

/// Living BMKG weather card. Unavailable data stays one honest line.
class _WeatherBar extends StatelessWidget {
  const _WeatherBar({
    required this.forecast,
    this.onTap,
    this.onReload,
    this.onPickLocation,
  });

  final Future<HomeForecast> forecast;
  final VoidCallback? onTap;
  final VoidCallback? onReload;
  final VoidCallback? onPickLocation;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return FutureBuilder<HomeForecast>(
      future: forecast,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        if (loading || data == null || !data.hasData) {
          final message = loading
              ? 'Memuat prakiraan BMKG…'
              : data?.notice ?? 'Prakiraan belum dapat dimuat.';
          return Material(
            animationDuration: Duration.zero,
            color: tokens.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap ?? (loading ? null : onReload),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.only(
                  left: 14,
                  right: 6,
                  top: 6,
                  bottom: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.line),
                ),
                child: Row(
                  children: [
                    Icon(
                      loading
                          ? Icons.cloud_queue_rounded
                          : Icons.cloud_off_rounded,
                      size: 18,
                      color: tokens.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!loading)
                      TextButton(
                        onPressed: onReload ?? onTap,
                        style: TextButton.styleFrom(
                          foregroundColor: tokens.accent,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Muat ulang'),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        final humidity = data.humidity;
        final wind = data.windSpeed;
        final telemetry = [
          if (humidity != null) 'Kelembapan $humidity%',
          if (wind != null && wind.isFinite)
            'Angin ${wind.toStringAsFixed(1)} km/j',
          'Hujan ${data.precipitationProbability}%',
        ].join(' \u00b7 ');
        final days = data.days;
        final today = days.isEmpty ? null : days.first;
        final temperature = data.temperature;
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
        final stripHeight = 96 + 26 * (scale - 1);

        return RanahGlassBentoCard(
          onTap: onTap,
          translucent: true,
          radius: 22,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: RanahLivingWeatherSky(
                    condition: data.condition,
                    isDay: data.isDay,
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RanahWeatherIcon(
                          condition: data.condition,
                          isDay: data.isDay,
                          size: 46,
                          semanticLabel: data.condition,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data.areaLabel ?? data.location,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                data.condition.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.warningText,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .8,
                                ),
                              ),
                              if (telemetry.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  telemetry,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              temperature != null && temperature.isFinite
                                  ? '${temperature.round()}°'
                                  : '–',
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 38,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.6,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (today?.high case final high?)
                                  '${high.round()}° ↑',
                                if (today?.low case final low?)
                                  '${low.round()}° ↓',
                              ].join('  '),
                              style: TextStyle(
                                color: tokens.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (onPickLocation != null)
                          IconButton(
                            onPressed: onPickLocation,
                            tooltip: 'Pilih lokasi cuaca',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.location_searching_rounded,
                              size: 18,
                              color: tokens.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            tokens.line.withValues(alpha: 0),
                            tokens.line.withValues(alpha: .8),
                            tokens.line.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (days.isEmpty)
                      Text(
                        'Prakiraan harian belum tersedia',
                        style: TextStyle(color: tokens.textMuted, fontSize: 11),
                      )
                    else if (days.length <= 4)
                      SizedBox(
                        height: stripHeight,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < days.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: _ForecastCapsule(day: days[i])),
                            ],
                          ],
                        ),
                      )
                    else
                      SizedBox(
                        height: stripHeight,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: days.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) => SizedBox(
                            width: 74 + 18 * (scale - 1),
                            child: _ForecastCapsule(day: days[index]),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 5,
                      children: [
                        Text(
                          data.sourceLabel == 'Open-Meteo'
                              ? 'Open-Meteo · Peringatan: BMKG'
                              : 'Sumber: BMKG',
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 9.5,
                          ),
                        ),
                        if (data.simulated)
                          Text(
                            'SIMULASI',
                            style: TextStyle(
                              color: tokens.eruptionText,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (data.updatedAt case final updated?)
                          Text(
                            '· ${homeForecastTime(updated)}',
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 9.5,
                            ),
                          ),
                        if (data.isStale)
                          Text(
                            '· data tersimpan',
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 9.5,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One real forecast day. Rain slots get a subtle half-height tinted fill.
class _ForecastCapsule extends StatelessWidget {
  const _ForecastCapsule({required this.day});

  final HomeForecastDay day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final high = day.high;
    final low = day.low;
    final range = high != null && low != null
        ? '${low.round()} sampai ${high.round()} derajat'
        : 'suhu tidak tersedia';
    final probability = day.probability;
    final rainChance = probability ?? (day.isRainy ? 50 : 0);
    return Semantics(
      label:
          '${day.label}, ${day.condition}, $range'
          '${probability != null ? ', peluang hujan $probability persen' : ''}',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tokens.surface.withValues(alpha: tokens.blend(.74, .5)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: tokens.line.withValues(alpha: .9)),
        ),
        child: Stack(
          children: [
            if (rainChance > 0)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    widthFactor: 1,
                    heightFactor: (.2 + rainChance / 100 * .55).clamp(.2, .75),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            tokens.info.withValues(alpha: .02),
                            tokens.info.withValues(alpha: .26),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    day.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  RanahWeatherIcon(condition: day.condition, size: 28),
                  Text(
                    high != null && high.isFinite ? '${high.round()}°' : '',
                    maxLines: 1,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SizedBox(
      height: 228,
      child: RanahGlassBentoCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peta Risiko & Simulasi Rute',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Zona bahaya, titik kumpul, dan simulasi rute.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const EvacuationMapPreview(),
                  Positioned(
                    right: 14,
                    bottom: 14,
                    child: _Pill(label: 'Buka peta', onTap: onTap),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: tokens.accent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: tokens.onAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_outward_rounded,
                size: 12,
                color: tokens.onAccent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 50/50 feature row that stacks from 120% text scaling or when space is tight.
class _BentoTiles extends StatelessWidget {
  const _BentoTiles({
    required this.volcanoes,
    this.onActivity,
    this.onOpenContacts,
  });

  final Future<List<dynamic>>? volcanoes;
  final VoidCallback? onActivity;
  final VoidCallback? onOpenContacts;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.20;
    final volcano = _VolcanoTile(volcanoes: volcanoes, onTap: onActivity);
    final contacts = ValueListenableBuilder<bool>(
      valueListenable: padangContactRegion,
      builder: (context, _, _) => _ContactsTile(onOpenAll: onOpenContacts),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (stacked || constraints.maxWidth < 350) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [volcano, const SizedBox(height: 14), contacts],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: volcano),
              const SizedBox(width: 14),
              Expanded(child: contacts),
            ],
          ),
        );
      },
    );
  }
}

class _VolcanoTile extends StatelessWidget {
  const _VolcanoTile({required this.volcanoes, this.onTap});

  final Future<List<dynamic>>? volcanoes;
  final VoidCallback? onTap;

  static const _levelValues = {'I': 1, 'II': 2, 'III': 3, 'IV': 4};
  static const _levelNames = {1: 'Normal', 2: 'Waspada', 3: 'Siaga', 4: 'Awas'};
  static const _levelLabels = ['I', 'II', 'III', 'IV'];

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      radius: 18,
      child: FutureBuilder<List<dynamic>>(
        future: volcanoes,
        builder: (context, snapshot) {
          final session = RanahSimulationScope.maybeOf(context);
          final items = [
            for (final raw in snapshot.data?.whereType<Map>() ?? const <Map>[])
              session?.project(Map<String, dynamic>.from(raw)) ?? raw,
          ];
          final levelPattern = RegExp(
            r'\b(?:level\s*)?(IV|III|II|I)\b',
            caseSensitive: false,
          );
          final levels = items
              .map(
                (item) =>
                    _levelValues[levelPattern
                        .firstMatch(item['status_aktivitas']?.toString() ?? '')
                        ?.group(1)
                        ?.toUpperCase()],
              )
              .whereType<int>()
              .toList();
          final counts = {
            for (final level in [1, 2, 3, 4]) level: 0,
          };
          for (final level in levels) {
            counts[level] = counts[level]! + 1;
          }
          final highest = const [
            4,
            3,
            2,
            1,
          ].where((level) => counts[level]! > 0).firstOrNull;
          final (severityColor, severityText) = switch (highest) {
            4 => (tokens.eruption, tokens.eruptionText),
            3 => (tokens.watch, tokens.watchText),
            2 => (tokens.warning, tokens.warningText),
            1 => (tokens.safe, tokens.safeText),
            _ => (tokens.lineStrong, tokens.textMuted),
          };
          final message = snapshot.connectionState == ConnectionState.waiting
              ? 'Memuat status gunung…'
              : snapshot.hasError
              ? 'Status gunung belum dapat dimuat.'
              : items.isEmpty
              ? 'Belum ada status gunung.'
              : null;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Aktivitas Gunung Api',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (message != null)
                      Icon(
                        Icons.refresh_rounded,
                        size: 14,
                        color: tokens.textMuted,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (message != null)
                  Text(
                    message,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  )
                else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${items.length}',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 42,
                          height: 1,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Gunung dipantau',
                          maxLines: 2,
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 10.5,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: severityColor.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      highest == null
                          ? 'Level belum tersedia'
                          : 'Level ${_levelLabels[highest - 1]} \u00b7 '
                                '${counts[highest]} ${_levelNames[highest]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: severityText,
                        fontSize: 10,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _LevelBar(counts: counts, total: items.length),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'PVMBG',
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 11,
                      color: tokens.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Proportional Normal/Waspada/Siaga/Awas track from the real counts.
/// Zero-count levels collapse to nothing; nothing is invented to fill space.
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.counts, required this.total});

  final Map<int, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final unknown =
        total - counts.values.fold<int>(0, (sum, value) => sum + value);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (level, color) in [
              (1, tokens.safe),
              (2, tokens.warning),
              (3, tokens.watch),
              (4, tokens.eruption),
            ])
              if (counts[level]! > 0)
                Expanded(
                  flex: counts[level]!,
                  child: ColoredBox(color: color),
                ),
            if (unknown > 0)
              Expanded(
                flex: unknown,
                child: ColoredBox(color: tokens.lineStrong),
              ),
          ],
        ),
      ),
    );
  }
}

class _ContactsTile extends StatelessWidget {
  const _ContactsTile({this.onOpenAll});

  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final contacts = sampleEmergencyContacts
        .where(
          (contact) => contact.numberVerified && contact.dialNumbers.isNotEmpty,
        )
        .toList();
    final primary = contacts.firstOrNull;
    final secondary = contacts.skip(1).take(3).toList();
    return RanahGlassBentoCard(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.circle, size: 7, color: tokens.eruption),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Kontak Darurat',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (primary != null)
              Material(
                color: tokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('home-emergency-${primary.organization}'),
                  onTap: () => _dial(context, primary),
                  splashColor: tokens.eruptionBorder,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.phone_rounded,
                          size: 14,
                          color: tokens.eruptionText,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  primary.dialNumbers.join(' / '),
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 20,
                                    height: 1.05,
                                    letterSpacing: -.6,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                primary.organization,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.textMuted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        HomeContactActions(
                          repository: contactRepository,
                          primaryNumber: primary.dialNumbers.first,
                          dense: true,
                          iconSize: 15,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (secondary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 34),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tokens.line),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < secondary.length; i++) ...[
                        if (i > 0)
                          Text(
                            '\u00b7',
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        InkWell(
                          onTap: () => _dial(context, secondary[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 6,
                            ),
                            child: Text(
                              secondary[i].displayNumber,
                              maxLines: 1,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            InkWell(
              onTap: onOpenAll,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Semua',
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 11,
                      color: tokens.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _dial(BuildContext context, EmergencyContact contact) =>
      confirmContactDial(
        context,
        name: contact.organization,
        numbers: contact.dialNumbers,
        source:
            '${contact.sourceTitle} (${contact.sourceOrganization}), '
            'diakses ${contact.sourceAccessedAt}.\n'
            '${contact.sourceUrl}',
      );
}

class _NewsHeader extends StatelessWidget {
  const _NewsHeader({this.onAllNews, this.showAll = false});

  final VoidCallback? onAllNews;
  final bool showAll;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Berita terbaru',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
        ),
        if (showAll)
          InkWell(
            onTap: onAllNews,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lihat semua',
                    style: TextStyle(
                      color: tokens.accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 12,
                    color: tokens.accent,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _NoPublishedNews extends StatelessWidget {
  const _NoPublishedNews({
    required this.hasOtherEditions,
    this.loadError,
    this.isLoading = false,
    this.onRetry,
  });

  final bool hasOtherEditions;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(10),
        color: tokens.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isLoading
                ? 'Memuat berita dari server...'
                : loadError == null
                ? (hasOtherEditions
                      ? NewsEdition.latest.emptyMessage
                      : 'Belum ada berita yang dipublikasikan.')
                : 'Berita belum dapat dimuat dari server. Periksa koneksi lalu coba lagi.',
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: LoadingSkeleton(),
            )
          else if (loadError != null && onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Coba lagi'),
                style: TextButton.styleFrom(foregroundColor: tokens.accent),
              ),
            ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.item, required this.onTap});

  final NewsItem item;
  final ValueChanged<NewsItem> onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final meta = [
      item.category.toUpperCase(),
      ?item.timeLabel,
    ].join(' \u00b7 ');
    final imageUrl = item.imageUrl?.trim();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    return RanahGlassBentoCard(
      onTap: () => onTap(item),
      radius: 16,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meta,
                  style: TextStyle(
                    color: tokens.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (hasImage) ...[
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageUrl,
                width: 84,
                height: 64,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Padding(
            padding: EdgeInsets.only(top: hasImage ? 24 : 2),
            child: Icon(
              Icons.arrow_outward_rounded,
              size: 13,
              color: tokens.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.line)),
      ),
      child: Text(
        'RANAH membantu menyajikan informasi. Ikuti arahan resmi petugas kebencanaan.',
        style: TextStyle(color: tokens.textMuted, fontSize: 11, height: 1.5),
      ),
    );
  }
}
