part of 'evacuation_advisor.dart';

abstract final class RanahGoogleMapsLauncher {
  static Uri directions(
    LatLng origin,
    List<LatLng> points,
    RanahMapLocationSource source,
  ) {
    if (points.length < 2) throw ArgumentError.value(points.length, 'points');
    String coordinates(LatLng p) =>
        '${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}';
    // Include the off-road connector when the road starts away from the pin.
    final path = _distance(origin, points.first) > 60
        ? [origin, ...points]
        : points;
    final lengths = [0.0];
    for (var i = 1; i < path.length; i++) {
      lengths.add(lengths.last + _distance(path[i - 1], path[i]));
    }
    // Sample by travelled distance, not vertex count (hairpins have many vertices).
    final waypoints = <String>{};
    if (path.length >= 3) {
      for (final fraction in [.40, if (lengths.last > 8000) .75]) {
        final index = lengths.indexWhere((m) => m >= lengths.last * fraction);
        waypoints.add(coordinates(path[index.clamp(1, path.length - 2)]));
      }
    }
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': coordinates(origin),
      'destination': coordinates(points.last),
      if (waypoints.isNotEmpty) 'waypoints': waypoints.join('|'),
      'travelmode': 'driving',
      if (source == RanahMapLocationSource.gps) 'dir_action': 'navigate',
    });
  }

  static Future<void> open(
    BuildContext context,
    LatLng origin,
    List<LatLng> points,
    RanahMapLocationSource source,
  ) async {
    final url = directions(origin, points, source);
    try {
      if (await launchUrl(
        url,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      ))
        return;
    } catch (_) {
      // A browser can block external navigation.
    }
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Google Maps tidak dapat dibuka. Gunakan Fokus Rute di RANAH.',
          ),
        ),
      );
  }
}
