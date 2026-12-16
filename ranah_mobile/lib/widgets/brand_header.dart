import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/app_theme.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    this.onOpenNotifications,
    this.logo,
    this.notificationCount,
    this.isOnline = false,
    this.locationLabel,
    this.locationPending = false,
    this.onSelectLocation,
  });

  final VoidCallback? onOpenNotifications;
  final Widget? logo;

  /// Number of current earthquake items; zero hides the badge.
  final int? notificationCount;
  final bool isOnline;

  /// Verified ADM4 label shown under the brand, e.g. `Padang, Sumbar`.
  final String? locationLabel;
  final bool locationPending;
  final VoidCallback? onSelectLocation;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSizes.brandHeaderVerticalPadding,
        AppSpacing.sm,
        AppSizes.brandHeaderVerticalPadding,
      ),
      decoration: BoxDecoration(
        color: tokens.headerBg,
        border: Border(bottom: BorderSide(color: tokens.line, width: 1.0)),
      ),
      child: Row(
        children: [
          Semantics(
            image: true,
            label: 'Logo RANAH',
            child: Container(
              width: AppSizes.brandMark,
              height: AppSizes.brandMark,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: tokens.lineStrong, width: 1.2),
                boxShadow: tokens.elevation,
              ),
              clipBehavior: Clip.antiAlias,
              child:
                  logo ??
                  Image.asset(
                    'assets/images/brand_mark.png',
                    fit: BoxFit.cover,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: AppSizes.brandMark),
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RANAH',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (onSelectLocation != null)
                    InkWell(
                      onTap: onSelectLocation,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                locationPending
                                    ? 'Memuat wilayah…'
                                    : locationLabel ?? 'Pilih wilayah',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.textMuted,
                                  fontSize: 11,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!locationPending)
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 16,
                                color: tokens.textMuted,
                              ),
                          ],
                        ),
                      ),
                    )
                  else
                    Text(
                      'Informasi bencana dan evakuasi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ),
          RanahTooltip(
            message: isOnline
                ? 'Terhubung ke internet. Data dapat diperbarui.'
                : 'Tidak terhubung ke internet. Data tersimpan mungkin belum terbaru.',
            child: Focus(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ConnectionIndicator(isOnline: isOnline),
                    const SizedBox(width: 4),
                    Icon(
                      isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                      size: 15,
                      color: isOnline ? tokens.safe : tokens.eruption,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const RanahTextSizeButton(),
          const RanahThemeToggle(compact: true),
          RanahTooltip(
            message: (notificationCount ?? 0) > 0
                ? '$notificationCount gempa tercatat di Info BMKG'
                : 'Buka Info BMKG Sumatera Barat',
            child: IconButton(
              onPressed:
                  onOpenNotifications ??
                  () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Info BMKG belum tersedia.')),
                  ),
              icon: _simulationBell(
                context,
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      semanticLabel: 'Info BMKG',
                      size: AppSizes.iconMedium,
                    ),
                    if (notificationCount != null && notificationCount! > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: ExcludeSemantics(
                          child: _NotificationBadge(count: notificationCount),
                        ),
                      ),
                  ],
                ),
              ),
              style: ranahHeaderActionStyle(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionIndicator extends StatelessWidget {
  const _ConnectionIndicator({required this.isOnline});
  final bool isOnline;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    width: 9,
    height: 9,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: isOnline ? const Color(0xFF74D8AE) : AppColors.danger,
    ),
  );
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

class _NotificationBadge extends StatelessWidget {
  const _NotificationBadge({required this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    final value = count;
    if (value == null) {
      return const SizedBox(
        width: 8,
        height: 8,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.danger,
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    final label = value > 99 ? '99+' : '$value';
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: context.ranah.eruption,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: context.ranah.headerBg, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(label, style: AppTypography.badge.copyWith(fontSize: 10.5)),
    );
  }
}
