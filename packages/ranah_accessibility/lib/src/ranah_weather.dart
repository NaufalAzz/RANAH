import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where a weather lookup's coordinates came from.
enum RanahWeatherPlaceSource { simulation, manual, gps, cached, fallback }

/// A resolved place used for the Open-Meteo lookup.
class RanahWeatherPlace {
  const RanahWeatherPlace({
    required this.latitude,
    required this.longitude,
    required this.label,
    required this.source,
    this.province,
  });

  final double latitude;
  final double longitude;
  final String label;
  final String? province;
  final RanahWeatherPlaceSource source;

  LatLng get point => LatLng(latitude, longitude);
  bool get isSimulated => source == RanahWeatherPlaceSource.simulation;

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lon': longitude,
    'label': label,
    'province': province,
    'source': source.name,
  };

  static RanahWeatherPlace? fromJson(Object? value) {
    if (value is! Map) return null;
    final lat = (value['lat'] as num?)?.toDouble();
    final lon = (value['lon'] as num?)?.toDouble();
    final label = value['label']?.toString();
    if (lat == null || lon == null || label == null || label.isEmpty) {
      return null;
    }
    final source = RanahWeatherPlaceSource.values.firstWhere(
      (item) => item.name == value['source'],
      orElse: () => RanahWeatherPlaceSource.cached,
    );
    return RanahWeatherPlace(
      latitude: lat,
      longitude: lon,
      label: label,
      province: value['province']?.toString(),
      source: source,
    );
  }
}

class RanahWeatherNow {
  const RanahWeatherNow({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.humidity,
    required this.precipitation,
    required this.rain,
    required this.showers,
    required this.weatherCode,
    required this.cloudCover,
    required this.windSpeed,
    required this.windDirection,
    required this.isDay,
    this.surfacePressure,
    this.dewPoint,
    this.uvIndex,
  });

  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final int humidity;
  final double precipitation;
  final double rain;
  final double showers;
  final int weatherCode;
  final int cloudCover;
  final double windSpeed;
  final int windDirection;
  final bool isDay;

  /// Optional Open-Meteo extras; absent on older cached payloads.
  final double? surfacePressure;
  final double? dewPoint;
  final double? uvIndex;
}

class RanahWeatherHour {
  const RanahWeatherHour({
    required this.time,
    required this.temperature,
    required this.humidity,
    required this.precipitationProbability,
    required this.precipitation,
    required this.weatherCode,
    required this.windSpeed,
    required this.isDay,
    required this.condition,
    this.isNow = false,
  });

  final DateTime time;
  final double temperature;
  final int humidity;
  final int precipitationProbability;
  final double precipitation;
  final int weatherCode;
  final double windSpeed;
  final bool isDay;
  final String condition;
  final bool isNow;
}

class RanahWeatherDay {
  const RanahWeatherDay({
    required this.date,
    required this.weatherCode,
    required this.condition,
    required this.high,
    required this.low,
    required this.precipitationProbabilityMax,
    required this.precipitationSum,
    required this.windSpeedMax,
  });

  final DateTime date;
  final int weatherCode;
  final String condition;
  final double high;
  final double low;
  final int precipitationProbabilityMax;
  final double precipitationSum;
  final double windSpeedMax;
}

/// The complete Open-Meteo payload used by Home and the Weather pages.
class RanahWeatherBundle {
  const RanahWeatherBundle({
    required this.place,
    required this.now,
    required this.condition,
    required this.hours,
    required this.days,
    required this.fetchedAt,
    this.stale = false,
    this.offline = false,
  });

  final RanahWeatherPlace place;
  final RanahWeatherNow now;
  final String condition;
  final List<RanahWeatherHour> hours;
  final List<RanahWeatherDay> days;
  final DateTime fetchedAt;
  final bool stale;
  final bool offline;

