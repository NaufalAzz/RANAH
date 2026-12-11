import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';
import 'ranah_visuals.dart';

/// Canonical RANAH page banner: tonal surface, rounded-square icon badge,
/// eyebrow / title / subtitle stack, and optional trailing actions.
///
/// Topographic contours are painted in a narrow band hugging the right edge,
/// never across the page body.
class RanahFeatureHeader extends StatelessWidget {
  const RanahFeatureHeader({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.accent,
    this.actions = const [],
    this.minHeight = 0,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    this.topInset = EdgeInsets.zero,
    this.iconSize = 44,
    this.iconGap = 14,
    this.eyebrowStyle,
    this.titleStyle,
    this.subtitleStyle,
    this.background,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.border,
    this.showContours = true,
    this.compact = false,
    super.key,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String subtitle;

  /// Per-feature tint for the badge and eyebrow. Defaults to `tokens.accent`.
  final Color? accent;
  final List<Widget> actions;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  /// Extra top padding for banners that sit under the status bar.
  final EdgeInsets topInset;
  final double iconSize;
  final double iconGap;
  final TextStyle? eyebrowStyle;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final Color? background;
  final BorderRadius borderRadius;
  final BoxBorder? border;
  final bool showContours;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final ink = accent ?? tokens.accent;
    final radius = borderRadius;
    final decoration = BoxDecoration(
      color: background ?? tokens.surface,
      borderRadius: radius,
      border:
          border ??
          (radius == BorderRadius.zero
              ? Border(bottom: BorderSide(color: tokens.line))
              : Border.all(color: tokens.line)),
    );
    final contours = Positioned.fill(
      child: FractionallySizedBox(
        alignment: Alignment.centerRight,
        widthFactor: compact ? .3 : .27,
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: RanahContours(color: tokens.contourColor),
          ),
        ),
      ),
    );
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      clipBehavior: Clip.antiAlias,
      decoration: decoration,
      child: Stack(
        children: [
          if (showContours) contours,
          Padding(
            padding: topInset.add(padding),
            child: Row(
              children: [
                Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: tokens.blend(.12, .16)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ink.withValues(alpha: tokens.blend(.26, .32)),
                    ),
                  ),
                  child: Icon(icon, size: iconSize * .52, color: ink),
                ),
                SizedBox(width: iconGap),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            eyebrowStyle ??
                            TextStyle(
                              color: ink,
                              fontSize: compact ? 10.5 : 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: compact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            titleStyle ??
                            TextStyle(
                              color: tokens.textPrimary,
                              fontSize: compact ? 19 : 22,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.4,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            subtitleStyle ??
                            TextStyle(
                              color: tokens.textSecondary,
                              fontSize: compact ? 12 : 13,
                              height: compact ? 1.35 : 1.4,
                            ),
                      ),
                    ],
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  SizedBox(width: compact ? 4 : 12),
                  Wrap(
                    spacing: compact ? 0 : 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ghost action for banner trailing slots (back, refresh, secondary links).
class RanahHeaderAction extends StatelessWidget {
  const RanahHeaderAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.accent,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: accent ?? tokens.textSecondary,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
