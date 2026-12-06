import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'contact_repository.dart';
import 'device_contact_picker.dart';
import 'phone_actions.dart';
import 'phone_number.dart';
import 'contact_privacy_settings.dart';

class ContactManagement extends StatefulWidget {
  const ContactManagement({
    required this.repository,
    this.builtInBuilder,
    this.dialer,
    this.onOpenPrivacy,
    super.key,
  });
  final ContactRepository repository;
  final Widget Function(BuildContext, RanahContact)? builtInBuilder;
  final Future<void> Function(String)? dialer;
  final VoidCallback? onOpenPrivacy;
  @override
  State<ContactManagement> createState() => _ContactManagementState();
}

class _ContactManagementState extends State<ContactManagement> {
  String _query = '';
  ContactCategory? _category;
  bool _favorites = false;
  final _searchController = TextEditingController();
  @override
  void initState() {
    super.initState();
    widget.repository.load();
    widget.repository.addListener(_privacyChanged);
  }

  void _privacyChanged() {
    if (mounted && widget.repository.restricted) {
      _searchController.clear();
      setState(() {
        _query = '';
        _category = null;
        _favorites = false;
      });
    }
  }

  @override
  void dispose() {
    widget.repository.removeListener(_privacyChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan kontak tidak dapat disimpan. Coba lagi.'),
          ),
        );
    }
  }

  Future<void> _edit(
    BuildContext themedContext, [
    RanahContact? contact,
  ]) async {
    if (widget.repository.restricted) return;
    await showDialog<void>(
      context: themedContext,
      barrierDismissible: false,
      builder: (_) => ContactAccessGuard(
        repository: widget.repository,
        child: _ContactEditor(contact: contact, onSave: widget.repository.save),
      ),
    );
  }

  Future<void> _delete(BuildContext themedContext, RanahContact contact) async {
    if (widget.repository.restricted) return;
    final approved = await showDialog<bool>(
      context: themedContext,
      builder: (context) => ContactAccessGuard(
        repository: widget.repository,
        child: AlertDialog(
          title: Text('Hapus ${contact.name}?'),
          content: const Text(
            'Kontak tambahan ini akan dihapus dari penyimpanan lokal.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
    if (approved == true)
      await _run(() => widget.repository.delete(contact.id));
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(
        context,
      ).textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF163F60),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 16),
      ),
      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
        labelStyle: const TextStyle(color: Color(0xFFD1D9E2)),
        floatingLabelStyle: const TextStyle(color: Color(0xFF8DE5EC)),
        helperStyle: const TextStyle(color: Color(0xFFD1D9E2)),
        errorStyle: const TextStyle(color: Color(0xFFFFBAC2)),
        enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF7392AA)),
        ),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF8DE5EC), width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF8DE5EC),
          foregroundColor: const Color(0xFF0C2B45),
          minimumSize: const Size(48, 48),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFF8DE5EC)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF8DE5EC),
          side: const BorderSide(color: Color(0xFF7392AA)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Colors.white),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF163F60),
        selectedColor: const Color(0xFF8DE5EC),
        checkmarkColor: const Color(0xFF0C2B45),
        side: const BorderSide(color: Color(0xFF7392AA)),
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF0C2B45)
                : Colors.white,
          ),
        ),
      ),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF8DE5EC),
        onPrimary: Color(0xFF0C2B45),
        surface: Color(0xFF163F60),
        onSurface: Colors.white,
      ),
    ),
    child: Builder(
      builder: (context) => AnimatedBuilder(
        animation: widget.repository,
        builder: (context, _) {
          final contacts = widget.repository
              .search(_query)
              .where(
                (c) =>
                    (_category == null || c.category == _category) &&
                    (!_favorites || c.favorite),
              )
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kontak tambahan disimpan di perangkat atau browser ini. Tidak dikirim ke server.',
                style: TextStyle(color: Color(0xFFD1D9E2), height: 1.4),
              ),
              const SizedBox(height: 12),
              if (widget.onOpenPrivacy != null)
                TextButton.icon(
                  onPressed: widget.onOpenPrivacy,
                  icon: const Icon(Icons.privacy_tip_outlined),
                  label: const Text('Buka Menu: Suara dan Privasi'),
                ),
              if (widget.repository.restricted) ...[
                const Text(
                  'Kontak tambahan terkunci. Kontak bantuan resmi tetap tersedia.',
                  style: TextStyle(color: Colors.white),
                ),
                TextButton.icon(
                  onPressed: () => _run(widget.repository.unlock),
                  icon: const Icon(Icons.lock_open),
                  label: const Text('Buka perlindungan kontak'),
                ),
              ],
              TextField(
                key: const ValueKey('contact-search'),
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  labelText: 'Cari nama, alias, atau nomor',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: Text(
                      'Semua',
                      style: TextStyle(
                        color: _category == null
                            ? const Color(0xFF0C2B45)
                            : Colors.white,
                      ),
                    ),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                  for (final category in ContactCategory.values)
                    ChoiceChip(
                      label: Text(
                        category.label,
                        style: TextStyle(
                          color: _category == category
                              ? const Color(0xFF0C2B45)
                              : Colors.white,
                        ),
                      ),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  FilterChip(
                    label: Text(
                      'Favorit',
                      style: TextStyle(
                        color: _favorites
                            ? const Color(0xFF0C2B45)
                            : Colors.white,
                      ),
                    ),
                    selected: _favorites,
                    onSelected: (value) => setState(() => _favorites = value),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('contact-add'),
                    onPressed: widget.repository.restricted
                        ? null
                        : () => _edit(context),
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Tambah kontak'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.repository.error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.repository.error!,
                    style: const TextStyle(color: Color(0xFFFFBAC2)),
                  ),
                ),
              if (!widget.repository.loaded && widget.repository.error == null)
                const Text('Memuat kontak tersimpan…'),
              if (contacts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Kontak tidak ditemukan. Coba nama lain atau tambahkan kontak.',
                  ),
                ),
              for (final (index, contact) in contacts.indexed) ...[
                if (index == 0 ||
                    contacts[index - 1].builtIn != contact.builtIn)
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, index == 0 ? 4 : 12, 4, 8),
                    child: Semantics(
                      header: true,
                      child: Text(
                        contact.builtIn ? 'Layanan resmi' : 'Kontak pribadi',
                        style: const TextStyle(
                          color: Color(0xFFB7C8D7),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (contact.builtIn && widget.builtInBuilder != null)
                        widget.builtInBuilder!(context, contact)
                      else
                        Material(
                          color: const Color(0xFF163F60),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  contact.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${contact.category.label}${contact.region.isEmpty ? '' : ' · ${contact.region}'}',
                                  style: const TextStyle(
                                    color: Color(0xFFD1D9E2),
                                  ),
                                ),
                                Text(
                                  contact.numbers.join(' / '),
                                  style: const TextStyle(color: Colors.white),
                                ),
                                if (contact.aliases.isNotEmpty)
                                  Text('Alias: ${contact.aliases.join(', ')}'),
                                Text(
                                  contact.builtIn && contact.verified
                                      ? contact.source
                                      : 'Ditambahkan pengguna · bukan layanan resmi terverifikasi',
                                ),
                                if (!contact.builtIn)
                                  Text(
                                    'Panel Suara: ucapkan “Telepon ${contact.name}”.',
                                    style: const TextStyle(
                                      color: Color(0xFFB7C8D7),
                                      fontSize: 13,
                                    ),
                                  ),
                                TextButton.icon(
                                  onPressed: () => confirmContactDial(
                                    context,
                                    name: contact.name,
                                    numbers: contact.numbers,
                                    source: contact.source,
                                    dialer: widget.dialer,
                                    repository: contact.builtIn
                                        ? null
                                        : widget.repository,
                                    canDial: () =>
                                        widget.repository.contacts.any(
                                          (c) =>
                                              c.id == contact.id &&
                                              c.name == contact.name &&
                                              c.numbers.length ==
                                                  contact.numbers.length &&
                                              c.numbers.every(
                                                contact.numbers.contains,
                                              ),
                                        ),
                                  ),
                                  icon: const Icon(Icons.phone),
                                  label: const Text('Telepon'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Wrap(
                        spacing: 4,
                        children: [
                          IconButton(
                            tooltip: contact.favorite
                                ? 'Hapus favorit ${contact.name}'
                                : 'Favoritkan ${contact.name}',
                            onPressed: () => _run(
                              () =>
                                  widget.repository.toggleFavorite(contact.id),
                            ),
                            icon: Icon(
                              contact.favorite ? Icons.star : Icons.star_border,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Salin nomor ${contact.name}',
                            onPressed: () async {
                              if (!contact.builtIn &&
                                  widget.repository.restricted)
                                return;
                              await Clipboard.setData(
                                ClipboardData(text: contact.numbers.join('\n')),
                              );
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Nomor disalin.'),
                                  ),
                                );
                            },
                            icon: const Icon(Icons.copy),
                          ),
                          if (!contact.builtIn) ...[
                            IconButton(
                              tooltip: 'Edit ${contact.name}',
                              onPressed: () => _edit(context, contact),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Hapus ${contact.name}',
                              onPressed: () => _delete(context, contact),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _ContactEditor extends StatefulWidget {
  const _ContactEditor({this.contact, required this.onSave});
  final RanahContact? contact;
  final Future<void> Function(RanahContact) onSave;
  @override
  State<_ContactEditor> createState() => _ContactEditorState();
}

class _ContactEditorState extends State<_ContactEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.contact?.name);
  late final _numbers = TextEditingController(
    text: widget.contact?.numbers.join('; '),
  );
  late final _aliases = TextEditingController(
    text: widget.contact?.aliases.join(', '),
  );
  late final _region = TextEditingController(text: widget.contact?.region);
  late final _relationship = TextEditingController(
    text: widget.contact?.relationship,
  );
  late final _source = TextEditingController(text: widget.contact?.source);
  late ContactCategory _category =
      widget.contact?.category ?? ContactCategory.personal;
  final _picker = DeviceContactPicker();
  bool _picking = false;
  bool _saving = false;
  late final String _id =
      widget.contact?.id ?? 'user-${DateTime.now().microsecondsSinceEpoch}';
  String? _error;
  @override
  void dispose() {
    for (final c in [
      _name,
      _numbers,
      _aliases,
      _region,
      _relationship,
      _source,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await _picker.pick();
      if (mounted && result != null) {
        _name.text = result['name'] ?? '';
        _numbers.text = result['number'] ?? '';
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Kontak tidak dipilih atau izin belum diberikan. Anda tetap dapat mengisi manual.',
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final contact = RanahContact(
      id: _id,
      name: _name.text,
      numbers: _numbers.text.split(';'),
      category: _category,
      aliases: _aliases.text
          .split(',')
          .map((a) => a.trim())
          .where((a) => a.isNotEmpty)
          .toList(),
      relationship: _relationship.text,
      region: _region.text,
      source: _source.text,
      favorite: widget.contact?.favorite ?? false,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(contact);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Kontak belum dapat disimpan. Isian tetap tersedia; coba simpan lagi.',
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.contact == null ? 'Tambah kontak' : 'Edit kontak'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_picker.supported)
                  TextButton.icon(
                    onPressed: _picking || _saving ? null : _pick,
                    icon: const Icon(Icons.contacts_outlined),
                    label: Text(
                      _picking
                          ? 'Menunggu pilihan kontak…'
                          : 'Pilih dari kontak perangkat',
                    ),
                  ),
                if (_error != null)
                  Semantics(liveRegion: true, child: Text(_error!)),
                TextFormField(
                  key: const ValueKey('contact-name'),
                  controller: _name,
                  enabled: !_saving,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Nama kontak'),
                  validator: (v) => v?.trim().isEmpty != false
                      ? 'Nama kontak wajib diisi.'
                      : null,
                ),
                TextFormField(
                  key: const ValueKey('contact-number'),
                  controller: _numbers,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Nomor telepon',
                    helperText: 'Pisahkan beberapa nomor dengan ;',
                  ),
                  validator: (v) =>
                      (v ?? '')
                          .split(';')
                          .any((n) => normalizePhoneNumber(n) == null)
                      ? 'Masukkan nomor telepon yang valid.'
                      : null,
                ),
                DropdownButtonFormField<ContactCategory>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in [
                      ContactCategory.personal,
                      ContactCategory.regional,
                    ])
                      DropdownMenuItem(value: c, child: Text(c.label)),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _category = value!),
                ),
                TextFormField(
                  key: const ValueKey('contact-aliases'),
                  controller: _aliases,
                  enabled: !_saving,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Alias / nama panggilan',
                    helperText: 'Contoh: mama, bunda. Pisahkan dengan koma.',
                  ),
                  validator: (v) =>
                      (v ?? '')
                              .split(',')
                              .where((s) => s.trim().isNotEmpty)
                              .length >
                          20
                      ? 'Maksimal 20 alias.'
                      : null,
                ),
                TextFormField(
                  controller: _relationship,
                  enabled: !_saving,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Hubungan (opsional)',
                  ),
                ),
                TextFormField(
                  controller: _region,
                  enabled: !_saving,
                  maxLength: 150,
                  decoration: const InputDecoration(
                    labelText: 'Wilayah (opsional)',
                  ),
                ),
                TextFormField(
                  controller: _source,
                  enabled: !_saving,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Sumber / catatan (opsional)',
                  ),
                ),
                const Text(
                  'Kontak tambahan tidak ditandai sebagai layanan resmi terverifikasi.',
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _picking || _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('contact-save'),
          onPressed: _picking || _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
        ),
      ],
    ),
  );
}
