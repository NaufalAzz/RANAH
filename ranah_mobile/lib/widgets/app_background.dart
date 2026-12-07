import 'package:flutter/material.dart';

import 'package:ranah_accessibility/ranah_accessibility.dart';

abstract final class AppBackground {
  static const decoration = BoxDecoration(gradient: RanahPalette.pageGradient);

  static BoxDecoration of(BuildContext context) =>
      BoxDecoration(gradient: context.ranah.pageGradient);
}
