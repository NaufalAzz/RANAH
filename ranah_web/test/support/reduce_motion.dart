import 'package:flutter_test/flutter_test.dart';

void reduceMotionForTest(WidgetTester tester) {
  // The Home weather backdrop keeps scheduling frames at normal motion.
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}
