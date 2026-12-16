import 'dart:async';

import 'package:flutter/material.dart';

import 'voice_engine.dart';

const marapiSimulationBanner = 'SIMULASI • Marapi Level IV (Awas)';
const marapiSimulationDisclaimer = 'SIMULASI • bukan peringatan resmi';

/// Fictional Marapi exercise state. It never reads real warnings or location.
class MarapiSimulation extends ChangeNotifier {
  static const messages = [
    'Di lokasi contoh, petugas dalam skenario meminta warga mengungsi. Latihan dapat diikuti dari tempat Anda.',
    'Buka kembali peringatan melalui lonceng RANAH. Tekan Dimengerti setelah membacanya.',
    'Ikuti penanda di jalur latihan yang dimulai di dalam KRB contoh.',
    'Penanda mencapai batas KRB contoh. Pilih Langkah berikutnya untuk melintasi batas.',
    'Latihan selesai. Penanda berada di luar KRB contoh, tetapi masih bisa terpapar abu vulkanik dalam skenario ini. Jalur rekaan ini bukan jalur evakuasi dan titik akhirnya bukan penanda tempat aman.',
  ];

  bool _active = false;
  bool _alertOpen = false;
  int _step = 0;

  bool get isActive => _active;
  bool get alertOpen => _active && _alertOpen;
  int get step => _step;
  String get message => messages[_step];
  bool get isFinished => _active && _step == messages.length - 1;
  String get positionLabel => _step < 3
      ? 'di dalam KRB contoh'
      : _step == 3
      ? 'di batas KRB contoh'
      : 'di luar KRB contoh';

  void start() {
    if (_active) return;
    _active = true;
    _alertOpen = true;
    _step = 0;
    notifyListeners();
  }

  void acknowledge() {
    if (!_active || !_alertOpen) return;
    _alertOpen = false;
    notifyListeners();
  }

  void openAlert() {
    if (!_active) return;
    _alertOpen = true;
    notifyListeners();
  }

  void goToStep(int step) {
    if (!_active) return;
    _step = step.clamp(0, messages.length - 1);
    notifyListeners();
  }

  void next() => goToStep(_step + 1);

  void previous() => goToStep(_step - 1);

  void replay() => goToStep(0);

  void end() {
    if (!_active) return;
    _active = false;
    _alertOpen = false;
    _step = 0;
    notifyListeners();
  }
}

class MarapiSimulationScope extends InheritedNotifier<MarapiSimulation> {
  const MarapiSimulationScope({
    required MarapiSimulation controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static MarapiSimulation? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MarapiSimulationScope>()
      ?.notifier;
}

/// Confirmation before the whole app switches into the fictional exercise.
Future<bool> confirmMarapiSimulation(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: const Text('Mulai simulasi erupsi Marapi?'),
      content: const Text(
        'Latihan dapat diikuti dari mana saja. Level IV dan perintah mengungsi adalah rekaan. '
        'Selama latihan, RANAH tidak memantau peringatan nyata dan tidak memakai lokasi Anda.',
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Mulai simulasi'),
        ),
      ],
    ),
  );
  return confirmed == true && context.mounted;
}

/// App-wide simulation chrome: banner, exit control, alert modal and steps.
class MarapiSimulationLayer extends StatefulWidget {
  const MarapiSimulationLayer({
    required this.controller,
    required this.child,
    this.voice,
    this.keepChildWhileActive = false,
    this.showBar = true,
    super.key,
  });

  final MarapiSimulation controller;
  final Widget child;
  final VoiceEngine? voice;

  /// True only when the child is the exercise itself, not a live app page.
  final bool keepChildWhileActive;

  /// False where the host app already shows the banner and exit control.
  final bool showBar;

  @override
  State<MarapiSimulationLayer> createState() => _MarapiSimulationLayerState();
}

class _MarapiSimulationLayerState extends State<MarapiSimulationLayer> {
  int? _spokenStep;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    if (widget.controller.isActive && !widget.controller.alertOpen) {
      _announce();
    }
  }

  @override
  void didUpdateWidget(covariant MarapiSimulationLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  void _onChanged() {
    if (!mounted) return;
    final controller = widget.controller;
    if (controller.isActive && !controller.alertOpen) {
      _announce();
    } else {
      _spokenStep = null;
      unawaited(widget.voice?.stopSpeaking().catchError((Object _) {}));
    }
    setState(() {});
  }

  void _announce() {
    final controller = widget.controller;
    if (_spokenStep == controller.step) return;
    _spokenStep = controller.step;
    unawaited(
      (widget.voice ?? DeviceVoiceEngine())
          .speak('Simulasi. ${controller.message}')
          .catchError((Object _) {}),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    unawaited(widget.voice?.stopSpeaking().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Keep app-wide mode mounted, but never build live pages underneath it.
        controller.isActive && !widget.keepChildWhileActive
            ? const SizedBox.expand()
            : widget.child,
        if (controller.isActive && !controller.alertOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: _SimulationSteps(controller: controller),
            ),
          ),
        if (controller.alertOpen)
          Positioned.fill(child: _SimulationAlert(controller: controller)),
        if (controller.isActive && widget.showBar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: _SimulationBar(controller: controller),
            ),
          ),
      ],
    );
  }
}

class _SimulationBar extends StatelessWidget {
  const _SimulationBar({required this.controller});

  final MarapiSimulation controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      color: colors.surface,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  marapiSimulationBanner,
                  style: TextStyle(
                    color: colors.error,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  marapiSimulationDisclaimer,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: controller.end,
            child: const Text('Akhiri simulasi'),
          ),
        ],
      ),
    );
  }
}

