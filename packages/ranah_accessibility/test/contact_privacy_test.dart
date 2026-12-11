import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'contact_repository_test.dart' show MemoryContactStorage, person;
import 'voice_contact_flow_test.dart' show CommandEngine;

class ProtectedMemoryStorage extends MemoryContactStorage
    implements ProtectedContactStorage {
  Future<void>? readGate, statusGate;
  final readStarted = Completer<void>();
  bool enabled = false, unlocked = false, approved = true, available = true;
  @override
  Future<ContactProtectionStatus> status() async {
    await statusGate;
    return ContactProtectionStatus(
      enabled: enabled,
      locked: enabled && !unlocked,
      supported: available,
    );
  }

  @override
  Future<bool> authenticate() async {
    unlocked = approved && available;
    return unlocked;
  }

  @override
  Future<void> setProtection(bool value) async {
    if (!unlocked) throw const ContactLockException();
    enabled = value;
  }

  @override
  Future<void> lock() async {
    unlocked = false;
  }

  @override
  Future<String?> read(String key) async {
    if (!readStarted.isCompleted) readStarted.complete();
    await readGate;
    if (enabled && !unlocked) throw const ContactLockException();
    return super.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (enabled && !unlocked) throw const ContactLockException();
    await super.write(key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProtectedMemoryStorage storage;
  late ContactRepository repository;
  final official = RanahContact(
    id: 'official',
    name: 'Bantuan Resmi',
    numbers: ['117'],
    category: ContactCategory.national,
    builtIn: true,
    verified: true,
  );
  setUp(() {
    storage = ProtectedMemoryStorage();
    repository = ContactRepository(
      storage: storage,
      builtIns: () => [official],
    );
    storage.values[repository.storageKey] = jsonEncode({
      'contacts': [
        person(name: 'Nama Rahasia', aliases: ['mama']).toJson(),
        person(
          id: 'user-daerah',
          name: 'Kontak Daerah Rahasia',
          category: ContactCategory.regional,
          aliases: ['daerah'],
          numbers: ['0751234567'],
        ).toJson(),
      ],
      'favorites': ['user-ibu', 'official'],
    });
  });
  tearDown(() => repository.dispose());

  test(
    'background during unprotected read preserves loaded contacts before mutation',
    () async {
      final gate = Completer<void>();
      storage.readGate = gate.future;
      final loading = repository.load();
      await storage.readStarted.future;
      repository.lock();
      gate.complete();
      await loading;
      expect(repository.loaded, isTrue);
      expect(repository.search('mama'), hasLength(1));
      await repository.save(
        person(id: 'user-new', name: 'Baru', aliases: ['baru']),
      );
      final saved = jsonDecode(storage.values[repository.storageKey]!) as Map;
      expect(saved['contacts'], hasLength(3));
    },
  );

  test(
    'background before privacy status resolves permits safe loading retry',
    () async {
      final gate = Completer<void>();
      storage.statusGate = gate.future;
      final loading = repository.load();
      repository.lock();
      gate.complete();
      await loading;
      expect(repository.restricted, isTrue);
      await repository.load();
      expect(repository.loaded, isTrue);
      expect(repository.search('mama'), hasLength(1));
    },
  );

  test(
    'different local app containers isolate contacts without accounts',
    () async {
      final other = ContactRepository(
        storage: ProtectedMemoryStorage(),
        builtIns: () => [official],
      );
      await repository.load();
      await other.load();
      expect(repository.search('mama'), hasLength(1));
      expect(other.search('mama'), isEmpty);
      expect(other.contacts.map((c) => c.id), ['official']);
      other.dispose();
    },
  );
  test(
    'restart in same local container preserves contacts and protection defaults off',
    () async {
      await repository.load();
      expect(repository.protectionEnabled, isFalse);
      final restarted = ContactRepository(
        storage: storage,
        builtIns: () => [official],
      );
      await restarted.load();
      expect(restarted.search('mama').single.name, 'Nama Rahasia');
      restarted.dispose();
    },
  );
  test(
    'delete all removes only additional contacts and their favorites',
    () async {
      await repository.load();
      await repository.deleteAllAdditional();
      expect(repository.contacts.map((c) => c.id), ['official']);
      expect(repository.contacts.single.favorite, isTrue);
      final raw = jsonDecode(storage.values[repository.storageKey]!) as Map;
      expect(raw['contacts'], isEmpty);
      expect(raw['favorites'], ['official']);
      expect(repository.privacyRevision, 1);
    },
  );
  test(
    'failed bulk deletion preserves persisted and visible contacts',
    () async {
      await repository.load();
      final before = storage.values[repository.storageKey];
      storage.failWrite = true;
      await expectLater(repository.deleteAllAdditional(), throwsStateError);
      expect(storage.values[repository.storageKey], before);
      expect(repository.search('mama'), hasLength(1));
    },
  );
  test(
    'cancelled credential confirmation cannot activate protection',
    () async {
      storage.approved = false;
      await repository.setProtection(true);
      expect(repository.protectionEnabled, isFalse);
      expect(repository.search('mama'), hasLength(1));
    },
  );
  test(
    'locked store hides names aliases favorites and blocks mutations while official contacts stay accessible',
    () async {
      await repository.setProtection(true);
      expect(repository.restricted, isTrue);
      expect(repository.search('mama'), isEmpty);
      expect(repository.search('081234567890'), isEmpty);
      expect(repository.contacts.map((c) => c.id), ['official']);
      await expectLater(
        repository.save(person()),
        throwsA(isA<ContactLockException>()),
      );
      await expectLater(
        repository.delete('user-ibu'),
        throwsA(isA<ContactLockException>()),
      );
      await expectLater(
        repository.toggleFavorite('user-ibu'),
        throwsA(isA<ContactLockException>()),
      );
      await expectLater(
        repository.deleteAllAdditional(),
        throwsA(isA<ContactLockException>()),
      );
      final call = VoiceCallRequest(
        contact: official,
        number: '117',
        expiresAt: DateTime.now().add(const Duration(seconds: 30)),
      );
      expect(call.validAt(DateTime.now(), repository.contacts), isTrue);
    },
  );
  test(
    'unlock requires successful device authentication and relock invalidates private call targets',
    () async {
      await repository.setProtection(true);
      storage.approved = false;
      await repository.unlock();
      expect(repository.restricted, isTrue);
      storage.approved = true;
      await repository.unlock();
      expect(repository.search('mama').single.name, 'Nama Rahasia');
      final call = VoiceCallRequest(
        contact: repository.search('mama').single,
        number: '081234567890',
        expiresAt: DateTime.now().add(const Duration(seconds: 30)),
      );
      repository.lock();
      expect(call.consume(DateTime.now(), repository.contacts), isFalse);
      expect(repository.contacts.map((c) => c.id), ['official']);
    },
  );
  testWidgets('foreground protection relocks after two minutes', (
    tester,
  ) async {
    await repository.setProtection(true);
    await repository.unlock();
    expect(repository.restricted, isFalse);
    await tester.pump(const Duration(minutes: 2, seconds: 1));
    expect(repository.restricted, isTrue);
    expect(repository.search('mama'), isEmpty);
  });
  test(
    'disabling protection requires authentication and retains data',
    () async {
      await repository.setProtection(true);
      storage.approved = false;
      await repository.setProtection(false);
      expect(repository.protectionEnabled, isTrue);
      storage.approved = true;
      await repository.setProtection(false);
      expect(repository.protectionEnabled, isFalse);
      expect(repository.search('mama'), hasLength(1));
    },
  );
  test(
    'corrupt payload and native errors do not expose sensitive data in application logs',
    () async {
      final logs = <String>[];
      final before = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) =>
          logs.add(message ?? '');
      addTearDown(() => debugPrint = before);
      storage.values[repository.storageKey] =
          '{ Nama Rahasia 081234567890 mama';
      await repository.load();
      expect(repository.error, isNot(contains('Nama Rahasia')));
      expect(repository.error, isNot(contains('081234567890')));
      expect(logs.join(), isNot(matches('Nama Rahasia|081234567890|mama')));
    },
  );

  Future<void> showManagement(WidgetTester tester) async {
    await repository.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ContactManagement(repository: repository),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'locking clears search input and closes an editor containing private data',
    (tester) async {
      await repository.setProtection(true);
      await repository.unlock();
      await showManagement(tester);
      await tester.enterText(
        find.byKey(const ValueKey('contact-search')),
        'mama',
      );
      final edit = find.byTooltip('Edit Nama Rahasia');
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('contact-name')), findsOneWidget);
      repository.lock();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('Nama Rahasia'), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('contact-search')))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text('Bantuan Resmi'), findsOneWidget);
    },
  );
  testWidgets('locked private numbers cannot be copied by stale controls', (
    tester,
  ) async {
    await repository.setProtection(true);
    await repository.unlock();
    await showManagement(tester);
    final writes = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        writes.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    IconButton action(String label) => tester.widget<IconButton>(
      find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label),
    );
    final privateCopy = action('Salin nomor Nama Rahasia').onPressed!;
    repository.lock();
    privateCopy();
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(find.byTooltip('Salin nomor Nama Rahasia'), findsNothing);
    expect(
      action('Buka perlindungan kontak untuk mengubah favorit').onPressed,
      isNull,
    );
    final officialCopy = find.byTooltip('Salin nomor Bantuan Resmi');
    await tester.ensureVisible(officialCopy);
    await tester.tap(officialCopy);
    await tester.pumpAndSettle();
    expect(writes, ['117']);
  });

  testWidgets(
    'locking dismisses a manual phone dialog and prevents its stale confirmation',
    (tester) async {
      await repository.setProtection(true);
      await repository.unlock();
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => confirmContactDial(
                  context,
                  name: 'Nama Rahasia',
                  numbers: ['081234567890'],
                  repository: repository,
                  canDial: () => !repository.restricted,
                  dialer: (n) async => sent.add(n),
                ),
                child: const Text('Call'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Call'));
      await tester.pumpAndSettle();
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Buka Telepon 081234567890'),
      );
      repository.lock();
      await tester.pumpAndSettle();
      button.onPressed?.call();
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(find.textContaining('Nama Rahasia'), findsNothing);
    },
  );
  testWidgets(
    'bulk deletion requires confirmation and supports cancellation at enlarged text',
    (tester) async {
      await repository.load();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: SingleChildScrollView(
                child: ContactPrivacySettings(repository: repository),
              ),
            ),
          ),
        ),
      );
      final erase = find.text('Hapus seluruh kontak tambahan lokal');
      await tester.ensureVisible(erase);
      await tester.tap(erase);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(repository.search('mama'), hasLength(1));
      await tester.ensureVisible(erase);
      await tester.tap(erase);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hapus kontak lokal'));
      await tester.tap(find.text('Hapus kontak lokal'));
      await tester.pumpAndSettle();
      expect(repository.contacts.map((c) => c.id), ['official']);
      expect(find.text('Kontak tambahan lokal telah dihapus.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final lockedInitially in [true, false]) {
    testWidgets(
      'voice cannot bypass ${lockedInitially ? 'initial' : 'subsequent'} private-contact lock',
      (tester) async {
        final engine = CommandEngine();
        final calls = <String>[];
        await repository.setProtection(true);
        if (!lockedInitially) await repository.unlock();
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: VoiceNavigationSheet(
                engine: engine,
                contacts: repository,
                dialer: (n) async => calls.add(n),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('voice-start')));
        await tester.pumpAndSettle();
        engine.result('telepon mama', true);
        await tester.pumpAndSettle();
        final stale = engine.result;
        if (!lockedInitially) {
          expect(
            find.byKey(const ValueKey('voice-call-target')),
            findsOneWidget,
          );
          repository.lock();
          await tester.pumpAndSettle();
        }
        stale('ya telepon', true);
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        expect(find.textContaining('Nama Rahasia'), findsNothing);
        expect(find.textContaining('081234567890'), findsNothing);
        expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  group('native storage migration', () {
    const channel = MethodChannel('test/contact_vault');
    const key = 'ranah.contacts.v1.bG9jYWwtZGV2aWNl';
    const raw = '{"contacts":[],"favorites":[]}';
    late String? secure;
    late bool failWrite, failRead, mismatch;
    setUp(() {
      SharedPreferences.setMockInitialValues({key: raw});
      secure = null;
      failWrite = false;
      failRead = false;
      mismatch = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'read') {
              if (failRead)
                throw PlatformException(code: 'LOCKED', message: 'redacted');
              return mismatch && secure != null ? 'mismatch' : secure;
            }
            if (call.method == 'write') {
              if (failWrite) throw PlatformException(code: 'SAVE_FAILED');
              secure = (call.arguments as Map)['value'] as String;
              return null;
            }
            throw MissingPluginException();
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    test('verified migration removes plaintext only after readback', () async {
      expect(await NativeContactStorage(channel: channel).read(key), raw);
      expect(secure, raw);
      expect((await SharedPreferences.getInstance()).getString(key), isNull);
    });
    test('failed secure write keeps legacy data', () async {
      failWrite = true;
      await expectLater(
        NativeContactStorage(channel: channel).read(key),
        throwsA(isA<PlatformException>()),
      );
      expect((await SharedPreferences.getInstance()).getString(key), raw);
    });
    test('readback mismatch keeps legacy data', () async {
      mismatch = true;
      await expectLater(
        NativeContactStorage(channel: channel).read(key),
        throwsStateError,
      );
      expect((await SharedPreferences.getInstance()).getString(key), raw);
    });
    test('native read failure never falls back to plaintext', () async {
      failRead = true;
      await expectLater(
        NativeContactStorage(channel: channel).read(key),
        throwsA(isA<PlatformException>()),
      );
      expect((await SharedPreferences.getInstance()).getString(key), raw);
    });
    test(
      'interrupted cleanup resumes without overwriting newer secure data',
      () async {
        secure = '{"contacts":[],"favorites":["official"]}';
        expect(await NativeContactStorage(channel: channel).read(key), secure);
        expect((await SharedPreferences.getInstance()).getString(key), isNull);
      },
    );
  });
}
