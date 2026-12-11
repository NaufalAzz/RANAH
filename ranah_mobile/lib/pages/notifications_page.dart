import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../models/notification_item.dart';
import '../models/weather_forecast.dart';
import '../services/notifications_repository.dart';
import '../services/mobile_location_provider.dart';
import '../services/mobile_map_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_card_surface.dart';
import '../widgets/app_page_banner.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    this.repository,
    this.initialWeather = false,
    this.locationProvider,
    this.mapRepository,
    super.key,
  });

  final NotificationsRepository? repository;
  final bool initialWeather;
  final MobileLocationProvider? locationProvider;
  final MobileMapRepository? mapRepository;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationsRepository _repository;
  late Future<NotificationFeedSnapshot> _feed;
  late String _category = widget.initialWeather ? 'Cuaca' : 'Semua';
  late Future<List<WeatherArea>> _weatherAreas;
  Object? _weatherAreaError;
  WeatherArea? _selectedWeatherArea;
  WeatherForecast? _forecast;
  Object? _forecastError;
  bool _forecastLoading = false;
  int _forecastRequest = 0;
  bool _weatherLocationLoading = false;
  String? _weatherLocationError;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? NotificationsRepository();
    _feed = _repository.load();
    _weatherAreas = _loadWeatherAreas();
    if (widget.initialWeather) _resolveCurrentWeather();
  }

  Future<void> _reload() async {
    setState(() => _feed = _repository.load());
    await _feed;
    if (_category == 'Cuaca') {
      await _resolveCurrentWeather();
    }
  }

  Future<void> _loadForecast(WeatherArea area) async {
    final request = ++_forecastRequest;
    setState(() {
      _forecastLoading = true;
      _forecastError = null;
      _forecast = null;
    });
    try {
      final result = await _repository.loadWeatherForecast(area.adm4);
      if (mounted &&
          request == _forecastRequest &&
          _selectedWeatherArea?.adm4 == area.adm4) {
        setState(() => _forecast = result);
      }
    } catch (error) {
      if (mounted &&
          request == _forecastRequest &&
          _selectedWeatherArea?.adm4 == area.adm4) {
        setState(() => _forecastError = error);
      }
    } finally {
      if (mounted && request == _forecastRequest) {
        setState(() => _forecastLoading = false);
      }
    }
  }

  void _selectCategory(String category) {
    setState(() => _category = category);
    if (category != 'Cuaca') {
      _reloadNotificationsOnly();
    } else {
      _resolveCurrentWeather();
    }
  }

  Future<void> _resolveCurrentWeather() async {
    if (_weatherLocationLoading) return;
    setState(() {
      _weatherLocationLoading = true;
      _weatherLocationError = null;
      _selectedWeatherArea = null;
      _forecast = null;
    });
    try {
      final areas = await _weatherAreas;
      if (areas.isEmpty) return;
      final fix =
          await (widget.locationProvider ?? const GeolocatorLocationProvider())
              .currentFix();
      if (!fix.isValid) {
        throw const FormatException('Koordinat lokasi tidak valid.');
      }
      final address =
          await (widget.mapRepository ?? LaravelMobileMapRepository())
              .lookupAddress(
                DeviceCoordinates(
                  latitude: fix.latitude,
                  longitude: fix.longitude,
                ),
              );
      if (!mounted) return;
      final matches = areas
          .where(
            (area) => matchesWeatherArea(
              areaVillage: area.village,
              areaDistrict: area.district,
              areaCity: area.city,
              areaProvince: area.province,
              locationVillage: address.village ?? address.locality,
              locationDistrict: address.district,
              locationCity: address.regency,
              locationProvince: address.province,
            ),
          )
          .toList();
      if (matches.length != 1) {
        setState(
          () => _weatherLocationError = 'Prakiraan untuk lokasi saat ini belum tersedia pada wilayah BMKG yang terverifikasi.',
        );
      } else {
        await _selectWeatherArea(matches.single);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _weatherLocationError =
              'Lokasi belum dapat dibaca. Izinkan lokasi lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _weatherLocationLoading = false);
    }
  }

  void _reloadNotificationsOnly() {
    setState(() => _feed = _repository.load());
  }

  Future<void> _selectWeatherArea(WeatherArea? area) async {
    setState(() {
      _selectedWeatherArea = area;
      _forecast = null;
      _forecastError = null;
    });
    if (area != null) await _loadForecast(area);
  }

  Future<List<WeatherArea>> _loadWeatherAreas() async {
    try {
      return await _repository.loadWeatherAreas();
    } catch (error) {
      _weatherAreaError = error;
      return const [];
    }
  }

  void _retryWeatherAreas() {
    setState(() {
      _weatherAreaError = null;
      _selectedWeatherArea = null;
      _forecast = null;
      _weatherAreas = _loadWeatherAreas();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      decoration: AppBackground.of(context),
      child: Stack(
        children: [
          const Positioned(top: 112, right: -76, child: _BackgroundRings()),
          FutureBuilder<NotificationFeedSnapshot>(
            future: _feed,
            builder: (context, snapshot) {
              final result = snapshot.data;
              final allItems = result?.items ?? const <NotificationItem>[];
              const categories = ['Semua', 'Gempa', 'Cuaca', 'Peringatan'];
              final items = _category == 'Semua'
                  ? allItems
                  : allItems
                        .where(
                          (item) => switch (_category) {
                            'Gempa' => item.kind == NotificationKind.earthquake,
                            'Peringatan' =>
                              item.kind == NotificationKind.latestNews &&
                                  item.status == 'aktif',
                            _ => false,
                          },
                        )
                        .toList();
              return ListView(
                padding: const EdgeInsets.only(top: 18, bottom: 28),
                children: [
                  const _NotificationBanner(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 25, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Notifikasi Sumatera Barat',
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Muat ulang notifikasi',
                              onPressed:
                                  snapshot.connectionState ==
                                      ConnectionState.waiting
                                  ? null
                                  : _reload,
                              icon: Icon(
                                Icons.refresh,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (result?.isFromCache == true)
                          const _StatusMessage(
                            text: 'Menampilkan cache lokal. Informasi mungkin tidak terbaru.',
                            warning: true,
                          )
                        else if (result?.lastSyncedAt != null)
                          _StatusMessage(
                            text:
                                'Terakhir diperiksa aplikasi ${_formatDateTime(result!.lastSyncedAt!)} · Waktu pengambilan sumber ditampilkan per item.',
                          ),
                        if (result != null)
                          _StatusMessage(
                            text: result.sourceUpdatedAt == null
                                ? 'Sinkronisasi sumber BMKG belum tercatat oleh server.'
                                : 'Sinkronisasi sumber BMKG terakhir ${_formatDateTime(result.sourceUpdatedAt!)}.',
                            warning: result.sourceUpdatedAt == null,
                          ),
                        if (result != null) ...[
                          const SizedBox(height: 8),
                          NotificationOverview(
                            earthquakes: allItems
                                .where(
                                  (item) =>
                                      item.kind == NotificationKind.earthquake,
                                )
                                .length,
                            warnings: allItems
                                .where(
                                  (item) =>
                                      item.status == 'aktif' &&
                                      item.kind == NotificationKind.latestNews,
                                )
                                .length,
                            updatedLabel: result.isFromCache
                                ? 'Data tersimpan di perangkat'
                                : 'Data BMKG yang tersedia saat ini',
                          ),
                        ],
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            result == null)
                          const Padding(
                            padding: EdgeInsets.all(28),
                            child: Center(child: LoadingSkeleton()),
                          )
                        else if (result?.error != null && result!.items.isEmpty)
                          _ErrorState(
                            message: result.error.toString(),
                            onRetry: _reload,
                          )
                        else if (result != null) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final category in categories)
                                ChoiceChip(
                                  label: Text(category),
                                  selected: _category == category,
                                  selectedColor: tokens.accentSoft,
                                  backgroundColor: tokens.surfaceRaised,
                                  labelStyle: TextStyle(
                                    color: _category == category
                                        ? tokens.accent
                                        : tokens.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  checkmarkColor: tokens.accent,
                                  side: BorderSide(
                                    color: _category == category
                                        ? tokens.accent
                                        : tokens.line,
                                  ),
                                  onSelected: (_) => _selectCategory(category),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ] else
                          const SizedBox(height: 12),
                        if (_category == 'Cuaca') ...[
                          _WeatherForecastSection(
                            areas: _weatherAreas,
                            selectedArea: _selectedWeatherArea,
                            areasError: _weatherAreaError,
                            forecast: _forecast,
                            loading: _forecastLoading,
                            error: _forecastError,
                            onAreaChanged: _selectWeatherArea,
                            locationLoading: _weatherLocationLoading,
                            locationError: _weatherLocationError,
                            onRetryLocation: _resolveCurrentWeather,
                            onRetryAreas: _retryWeatherAreas,
                            onRetryForecast: _selectedWeatherArea == null
                                ? null
                                : () => _loadForecast(_selectedWeatherArea!),
                          ),
                        ],
                        if (_category != 'Cuaca' &&
                            snapshot.connectionState !=
                                ConnectionState.waiting &&
                            result != null &&
                            items.isEmpty &&
                            result.error == null)
                          const _EmptyNotifications(),
                        for (var index = 0; index < items.length; index++) ...[
                          _NotificationCard(item: items[index]),
                          if (index < items.length - 1)
                            const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NotificationBanner extends StatelessWidget {
  const _NotificationBanner();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppPageBanner(
      icon: Icons.notifications_none_rounded,
      eyebrow: 'INFORMASI RANAH',
      title: 'Notifikasi',
      subtitle: 'Gempa terbaru dan peringatan cuaca aktif dari BMKG',
      minHeight: 88,
      padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 14),
      iconSize: 38,
      iconGap: 19,
      eyebrowStyle: TextStyle(
        color: tokens.accent,
        fontSize: 14,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
      subtitleStyle: TextStyle(
        color: tokens.textSecondary,
        fontSize: 14,
        height: 1.15,
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({required this.text, this.warning = false});
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: warning ? tokens.warningText : tokens.textSecondary,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(15),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            color: tokens.accent,
            size: 32,
          ),
          const SizedBox(height: 8),
          Text(
            'Notifikasi belum dapat dimuat dari server.',
            style: TextStyle(color: tokens.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: tokens.accent),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(15),
        boxShadow: tokens.elevation,
      ),
      child: Text(
        'Belum ada notifikasi dari sumber yang terhubung.',
        textAlign: TextAlign.center,
        style: TextStyle(color: tokens.textSecondary, fontSize: 14),
      ),
    );
  }
}

class _WeatherForecastSection extends StatelessWidget {
  const _WeatherForecastSection({
    required this.areas,
    required this.selectedArea,
    required this.areasError,
    required this.forecast,
    required this.loading,
    required this.error,
    required this.onAreaChanged,
    required this.locationLoading,
    required this.locationError,
    required this.onRetryLocation,
    required this.onRetryAreas,
    required this.onRetryForecast,
  });

  final Future<List<WeatherArea>> areas;
  final WeatherArea? selectedArea;
  final Object? areasError;
  final WeatherForecast? forecast;
  final bool loading;
  final Object? error;
  final ValueChanged<WeatherArea?> onAreaChanged;
  final bool locationLoading;
  final String? locationError;
  final VoidCallback onRetryLocation;
  final VoidCallback onRetryAreas;
  final VoidCallback? onRetryForecast;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return FutureBuilder<List<WeatherArea>>(
      future: areas,
      builder: (context, snapshot) {
        final available = snapshot.data ?? const <WeatherArea>[];
        return AppCardSurface(
          variant: AppCardVariant.notification,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Prakiraan Cuaca BMKG',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Prakiraan BMKG untuk lokasi Anda, bukan pengamatan cuaca langsung.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              if (snapshot.connectionState == ConnectionState.waiting ||
                  locationLoading)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: tokens.accent,
                    ),
                  ),
                )
            else if (areasError != null)
              _WeatherError(
                message: 'Daftar wilayah prakiraan belum dapat dimuat.',
                onRetry: onRetryAreas,
              )
            else if (available.isEmpty)
              const Text(
                'Prakiraan belum tersedia. Server belum memiliki wilayah BMKG terverifikasi.',
              )
            else if (locationError != null)
              _WeatherError(message: locationError!, onRetry: onRetryLocation)
            else if (selectedArea == null)
              const Text('Mencari prakiraan untuk lokasi Anda…'),
            if (selectedArea != null) ...[
              const SizedBox(height: 12),
              Text(
                'Prakiraan Cuaca — ${selectedArea!.village}, ${selectedArea!.district}, ${selectedArea!.city}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (loading)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: tokens.accent,
                    ),
                  ),
                ),
              if (error != null)
                _WeatherError(
                  message: 'Prakiraan belum dapat dimuat: $error',
                  onRetry: onRetryForecast,
                ),
              if (!loading && error == null && forecast != null) ...[
                if (forecast!.isStale || forecast!.status == 'data_lama')
                  Text(
                    'Data prakiraan terakhir sudah lama; periksa waktu pembuatan sebelum digunakan.',
                    style: TextStyle(color: tokens.warningText),
                  ),
                if (forecast!.status == 'belum_tersedia')
                  const Text(
                    'Prakiraan belum tersedia dari sinkronisasi server.',
                  ),
                for (final interval in forecast!.intervals.take(8))
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.surfaceRaised,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.line),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_outlined,
                          color: tokens.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                interval.condition,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              Text(
                                '${_formatDateTime(interval.localTime)}${interval.temperature == null ? '' : ' · ${interval.temperature!.round()}°C'}${interval.humidity == null ? '' : ' · RH ${interval.humidity}%'}${interval.windSpeed == null ? '' : ' · Angin ${interval.windSpeed!.toStringAsFixed(1)} km/jam'}',
                                style: TextStyle(
                                  color: tokens.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (forecast!.intervals.isEmpty &&
                    forecast!.status != 'belum_tersedia')
                  const Text(
                    'Tidak ada interval prakiraan mendatang pada data tersimpan.',
                  ),
                if (forecast!.analysisAt != null)
                  Text(
                    'Data dibuat ${_formatDateTime(forecast!.analysisAt!)} · Sumber: BMKG',
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                    ),
                  ),
                if (forecast!.retrievedAt != null)
                  Text(
                    'Diambil server ${_formatDateTime(forecast!.retrievedAt!)}',
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                    ),
                  ),
              ],
            ],
          ],
        ),
      );
    },
  );
  }
}

class _WeatherError extends StatelessWidget {
  const _WeatherError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Column(
      children: [
        Text(message, style: TextStyle(color: tokens.warningText)),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: tokens.accent),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item});
  final NotificationItem item;

  bool get _isActiveWarning =>
      item.status == 'aktif' && item.kind == NotificationKind.latestNews;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final accent = _isActiveWarning ? tokens.warningText : tokens.accent;
    final iconBg = _isActiveWarning ? tokens.warningBg : tokens.accentSoft;
    return AppCardSurface(
      variant: AppCardVariant.notification,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSizes.minimumTapTarget,
            height: AppSizes.minimumTapTarget,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Icon(item.icon, color: accent, size: 25),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (item.category ?? item.kindLabel).toUpperCase(),
                        style: TextStyle(
                          color: accent,
                          fontSize: 13,
                          letterSpacing: 0.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (item.status != null)
                      Text(
                        _statusLabel(item.status!),
                        style: TextStyle(
                          color: item.status == 'aktif'
                              ? accent
                              : tokens.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.title,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 18,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.summary,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                if (item.region != null)
                  _MetadataLine(label: 'Wilayah', value: item.region!),
                if (item.eventAt != null)
                  _MetadataLine(
                    label: 'Kejadian/mulai',
                    value: _formatDateTime(item.eventAt!),
                  ),
                if (item.publishedAt != null)
                  _MetadataLine(
                    label: 'Publikasi',
                    value: _formatDateTime(item.publishedAt!),
                  ),
                if (item.expiresAt != null)
                  _MetadataLine(
                    label: 'Berakhir',
                    value: _formatDateTime(item.expiresAt!),
                  ),
                if (item.retrievedAt != null)
                  _MetadataLine(
                    label: 'Diambil RANAH',
                    value: _formatDateTime(item.retrievedAt!),
                  ),
                if (item.importance != null)
                  _MetadataLine(label: 'Tingkat sumber', value: item.importance!),
                _MetadataLine(
                  label: 'Sumber',
                  value: item.source ?? 'Tidak tersedia',
                ),
                if (item.sourceUrl != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: tokens.accent,
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(item.sourceUrl!);
                        final opened = await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Tautan sumber tidak dapat dibuka.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Buka sumber asli'),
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

class _MetadataLine extends StatelessWidget {
  const _MetadataLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      '$label: $value',
      style: TextStyle(color: context.ranah.textMuted, fontSize: 12),
    ),
  );
}

class _BackgroundRings extends StatelessWidget {
  const _BackgroundRings();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    height: 190,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: context.ranah.contourColor,
          width: 20,
        ),
      ),
    ),
  );
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} '
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _statusLabel(String status) => switch (status) {
  'aktif' => 'AKTIF',
  'kedaluwarsa' => 'KEDALUWARSA',
  'sudah_diperbarui' => 'SUDAH DIPERBARUI',
  _ => status.toUpperCase(),
};
