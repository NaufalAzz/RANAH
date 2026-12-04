import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

class MemoryContactStorage implements ContactStorage {
  final values = <String, String>{};
  bool failWrite = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    if (failWrite) throw StateError('disk full');
    values[key] = value;
  }
}

RanahContact person({
  String id = 'user-ibu',
  String name = 'Ibu',
  ContactCategory category = ContactCategory.personal,
  List<String> numbers = const ['081234567890'],
  List<String> aliases = const ['Mama', 'Bunda'],
}) => RanahContact(
  id: id,
  name: name,
  numbers: numbers,
  category: category,
  aliases: aliases,
);

void main() {
  late MemoryContactStorage storage;
  late ContactRepository repository;
  setUp(() {
    storage = MemoryContactStorage();
    repository = ContactRepository(
      storage: storage,
      builtIns: () => [
        RanahContact(
          id: 'bnpb',
          name: 'BNPB',
          numbers: ['117'],
          category: ContactCategory.national,
          builtIn: true,
          verified: true,
        ),
      ],
    );
  });
  test(
    'personal CRUD persists normalized numbers across repository restarts offline',
    () async {
      await repository.save(person(numbers: ['+62 (812) 3456-7890']));
      expect(repository.search('mama').single.numbers, ['+6281234567890']);
      final restarted = ContactRepository(storage: storage, builtIns: () => []);
      await restarted.load();
      expect(restarted.search('BUNDA').single.name, 'Ibu');
      await restarted.save(person(name: 'Ibu Rumah'));
      expect(restarted.contacts.single.name, 'Ibu Rumah');
      await restarted.delete('user-ibu');
      expect(restarted.contacts, isEmpty);
    },
  );
  test(
    'regional user contacts coexist with national and remain unverified',
    () async {
      await repository.save(person(category: ContactCategory.regional));
      expect(
        repository.contacts.map((c) => c.category),
        containsAll([ContactCategory.national, ContactCategory.regional]),
      );
      expect(repository.search('ibu').single.verified, isFalse);
      await repository.save(
        person(name: 'Posko desa', category: ContactCategory.regional),
      );
      expect(repository.search('posko').single.name, 'Posko desa');
      await repository.delete('user-ibu');
      expect(repository.contacts.single.builtIn, isTrue);
    },
  );
  test(
    'duplicates remain ambiguous and matches use complete words or exact alias',
    () async {
      await repository.save(person());
      await repository.save(person(id: 'user-ibu-2'));
      expect(repository.search('ibu'), hasLength(2));
      expect(repository.search('mama'), hasLength(2));
      expect(repository.search('ib'), isEmpty);
      expect(repository.search('ayah'), isEmpty);
      expect(repository.search('081234567890'), hasLength(2));
    },
  );
  test('favorites persist without editing official data', () async {
    await repository.toggleFavorite('bnpb');
    final restarted = ContactRepository(
      storage: storage,
      builtIns: repository.builtIns,
    );
    await restarted.load();
    expect(restarted.contacts.single.favorite, isTrue);
    expect(restarted.contacts.single.verified, isTrue);
    await expectLater(restarted.delete('bnpb'), throwsArgumentError);
    expect(
      () => restarted.save(
        RanahContact(
          id: 'bnpb',
          name: 'Fake',
          numbers: ['123'],
          category: ContactCategory.national,
        ),
      ),
      throwsArgumentError,
    );
  });
  test('owner storage namespaces isolate private contacts', () async {
    final alice = ContactRepository(
      storage: storage,
      builtIns: () => [],
      owner: 'alice',
    );
    final bob = ContactRepository(
      storage: storage,
      builtIns: () => [],
      owner: 'bob',
    );
    await alice.save(person());
    await bob.load();
    expect(bob.contacts, isEmpty);
    expect(alice.storageKey, isNot(bob.storageKey));
    await bob.save(person(name: 'Kontak Bob'));
    expect(alice.contacts.single.name, 'Ibu');
  });
  test(
    'failed writes preserve current data and concurrent edits do not lose updates',
    () async {
      await Future.wait([
        repository.save(person()),
        repository.save(person(id: 'user-ayah', name: 'Ayah')),
      ]);
      expect(repository.contacts, hasLength(3));
      storage.failWrite = true;
      await expectLater(repository.delete('user-ibu'), throwsStateError);
      expect(repository.search('ibu'), hasLength(1));
    },
  );
  test('corrupt data is not silently replaced', () async {
    storage.values[repository.storageKey] = 'invalid json';
    await repository.load();
    expect(repository.error, isNotNull);
    await expectLater(repository.save(person()), throwsStateError);
    expect(storage.values[repository.storageKey], 'invalid json');
  });
  test('untrusted stored verification flags are discarded', () async {
    storage.values[repository.storageKey] = jsonEncode({
      'contacts': [
        {...person().toJson(), 'verified': true, 'builtIn': true},
      ],
      'favorites': [],
    });
    await repository.load();
    expect(repository.search('ibu').single.verified, isFalse);
    expect(repository.search('ibu').single.builtIn, isFalse);
  });
  test('invalid phone data cannot enter storage', () {
    expect(
      () => repository.save(person(numbers: ['tel:117;evil'])),
      throwsArgumentError,
    );
    expect(storage.values, isEmpty);
  });
  test(
    'call confirmation expires, is target-bound and can only be consumed once',
    () {
      final contact = person();
      final now = DateTime(2026, 12, 4);
      final request = VoiceCallRequest(
        contact: contact,
        number: contact.numbers.single,
        expiresAt: now.add(const Duration(seconds: 30)),
      );
      expect(request.validAt(now, [person(name: 'Other')]), isFalse);
      expect(
        request.validAt(now, [
          person(numbers: ['089999999999']),
        ]),
        isFalse,
      );
      expect(request.consume(now, [contact]), isTrue);
      expect(request.consume(now, [contact]), isFalse);
      final expired = VoiceCallRequest(
        contact: contact,
        number: contact.numbers.single,
        expiresAt: now,
      );
      expect(expired.consume(now, [contact]), isFalse);
      final cancelled = VoiceCallRequest(
        contact: contact,
        number: contact.numbers.single,
        expiresAt: now.add(const Duration(seconds: 30)),
      );
      cancelled.cancel();
      expect(cancelled.consume(now, [contact]), isFalse);
    },
  );
}