  /// Day 0 starts at the active hour; later days cover 00:00-23:00.
  List<RanahWeatherHour> hoursForDay(int index) {
    if (hours.isEmpty) return const [];
    if (index == 0) {
      final start = hours.indexWhere((hour) => hour.isNow);
      return hours.sublist(start < 0 ? 0 : start).take(24).toList();
    }
    if (index < 0 || index >= days.length) return const [];
    final date = days[index].date;
    return hours
        .where(
          (hour) =>
              hour.time.year == date.year &&
              hour.time.month == date.month &&
              hour.time.day == date.day,
        )
        .take(24)
        .toList();
  }

  RanahWeatherBundle copyWith({bool? stale, bool? offline}) =>
      RanahWeatherBundle(
        place: place,
        now: now,
        condition: condition,
        hours: hours,
        days: days,
        fetchedAt: fetchedAt,
        stale: stale ?? this.stale,
        offline: offline ?? this.offline,
      );

  Map<String, dynamic> toJson() => {
    'place': place.toJson(),
    'now': {
      'time': now.time.toIso8601String(),
      'temperature': now.temperature,
      'apparent': now.apparentTemperature,
      'humidity': now.humidity,
      'precipitation': now.precipitation,
      'rain': now.rain,
      'showers': now.showers,
      'code': now.weatherCode,
      'cloud': now.cloudCover,
      'wind': now.windSpeed,
      'windDirection': now.windDirection,
      'isDay': now.isDay,
      'surfacePressure': now.surfacePressure,
      'dewPoint': now.dewPoint,
      'uvIndex': now.uvIndex,
    },
    'condition': condition,
    'hours': [
      for (final hour in hours)
        {
          'time': hour.time.toIso8601String(),
          'temperature': hour.temperature,
          'humidity': hour.humidity,
          'probability': hour.precipitationProbability,
          'precipitation': hour.precipitation,
          'code': hour.weatherCode,
          'wind': hour.windSpeed,
          'isDay': hour.isDay,
          'isNow': hour.isNow,
          'condition': hour.condition,
        },
    ],
    'days': [
      for (final day in days)
        {
          'date': day.date.toIso8601String(),
          'code': day.weatherCode,
          'high': day.high,
          'low': day.low,
          'probability': day.precipitationProbabilityMax,
          'precipitation': day.precipitationSum,
          'wind': day.windSpeedMax,
        },
    ],
    'fetchedAt': fetchedAt.toIso8601String(),
  };

  static RanahWeatherBundle? fromJson(Object? value) {
    if (value is! Map) return null;
    final place = RanahWeatherPlace.fromJson(value['place']);
    final now = value['now'];
    if (place == null || now is! Map) return null;
    try {
      final hours = [
        for (final item in (value['hours'] as List? ?? const []))
          if (item is Map)
            RanahWeatherHour(
              time: DateTime.parse(item['time'].toString()),
              temperature: (item['temperature'] as num).toDouble(),
              humidity: (item['humidity'] as num).toInt(),
              precipitationProbability: (item['probability'] as num).toInt(),
              precipitation: (item['precipitation'] as num).toDouble(),
              weatherCode: (item['code'] as num).toInt(),
              windSpeed: (item['wind'] as num).toDouble(),
              isDay: item['isDay'] == true,
              condition:
                  item['condition']?.toString() ??
                  ranahWeatherConditionFromCode((item['code'] as num).toInt()),
              isNow: item['isNow'] == true,
            ),
      ];
      final days = [
        for (final item in (value['days'] as List? ?? const []))
          if (item is Map)
            RanahWeatherDay(
              date: DateTime.parse(item['date'].toString()),
              weatherCode: (item['code'] as num).toInt(),
              condition: ranahWeatherConditionFromCode(
                (item['code'] as num).toInt(),
              ),
              high: (item['high'] as num).toDouble(),
              low: (item['low'] as num).toDouble(),
              precipitationProbabilityMax: (item['probability'] as num).toInt(),
              precipitationSum: (item['precipitation'] as num).toDouble(),
              windSpeedMax: (item['wind'] as num).toDouble(),
            ),
      ];
      return RanahWeatherBundle(
        place: place,
        now: RanahWeatherNow(
          time: DateTime.parse(now['time'].toString()),
          temperature: (now['temperature'] as num).toDouble(),
          apparentTemperature: (now['apparent'] as num).toDouble(),
          humidity: (now['humidity'] as num).toInt(),
          precipitation: (now['precipitation'] as num).toDouble(),
          rain: (now['rain'] as num).toDouble(),
          showers: (now['showers'] as num).toDouble(),
          weatherCode: (now['code'] as num).toInt(),
          cloudCover: (now['cloud'] as num).toInt(),
          windSpeed: (now['wind'] as num).toDouble(),
          windDirection: (now['windDirection'] as num?)?.toInt() ?? 0,
          isDay: now['isDay'] == true,
          surfacePressure: (now['surfacePressure'] as num?)?.toDouble(),
          dewPoint: (now['dewPoint'] as num?)?.toDouble(),
          uvIndex: (now['uvIndex'] as num?)?.toDouble(),
        ),
        condition: value['condition']?.toString() ?? 'Berawan',
        hours: hours,
        days: days,
        fetchedAt: DateTime.parse(value['fetchedAt'].toString()),
      );
    } catch (_) {
      return null;
    }
  }
}

