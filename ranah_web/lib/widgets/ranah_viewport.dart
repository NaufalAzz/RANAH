import 'package:flutter/material.dart';

import 'ranah_header.dart';

/// Keeps browser startup/restart metrics from collapsing the application canvas.
class RanahViewport extends StatefulWidget {
  const RanahViewport({required this.builder, super.key});

  final WidgetBuilder builder;

  @override
  State<RanahViewport> createState() => _RanahViewportState();
}

class _RanahViewportState extends State<RanahViewport> {
  Size? _lastUsableSize;

  bool _canLayout(Size size) {
    final chromeHeight = size.width < 600
        ? RanahHeader.compactHeight + RanahBottomNavigation.height
        : RanahHeader.wideHeight;
    return size.isFinite &&
        size.width >= kMinInteractiveDimension &&
        size.height >= chromeHeight + kMinInteractiveDimension;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final available = constraints.biggest;
      if (_canLayout(available)) _lastUsableSize = available;

      final display = View.of(context).display;
      final displaySize = display.size / display.devicePixelRatio;
      if (_lastUsableSize == null && _canLayout(displaySize)) {
        _lastUsableSize = displaySize;
      }
      final size = _lastUsableSize;
      // Some startup frames have no usable viewport or display metrics yet.
      // Mount the application once a real canvas is available, without inventing one.
      if (size == null) return const SizedBox.expand();
      return OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(size: size),
            child: Builder(builder: widget.builder),
          ),
        ),
      );
    },
  );
}
