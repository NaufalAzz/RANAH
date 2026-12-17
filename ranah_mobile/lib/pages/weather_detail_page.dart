import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

class WeatherDetailPage extends StatefulWidget {
  const WeatherDetailPage({
    required this.forecast,
    required this.onRetry,
    this.onPickPlace,
    this.bmkgWarning,
    super.key,
  });

  final Future<HomeForecast> forecast;
  final Future<HomeForecast> Function() onRetry;
  final Future<bool> Function()? onPickPlace;
  final String? bmkgWarning;

  @override
  State<WeatherDetailPage> createState() => _WeatherDetailPageState();
}

class _WeatherDetailPageState extends State<WeatherDetailPage> {
  late Future<HomeForecast> _forecast = widget.forecast;
  int _dayIndex = 0;

  void _retry({bool changedPlace = false}) {
    final next = widget.onRetry();
    setState(() {
      _forecast = next;
      if (changedPlace) _dayIndex = 0;
    });
  }

  Future<void> _pick() async {
    final pick = widget.onPickPlace;
    if (pick == null || !await pick() || !mounted) return;
    _retry(changedPlace: true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Scaffold(
      backgroundColor: tokens.pageBg,
      body: FutureBuilder<HomeForecast>(
        future: _forecast,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final forecast = snapshot.data;
          final hasData = forecast != null && forecast.hasData;
          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: tokens.pageBg),
              if (hasData)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RanahLivingWeatherSky(
                      condition: forecast.condition,
                      isDay: forecast.isDay,
                      intensity: RanahSkyIntensity.fullScreen,
                    ),
                  ),
                ),
              if (hasData)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            tokens.pageBg.withValues(alpha: .1),
                            tokens.pageBg.withValues(alpha: .72),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Column(
                  children: [
                    _TopBar(
                      forecast: forecast,
                      loading: loading,
                      onBack: () => Navigator.of(context).maybePop(),
                      onRefresh: _retry,
                      onPick: widget.onPickPlace == null ? null : _pick,
                    ),
                    Expanded(
                      child: loading && !hasData
                          ? const Center(child: CircularProgressIndicator())
                          : hasData
                          ? _content(context, forecast)
                          : _missing(context, forecast?.notice),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, HomeForecast forecast) {
    final days = forecast.days;
    final index = _dayIndex.clamp(0, days.isEmpty ? 0 : days.length - 1);
    final today = days.isEmpty ? null : days[index];
    final condition = index == 0 ? forecast.condition : today?.condition ?? '';
    final hours = _hoursFor(forecast, index);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RanahWeatherIcon(
              condition: condition,
              isDay: index == 0 ? forecast.isDay : true,
              size: 72,
              semanticLabel: condition,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    index == 0
                        ? '${forecast.temperature?.round() ?? '-'}°'
                        : '${today?.high?.round() ?? '-'}°',
                    style: TextStyle(
                      color: context.ranah.textPrimary,
                      fontSize: 58,
                      height: .95,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2.4,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    condition,
                    style: TextStyle(
                      color: context.ranah.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (today != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Maks ${today.high?.round() ?? '-'}° · Min ${today.low?.round() ?? '-'}°'
                      ' · Peluang hujan ${today.probability ?? 0}%',
                      style: TextStyle(
                        color: context.ranah.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _telemetry(context, forecast),
        if (widget.bmkgWarning != null) ...[
          const SizedBox(height: 14),
          _warning(context, widget.bmkgWarning!),
        ],
        const SizedBox(height: 20),
        _sectionTitle(context, 'Prakiraan 7 hari'),
        const SizedBox(height: 10),
        SizedBox(
          height: 138,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, itemIndex) => _DayChip(
              day: days[itemIndex],
              index: itemIndex,
              selected: itemIndex == index,
              onTap: () => setState(() => _dayIndex = itemIndex),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: _sectionTitle(context, 'Per jam')),
            Text(
              index == 0
                  ? 'Mulai sekarang'
                  : '${days[index].date.day}/${days[index].date.month}',
              style: TextStyle(color: context.ranah.textMuted, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: context.ranah.surface.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.ranah.line),
          ),
          child: Column(
            children: [
              for (var i = 0; i < hours.length; i++)
                _HourRow(hour: hours[i], showLabel: i == 0),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          forecast.simulated
              ? 'SIMULASI · Prakiraan: Open-Meteo · Peringatan Dini: BMKG'
              : forecast.sourceLabel == 'Open-Meteo'
              ? 'Prakiraan: Open-Meteo · Peringatan Dini: BMKG'
              : 'Sumber: BMKG',
          style: TextStyle(color: context.ranah.textMuted, fontSize: 10.5),
        ),
        if (forecast.isStale) ...[
          const SizedBox(height: 4),
          Text(
            'Data tersimpan · sambungkan internet untuk memperbarui',
            style: TextStyle(color: context.ranah.textMuted, fontSize: 10.5),
          ),
        ],
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      color: context.ranah.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _telemetry(BuildContext context, HomeForecast forecast) {
    final tokens = context.ranah;
    final values = [
      (
        'Terasa seperti',
        forecast.feelsLike == null ? '-' : '${forecast.feelsLike!.round()}°',
      ),
      ('Kelembapan', forecast.humidity == null ? '-' : '${forecast.humidity}%'),
      (
        'Angin',
        forecast.windSpeed == null
            ? '-'
            : '${forecast.windSpeed!.toStringAsFixed(1)} km/j',
      ),
      (
        'Curah hujan',
        forecast.precipitation == null
            ? '-'
            : '${forecast.precipitation!.toStringAsFixed(1)} mm',
      ),
      (
        'Tutupan awan',
        forecast.cloudCover == null ? '-' : '${forecast.cloudCover}%',
      ),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, value) in values)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.surface.withValues(alpha: .62),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(color: tokens.textMuted, fontSize: 10),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _warning(BuildContext context, String text) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.eruptionBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.eruptionBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: tokens.eruptionText,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Peringatan Dini BMKG · $text',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tokens.eruptionText, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _missing(BuildContext context, String? notice) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          notice ?? 'Prakiraan belum bisa dimuat.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.ranah.textSecondary),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );

  static List<RanahWeatherHour> _hoursFor(HomeForecast forecast, int index) {
    final hours = forecast.hours;
    if (hours.isEmpty) return const [];
    if (index == 0) {
      final start = hours.indexWhere((hour) => hour.isNow);
      return hours.sublist(start < 0 ? 0 : start).take(24).toList();
    }
    final day = forecast.days[index];
    return hours
        .where(
          (hour) =>
              hour.time.year == day.date.year &&
              hour.time.month == day.date.month &&
              hour.time.day == day.date.day,
        )
        .take(24)
        .toList();
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.forecast,
    required this.loading,
    required this.onBack,
    required this.onRefresh,
    this.onPick,
  });

  final HomeForecast? forecast;
  final bool loading;
  final VoidCallback onBack, onRefresh;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  forecast?.hasData == true
                      ? forecast!.areaLabel ?? forecast!.location
                      : 'Lokasi cuaca',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  loading
                      ? 'Memperbarui prakiraan…'
                      : forecast?.simulated == true
                      ? 'SIMULASI · titik KRB Gunung Marapi'
                      : forecast?.updatedAt == null
                      ? 'Waktu pembaruan belum tersedia'
                      : 'Diperbarui ${_timeLabel(forecast?.updatedAt)} WIB',
                  style: TextStyle(color: tokens.textMuted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          if (onPick != null)
            IconButton(
              onPressed: onPick,
              tooltip: 'Pilih lokasi cuaca',
              icon: const Icon(Icons.location_searching_rounded, size: 20),
            ),
          IconButton(
            onPressed: loading ? null : onRefresh,
            tooltip: 'Perbarui cuaca',
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

String _timeLabel(DateTime? time) {
  if (time == null) return '-';
  final local = time.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final HomeForecastDay day;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Semantics(
      selected: selected,
      button: true,
      label: '${index == 0 ? 'Hari Ini' : day.label}, ${day.condition}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          width: 102,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: selected
                ? tokens.surfaceRaised
                : tokens.surface.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? tokens.accent : tokens.line,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                index == 0 ? 'Hari Ini' : day.label,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${day.date.day}/${day.date.month}',
                style: TextStyle(color: tokens.textMuted, fontSize: 10),
              ),
              const SizedBox(height: 6),
              RanahWeatherIcon(condition: day.condition, size: 26),
              const SizedBox(height: 6),
              Text(
                '${day.probability ?? 0}%',
                style: TextStyle(
                  color: (day.probability ?? 0) >= 10
                      ? tokens.info
                      : tokens.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    '${day.low?.round() ?? '-'}°',
                    style: TextStyle(color: tokens.textMuted, fontSize: 11),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(
                          colors: [tokens.info, tokens.accentWarm],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${day.high?.round() ?? '-'}°',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.hour, required this.showLabel});

  final RanahWeatherHour hour;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final time =
        '${hour.time.hour.toString().padLeft(2, '0')}:'
        '${hour.time.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        border: Border(
          top: showLabel ? BorderSide.none : BorderSide(color: tokens.line),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: Text(
              hour.isNow ? 'Sekarang' : time,
              style: TextStyle(
                color: hour.isNow ? tokens.accent : tokens.textSecondary,
                fontSize: 11,
                fontWeight: hour.isNow ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          RanahWeatherIcon(
            condition: hour.condition,
            isDay: hour.isDay,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hour.condition,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tokens.textSecondary, fontSize: 11.5),
            ),
          ),
          Text(
            '${hour.precipitationProbability}%',
            style: TextStyle(
              color: hour.precipitationProbability >= 15
                  ? tokens.info
                  : tokens.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 42,
            child: Text(
              '${hour.temperature.round()}°',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