String ranahWeatherConditionFromCode(int code) => switch (code) {
  0 => 'Cerah',
  1 || 2 => 'Cerah Berawan',
  3 => 'Berawan',
  45 || 48 => 'Kabut',
  51 || 53 || 55 || 56 || 57 => 'Gerimis',
  61 || 80 => 'Hujan Ringan',
  63 || 81 => 'Hujan Sedang',
  65 || 82 => 'Hujan Lebat',
  66 || 67 => 'Hujan Beku',
  95 || 96 || 99 => 'Hujan Petir',
  _ => 'Berawan',
};

String ranahWeatherConditionForNow(RanahWeatherNow now) {
  final fallback = ranahWeatherConditionFromCode(now.weatherCode);
  final wet = now.rain > 0 || now.showers > 0 || now.precipitation >= .2;
  if (!wet || now.weatherCode >= 51) return fallback;
  return now.precipitation >= 2.5 ? 'Hujan Sedang' : 'Hujan Ringan';
}

/// Direct Open-Meteo client with a 10 minute, ~2 km bucket cache.
class RanahOpenMeteoService {
  RanahOpenMeteoService({http.Client? client})
    : _client = client ?? http.Client();

  static const _base = 'https://api.open-meteo.com/v1/forecast';
  static const _cacheKey = 'ranah.weather.openmeteo.v1';
  static const _ttl = Duration(minutes: 10);
  static final _memory = <String, RanahWeatherBundle>{};

  static String? cachedSummary(double latitude, double longitude) {
    final bundle = _memory[_bucket(latitude, longitude)];
    if (bundle == null || !_isFresh(bundle)) return null;
    final now = bundle.now;
    return '${bundle.condition}, angin ${now.windSpeed.round()} km/jam ${now.windDirection.round()}°';
  }

  final http.Client _client;

  Future<RanahWeatherBundle?> load(
    RanahWeatherPlace place, {
    bool forceRefresh = false,
  }) async {
    final key = _bucket(place.latitude, place.longitude);
    RanahWeatherBundle? cached = _memory[key];
    if (cached == null) {
      cached = await _readPersisted();
      if (cached != null &&
          _bucket(cached.place.latitude, cached.place.longitude) != key) {
        cached = null;
      }
    }
    if (!forceRefresh && cached != null && _isFresh(cached)) {
      _memory[key] = cached;
      return cached;
    }
    try {
      final bundle = await _fetch(place);
      _memory[key] = bundle;
      await _writePersisted(bundle);
      return bundle;
    } catch (_) {
      return cached?.copyWith(stale: true, offline: true);
    }
  }

  static String _bucket(double lat, double lon) =>
      '${(lat * 50).round()}:${(lon * 50).round()}';

