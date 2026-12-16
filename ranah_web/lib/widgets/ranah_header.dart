import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/ranah_theme.dart';

enum RanahDestination { home, map, voice, news, menu }

class RanahBackButton extends StatelessWidget {
  const RanahBackButton({
    required this.onPressed,
    this.label = 'Kembali',
    super.key,
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahTooltip(
      message: label,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_back_rounded, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(tokens.textPrimary),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)
                ? tokens.surfaceRaised
                : tokens.surface,
          ),
          overlayColor: WidgetStatePropertyAll(tokens.accentSoft),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
          side: WidgetStatePropertyAll(BorderSide(color: tokens.line)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RanahRadii.sm),
            ),
          ),
        ),
      ),
    );
  }
}

class RanahHeader extends StatelessWidget {
  static const wideHeight = 64.0;
  static const compactHeight = 72.0;

  const RanahHeader({
    required this.selected,
    required this.onSelect,
    required this.onNotifications,
    this.menuLink,
    this.notificationCount = 0,
    this.notificationsOpen = false,
    this.overlay = false,
    super.key,
  });

  final RanahDestination? selected;
  final ValueChanged<RanahDestination> onSelect;
  final VoidCallback onNotifications;
  final LayerLink? menuLink;
  final int notificationCount;
  final bool notificationsOpen;

