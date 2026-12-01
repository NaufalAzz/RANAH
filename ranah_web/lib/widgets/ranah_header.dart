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
  Widget build(BuildContext context) => RanahTooltip(
    message: label,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.arrow_back_rounded, size: 18),
      label: Text(
        label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(Colors.white),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)
              ? const Color(0xFF285987)
              : RanahColors.cardBlue,
        ),
        overlayColor: const WidgetStatePropertyAll(Color(0x2228B9D8)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        tapTargetSize: MaterialTapTargetSize.padded,
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0xFF6BA5C4), width: 1),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RanahRadii.sm),
          ),
        ),
      ),
    ),
  );
}

class RanahHeader extends StatelessWidget {
  static const wideHeight = 64.0;
  static const compactHeight = 72.0;

  const RanahHeader({
    required this.selected,
    required this.onSelect,
    required this.onNotifications,
    this.notificationCount = 0,
    this.notificationsOpen = false,
    super.key,
  });

  final RanahDestination? selected;
  final ValueChanged<RanahDestination> onSelect;
  final VoidCallback onNotifications;
  final int notificationCount;
  final bool notificationsOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [RanahColors.headerStart, RanahColors.headerEnd],
            ),
          ),
          child: compact
              ? _buildCompact(context, constraints.maxWidth)
              : _buildWide(context, constraints.maxWidth),
        );
      },
    );
  }

  Widget _buildWide(BuildContext context, double width) {
    final navWidth = width < 760 ? 64.0 : 72.0;
    return SizedBox(
      height: wideHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.lg),
        child: Row(
          children: [
            _Brand(),
            const SizedBox(width: RanahSpacing.md),
            SizedBox(
              width: width < 760 ? 180 : 220,
              height: 64,
              child: const _BrandLabel(),
            ),
            const Spacer(),
            for (final destination in RanahDestination.values)
              SizedBox(
                width: navWidth,
                child: _NavigationButton(
                  destination: destination,
                  selected: selected == destination,
                  onPressed: () => onSelect(destination),
                ),
              ),
            SizedBox(
              width: 48,
              child: _NotificationButton(
                onPressed: onNotifications,
                count: notificationCount,
                selected: notificationsOpen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context, double width) {
    const notificationWidth = 48.0;
    const brandWidth = 29.0;
    const brandGap = RanahSpacing.sm;
    final contentWidth = math.max(width - 14, 135.0);
    final labelWidth =
        (contentWidth - brandWidth - brandGap - notificationWidth)
            .clamp(0.0, 240.0)
            .toDouble();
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
                SizedBox(
                  width: labelWidth,
                  height: 56,
                  child: const _BrandLabel(compact: true),
                ),
                const Spacer(),
                SizedBox(
                  width: notificationWidth,
                  child: _NotificationButton(
                    onPressed: onNotifications,
                    count: notificationCount,
                    selected: notificationsOpen,
                    compact: true,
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

class RanahBottomNavigation extends StatelessWidget {
  static const height = 68.0;

  const RanahBottomNavigation({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final RanahDestination? selected;
  final ValueChanged<RanahDestination> onSelect;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [RanahColors.headerEnd, RanahColors.headerStart],
        ),
        border: Border(top: BorderSide(color: Color(0x336E6594))),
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
  const _BrandLabel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF061D3B),
        borderRadius: BorderRadius.circular(RanahRadii.sm),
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
              color: Colors.white,
              fontSize: compact ? 14 : 16,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'Aplikasi Informasi Bencana dan Evakuasi',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 9 : 10,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.destination,
    required this.selected,
    required this.onPressed,
    this.compact = false,
  });

  final RanahDestination destination;
  final bool selected;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (destination) {
      RanahDestination.home => ('Home', Icons.home_rounded),
      RanahDestination.map => ('Peta', Icons.map_rounded),
      RanahDestination.voice => ('Suara', Icons.mic_rounded),
      RanahDestination.news => ('Berita', Icons.article_rounded),
      RanahDestination.menu => ('Menu', Icons.menu_rounded),
    };
    final button = Semantics(
      key: ValueKey('ranah-nav-${destination.name}'),
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        child: SizedBox(
          height: compact ? 68 : 60,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 2 : 7,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF254457)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: compact ? 18 : 20,
                      color: selected
                          ? const Color(0xFFAFE8E3)
                          : RanahColors.headerMuted,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? Colors.white
                            : RanahColors.headerMuted,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return destination == RanahDestination.voice
        ? RanahTooltip(
            message: 'Buka fitur dengan suara. Misalnya, ucapkan “peta” atau “panduan”.',
            child: button,
          )
        : button;
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({
    required this.onPressed,
    required this.count,
    required this.selected,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final int count;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return RanahTooltip(
      message: count == 0
          ? 'Notifikasi gempa'
          : '$count informasi gempa terbaru',
      child: IconButton(
        onPressed: onPressed,
        isSelected: selected,
        style: IconButton.styleFrom(
          backgroundColor: selected ? const Color(0xFF254457) : null,
          foregroundColor: selected ? const Color(0xFFAFE8E3) : Colors.white,
        ),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: compact ? 21 : 24,
              semanticLabel: count == 0
                  ? 'Notifikasi gempa'
                  : '$count informasi gempa terbaru',
            ),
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
                  decoration: const BoxDecoration(
                    color: RanahColors.eruption,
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
    );
  }
}
