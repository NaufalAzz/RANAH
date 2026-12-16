import 'package:flutter/material.dart';

import 'marapi_simulation.dart';
import 'voice_engine.dart';

/// Starts the app-wide exercise when a [MarapiSimulationScope] exists.
/// Without a host scope it opens a self-contained exercise page instead.
Future<void> showMarapiDrill(BuildContext context, {VoiceEngine? voice}) async {
  final controller = MarapiSimulationScope.maybeOf(context);
  if (!await confirmMarapiSimulation(context)) return;
  if (controller != null) {
    controller.start();
    return;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/simulasi-marapi'),
      builder: (_) => MarapiDrillPage(voice: voice),
    ),
  );
}

/// Standalone exercise page for hosts without an app-wide simulation scope.
class MarapiDrillPage extends StatefulWidget {
  const MarapiDrillPage({this.voice, super.key});

  final VoiceEngine? voice;

  @override
  State<MarapiDrillPage> createState() => _MarapiDrillPageState();
}

class _MarapiDrillPageState extends State<MarapiDrillPage> {
  final MarapiSimulation controller = MarapiSimulation();

  @override
  void initState() {
    super.initState();
    controller.addListener(_onChanged);
    controller.start();
  }

  void _onChanged() {
    if (!controller.isActive) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    controller.removeListener(_onChanged);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MarapiSimulationLayer(
        controller: controller,
        voice: widget.voice,
        keepChildWhileActive: true,
        child: const SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 72, 16, 16),
            child: Text('Ikuti langkah di bawah tanpa berpindah tempat.'),
          ),
        ),
      ),
    );
  }
}
