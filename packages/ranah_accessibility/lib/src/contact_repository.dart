import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phone_number.dart';

enum ContactCategory {
  national('Nasional'),
  regional('Bantuan daerah'),
  personal('Pribadi');

  const ContactCategory(this.label);
  final String label;
}

String normalizeContactText(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class RanahContact {
  RanahContact({
    required this.id,
    required this.name,
    required List<String> numbers,
    required this.category,
    List<String> aliases = const [],
    this.relationship = '',
    this.region = '',
    this.favorite = false,
    this.source = '',
    this.verified = false,
    this.builtIn = false,
  }) : numbers = List.unmodifiable(numbers),
       aliases = List.unmodifiable(aliases);
  final String id, name, relationship, region, source;
  final List<String> numbers, aliases;
  final ContactCategory category;
  final bool favorite, verified, builtIn;

  RanahContact copyWith({bool? favorite}) => RanahContact(
    id: id,
    name: name,
    numbers: numbers,
    category: category,
    aliases: aliases,
    relationship: relationship,
    region: region,
    favorite: favorite ?? this.favorite,
    source: source,
    verified: verified,
    builtIn: builtIn,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'numbers': numbers,
    'category': category.name,
    'aliases': aliases,
    'relationship': relationship,
    'region': region,
    'favorite': favorite,
    'source': source,
  };

  factory RanahContact.fromJson(Map<String, dynamic> json) => RanahContact(
    id: json['id'] as String,
    name: json['name'] as String,
    numbers: (json['numbers'] as List).cast<String>(),
    category: ContactCategory.values.byName(json['category'] as String),
    aliases: (json['aliases'] as List? ?? []).cast<String>(),
    relationship: json['relationship'] as String? ?? '',
    region: json['region'] as String? ?? '',
    favorite: json['favorite'] == true,
    source: json['source'] as String? ?? '',
  );
}

abstract interface class ContactStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class LocalContactStorage implements ContactStorage {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String key, String value) async {
    if (!await (await SharedPreferences.getInstance()).setString(key, value)) {
      throw StateError('Kontak tidak dapat disimpan.');
    }
  }
}

class ContactRepository extends ChangeNotifier {
  ContactRepository({
    required this.builtIns,
    ContactStorage? storage,
    this.owner = 'local-device',
  }) : storage = storage ?? LocalContactStorage();
  final List<RanahContact> Function() builtIns;
  final ContactStorage storage;
  final String owner;
  final List<RanahContact> _custom = [];
  final Set<String> _favorites = {};
  Future<void>? _loading;
  Future<void>? _writes;
  bool loaded = false;
  String? error;
  String get storageKey =>
      'ranah.contacts.v1.${base64Url.encode(utf8.encode(owner))}';

  List<RanahContact> get contacts {
    final list = [
      ...builtIns(),
      ..._custom,
    ].map((c) => c.copyWith(favorite: _favorites.contains(c.id))).toList();
    list.sort(
      (a, b) => a.favorite == b.favorite
          ? 0
          : a.favorite
          ? -1
          : 1,
    );
    return List.unmodifiable(list);
  }

  Future<void> load() => _loading ??= _load();
  Future<void> _load() async {
    try {
      final raw = await storage.read(storageKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final parsed = (data['contacts'] as List)
            .map((c) => RanahContact.fromJson(Map<String, dynamic>.from(c)))
            .toList();
        for (final c in parsed) {
          _validate(c);
        }
        if (parsed.map((c) => c.id).toSet().length != parsed.length)
          throw const FormatException('Duplicate id');
        _custom.addAll(parsed);
        _favorites.addAll((data['favorites'] as List).cast<String>());
      }
      loaded = true;
    } catch (_) {
      error =
          'Kontak tersimpan belum dapat dibaca. Data lama tidak ditimpa. Tutup dan buka kembali aplikasi untuk mencoba lagi.';
    }
    notifyListeners();
  }

  void _validate(RanahContact contact) {
    if (contact.builtIn ||
        contact.category == ContactCategory.national ||
        !contact.id.startsWith('user-') ||
        contact.name.trim().isEmpty ||
        contact.name.length > 100 ||
        contact.numbers.isEmpty ||
        contact.numbers.any((n) => normalizePhoneNumber(n) == null) ||
        contact.aliases.length > 20 ||
        contact.aliases.any((a) => a.trim().isEmpty || a.length > 100)) {
      throw ArgumentError(
        'Nama, nomor, kategori, atau alias kontak tidak valid.',
      );
    }
  }

  Future<void> _mutate(void Function(List<RanahContact>, Set<String>) change) {
    Future<void> apply() async {
      await load();
      if (error != null) throw StateError(error!);
      final next = [..._custom];
      final favorites = {..._favorites};
      change(next, favorites);
      await storage.write(
        storageKey,
        jsonEncode({
          'contacts': next.map((c) => c.toJson()).toList(),
          'favorites': favorites.toList(),
        }),
      );
      _custom
        ..clear()
        ..addAll(next);
      _favorites
        ..clear()
        ..addAll(favorites);
      notifyListeners();
    }

    final operation = _writes == null ? apply() : _writes!.then((_) => apply());
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  Future<void> save(RanahContact contact) {
    _validate(contact);
    final normalized = RanahContact(
      id: contact.id,
      name: contact.name.trim(),
      numbers: contact.numbers
          .map((n) => normalizePhoneNumber(n)!)
          .toSet()
          .toList(),
      category: contact.category,
      aliases: contact.aliases.map((a) => a.trim()).toSet().toList(),
      relationship: contact.relationship.trim(),
      region: contact.region.trim(),
      source: contact.source.trim(),
    );
    return _mutate((list, favorites) {
      list.removeWhere((c) => c.id == contact.id);
      list.add(normalized);
      if (contact.favorite) {
        favorites.add(contact.id);
      } else {
        favorites.remove(contact.id);
      }
    });
  }

  Future<void> delete(String id) => _mutate((list, favorites) {
    if (builtIns().any((c) => c.id == id))
      throw ArgumentError('Kontak bawaan tidak dapat dihapus.');
    list.removeWhere((c) => c.id == id);
    favorites.remove(id);
  });

  Future<void> toggleFavorite(String id) => _mutate((_, favorites) {
    if (!contacts.any((c) => c.id == id))
      throw ArgumentError('Kontak tidak ditemukan.');
    if (!favorites.remove(id)) favorites.add(id);
  });

  List<RanahContact> search(String query) {
    final q = normalizeContactText(query);
    if (q.isEmpty) return contacts;
    final exact = contacts
        .where(
          (c) =>
              [c.name, ...c.aliases].any((n) => normalizeContactText(n) == q),
        )
        .toList();
    if (exact.isNotEmpty) return exact;
    final number = normalizePhoneNumber(query);
    return contacts
        .where(
          (c) =>
              (number != null && c.numbers.contains(number)) ||
              [c.name, ...c.aliases].any((name) {
                final words = normalizeContactText(name).split(' ');
                return q.split(' ').every(words.contains);
              }),
        )
        .toList();
  }
}