  static bool _isFresh(RanahWeatherBundle bundle) {
    final now = DateTime.now();
    if (now.difference(bundle.fetchedAt) >= _ttl) return false;
    return now.year == bundle.now.time.year &&
        now.month == bundle.now.time.month &&
        now.day == bundle.now.time.day &&
        now.hour == bundle.now.time.hour;
  }

  Future<RanahWeatherBundle> _fetch(RanahWeatherPlace place) async {
    final uri = Uri.parse(_base).replace(
      queryParameters: {
        'latitude': place.latitude.toStringAsFixed(5),
        'longitude': place.longitude.toStringAsFixed(5),
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,'
            'precipitation,rain,showers,weather_code,cloud_cover,'
            'wind_speed_10m,wind_direction_10m,surface_pressure,dew_point_2m,'
            'uv_index',
        'hourly':
            'temperature_2m,relative_humidity_2m,precipitation_probability,'
            'precipitation,rain,showers,weather_code,wind_speed_10m,is_day',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,'
            'precipitation_probability_max,precipitation_sum,wind_speed_10m_max',
        'timezone': 'auto',
        'forecast_days': '7',
      },
    );
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw http.ClientException('Open-Meteo ${response.statusCode}');
    }
    final json = jsonDecode(response.body);
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Open-Meteo payload');
    }
    return _parse(json, place);
  }

  RanahWeatherBundle _parse(
    Map<String, dynamic> json,
    RanahWeatherPlace place,
  ) {
    final current = json['current'];
    final hourly = json['hourly'];
    final daily = json['daily'];
    if (current is! Map || hourly is! Map || daily is! Map) {
      throw const FormatException('Open-Meteo sections');
    }
    final nowTime = _wall(current['time']);
    final now = RanahWeatherNow(
      time: nowTime,
      temperature: _num(current['temperature_2m']),
      apparentTemperature: _num(current['apparent_temperature']),
      humidity: _num(current['relative_humidity_2m']).round(),
      precipitation: _num(current['precipitation']),
      rain: _num(current['rain']),
      showers: _num(current['showers']),
      weatherCode: _num(current['weather_code']).round(),
      cloudCover: _num(current['cloud_cover']).round(),
      windSpeed: _num(current['wind_speed_10m']),
      windDirection: _num(current['wind_direction_10m']).round(),
      isDay: _num(current['is_day']) == 1,
      surfacePressure: _numOrNull(current['surface_pressure']),
      dewPoint: _numOrNull(current['dew_point_2m']),
      uvIndex: _numOrNull(current['uv_index']),
    );
    final condition = ranahWeatherConditionForNow(now);

    final times = _strings(hourly['time']);
    final temperatures = _numbers(hourly['temperature_2m']);
    final humidities = _numbers(hourly['relative_humidity_2m']);
    final probabilities = _numbers(hourly['precipitation_probability']);
    final precipitations = _numbers(hourly['precipitation']);
    final codes = _numbers(hourly['weather_code']);
    final winds = _numbers(hourly['wind_speed_10m']);
    final isDays = _numbers(hourly['is_day']);
    final count = [
      times.length,
      temperatures.length,
      humidities.length,
      probabilities.length,
      precipitations.length,
      codes.length,
      winds.length,
      isDays.length,
    ].reduce((a, b) => a < b ? a : b);

    var currentIndex = -1;
    for (var i = 0; i < count; i++) {
      final time = DateTime.parse(times[i]);
      if (time.year == nowTime.year &&
          time.month == nowTime.month &&
          time.day == nowTime.day &&
          time.hour == nowTime.hour) {
        currentIndex = i;
        break;
      }
    }
    if (currentIndex < 0) currentIndex = 0;

    final hours = <RanahWeatherHour>[];
    for (var i = 0; i < count; i++) {
      final time = DateTime.parse(times[i]);
      final active = i == currentIndex;
      final code = codes[i].round();
      hours.add(
        RanahWeatherHour(
          time: time,
          // The active slot mirrors `current` so every surface agrees.
          temperature: active ? now.temperature : temperatures[i],
          humidity: active ? now.humidity : humidities[i].round(),
          precipitationProbability: probabilities[i].round(),
          precipitation: active ? now.precipitation : precipitations[i],
          weatherCode: active ? now.weatherCode : code,
          windSpeed: active ? now.windSpeed : winds[i],
          isDay: active ? now.isDay : isDays[i] == 1,
          condition: active ? condition : ranahWeatherConditionFromCode(code),
          isNow: active,
        ),
      );
    }

    final dates = _strings(daily['time']);
    final dailyCodes = _numbers(daily['weather_code']);
    final highs = _numbers(daily['temperature_2m_max']);
    final lows = _numbers(daily['temperature_2m_min']);
    final dailyProbabilities = _numbers(daily['precipitation_probability_max']);
    final dailyPrecipitations = _numbers(daily['precipitation_sum']);
    final dailyWinds = _numbers(daily['wind_speed_10m_max']);
    final dayCount = [
      dates.length,
      dailyCodes.length,
      highs.length,
      lows.length,
      dailyProbabilities.length,
      dailyPrecipitations.length,
      dailyWinds.length,
    ].reduce((a, b) => a < b ? a : b);
    final days = <RanahWeatherDay>[
      for (var i = 0; i < dayCount; i++)
        RanahWeatherDay(
          date: _wall(dates[i]),
          weatherCode: dailyCodes[i].round(),
          condition: ranahWeatherConditionFromCode(dailyCodes[i].round()),
          high: highs[i],
          low: lows[i],
          precipitationProbabilityMax: dailyProbabilities[i].round(),
          precipitationSum: dailyPrecipitations[i],
          windSpeedMax: dailyWinds[i],
        ),
    ];

    return RanahWeatherBundle(
      place: place,
      now: now,
      condition: condition,
      hours: hours,
      days: days,
      fetchedAt: DateTime.now(),
    );
  }

  static DateTime _wall(Object? value) => DateTime.parse(value.toString());

  static double _num(Object? value) => value is num ? value.toDouble() : 0;

  static double? _numOrNull(Object? value) =>
      value is num ? value.toDouble() : null;

  static List<String> _strings(Object? value) =>
      value is List ? [for (final item in value) item.toString()] : const [];

  static List<double> _numbers(Object? value) => value is List
      ? [for (final item in value) item is num ? item.toDouble() : 0]
      : const [];

  static Future<RanahWeatherBundle?> _readPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      return RanahWeatherBundle.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePersisted(RanahWeatherBundle bundle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(bundle.toJson()));
    } catch (_) {
      // Persistence is a warm-start nicety; the memory cache still works.
    }
  }
}

