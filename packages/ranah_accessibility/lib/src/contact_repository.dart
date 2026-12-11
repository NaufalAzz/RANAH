import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'contact_storage.dart';
export 'contact_storage.dart';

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

class ContactRepository extends ChangeNotifier {
  ContactRepository({
    required this.builtIns,
    ContactStorage? storage,
    this.owner = 'local-device',
  }) : storage = storage ?? defaultContactStorage();
  final List<RanahContact> Function() builtIns;
  final ContactStorage storage;
  final String owner;
  final List<RanahContact> _custom = [];
  final Set<String> _favorites = {};
  Future<void>? _loading;
  Future<void>? _writes;
  bool loaded = false;
  String? error;
  bool privacyReady = false,
      protectionEnabled = false,
      locked = true,
      supportsProtection = false;
  int _generation = 0;
  int privacyRevision = 0;
  Timer? _relock;
  bool get nativeProtection => storage is ProtectedContactStorage;
  bool get restricted => nativeProtection && (!privacyReady || locked);
  ProtectedContactStorage? get _protection => storage is ProtectedContactStorage
      ? storage as ProtectedContactStorage
      : null;

  Future<void> unlock() async {
    if (_protection == null || !await _protection!.authenticate()) return;
    await reload();
    _relock?.cancel();
    if (protectionEnabled && !restricted)
      _relock = Timer(const Duration(minutes: 2), lock);
  }

  Future<void> setProtection(bool enabled) async {
    if (_protection == null)
      throw UnsupportedError('Perlindungan ini khusus aplikasi mobile.');
    await load();
    if (!await _protection!.authenticate()) return;
    await _protection!.setProtection(enabled);
    await reload();
    if (enabled) lock();
  }

  Future<void> reload() {
    _loading = null;
    error = null;
    return load();
  }

  void lock() {
    if (!nativeProtection) return;
    _relock?.cancel();
    if (protectionEnabled || !privacyReady) {
      _generation++;
      _loading = null;
      locked = true;
      _custom.clear();
      _favorites.clear();
      notifyListeners();
    }
    unawaited(_protection!.lock().catchError((Object _) {}));
  }

  Future<void> deleteAllAdditional() => _mutate((list, favorites) {
    final ids = list.map((c) => c.id).toSet();
    list.clear();
    favorites.removeAll(ids);
  }, privacyChange: true);

  @override
  void dispose() {
    _relock?.cancel();
    super.dispose();
  }

  String get storageKey =>
      'ranah.contacts.v1.${base64Url.encode(utf8.encode(owner))}';

  List<RanahContact> get contacts {
    final list = [
      ...builtIns(),
      if (!restricted) ..._custom,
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
    final generation = _generation;
    try {
      if (_protection case final protection?) {
        final state = await protection.status();
        if (generation != _generation) return;
        privacyReady = true;
        protectionEnabled = state.enabled;
        locked = state.locked;
        supportsProtection = state.supported;
        if (locked) {
          loaded = true;
          notifyListeners();
          return;
        }
      }
      final raw = await storage.read(storageKey);
      if (generation != _generation) return;
      _custom.clear();
      _favorites.clear();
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

  Future<void> _mutate(
    void Function(List<RanahContact>, Set<String>) change, {
    bool privacyChange = false,
  }) {
    Future<void> apply() async {
      await load();
      if (restricted) throw const ContactLockException();
      if (error != null) throw StateError(error!);
      final generation = _generation;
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
      if (generation != _generation || restricted) return;
      _custom
        ..clear()
        ..addAll(next);
      _favorites
        ..clear()
        ..addAll(favorites);
      if (privacyChange) privacyRevision++;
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
