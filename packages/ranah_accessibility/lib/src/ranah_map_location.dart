import 'package:latlong2/latlong.dart';

/// Where the map's active point came from.
///
/// Accuracy only ever belongs to [gps]; a manual pin or a simulated point has
/// no device measurement behind it.
enum RanahMapLocationSource { gps, manual, simulation }

/// One resolved point shared by the GPS, manual-pin and simulation flows.
class RanahResolvedMapLocation {
  const RanahResolvedMapLocation({
    required this.position,
    required this.source,
    this.accuracyMeters,
    this.displayAddress,
    this.detailAddress,
    this.province,
    this.isResolvingAddress = false,
  });

  final LatLng position;
  final RanahMapLocationSource source;
  final double? accuracyMeters;
  final String? displayAddress;
  final String? detailAddress;
  final String? province;
  final bool isResolvingAddress;

  String get sourceLabel => switch (source) {
    RanahMapLocationSource.gps => 'GPS',
    RanahMapLocationSource.manual => 'LOKASI MANUAL',
    RanahMapLocationSource.simulation => 'SIMULASI',
  };

  RanahResolvedMapLocation copyWith({
    String? displayAddress,
    String? detailAddress,
    String? province,
    bool? isResolvingAddress,
  }) => RanahResolvedMapLocation(
    position: position,
    source: source,
    accuracyMeters: accuracyMeters,
    displayAddress: displayAddress ?? this.displayAddress,
    detailAddress: detailAddress ?? this.detailAddress,
    province: province ?? this.province,
    isResolvingAddress: isResolvingAddress ?? this.isResolvingAddress,
  );
}
