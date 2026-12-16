import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  CriticalAlert alert(
    String id, {
    CriticalAlertSeverity severity = CriticalAlertSeverity.severe,
    DateTime? expiresAt,
    DateTime? effectiveAt,
  }) => CriticalAlert(
    id: id,
    title: 'Peringatan $id',
    summary: 'Ringkasan $id',
    severity: severity,
    expiresAt: expiresAt,
    effectiveAt: effectiveAt,
  );

  test('hanya satu peringatan ditampilkan dan yang paling berat menang', () {
    final manager = CriticalAlertManager();
    manager.consider([
      alert('ringan', severity: CriticalAlertSeverity.moderate),
      alert('berat', severity: CriticalAlertSeverity.extreme),
    ], now: DateTime(2026, 12, 16, 10));

    expect(manager.current?.id, 'berat');
  });

  test('peringatan yang sudah dimengerti tidak muncul lagi', () {
    final manager = CriticalAlertManager();
    final now = DateTime(2026, 12, 16, 10);
    manager.consider([alert('a')], now: now);
    manager.acknowledge();
    expect(manager.current, isNull);

    manager.consider([alert('a')], now: now.add(const Duration(minutes: 1)));
    expect(manager.current, isNull);
    expect(manager.acknowledgedStillActive(now), isNotNull);
  });

  test('peringatan kedaluwarsa dan yang belum berlaku diabaikan', () {
    final manager = CriticalAlertManager();
    final now = DateTime(2026, 12, 16, 10);
    manager.consider([
      alert('lewat', expiresAt: now.subtract(const Duration(minutes: 1))),
      alert('nanti', effectiveAt: now.add(const Duration(hours: 1))),
    ], now: now);

    expect(manager.current, isNull);
    expect(manager.acknowledgedStillActive(now), isNull);
  });

  testWidgets('peringatan nyata menutup latihan dan tidak melanjutkannya', (
    tester,
  ) async {
    final simulation = MarapiSimulation();
    final manager = CriticalAlertManager();
    await tester.pumpWidget(
      MaterialApp(
        home: MarapiSimulationScope(
          controller: simulation,
          child: CriticalAlertLayer(
            manager: manager,
            child: MarapiSimulationLayer(
              controller: simulation,
              child: const Scaffold(body: Text('isi aplikasi')),
            ),
          ),
        ),
      ),
    );
    simulation.start();
    await tester.pump();
    expect(simulation.isActive, isTrue);

    manager.consider([alert('bmkg-1')], now: DateTime.now());
    await tester.pump();
    expect(find.text('Peringatan resmi'), findsOneWidget);
    expect(simulation.isActive, isFalse);
    expect(find.text('Akhiri simulasi'), findsNothing);

    await tester.tap(find.text('Dimengerti'));
    await tester.pump();
    expect(find.text('Peringatan resmi'), findsNothing);
    expect(simulation.isActive, isFalse);
    expect(find.text('isi aplikasi'), findsOneWidget);
  });
}
