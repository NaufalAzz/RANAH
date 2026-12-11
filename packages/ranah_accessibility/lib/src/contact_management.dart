import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'contact_repository.dart';
import 'device_contact_picker.dart';
import 'phone_actions.dart';
import 'phone_number.dart';
import 'contact_privacy_settings.dart';
import 'ranah_theme_system.dart';

class ContactManagement extends StatefulWidget {
  const ContactManagement({
    required this.repository,
    this.builtInBuilder,
    this.dialer,
    this.onOpenPrivacy,
    super.key,
  });
  final ContactRepository repository;
  final Widget Function(
    BuildContext,
    RanahContact,
    Widget Function(Widget number) numberGroup,
  )?
  builtInBuilder;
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

  void _feedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      _feedback('Perubahan kontak tidak dapat disimpan. Coba lagi.');
    }
  }

  RanahContact? _currentContact(RanahContact contact) => widget
      .repository
      .contacts
      .where(
        (current) =>
            current.id == contact.id &&
            current.name == contact.name &&
            current.numbers.length == contact.numbers.length &&
            current.numbers.every(contact.numbers.contains),
      )
      .firstOrNull;

  Future<void> _toggleFavorite(RanahContact contact) async {
    if (widget.repository.restricted || _currentContact(contact) == null)
      return;
    await _run(() async {
      await widget.repository.toggleFavorite(contact.id);
      if (widget.repository.restricted) return;
      if (_currentContact(contact) case final current?) {
        _feedback(
          current.favorite
              ? 'Ditambahkan ke favorit.'
              : 'Dihapus dari favorit.',
        );
      }
    });
  }

  Future<void> _copyNumber(RanahContact contact) async {
    if ((!contact.builtIn && widget.repository.restricted) ||
        _currentContact(contact) == null) {
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: contact.numbers.join('\n')));
      _feedback('Nomor disalin.');
    } catch (_) {
      _feedback('Nomor tidak dapat disalin. Coba lagi.');
    }
  }

  Widget _numberGroup(RanahContact contact, Widget number) => Builder(
    builder: (context) {
      final tokens = context.ranah;
      return Material(
        color: tokens.surfaceSubtle,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              number,
              _ContactNumberAction(
                icon: contact.favorite ? Icons.star : Icons.star_border,
                color: contact.favorite
                    ? tokens.accentWarm
                    : tokens.textSecondary,
                tooltip: widget.repository.restricted
                    ? 'Buka perlindungan kontak untuk mengubah favorit'
                    : contact.favorite
                    ? 'Hapus favorit ${contact.name}'
                    : 'Favoritkan ${contact.name}',
                onPressed: widget.repository.restricted
                    ? null
                    : () => _toggleFavorite(contact),
              ),
              if (contact.numbers.isNotEmpty &&
                  (!contact.builtIn || contact.verified))
                _ContactNumberAction(
                  icon: Icons.copy_rounded,
                  tooltip: 'Salin nomor ${contact.name}',
                  onPressed: () => _copyNumber(contact),
                ),
            ],
          ),
        ),
      );
    },
  );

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
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(
          bodyColor: tokens.textPrimary,
          displayColor: tokens.textPrimary,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: tokens.surface,
          titleTextStyle: TextStyle(
            color: tokens.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          contentTextStyle: TextStyle(
            color: tokens.textSecondary,
            fontSize: 16,
          ),
        ),
        inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
          labelStyle: TextStyle(color: tokens.textSecondary),
          floatingLabelStyle: TextStyle(color: tokens.accent),
          helperStyle: TextStyle(color: tokens.textMuted),
          errorStyle: TextStyle(color: tokens.eruptionText),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: tokens.lineStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: tokens.accent, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: tokens.accent,
            foregroundColor: tokens.onAccent,
            minimumSize: const Size(48, 48),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: tokens.accent),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: tokens.textPrimary,
            side: BorderSide(color: tokens.lineStrong),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: tokens.textPrimary),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: tokens.surface,
          selectedColor: tokens.accent,
          checkmarkColor: tokens.onAccent,
          side: BorderSide(color: tokens.line),
          labelStyle: TextStyle(color: tokens.textPrimary),
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: tokens.accent,
          onPrimary: tokens.onAccent,
          surface: tokens.surface,
          onSurface: tokens.textPrimary,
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
                Row(
                  spacing: 8,
                  children: [
                    Flexible(
                      child: OutlinedButton(
                        key: const ValueKey('contact-add'),
                        onPressed: widget.repository.restricted
                            ? null
                            : () => _edit(context),
                        child: const Text('Tambah kontak'),
                      ),
                    ),
                    Expanded(
                      child: widget.repository.restricted
                          ? TextButton(
                              onPressed: () => _run(widget.repository.unlock),
                              child: const Text('Buka perlindungan kontak'),
                            )
                          : Text(
                              'Kontak tambahan hanya disimpan di perangkat ini.',
                              style: TextStyle(
                                color: tokens.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                    ),
                    if (widget.onOpenPrivacy != null)
                      _ContactNumberAction(
                        icon: Icons.privacy_tip_outlined,
                        tooltip: 'Privasi kontak',
                        onPressed: widget.onOpenPrivacy,
                      ),
                  ],
                ),

                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('contact-search'),
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    labelText: 'Cari nama, alias, atau nomor',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  key: const ValueKey('contact-filters'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        labelStyle: TextStyle(
                          color: _category == null
                              ? tokens.onAccent
                              : tokens.textPrimary,
                        ),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                      for (final category in ContactCategory.values)
                        ChoiceChip(
                          label: Text(category.label),
                          labelStyle: TextStyle(
                            color: _category == category
                                ? tokens.onAccent
                                : tokens.textPrimary,
                          ),
                          selected: _category == category,
                          onSelected: (_) =>
                              setState(() => _category = category),
                        ),
                      FilterChip(
                        label: const Text('Favorit'),
                        labelStyle: TextStyle(
                          color: _favorites
                              ? tokens.onAccent
                              : tokens.textPrimary,
                        ),
                        selected: _favorites,
                        onSelected: (value) =>
                            setState(() => _favorites = value),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (widget.repository.error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.repository.error!,
                      style: TextStyle(color: tokens.eruptionText),
                    ),
                  ),
                if (!widget.repository.loaded &&
                    widget.repository.error == null)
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
                      padding: EdgeInsets.fromLTRB(
                        4,
                        index == 0 ? 4 : 12,
                        4,
                        8,
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          contact.builtIn ? 'Layanan resmi' : 'Kontak pribadi',
                          style: TextStyle(
                            color: tokens.textMuted,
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
                          widget.builtInBuilder!(
                            context,
                            contact,
                            (number) => _numberGroup(contact, number),
                          )
                        else
                          Material(
                            color: tokens.surfaceRaised,
                            borderRadius: BorderRadius.circular(2),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    contact.name,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${contact.category.label}${contact.region.isEmpty ? '' : ' · ${contact.region}'}',
                                    style: TextStyle(
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _numberGroup(
                                    contact,
                                    Text(
                                      contact.numbers.join(' / '),
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (contact.aliases.isNotEmpty)
                                    Text(
                                      'Alias: ${contact.aliases.join(', ')}',
                                    ),
                                  Text(
                                    contact.builtIn && contact.verified
                                        ? contact.source
                                        : 'Ditambahkan pengguna · bukan layanan resmi terverifikasi',
                                  ),
                                  if (!contact.builtIn)
                                    Text(
                                      'Panel Suara: ucapkan “Telepon ${contact.name}”.',
                                      style: TextStyle(
                                        color: tokens.textMuted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (contact.numbers.isNotEmpty &&
                                          (!contact.builtIn ||
                                              contact.verified))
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
                                                _currentContact(contact) !=
                                                null,
                                          ),
                                          icon: const Icon(Icons.phone),
                                          label: const Text('Telepon'),
                                        ),
                                      if (!contact.builtIn) ...[
                                        _ContactNumberAction(
                                          icon: Icons.edit_outlined,
                                          tooltip: 'Edit ${contact.name}',
                                          onPressed: () =>
                                              _edit(context, contact),
                                        ),
                                        _ContactNumberAction(
                                          icon: Icons.delete_outline,
                                          tooltip: 'Hapus ${contact.name}',
                                          onPressed: () =>
                                              _delete(context, contact),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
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

class _ContactNumberAction extends StatelessWidget {
  const _ContactNumberAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    iconSize: 20,
    style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      visualDensity: VisualDensity.standard,
      foregroundColor: color ?? context.ranah.textSecondary,
    ),
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    icon: Icon(icon),
  );
}