  /// Floats the header over the immersive hero with light-on-photograph type.
  final bool overlay;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: overlay ? 0 : 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          builder: (context, opacity, _) {
            final photoInk = (1 - opacity) * tokens.darkProgress;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.headerBg.withValues(alpha: opacity),
                border: Border(
                  bottom: BorderSide(
                    color: tokens.line.withValues(
                      alpha: tokens.line.a * opacity,
                    ),
                  ),
                ),
              ),
              child: compact
                  ? _buildCompact(context, constraints.maxWidth, photoInk)
                  : _buildWide(context, constraints.maxWidth, photoInk),
            );
          },
        );
      },
    );
  }

  Widget _buildWide(BuildContext context, double width, double photoInk) {
    final tokens = context.ranah;
    final tight = width < 900;
    return SizedBox(
      height: wideHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: tight ? 16 : 28),
        child: Row(
          children: [
            const _Brand(),
            if (!tight) ...[
              const SizedBox(width: RanahSpacing.sm),
              SizedBox(
                width: width >= 1200 ? 208 : 176,
                height: wideHeight,
                child: _BrandLabel(photoInk: photoInk),
              ),
            ],
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final destination in RanahDestination.values)
                    Flexible(
                      child: _NavigationButton(
                        destination: destination,
                        selected: selected == destination,
                        onPressed: () => onSelect(destination),
                        compact: tight,
                        stacked: tight,
                        menuLink: menuLink,
                        photoInk: photoInk,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: RanahSpacing.sm),
            Container(
              width: 1,
              height: 22,
              color: Color.lerp(tokens.line, const Color(0x40FFFFFF), photoInk),
            ),
            SizedBox(width: tight ? 6 : RanahSpacing.md),
            RanahTextSizeButton(photoInk: photoInk),
            RanahThemeToggle(compact: true, photoInk: photoInk),
            const SizedBox(width: 4),
            SizedBox(
              width: 48,
              child: _NotificationButton(
                onPressed: onNotifications,
                count: notificationCount,
                selected: notificationsOpen,
                photoInk: photoInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context, double width, double photoInk) {
    final contentWidth = math.max(width - RanahSpacing.sm * 2, 190.0);
    return SizedBox(
      height: compactHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.sm),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: contentWidth,
            child: Row(
              children: [
                const RanahBrandMark(size: 29),
                const SizedBox(width: RanahSpacing.sm),
                Expanded(child: _BrandLabel(compact: true, photoInk: photoInk)),
                RanahTextSizeButton(photoInk: photoInk),
                RanahThemeToggle(compact: true, photoInk: photoInk),
                _NotificationButton(
                  onPressed: onNotifications,
                  count: notificationCount,
                  selected: notificationsOpen,
                  photoInk: photoInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RanahBottomNavigation extends StatelessWidget {
  static const height = 68.0;

  const RanahBottomNavigation({
    required this.selected,
    required this.onSelect,
    this.menuLink,
    super.key,
  });

  final RanahDestination? selected;
  final ValueChanged<RanahDestination> onSelect;
  final LayerLink? menuLink;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.headerBg,
          border: Border(top: BorderSide(color: tokens.line)),
        ),
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth = math.max(constraints.maxWidth, 240.0);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: contentWidth,
                  child: Row(
                    children: [
                      for (final destination in RanahDestination.values)
                        Expanded(
                          child: _NavigationButton(
                            destination: destination,
                            selected: selected == destination,
                            compact: true,
                            stacked: true,
                            bottomBar: true,
                            menuLink: menuLink,
                            onPressed: () => onSelect(destination),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class RanahBrandMark extends StatelessWidget {
  const RanahBrandMark({this.size = 40, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(RanahRadii.sm),
      child: Image.asset(
        'assets/images/brand_mark.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        semanticLabel: 'Logo RANAH',
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => const RanahBrandMark(size: 38);
}

class _BrandLabel extends StatelessWidget {
  const _BrandLabel({this.compact = false, this.photoInk = 0});

  final bool compact;
  final double photoInk;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 0 : 4,
        vertical: compact ? 3 : 5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'RANAH',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Color.lerp(tokens.textPrimary, Colors.white, photoInk),
              fontSize: compact ? 14 : 16,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8,
            ),
          ),
          Text(
            'Informasi bencana dan evakuasi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Color.lerp(
                tokens.textSecondary,
                const Color(0xCCFFFFFF),
                photoInk,
              ),
              fontSize: compact ? 9 : 10,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationButton extends StatefulWidget {
  const _NavigationButton({
    required this.destination,
    required this.selected,
    required this.onPressed,
    this.compact = false,
    this.stacked = false,
    this.bottomBar = false,
    this.menuLink,
    this.photoInk = 0,
  });

  final RanahDestination destination;
  final bool selected;
  final VoidCallback onPressed;
  final bool compact;
  final bool stacked;
  final bool bottomBar;
  final LayerLink? menuLink;
  final double photoInk;

  @override
  State<_NavigationButton> createState() => _NavigationButtonState();
}

class _NavigationButtonState extends State<_NavigationButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final (label, icon) = switch (widget.destination) {
      RanahDestination.home => ('Home', Icons.home_rounded),
      RanahDestination.map => ('Peta', Icons.map_rounded),
      RanahDestination.voice => ('Suara', Icons.mic_rounded),
      RanahDestination.news => ('Berita', Icons.article_rounded),
      RanahDestination.menu => ('Menu', Icons.menu_rounded),
    };
    final active = widget.selected || _hovered;
    final photoInk = widget.photoInk;
    final activeColor = Color.lerp(tokens.textPrimary, Colors.white, photoInk);
    final idleColor = Color.lerp(
      tokens.textMuted,
      const Color(0xCCFFFFFF),
      photoInk,
    );
    final iconColor = Color.lerp(
      active ? tokens.accent : tokens.textMuted,
      active ? Colors.white : const Color(0xE6FFFFFF),
      photoInk,
    );
    final button = Semantics(
      key: ValueKey('ranah-nav-${widget.destination.name}'),
      button: true,
      selected: widget.selected,
      label: label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: widget.onPressed,
          borderRadius: BorderRadius.circular(2),
          hoverColor: Colors.transparent,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 2 : 13,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  if (widget.bottomBar &&
                      widget.destination == RanahDestination.voice) ...[
                    const RanahVoiceNavIcon(size: 36),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: tokens.textPrimary),
                    ),
                  ] else if (widget.stacked)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: iconColor),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: active ? activeColor : idleColor,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: iconColor),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: active ? activeColor : idleColor,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              letterSpacing: .1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const Spacer(),
                  AnimatedContainer(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    height: 2,
                    width: widget.selected ? 22 : (_hovered ? 10 : 0),
                    color: tokens.accentWarm,
                  ),
                  SizedBox(height: widget.bottomBar ? 2 : 14),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.destination == RanahDestination.menu &&
        widget.menuLink != null) {
      return CompositedTransformTarget(link: widget.menuLink!, child: button);
    }
    return widget.destination == RanahDestination.voice
        ? RanahTooltip(
            message: 'Buka fitur dengan suara. Misalnya, ucapkan “peta” atau “panduan”.',
            child: button,
          )
        : button;
  }
}

Widget _simulationBell(BuildContext context, Widget child) {
  final simulation = RanahSimulationScope.maybeOf(context);
  if (simulation != null && simulation.isActive) {
    return AlertBellBadge(
      alertOpen: !simulation.emergencyPopupDismissed,
      child: child,
    );
  }
  final alerts = CriticalAlertScope.maybeOf(context);
  // Pulsing while a real warning waits, static once it is acknowledged.
  final pulsing = alerts?.hasPending ?? false;
  final acknowledged = alerts?.acknowledgedStillActive(DateTime.now()) != null;
  if (!pulsing && !acknowledged) return child;
  return AlertBellBadge(alertOpen: pulsing, child: child);
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({
    required this.onPressed,
    required this.count,
    required this.selected,
    this.photoInk = 0,
  });

  final VoidCallback onPressed;
  final int count;
  final bool selected;
  final double photoInk;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final simulation = RanahSimulationScope.maybeOf(context);
    final simulating = simulation?.isActive ?? false;
    final label = simulating
        ? 'Buka peringatan simulasi'
        : count == 0
        ? 'Info BMKG'
        : '$count gempa tercatat di Info BMKG';
    return RanahTooltip(
      message: label,
      child: IconButton(
        onPressed: onPressed,
        isSelected: selected,
        style: ranahHeaderActionStyle(
          context,
          photoInk: photoInk,
          selected: selected,
        ),
        icon: _simulationBell(
          context,
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(Icons.notifications_none_rounded, semanticLabel: label),
              if (count > 0)
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tokens.eruption,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
