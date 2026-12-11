import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/app_theme.dart';

/// Mobile page banner. Thin wrapper over the shared [RanahFeatureHeader] so the
/// whole app shares one banner implementation.
class AppPageBanner extends StatelessWidget {
  const AppPageBanner({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.minHeight = AppSizes.pageBannerMinHeight,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.md,
    ),
    this.iconSize = AppSizes.bannerIcon,
    this.iconGap = AppSpacing.md,
    this.eyebrowStyle,
    this.titleStyle,
    this.subtitleStyle,
    this.showContours = true,
    this.actions = const [],
    this.accent,
    this.borderRadius = BorderRadius.zero,
    super.key,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String subtitle;
  final double minHeight;
  final EdgeInsets padding;
  final double iconSize;
  final double iconGap;
  final TextStyle? eyebrowStyle;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final bool showContours;
  final List<Widget> actions;
  final Color? accent;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahFeatureHeader(
      icon: icon,
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      accent: accent ?? tokens.accentWarm,
      actions: actions,
      minHeight: minHeight,
      padding: padding,
      topInset: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      iconSize: iconSize,
      iconGap: iconGap,
      eyebrowStyle: eyebrowStyle,
      titleStyle: titleStyle,
      subtitleStyle: subtitleStyle,
      showContours: showContours,
      background: tokens.headerBg,
      borderRadius: borderRadius,
      compact: true,
    );
  }
}
