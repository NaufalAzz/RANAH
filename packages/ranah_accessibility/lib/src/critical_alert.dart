import 'package:flutter/material.dart';

import 'marapi_simulation.dart';
import 'global_simulation.dart';

/// Severity as delivered by CAP, ranked. `minor` and `unknown` are shown last.
enum CriticalAlertSeverity { extreme, severe, moderate, minor, unknown }

CriticalAlertSeverity parseCriticalAlertSeverity(String? value) =>
    switch (value?.trim().toLowerCase()) {
      'extreme' => CriticalAlertSeverity.extreme,
      'severe' => CriticalAlertSeverity.severe,
      'moderate' => CriticalAlertSeverity.moderate,
      'minor' => CriticalAlertSeverity.minor,
      _ => CriticalAlertSeverity.unknown,
    };

/// A warning that has already passed server-side CAP validation.
class CriticalAlert {
  const CriticalAlert({
    required this.id,
    required this.title,
    required this.summary,
    required this.severity,
    this.source,
    this.sourceUrl,
    this.region,
    this.effectiveAt,
    this.expiresAt,
  });

  /// Server `sumber_id`: source + incident + revision already hashed by the API.
  final String id;
  final String title;
  final String summary;
  final CriticalAlertSeverity severity;
  final String? source;
  final String? sourceUrl;
  final String? region;
  final DateTime? effectiveAt;
  final DateTime? expiresAt;
}

/// Decides which single real warning may interrupt the app.
///
/// Only warnings that are currently valid and not yet acknowledged qualify, so
/// returning to the app never reopens the same message. Exercises never pass
/// through this manager.
class CriticalAlertManager extends ChangeNotifier {
  CriticalAlert? _current;
  final Map<String, CriticalAlert> _acknowledged = <String, CriticalAlert>{};

  CriticalAlert? get current => _current;

  bool get hasPending => _current != null;

  bool isAcknowledged(String id) => _acknowledged.containsKey(id);

  /// Keeps the bell badge static while a read warning is still in effect.
  CriticalAlert? acknowledgedStillActive(DateTime now) {
    for (final alert in _acknowledged.values) {
      final expiresAt = alert.expiresAt;
      if (expiresAt == null || expiresAt.isAfter(now)) return alert;
    }
    return null;
  }

  /// Picks the highest-ranked unacknowledged warning; the rest wait.
  void consider(Iterable<CriticalAlert> candidates, {required DateTime now}) {
    CriticalAlert? best;
    for (final alert in candidates) {
      if (_acknowledged.containsKey(alert.id)) continue;
      final expiresAt = alert.expiresAt;
      if (expiresAt != null && !expiresAt.isAfter(now)) continue;
      final effectiveAt = alert.effectiveAt;
      if (effectiveAt != null && effectiveAt.isAfter(now)) continue;
      if (best == null || _rank(alert) > _rank(best)) best = alert;
    }
    if (best == null || best.id == _current?.id) return;
    // shortcut: acknowledged warnings are remembered per session only; add
    // persistence if the API starts re-sending warnings long after they end.
    _current = best;
    notifyListeners();
  }

  void acknowledge() {
    final current = _current;
    if (current == null) return;
    _acknowledged[current.id] = current;
    _current = null;
    notifyListeners();
  }

  void dismissForExercise() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  /// Reopens the warning the resident already read but that is still valid.
  void reopen() {
    final alert = acknowledgedStillActive(DateTime.now());
    if (alert == null || _current?.id == alert.id) return;
    _current = alert;
    notifyListeners();
  }

  int _rank(CriticalAlert alert) => switch (alert.severity) {
    CriticalAlertSeverity.extreme => 4,
    CriticalAlertSeverity.severe => 3,
    CriticalAlertSeverity.moderate => 2,
    CriticalAlertSeverity.minor => 1,
    CriticalAlertSeverity.unknown => 0,
  };
}

class CriticalAlertScope extends InheritedNotifier<CriticalAlertManager> {
  const CriticalAlertScope({
    required CriticalAlertManager manager,
    required super.child,
    super.key,
  }) : super(notifier: manager);

  static CriticalAlertManager? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CriticalAlertScope>()
      ?.notifier;
}

/// One modal at a time, drawn above navigation, below the exercise layer.
class CriticalAlertLayer extends StatefulWidget {
  const CriticalAlertLayer({
    required this.manager,
    required this.child,
    super.key,
  });

  final CriticalAlertManager manager;
  final Widget child;

  @override
  State<CriticalAlertLayer> createState() => _CriticalAlertLayerState();
}

class _CriticalAlertLayerState extends State<CriticalAlertLayer> {
  @override
  void initState() {
    super.initState();
    widget.manager.addListener(_closeExercise);
  }

  @override
  void didUpdateWidget(covariant CriticalAlertLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manager != widget.manager) {
      oldWidget.manager.removeListener(_closeExercise);
      widget.manager.addListener(_closeExercise);
    }
  }

  @override
  void dispose() {
    widget.manager.removeListener(_closeExercise);
    super.dispose();
  }

  /// A real warning preempts the exercise, and the exercise never resumes.
  void _closeExercise() {
    if (!mounted || widget.manager.current == null) return;
    MarapiSimulationScope.maybeOf(context)?.end();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.manager,
      builder: (context, _) {
        final alert = widget.manager.current;
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (alert != null)
              Positioned.fill(
                child: _CriticalAlertDialog(
                  alert: alert,
                  onAcknowledge: widget.manager.acknowledge,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CriticalAlertDialog extends StatelessWidget {
  const _CriticalAlertDialog({
    required this.alert,
    required this.onAcknowledge,
  });

  final CriticalAlert alert;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 800;
    final card = EmergencySurface(
      title: alert.title,
      body: alert.summary,
      meta: [alert.source, alert.region].whereType<String>().join(' · '),
      onClose: onAcknowledge,
    );
    return SafeArea(
      child: Stack(
        children: [
          if (!desktop)
            const ModalBarrier(color: Colors.black38, dismissible: false),
          Align(
            alignment: desktop ? Alignment.topRight : Alignment.center,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, desktop ? 132 : 16, 16, 16),
              child: Material(type: MaterialType.transparency, child: card),
            ),
          ),
        ],
      ),
    );
  }
}
