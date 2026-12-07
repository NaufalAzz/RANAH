import 'package:flutter/material.dart';

import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../theme/app_theme.dart';

/// Shared page-heading surface. Text may wrap so larger system font scales are
/// not clipped by a fixed-height banner.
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
    this.eyebrowStyle = AppTypography.bannerEyebrow,
    this.titleStyle = AppTypography.bannerTitle,
    this.subtitleStyle = AppTypography.bannerSubtitle,
    this.gradient = AppGradients.pageBanner,
    this.borderRadius = BorderRadius.zero,
    this.border,
    super.key,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String subtitle;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final double iconSize;
  final double iconGap;
  final TextStyle eyebrowStyle;
  final TextStyle titleStyle;
  final TextStyle subtitleStyle;
  final Gradient gradient;
  final BorderRadiusGeometry borderRadius;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    // Pushed pages sit outside the shell's SafeArea; keep the banner text clear
    // of the status bar while the gradient still paints behind it.
    final tokens = context.ranah;
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tokens.headerBg,
        borderRadius: borderRadius,
        border: border ?? Border(bottom: BorderSide(color: tokens.line)),
      ),
      child: CustomPaint(
        painter: RanahContours(color: tokens.contourColor),
        child: Padding(
          padding: padding
              .resolve(Directionality.of(context))
              .add(EdgeInsets.only(top: topInset)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  border: Border.all(
                    color: tokens.accent.withValues(alpha: .35),
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    icon,
                    color: tokens.accentWarm,
                    size: iconSize * .84,
                  ),
                ),
              ),
              SizedBox(width: iconGap),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow,
                      style: eyebrowStyle.copyWith(color: tokens.accentWarm),
                    ),
                    Text(
                      title,
                      style: titleStyle.copyWith(color: tokens.textPrimary),
                    ),
                    Text(
                      subtitle,
                      style: subtitleStyle.copyWith(
                        color: tokens.textSecondary,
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
  }
}
