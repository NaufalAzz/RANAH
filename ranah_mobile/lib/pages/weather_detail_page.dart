import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

class WeatherDetailPage extends StatefulWidget {
  const WeatherDetailPage({
    required this.forecast,
    required this.onRetry,
    super.key,
  });

  final Future<HomeForecast> forecast;
  final Future<HomeForecast> Function() onRetry;

  @override
  State<WeatherDetailPage> createState() => _WeatherDetailPageState();
}

class _WeatherDetailPageState extends State<WeatherDetailPage> {
  late Future<HomeForecast> _forecast = widget.forecast;

  void _retry() => setState(() => _forecast = widget.onRetry());

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Scaffold(
      backgroundColor: tokens.pageBg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: tokens.textPrimary,
        title: const Text('Prakiraan Cuaca'),
      ),
      body: FutureBuilder<HomeForecast>(
        future: _forecast,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Memuat prakiraan cuaca',
              ),
            );
          }
          final forecast = snapshot.data;
          final hasData = forecast != null && forecast.hasData;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (hasData)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RanahLivingWeatherSky(
                      condition: forecast.condition,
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
                            tokens.pageBg.withValues(alpha: 0),
                            tokens.pageBg.withValues(alpha: .28),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      MediaQuery.paddingOf(context).top + kToolbarHeight + 8,
                      18,
                      28,
                    ),
                    children: [
                      if (hasData)
                        ..._details(context, forecast)
                      else ...[
                        const SizedBox(height: 96),
                        Text(
                          forecast?.notice ?? 'Prakiraan belum bisa dimuat.',
                          style: TextStyle(color: tokens.textSecondary),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _details(BuildContext context, HomeForecast forecast) {
    final tokens = context.ranah;
    final nextPeriod = forecast.periods.firstOrNull;
    final firstDay = forecast.days.firstOrNull;
    final heroDay =
        firstDay != null &&
            nextPeriod != null &&
            DateUtils.isSameDay(firstDay.date, nextPeriod.time.toLocal())
        ? firstDay
        : null;
    final updatedAt = forecast.updatedAt;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 28),
        child: Column(
          children: [
            Text(
              forecast.location,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _degrees(forecast.temperature, unit: 'C'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 84,
                height: 1.05,
                fontWeight: FontWeight.w300,
                letterSpacing: -3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              forecast.condition,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (heroDay != null) ...[
              const SizedBox(height: 6),
              Text(
                'Maks ${_degrees(heroDay.high)} · Min ${_degrees(heroDay.low)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (nextPeriod != null) ...[
              const SizedBox(height: 4),
              Text(
                'Prakiraan ${homeForecastTime(nextPeriod.time)}',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textSecondary, fontSize: 11.5),
              ),
            ],
          ],
        ),
      ),
      if (forecast.periods.isNotEmpty) ...[
        RanahGlassBentoCard(
          translucent: true,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Prakiraan per 3 jam',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.2,
                ),
              ),
              if (forecast.nextTime != null && forecast.nextCondition != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${homeForecastTime(forecast.nextTime!)}: ${forecast.nextCondition}',
                    style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
                  ),
                ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final period in forecast.periods)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Container(
                          width: 66,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.surface.withValues(
                              alpha: tokens.blend(.6, .34),
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: tokens.line),
                          ),
                          child: Column(
                            children: [
                              Text(
                                homeForecastTime(period.time),
                                maxLines: 1,
                                style: TextStyle(
                                  color: tokens.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              RanahWeatherIcon(
                                condition: period.condition,
                                size: 30,
                                semanticLabel: period.condition,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _degrees(period.temperature),
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (forecast.days.isNotEmpty) ...[
        _dailyPanel(context, forecast.days),
        const SizedBox(height: 12),
      ],
      RanahGlassBentoCard(
        translucent: true,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _Telemetry(
                    icon: Icons.water_drop_outlined,
                    label: 'Kelembapan',
                    value: forecast.humidity == null
                        ? '—'
                        : '${forecast.humidity}%',
                  ),
                ),
                Expanded(
                  child: _Telemetry(
                    icon: Icons.air_rounded,
                    label: 'Angin',
                    value:
                        forecast.windSpeed == null ||
                            !forecast.windSpeed!.isFinite
                        ? '—'
                        : '${forecast.windSpeed!.toStringAsFixed(1)} km/j',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              [
                'Sumber: BMKG',
                if (updatedAt != null) 'Terbit ${homeForecastTime(updatedAt)}',
                if (forecast.isStale) 'Data tersimpan; mungkin tidak terbaru',
              ].join(' · '),
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _dailyPanel(BuildContext context, List<HomeForecastDay> days) {
    final tokens = context.ranah;
    double? coldest;
    double? warmest;
    for (final day in days) {
      final low = day.low;
      final high = day.high;
      if (low != null && (coldest == null || low < coldest)) coldest = low;
      if (high != null && (warmest == null || high > warmest)) warmest = high;
    }
    final min = coldest;
    final span = min == null || warmest == null ? 0.0 : warmest - min;
    final barGradient = LinearGradient(
      colors: [tokens.info, tokens.accentWarm],
    );
    return RanahGlassBentoCard(
      translucent: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prakiraan harian',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
          const SizedBox(height: 6),
          for (final (index, day) in days.indexed) ...[
            if (index > 0) const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${day.label}, ${day.date.day}/${day.date.month}',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                RanahWeatherIcon(
                  condition: day.condition,
                  size: 26,
                  semanticLabel: day.condition,
                ),
                const SizedBox(width: 12),
                Text(
                  _degrees(day.low),
                  style: TextStyle(
                    color: tokens.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 5,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final low = day.low;
                        final high = day.high;
                        if (min == null ||
                            low == null ||
                            high == null ||
                            span <= 0) {
                          return ColoredBox(color: tokens.line);
                        }
                        final start = (low - min) / span;
                        final end = (high - min) / span;
                        assert(start >= 0 && start <= end && end <= 1);
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: tokens.line),
                            Positioned(
                              left: start * constraints.maxWidth,
                              right: (1 - end) * constraints.maxWidth,
                              top: 0,
                              bottom: 0,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: barGradient,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _degrees(day.high),
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _degrees(double? value, {String unit = ''}) =>
      value == null || !value.isFinite ? '—' : '${value.round()}°$unit';
}

class _Telemetry extends StatelessWidget {
  const _Telemetry({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      children: [
        Icon(icon, size: 18, color: tokens.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: tokens.textMuted, fontSize: 10.5),
              ),
              Text(
                value,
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
    );
  }
}
