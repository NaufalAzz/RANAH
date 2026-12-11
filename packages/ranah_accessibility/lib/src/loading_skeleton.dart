import 'package:flutter/material.dart';

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Memuat',
    child: TweenAnimationBuilder<double>(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      tween: Tween(begin: 0.55, end: 1),
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: SizedBox(
        width: 240,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final width in [216.0, 144.0])
              Container(
                width: width,
                height: 10,
                margin: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
