import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'contact_repository_test.dart' show MemoryContactStorage;

void main() {
  testWidgets('failed storage keeps editor values for a successful retry', (
    tester,
  ) async {
    final storage = MemoryContactStorage()..failWrite = true;
    final repo = ContactRepository(storage: storage, builtIns: () => []);
    await repo.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ContactManagement(repository: repo),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('contact-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('contact-name')),
      'Kontak retry',
    );
    await tester.enterText(
      find.byKey(const ValueKey('contact-number')),
      '081234567890',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('contact-save')));
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Isian tetap tersedia'), findsOneWidget);
    expect(find.text('Kontak retry'), findsOneWidget);
    expect(repo.contacts, isEmpty);
    storage.failWrite = false;
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(repo.contacts.single.name, 'Kontak retry');
    expect(find.byKey(const ValueKey('contact-save')), findsNothing);
  });
  Future<ContactRepository> mount(
    WidgetTester tester, {
    double scale = 1,
  }) async {
    final repo = ContactRepository(
      storage: MemoryContactStorage(),
      builtIns: () => [],
    );
    await repo.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ContactManagement(repository: repo),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'contact form validates, saves aliases, searches, favorites, edits and deletes',
    (tester) async {
      final repo = await mount(tester);
      await tapVisible(tester, find.byKey(const ValueKey('contact-add')));
      await tapVisible(tester, find.byKey(const ValueKey('contact-save')));
      expect(find.text('Nama kontak wajib diisi.'), findsOneWidget);
      expect(find.text('Masukkan nomor telepon yang valid.'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('contact-name')), 'Ibu');
      await tester.enterText(
        find.byKey(const ValueKey('contact-number')),
        '+62 812-3456-7890',
      );
      await tester.enterText(
        find.byKey(const ValueKey('contact-aliases')),
        'mama, bunda',
      );
      await tapVisible(tester, find.byKey(const ValueKey('contact-save')));
      expect(repo.search('mama').single.numbers, ['+6281234567890']);
      expect(repo.contacts.single.verified, isFalse);
      await tapVisible(tester, find.byTooltip('Favoritkan Ibu'));
      expect(repo.contacts.single.favorite, isTrue);
      await tester.enterText(
        find.byKey(const ValueKey('contact-search')),
        'mama',
      );
      await tester.pumpAndSettle();
      expect(find.text('Ibu'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Edit Ibu'));
      await tester.enterText(
        find.byKey(const ValueKey('contact-name')),
        'Ibu Rumah',
      );
      await tapVisible(tester, find.byKey(const ValueKey('contact-save')));
      expect(repo.contacts.single.name, 'Ibu Rumah');
      await tapVisible(tester, find.byTooltip('Hapus Ibu Rumah'));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(repo.contacts, hasLength(1));
      await tapVisible(tester, find.byTooltip('Hapus Ibu Rumah'));
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(repo.contacts, isEmpty);
    },
  );
  testWidgets(
    'device picker shares only selected contact and still requires Save',
    (tester) async {
      const channel = MethodChannel('ranah/phone_dialer');
      final methods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            methods.add(call.method);
            return {'name': 'Ayah', 'number': '081234567890'};
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final repo = await mount(tester);
      await tapVisible(tester, find.byKey(const ValueKey('contact-add')));
      await tapVisible(tester, find.text('Pilih dari kontak perangkat'));
      expect(methods, ['pickContact']);
      expect(repo.contacts, isEmpty);
      expect(find.text('Ayah'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('contact-save')));
      expect(repo.contacts.single.name, 'Ayah');
    },
  );
  testWidgets(
    'contact editor and category controls reflow at 200 percent text',
    (tester) async {
      await mount(tester, scale: 2);
      await tapVisible(tester, find.byKey(const ValueKey('contact-add')));
      await tester.ensureVisible(find.byKey(const ValueKey('contact-save')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('contact-name')), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'dialer failure provides copyable number instead of reporting connection',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => confirmContactDial(
                  context,
                  name: 'Kontak uji',
                  numbers: ['0751778775'],
                  dialer: (_) async => throw StateError('no dialer'),
                ),
                child: const Text('Telepon'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Telepon'));
      await tester.pumpAndSettle();
      expect(find.text('Buka Telepon 0751778775'), findsOneWidget);
      await tester.tap(find.text('Buka Telepon 0751778775'));
      await tester.pumpAndSettle();
      expect(find.text('Telepon belum dapat dibuka'), findsOneWidget);
      expect(find.text('Salin nomor'), findsOneWidget);
    },
  );
}
