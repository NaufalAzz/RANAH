import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'eruption_assessment.dart';
import 'ranah_glass_bento_card.dart';
import 'ranah_theme_system.dart';

class RanahSimulationController extends ChangeNotifier {
  static const start = LatLng(-0.401561, 100.407422);
  static const summit = LatLng(-0.381, 100.473);
  static const status = 'Level IV (Awas) · SIMULASI';
  static const address =
      'Batu Palano, Kec. Sungai Pua, Kab. Agam, Sumatera Barat';
  static const province = 'Sumatera Barat';
  String get locationLabel => simulatedUserPosition == start
      ? 'Titik Simulasi · Dalam Zona KRB Gunung Marapi'
      : 'Titik simulasi pilihan';
  static const alerts = [
    'Gunung Marapi Level IV (Awas) — Posisi awal di dalam zona KRB',
    'Peringatan Dini Cuaca & Sebaran Abu Vulkanik BMKG — Wilayah Sekitar Marapi',
  ];
  String get targetVolcanoName => 'Marapi';
  VoidCallback? openMap;
  bool _evacuationRequested = false;

  void requestEvacuation() {
    if (!isActive) return;
    _evacuationRequested = true;
    dismiss();
    openMap?.call();
  }

  bool takeEvacuationRequest() {
    final requested = _evacuationRequested;
    _evacuationRequested = false;
    return requested;
  }

  bool isActive = false;
  bool emergencyPopupDismissed = false;
  LatLng simulatedUserPosition = start;
  String simulatedAddress = address;

  double get simulatedDistanceToSummitKm =>
      const Distance().as(LengthUnit.Kilometer, simulatedUserPosition, summit);

  /// Immediate Level IV readiness card. The route and its outside-KRB end are
  /// practice only, so the card never claims the area is safe from ash.
  EruptionAssessment get simulatedAssessment => EruptionAssessment(
    kind: simulatedUserPosition == start
        ? EruptionAssessmentKind.mappedPotential
        : EruptionAssessmentKind.unknown,
    title: 'Gunung Marapi · Level IV (Awas) · SIMULASI',
    reason:
        'Jarak titik simulasi ke Gunung Marapi sekitar '
        '${simulatedDistanceToSummitKm.toStringAsFixed(1)} km dari puncak. '
        'Status Level IV ini hanya simulasi. Rute latihan di peta bukan jalur '
        'evakuasi resmi, dan paparan abu masih mungkin di luar KRB.',
  );
  bool matches(String name) =>
      const {'marapi', 'gunung marapi'}.contains(name.trim().toLowerCase());
  Map<String, dynamic> project(Map<String, dynamic> record) =>
      isActive && matches('${record['nama']}')
      ? {...record, 'status_aktivitas': status}
      : record;
  void toggle() => isActive ? endSimulation() : _reset(true);
  void endSimulation() => _reset(false);
  void _reset(bool active) {
    isActive = active;
    _evacuationRequested = false;
    simulatedUserPosition = start;
    simulatedAddress = address;
    emergencyPopupDismissed = false;
    notifyListeners();
  }

  void select(LatLng point) {
    if (!isActive || point == simulatedUserPosition) return;
    simulatedUserPosition = point;
    _evacuationRequested = false;
    // No geocoder on this path: keep a coordinate-accurate fallback address.
    simulatedAddress = point == start
        ? address
        : 'Titik simulasi ${point.latitude.toStringAsFixed(4)}, '
              '${point.longitude.toStringAsFixed(4)}';
    notifyListeners();
  }

  void dismiss() {
    emergencyPopupDismissed = true;
    notifyListeners();
  }
}

class RanahSimulationScope
    extends InheritedNotifier<RanahSimulationController> {
  const RanahSimulationScope({
    required RanahSimulationController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);
  static RanahSimulationController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<RanahSimulationScope>()
      ?.notifier;
}

class RanahGlobalSimulationHost extends StatefulWidget {
  const RanahGlobalSimulationHost({required this.child, super.key});
  final Widget child;
  @override
  State<RanahGlobalSimulationHost> createState() => _GlobalHostState();
}

class _GlobalHostState extends State<RanahGlobalSimulationHost> {
  final controller = RanahSimulationController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RanahSimulationScope(
    controller: controller,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        // MaterialApp.builder sits above the Navigator, so this layer has no
        // Overlay ancestor of its own. A local Overlay keeps Tooltip, SnackBar
        // and InkWell working without blocking the app underneath.
        Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (_) => _SimulationOverlay(controller: controller),
            ),
          ],
        ),
      ],
    ),
  );
}

class _SimulationOverlay extends StatelessWidget {
  const _SimulationOverlay({required this.controller});
  final RanahSimulationController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.isActive) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            MediaQuery.paddingOf(context).top + 76,
            12,
            0,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                RanahSimulationFloatingBanner(controller: controller),
                if (!controller.emergencyPopupDismissed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: EmergencySurface(
                      title: 'Gunung Marapi Level IV (Awas) & Peringatan BMKG',
                      body:
                          'Posisi awal latihan berada di dalam KRB Marapi. Lihat jalur untuk memeriksa titik simulasi melalui OSRM dan RANAH. Di luar KRB, paparan abu masih mungkin.',
                      meta: 'PVMBG · Level IV     BMKG · Peringatan Dini',
                      simulated: true,
                      onAction: controller.requestEvacuation,
                      onClose: controller.dismiss,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class RanahSimulationFloatingBanner extends StatelessWidget {
  const RanahSimulationFloatingBanner({required this.controller, super.key});
  final RanahSimulationController controller;
  @override
  Widget build(BuildContext context) => RanahGlassBentoCard(
    radius: 32,
    padding: EdgeInsets.zero,
    child: TextButton.icon(
      onPressed: () {
        controller.endSimulation();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Mode simulasi diakhiri · Kembali ke data aktual'),
          ),
        );
      },
      icon: Icon(Icons.circle, size: 9, color: context.ranah.eruption),
      label: Text(
        '${MediaQuery.sizeOf(context).width >= 800 ? 'MODE SIMULASI' : 'SIMULASI'} · Akhiri ×',
      ),
    ),
  );
}

class EmergencySurface extends StatelessWidget {
  const EmergencySurface({
    required this.title,
    required this.body,
    required this.meta,
    required this.onClose,
    this.simulated = false,
    this.onAction,
    super.key,
  });
  final String title, body, meta;
  final bool simulated;
  final VoidCallback onClose;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 260,
    ),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 6 * (1 - t)), child: child),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 400,
        maxHeight: MediaQuery.sizeOf(context).height * .55,
      ),
      child: SingleChildScrollView(
        child: Semantics(
          liveRegion: true,
          child: RanahGlassBentoCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${simulated ? 'SIMULASI · ' : ''}PERINGATAN DARURAT',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: context.ranah.eruptionText),
                      ),
                    ),
                    IconButton(
                      onPressed: onClose,
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(body),
                const SizedBox(height: 12),
                Text(meta, style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: onAction ?? onClose,
                  child: Text(
                    simulated ? 'Lihat Jalur Evakuasi' : 'Dimengerti',
                  ),
                ),
                if (simulated)
                  TextButton(onPressed: onClose, child: const Text('Tutup')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
