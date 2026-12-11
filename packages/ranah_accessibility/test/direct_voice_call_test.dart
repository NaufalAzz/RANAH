import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'contact_repository_test.dart' show person;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/direct_calls');
  late DirectVoiceCall calls;
  late List<String> dialed, methods;
  late bool enabled, supported;
  late String permission, response;
  bool fail = false;
  setUp(() {
    dialed = [];
    methods = [];
    enabled = false;
    supported = true;
    permission = 'granted';
    response = 'submitted';
    fail = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          methods.add(call.method);
          switch (call.method) {
            case 'callStatus':
              return {
                'enabled': enabled,
                'supported': supported,
                'permission': permission,
              };
            case 'setDirectEnabled':
              enabled = (call.arguments as Map)['enabled'] == true;
              return null;
            case 'requestCallPermission':
              return permission;
            case 'callDirect':
              if (fail) throw PlatformException(code: 'UNEXPECTED');
              return response;
          }
          throw MissingPluginException();
        });
    calls = DirectVoiceCall(
      channel: channel,
      android: true,
      dialer: (n) async => dialed.add(n),
    );
  });
  tearDown(() {
    calls.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  Future<VoiceCallOutcome> execute({
    RanahContact? contact,
    String number = '081234567890',
    bool allow = true,
    List<RanahContact> contacts = const [],
  }) => calls.execute(
    contact: contact ?? person(),
    number: number,
    contacts: contacts,
    allowDirect: allow,
    requestId: 'request-1',
  );

  test('default and disabled mode only open dialer', () async {
    await calls.refresh();
    expect(calls.status.enabled, isFalse);
    expect(await execute(), VoiceCallOutcome.dialer);
    expect(methods, ['callStatus']);
    expect(dialed, ['081234567890']);
  });
  test(
    'enable requests permission in context and saves preference; restart reads it',
    () async {
      await calls.setEnabled(true);
      expect(calls.status.enabled, isTrue);
      expect(
        methods.indexOf('requestCallPermission'),
        greaterThan(methods.indexOf('setDirectEnabled')),
      );
      final restarted = DirectVoiceCall(channel: channel, android: true);
      await restarted.refresh();
      expect(restarted.status.enabled, isTrue);
      restarted.dispose();
      await calls.setEnabled(false);
      expect(calls.status.enabled, isFalse);
      expect(methods.where((m) => m == 'requestCallPermission'), hasLength(1));
    },
  );
  for (final denied in ['denied', 'permanentlyDenied']) {
    test(
      '$denied cannot enable direct calls and falls back to dialer',
      () async {
        permission = denied;
        await calls.setEnabled(true);
        expect(calls.status.enabled, isFalse);
        expect(calls.status.permission, denied);
        expect(await execute(), VoiceCallOutcome.dialer);
        expect(methods, isNot(contains('callDirect')));
      },
    );
  }
  test('unsupported device uses dialer', () async {
    supported = false;
    await calls.setEnabled(true);
    expect(calls.status.enabled, isFalse);
    expect(await execute(), VoiceCallOutcome.dialer);
    expect(methods, isNot(contains('callDirect')));
  });
  test(
    'confirmed personal target dispatches ACTION_CALL adapter once without dialer',
    () async {
      await calls.setEnabled(true);
      expect(await execute(), VoiceCallOutcome.submitted);
      expect(methods.where((m) => m == 'callDirect'), hasLength(1));
      expect(dialed, isEmpty);
    },
  );
  test(
    'a prompt made in dialer mode cannot be promoted after opt-in',
    () async {
      await calls.setEnabled(true);
      expect(await execute(allow: false), VoiceCallOutcome.dialer);
      expect(methods, isNot(contains('callDirect')));
    },
  );
  for (final number in ['112', '119', '117', '911', '1234567', '00000000']) {
    test(
      'short/service/repeated number $number cannot use direct call',
      () async {
        await calls.setEnabled(true);
        expect(await execute(number: number), VoiceCallOutcome.dialer);
        expect(methods, isNot(contains('callDirect')));
      },
    );
  }
  test(
    'official long numbers and regional contacts cannot use direct calls',
    () async {
      await calls.setEnabled(true);
      final official = RanahContact(
        id: 'official',
        name: 'BPBD',
        numbers: ['081234567890'],
        category: ContactCategory.regional,
        builtIn: true,
        verified: true,
      );
      expect(await execute(contact: official), VoiceCallOutcome.dialer);
      expect(
        await execute(contact: person(category: ContactCategory.regional)),
        VoiceCallOutcome.dialer,
      );
      expect(await execute(contacts: [official]), VoiceCallOutcome.dialer);
      expect(methods, isNot(contains('callDirect')));
    },
  );
  test('invalid number rejects without any telephone action', () async {
    await calls.setEnabled(true);
    await expectLater(execute(number: '*123#'), throwsArgumentError);
    expect(dialed, isEmpty);
    expect(methods, isNot(contains('callDirect')));
  });
  test(
    'equivalent Indonesian and international forms of official numbers remain blocked',
    () async {
      await calls.setEnabled(true);
      final official = RanahContact(
        id: 'bpbd',
        name: 'BPBD',
        numbers: ['07512345678'],
        category: ContactCategory.regional,
        builtIn: true,
      );
      expect(
        await execute(number: '+627512345678', contacts: [official]),
        VoiceCallOutcome.dialer,
      );
      expect(
        await execute(number: '00627512345678', contacts: [official]),
        VoiceCallOutcome.dialer,
      );
      expect(methods, isNot(contains('callDirect')));
    },
  );
  test(
    'revoked permission and disabled setting cannot execute a formerly direct prompt',
    () async {
      await calls.setEnabled(true);
      permission = 'denied';
      await calls.refresh();
      expect(await execute(), VoiceCallOutcome.dialer);
      permission = 'granted';
      await calls.setEnabled(false);
      expect(await execute(), VoiceCallOutcome.dialer);
      expect(methods, isNot(contains('callDirect')));
    },
  );
  test('missing native adapter safely falls back', () async {
    await calls.setEnabled(true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => throw MissingPluginException(),
        );
    expect(await execute(), VoiceCallOutcome.dialer);
    expect(dialed, ['081234567890']);
  });
  testWidgets(
    'settings toggle enables and disables with visible busy feedback',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DirectCallSettings(calls: calls),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      expect(find.text('Izin telepon diberikan.'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
    },
  );
  test('known pre-dispatch failure safely opens dialer', () async {
    await calls.setEnabled(true);
    response = 'safeFallback';
    expect(await execute(), VoiceCallOutcome.dialer);
    expect(dialed, ['081234567890']);
  });
  for (final uncertain in ['uncertain', 'unexpected']) {
    test('$uncertain execution never retries or opens dialer', () async {
      await calls.setEnabled(true);
      response = uncertain;
      expect(await execute(), VoiceCallOutcome.uncertain);
      expect(dialed, isEmpty);
      expect(methods.where((m) => m == 'callDirect'), hasLength(1));
    });
  }
  test('unclassified native exception is uncertain without retry', () async {
    await calls.setEnabled(true);
    fail = true;
    expect(await execute(), VoiceCallOutcome.uncertain);
    expect(dialed, isEmpty);
  });
  testWidgets('late native response times out without automatic fallback', (
    tester,
  ) async {
    await calls.setEnabled(true);
    final delayed = Completer<String>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) => delayed.future);
    final result = execute();
    await tester.pump(const Duration(seconds: 6));
    expect(await result, VoiceCallOutcome.uncertain);
    delayed.complete('submitted');
    await tester.pump();
    expect(dialed, isEmpty);
  });
  for (final platform in ['web', 'iOS']) {
    test(
      '$platform stays on tel adapter without Android method calls',
      () async {
        final other = DirectVoiceCall(
          channel: channel,
          android: false,
          dialer: (n) async => dialed.add(n),
        );
        await other.refresh();
        expect(
          await other.execute(
            contact: person(),
            number: '081234567890',
            contacts: [],
            allowDirect: true,
            requestId: 'other',
          ),
          VoiceCallOutcome.dialer,
        );
        expect(methods, isEmpty);
        expect(dialed, ['081234567890']);
        other.dispose();
      },
    );
  }
  testWidgets('settings fit narrow enlarged text and show permission denial', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    permission = 'permanentlyDenied';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SingleChildScrollView(
              child: DirectCallSettings(calls: calls),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ditolak permanen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final toggle = find.byType(SwitchListTile);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(calls.status.enabled, isFalse);
    expect(
      find.byTooltip(
        'Di Android, perintah suara dengan nama atau alias yang cocok bisa langsung menelepon kontak pribadi tanpa konfirmasi. Biaya operator dapat berlaku.',
      ),
      findsOneWidget,
    );
  });
  testWidgets(
    'keyboard can toggle and refresh settings; unsupported hardware can still turn mode off',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DirectCallSettings(calls: calls),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(calls.status.enabled, isTrue);
      supported = false;
      await tester.tap(find.text('Periksa ulang izin'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('tidak tersedia pada perangkat'),
        findsOneWidget,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(calls.status.enabled, isFalse);
      final pendingStatus = Completer<Map<String, Object>>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) => pendingStatus.future);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: DirectCallSettings(
                key: const ValueKey('reduced'),
                calls: calls,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Memperbarui pengaturan…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      pendingStatus.complete({
        'enabled': false,
        'supported': true,
        'permission': 'granted',
      });
      await tester.pumpAndSettle();
      expect(find.text('Memperbarui pengaturan…'), findsNothing);
    },
  );
}