/// Last resolved place, so a denied GPS prompt still has honest context.
Future<RanahWeatherPlace?> readSavedRanahWeatherPlace() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('ranah.weather.place.v1');
    if (raw == null) return null;
    return RanahWeatherPlace.fromJson(jsonDecode(raw));
  } catch (_) {
    return null;
  }
}

Future<void> saveRanahWeatherPlace(RanahWeatherPlace place) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ranah.weather.place.v1', jsonEncode(place.toJson()));
  } catch (_) {
    // A denied permission must not break the forecast.
  }
}

class RanahWeatherPlaceResult {
  const RanahWeatherPlaceResult({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.admin1,
  });

  final String name;
  final String? admin1;
  final double latitude;
  final double longitude;

  String get label =>
      [name, if (admin1 != null && admin1!.isNotEmpty) admin1!].join(', ');
}

Future<List<RanahWeatherPlaceResult>> searchRanahWeatherPlaces(
  String query,
) async {
  final trimmed = query.trim();
  if (trimmed.length < 2) return const [];
  try {
    final uri = Uri.parse('https://geocoding-api.open-meteo.com/v1/search')
        .replace(
          queryParameters: {
            'name': trimmed,
            'count': '6',
            'language': 'id',
            'format': 'json',
          },
        );
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return const [];
    final json = jsonDecode(response.body);
    final results = json is Map ? json['results'] : null;
    if (results is! List) return const [];
    return [
      for (final item in results)
        if (item is Map &&
            item['latitude'] is num &&
            item['longitude'] is num &&
            item['name'] != null)
          RanahWeatherPlaceResult(
            name: item['name'].toString(),
            admin1: item['admin1']?.toString(),
            latitude: (item['latitude'] as num).toDouble(),
            longitude: (item['longitude'] as num).toDouble(),
          ),
    ];
  } catch (_) {
    return const [];
  }
}

