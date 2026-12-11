import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Tonal bento surface with an iOS-style specular glass rim.
///
/// The rim and inner sheen are painted, never blurred, so the card stays a
/// single cheap layer at 60 FPS on Android and Flutter Web.
class RanahGlassBentoCard extends StatefulWidget {
  const RanahGlassBentoCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.radius = 18,
    this.translucent = false,
    this.background,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Lets a living sky show through the tonal fill.
  final bool translucent;
  final Color? background;
  final String? semanticLabel;

  @override
  State<RanahGlassBentoCard> createState() => _RanahGlassBentoCardState();
}

/// Paints the iOS specular glass rim over any rounded child, without blur.
///
/// Shared so a house card primitive (e.g. a page's own surface widget) can
/// wear the same lit edge as [RanahGlassBentoCard].
class RanahGlassEdge extends StatelessWidget {
  const RanahGlassEdge({
    required this.child,
    this.radius = 18,
    this.lit = false,
    super.key,
  });

  final Widget child;
  final double radius;
  final bool lit;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _SpecularRim(
      tokens: context.ranah,
      radius: radius,
      lit: lit,
    ),
    child: child,
  );
}

class _RanahGlassBentoCardState extends State<RanahGlassBentoCard> {
  bool _active = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(widget.radius);
    final fill =
        widget.background ??
        (widget.translucent
            ? tokens.blendColor(
                RanahThemeTokens.light.surface.withValues(alpha: .38),
                RanahThemeTokens.dark.surface.withValues(alpha: .18),
              )
            : tokens.blendColor(
                RanahThemeTokens.light.surface.withValues(alpha: .92),
                RanahThemeTokens.dark.surfaceRaised.withValues(alpha: .84),
              ));
    final body = RanahGlassEdge(
      radius: widget.radius,
      lit: _active || _hovered,
      child: Padding(padding: widget.padding, child: widget.child),
    );
    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      child: MouseRegion(
        cursor: widget.onTap == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        onEnter: widget.onTap == null
            ? null
            : (_) => setState(() => _hovered = true),
        onExit: widget.onTap == null
            ? null
            : (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _active && !reduced ? .985 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Material(
            animationDuration: Duration.zero,
            color: fill,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: widget.onTap == null
                  ? null
                  : (value) => setState(() => _active = value),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularRim extends CustomPainter {
  const _SpecularRim({
    required this.tokens,
    required this.radius,
    required this.lit,
  });

  final RanahThemeTokens tokens;
  final double radius;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(.6),
      Radius.circular(radius),
    );
    final highlight = tokens.blendColor(Colors.white, const Color(0xFFD2EEFF));
    final lift = lit ? .12 : 0.0;

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          highlight.withValues(alpha: tokens.blend(.88, .48) + lift),
          tokens.line.withValues(alpha: tokens.blend(.7, .5)),
          tokens.lineStrong.withValues(alpha: tokens.blend(.36, .24)),
        ],
        stops: const [0, .42, 1],
      ).createShader(rect);
    canvas.drawRRect(rrect, stroke);

    // Razor-thin top sheen: the lit lip of a glass edge, no blur.
    final sheenHeight = (size.height * .22).clamp(10.0, 22.0);
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, sheenHeight),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: tokens.blend(.32, .06) + lift * .2),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, sheenHeight)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpecularRim oldDelegate) =>
      oldDelegate.lit != lit ||
      oldDelegate.radius != radius ||
      oldDelegate.tokens != tokens;
}
