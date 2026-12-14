import 'package:flutter/material.dart';

import 'package:ranah_accessibility/ranah_accessibility.dart';

enum AppCardVariant {
  news,
  notification,
  contact,
  mitigationStep,
  information,
  menu,
}

/// Shared surface treatment for the app's distinct card roles with fluid tactile feedback.
/// The child layout stays with each feature so card contents remain specific.
class AppCardSurface extends StatefulWidget {
  const AppCardSurface({
    required this.variant,
    required this.child,
    this.onTap,
    this.padding = EdgeInsets.zero,
    this.accent,
    this.minimumHeight,
    this.showBorder = true,
    super.key,
  });

  final AppCardVariant variant;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final double? minimumHeight;
  final bool showBorder;

  @override
  State<AppCardSurface> createState() => _AppCardSurfaceState();
}

class _AppCardSurfaceState extends State<AppCardSurface> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap != null) setState(() => _isPressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (widget.onTap != null) setState(() => _isPressed = false);
  }

  void _handleTapCancel() {
    if (widget.onTap != null) setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final style = _styleFor(widget.variant, widget.accent, tokens);
    final radius = BorderRadius.circular(style.radius);
    final animationsDisabled = MediaQuery.of(context).disableAnimations;

    final content = Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: widget.minimumHeight ?? 0),
      decoration: BoxDecoration(
        borderRadius: radius,
        border: !widget.showBorder || style.borderColor == null
            ? null
            : Border.all(color: style.borderColor!, width: 1.0),
      ),
      padding: widget.padding,
      child: widget.variant == AppCardVariant.notification
          ? DefaultTextStyle.merge(
              style: TextStyle(color: tokens.textPrimary),
              child: widget.child,
            )
          : widget.child,
    );

    final card = Material(
      color: style.background,
      borderRadius: radius,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        borderRadius: radius,
        splashColor: (widget.accent ?? tokens.accent).withValues(alpha: 0.08),
        highlightColor: (widget.accent ?? tokens.accent).withValues(
          alpha: 0.04,
        ),
        child: content,
      ),
    );

    if (widget.variant == AppCardVariant.contact) return card;

    final lit = RanahGlassEdge(
      radius: style.radius,
      lit: _isPressed,
      child: card,
    );

    if (widget.onTap == null || animationsDisabled) {
      return lit;
    }

    return AnimatedScale(
      scale: _isPressed ? 0.988 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: lit,
    );
  }

  _AppCardStyle _styleFor(
    AppCardVariant variant,
    Color? accent,
    RanahThemeTokens tokens,
  ) => switch (variant) {
    AppCardVariant.news => _AppCardStyle(
      background: tokens.surface,
      radius: 3,
      borderColor: tokens.line,
    ),
    AppCardVariant.notification => _AppCardStyle(
      background: tokens.surface,
      radius: 3,
      borderColor: tokens.line,
    ),
    AppCardVariant.contact => _AppCardStyle(
      background: tokens.surface,
      radius: 12,
      borderColor: tokens.line,
    ),
    AppCardVariant.mitigationStep => _AppCardStyle(
      background: (accent ?? tokens.accent).withValues(alpha: 0.12),
      radius: 2,
      borderColor: (accent ?? tokens.accent).withValues(alpha: 0.36),
    ),
    AppCardVariant.information => _AppCardStyle(
      background: tokens.surfaceRaised,
      radius: 3,
      borderColor: tokens.line,
    ),
    AppCardVariant.menu => _AppCardStyle(
      background: tokens.surface,
      radius: 3,
      borderColor: tokens.line,
    ),
  };
}

class _AppCardStyle {
  const _AppCardStyle({
    required this.background,
    required this.radius,
    this.borderColor,
  });

  final Color background;
  final double radius;
  final Color? borderColor;
}