/// Real data is hidden while the exercise runs, so nothing here can be
/// mistaken for a live warning.
class MarapiSimulationNotice extends StatelessWidget {
  const MarapiSimulationNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final controller = MarapiSimulationScope.maybeOf(context);
    return ColoredBox(
      color: colors.surface,
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: controller.end,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Akhiri simulasi'),
                    ),
                  ),
                Icon(Icons.school_outlined, color: colors.primary, size: 40),
                const SizedBox(height: 12),
                Text(
                  marapiSimulationBanner,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.error,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Data peringatan, berita, lokasi, dan kontak nyata tidak ditampilkan selama latihan. '
                  'Ikuti langkah di bawah, lalu akhiri simulasi untuk kembali.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SimulationAlert extends StatelessWidget {
  const _SimulationAlert({required this.controller});

  final MarapiSimulation controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        marapiSimulationBanner,
                        style: TextStyle(
                          color: colors.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        marapiSimulationDisclaimer,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Peringatan contoh. Petugas dalam skenario meminta warga di lokasi contoh mengungsi.',
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Anda tidak perlu berjalan, menyalakan lokasi, atau menghubungi siapa pun.',
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          autofocus: true,
                          onPressed: controller.acknowledge,
                          child: const Text('Dimengerti'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SimulationSteps extends StatelessWidget {
  const _SimulationSteps({required this.controller});

  final MarapiSimulation controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final last = controller.step == MarapiSimulation.messages.length - 1;
    return Material(
      color: colors.surface,
      elevation: 6,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.55,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MarapiSimulationSchematic(
                step: controller.step,
                positionLabel: controller.positionLabel,
              ),
              const SizedBox(height: 8),
              Text(
                'Langkah ${controller.step + 1} dari ${MarapiSimulation.messages.length}',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
              Text(controller.message),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (!last)
                    FilledButton(
                      onPressed: controller.next,
                      child: const Text('Langkah berikutnya'),
                    ),
                  if (controller.step > 0) ...[
                    TextButton(
                      onPressed: controller.previous,
                      child: const Text('Sebelumnya'),
                    ),
                    TextButton(
                      onPressed: controller.replay,
                      child: const Text('Ulangi'),
                    ),
                  ],
                  TextButton(
                    onPressed: controller.openAlert,
                    child: const Text('Buka peringatan'),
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

/// Abstract exercise diagram. It carries no coordinates, roads or distances.
class MarapiSimulationSchematic extends StatelessWidget {
  const MarapiSimulationSchematic({
    required this.step,
    required this.positionLabel,
    super.key,
  });

  final int step;
  final String positionLabel;

  static const _boundary = .65;
  static const _route = [
    Offset(.13, .72),
    Offset(.38, .40),
    Offset(_boundary, .58),
    Offset(.89, .30),
  ];
  static const _stops = [0.0, 0.0, 1.0, 2.0, 3.0];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Skema latihan • bukan peta jalan'),
        const SizedBox(height: 4),
        const Row(
          children: [
            Expanded(flex: 65, child: Text('KRB contoh')),
            Expanded(flex: 35, child: Text('Luar KRB contoh')),
          ],
        ),
        Semantics(
          label: 'Simulasi. Penanda $positionLabel',
          child: SizedBox(
            width: double.infinity,
            height: 72,
            child: TweenAnimationBuilder<double>(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 350),
              tween: Tween(end: _stops[step.clamp(0, _stops.length - 1)]),
              builder: (context, progress, child) =>
                  CustomPaint(painter: _PracticeRoutePainter(colors, progress)),
            ),
          ),
        ),
      ],
    );
  }
}

class _PracticeRoutePainter extends CustomPainter {
  const _PracticeRoutePainter(this.colors, this.progress);

  final ColorScheme colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final right = size.width * MarapiSimulationSchematic._boundary;
    final zone = Rect.fromLTRB(0, 0, right, size.height);
    canvas.drawRect(zone, Paint()..color = colors.secondaryContainer);
    canvas.drawLine(
      zone.topRight,
      zone.bottomRight,
      Paint()..color = colors.outline,
    );

    final points = [
      for (final point in MarapiSimulationSchematic._route)
        Offset(point.dx * size.width, point.dy * size.height),
    ];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in [points.first, points.last]) {
      canvas.drawCircle(point, 5, Paint()..color = colors.primary);
      canvas.drawCircle(point, 3, Paint()..color = colors.surface);
    }

    final segment = progress.floor().clamp(0, points.length - 2);
    final marker = Offset.lerp(
      points[segment],
      points[segment + 1],
      progress - segment,
    )!;
    canvas.drawCircle(marker, 10, Paint()..color = colors.surface);
    canvas.drawCircle(marker, 7, Paint()..color = colors.primary);
  }

  @override
  bool shouldRepaint(_PracticeRoutePainter oldDelegate) =>
      colors != oldDelegate.colors || progress != oldDelegate.progress;
}

/// Exclamation over the bell: pulsing until acknowledged, then static.
class AlertBellBadge extends StatefulWidget {
  const AlertBellBadge({
    required this.alertOpen,
    required this.child,
    super.key,
  });

  final bool alertOpen;
  final Widget child;

  @override
  State<AlertBellBadge> createState() => _AlertBellBadgeState();
}

class _AlertBellBadgeState extends State<AlertBellBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant AlertBellBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate =
        widget.alertOpen && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned(
          right: -3,
          top: -3,
          // Decorative only: it must never swallow the bell's tap target.
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: FadeTransition(
                opacity: _controller.drive(Tween(begin: 0.55, end: 1)),
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.error,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    '!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