/// Best-effort reverse geocode; caller keeps a coordinate label on failure.
Future<RanahWeatherPlace?> reverseGeocodeRanahWeatherPlace(
  double latitude,
  double longitude,
) async {
  try {
    final uri = Uri.parse('https://nominatim.openstreetmap.org/reverse')
        .replace(
          queryParameters: {
            'format': 'jsonv2',
            'lat': latitude.toStringAsFixed(5),
            'lon': longitude.toStringAsFixed(5),
            'zoom': '12',
            'addressdetails': '1',
            'accept-language': 'id',
          },
        );
    final response = await http
        .get(uri, headers: {'User-Agent': 'RANAH-weather/1.0'})
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body);
    if (json is! Map) return null;
    final address = json['address'];
    if (address is! Map) return null;
    String? text(Object? value) {
      final result = value?.toString().trim();
      return result == null || result.isEmpty ? null : result;
    }

    final locality =
        text(address['village']) ??
        text(address['town']) ??
        text(address['city']) ??
        text(address['municipality']) ??
        text(address['county']);
    final province = text(address['state']);
    if (locality == null) return null;
    return RanahWeatherPlace(
      latitude: latitude,
      longitude: longitude,
      label: [locality, if (province != null) province].join(', '),
      province: province,
      source: RanahWeatherPlaceSource.gps,
    );
  } catch (_) {
    return null;
  }
}

/// A coordinate label kept when reverse geocoding is unavailable.
RanahWeatherPlace coordinateRanahWeatherPlace(
  double latitude,
  double longitude, {
  RanahWeatherPlaceSource source = RanahWeatherPlaceSource.fallback,
}) => RanahWeatherPlace(
  latitude: latitude,
  longitude: longitude,
  label: '${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)}',
  source: source,
);

/// GPS resolution with a saved-place warm start and an honest fallback.
Future<RanahWeatherPlace> resolveGpsRanahWeatherPlace({
  required Future<(double, double)> Function() locate,
}) async {
  try {
    final (latitude, longitude) = await locate();
    final resolved = await reverseGeocodeRanahWeatherPlace(latitude, longitude);
    final place =
        (resolved ??
                coordinateRanahWeatherPlace(
                  latitude,
                  longitude,
                  source: RanahWeatherPlaceSource.gps,
                ))
            .copyWithSource(RanahWeatherPlaceSource.gps);
    await saveRanahWeatherPlace(place);
    return place;
  } catch (_) {
    final saved = await readSavedRanahWeatherPlace();
    if (saved != null) {
      return RanahWeatherPlace(
        latitude: saved.latitude,
        longitude: saved.longitude,
        label: saved.label,
        province: saved.province,
        source: RanahWeatherPlaceSource.cached,
      );
    }
    return const RanahWeatherPlace(
      latitude: -0.9471,
      longitude: 100.4172,
      label: 'Padang, Sumatera Barat (perkiraan awal)',
      province: 'Sumatera Barat',
      source: RanahWeatherPlaceSource.fallback,
    );
  }
}

extension on RanahWeatherPlace {
  RanahWeatherPlace copyWithSource(RanahWeatherPlaceSource value) =>
      RanahWeatherPlace(
        latitude: latitude,
        longitude: longitude,
        label: label,
        province: province,
        source: value,
      );
}
