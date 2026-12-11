import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  testWidgets('Home copies only primary number and saves favorite', (
    tester,
  ) async {
    final storage = _Storage();
    final repository = ContactRepository(
      storage: storage,
      builtIns: () => [
        RanahContact(
          id: 'national',
          name: 'Darurat',
          numbers: ['117', '119'],
          category: ContactCategory.national,
          builtIn: true,
          verified: true,
        ),
      ],
    );
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData')
        copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeContactActions(
            repository: repository,
            primaryNumber: '117',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Salin nomor 117'));
    await tester.pumpAndSettle();
    expect(copied, '117');
    await tester.tap(find.byTooltip('Tambahkan ke favorit'));
    await tester.pumpAndSettle();
    expect(repository.contacts.single.favorite, isTrue);
    expect(find.byTooltip('Hapus dari favorit'), findsOneWidget);
  });
}

class _Storage implements ContactStorage {
  String? value;
  @override
  Future<String?> read(String key) async => value;
  @override
  Future<void> write(String key, String data) async => value = data;
}
