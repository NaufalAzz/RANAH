import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  test('Sesi mengubah Marapi saja dan tidak menimpa data aktual', () {
    final controller = RanahSimulationController();
    addTearDown(controller.dispose);
    final real = {'nama': 'Marapi', 'status_aktivitas': 'Level II'};
    final merapi = {'nama': 'Merapi', 'status_aktivitas': 'Level III'};
    controller.toggle();
    expect(
      controller.project(real)['status_aktivitas'],
      RanahSimulationController.status,
    );
    expect(controller.project(merapi), same(merapi));
    controller.dismiss();
    expect(controller.emergencyPopupDismissed, isTrue);
    controller.endSimulation();
    expect(controller.project(real), same(real));
    expect(real['status_aktivitas'], 'Level II');
    controller.toggle();
    expect(controller.emergencyPopupDismissed, isFalse);
    expect(controller.simulatedUserPosition, RanahSimulationController.start);
  });
}
