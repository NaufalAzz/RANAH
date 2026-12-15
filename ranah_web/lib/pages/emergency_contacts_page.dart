import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/emergency_contacts.dart';
import '../services/complaint_repository.dart';
import '../theme/ranah_theme.dart';
import '../utils/complaint_file_picker.dart';
import '../widgets/ranah_full_width_title_background.dart';
import '../widgets/ranah_header.dart';

const _complaintCategories = [
  'Masalah aplikasi',
  'Data tidak akurat',
  'Saran fitur',
  'Lainnya',
];

typedef ComplaintFilePicker = Future<List<ComplaintAttachment>> Function();

class EmergencyContactsPage extends StatefulWidget {
  const EmergencyContactsPage({
    required this.onBack,
    this.complaintRepository,
    this.filePicker,
    super.key,
  });

  final VoidCallback onBack;
  final ComplaintRepository? complaintRepository;
  final ComplaintFilePicker? filePicker;

  @override
  State<EmergencyContactsPage> createState() => _EmergencyContactsPageState();
}

class _EmergencyContactsPageState extends State<EmergencyContactsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final ComplaintRepository _complaintRepository;
  late final bool _ownsComplaintRepository;
  String? _selectedCategory;
  List<ComplaintAttachment> _selectedFiles = [];
  bool _showComplaint = false;
  bool _consented = false;
  bool _isSubmitting = false;
  bool _consentError = false;
  String? _submissionError;
  Map<String, String> _fieldErrors = {};
  bool _isPickingFiles = false;

  @override
  void initState() {
    super.initState();
    _ownsComplaintRepository = widget.complaintRepository == null;
    _complaintRepository = widget.complaintRepository ?? ComplaintRepository();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    if (_ownsComplaintRepository) _complaintRepository.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: padangContactRegion,
    builder: (context, _, _) => _contactContent(context),
  );

  Widget _contactContent(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth.clamp(0.0, 960.0).toDouble();
      final horizontal = width < 600 ? 20.0 : 34.0;
      return RanahPageScrollLayout(
        maxContentWidth: width,
        title: _ContactsBanner(maxContentWidth: width),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                RanahSpacing.md,
                horizontal,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: RanahBackButton(onPressed: widget.onBack),
              ),
            ),
            if (ranahComplaintsEnabled)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  RanahSpacing.md,
                  horizontal,
                  0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Row(
                      spacing: RanahSpacing.sm,
                      children: [
                        Expanded(
                          child: _ContactTab(
                            selected: !_showComplaint,
                            onTap: () => setState(() => _showComplaint = false),
                          ),
                        ),
                        Expanded(
                          child: _ComplaintTab(
                            selected: _showComplaint,
                            onTap: () => setState(() => _showComplaint = true),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (ranahComplaintsEnabled && _showComplaint)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  RanahSpacing.lg,
                  horizontal,
                  0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: _ComplaintForm(
                      formKey: _formKey,
                      nameController: _nameController,
                      emailController: _emailController,
                      phoneController: _phoneController,
                      locationController: _locationController,
                      descriptionController: _descriptionController,
                      selectedCategory: _selectedCategory,
                      onCategoryChanged: (value) =>
                          setState(() => _selectedCategory = value),
                      selectedFiles: _selectedFiles,
                      onPickFiles: _pickFiles,
                      onSubmit: _submitComplaint,
                      isSubmitting: _isSubmitting,
                      consented: _consented,
                      consentError: _consentError,
                      onConsentChanged: (value) => setState(() {
                        _consented = value;
                        _consentError = false;
                      }),
                      submissionError: _submissionError,
                      fieldErrors: _fieldErrors,
                      isPickingFiles: _isPickingFiles,
                    ),
                  ),
                ),
              )
            else ...[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  RanahSpacing.md,
                  horizontal,
                  0,
                ),
                child: const _EmergencyNotice(),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  RanahSpacing.md,
                  horizontal,
                  RanahSpacing.sm,
                ),
                child: Text(
                  'Kontak Darurat',
                  style: TextStyle(
                    color: context.ranah.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                child: ContactManagement(
                  repository: contactRepository,
                  builtInBuilder: (context, contact, numberGroup) =>
                      _EmergencyContactCard(
                        contact: allEmergencyContacts.firstWhere(
                          (c) => c.id == contact.id,
                        ),
                        numberGroup: numberGroup,
                      ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  Future<void> _pickFiles() async {
    if (_isPickingFiles || _isSubmitting) return;
    setState(() => _isPickingFiles = true);
    try {
      final files = await (widget.filePicker ?? pickComplaintFiles)();
      if (mounted && files.isNotEmpty) {
        setState(() {
          _selectedFiles = files;
          _submissionError = null;
        });
      }
    } on ComplaintSubmissionException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Foto tidak dapat dibaca. Silakan pilih kembali.');
    } finally {
      if (mounted) setState(() => _isPickingFiles = false);
    }
  }

  Future<void> _submitComplaint() async {
    if (_isSubmitting || _isPickingFiles) return;
    setState(() => _fieldErrors = {});
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!ComplaintValidation.hasText(_emailController.text) &&
        !ComplaintValidation.hasText(_phoneController.text)) {
      setState(
        () => _fieldErrors = {
          ..._fieldErrors,
          'email_pelapor': 'Isi email atau nomor telepon.',
        },
      );
      return;
    }
    if (!_consented) {
      setState(() => _consentError = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _submissionError = null;
      _consentError = false;
    });
    try {
      final receipt = await _complaintRepository.submit(
        reporterName: _nameController.text.trim(),
        reporterEmail: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        category: _selectedCategory!,
        location: _locationController.text.trim(),
        description: _descriptionController.text.trim(),
        consented: _consented,
        attachments: _selectedFiles,
      );
      if (!mounted) return;
      _formKey.currentState?.reset();
      setState(() {
        _nameController.clear();
        _emailController.clear();
        _phoneController.clear();
        _locationController.clear();
        _descriptionController.clear();
        _selectedFiles = [];
        _selectedCategory = null;
        _consented = false;
      });
      _showMessage(
        'Server menerima pengaduan #${receipt.id} pada '
        '${_formatReceivedAt(receipt.receivedAt)}. Ini belum berarti laporan telah ditangani.',
      );
    } on ComplaintSubmissionException catch (error) {
      if (!mounted) return;
      final fieldMessages = error.fieldErrors.entries
          .map((entry) => '${_fieldLabel(entry.key)}: ${entry.value}')
          .join('\n');
      setState(() {
        _fieldErrors = error.fieldErrors;
        _submissionError = fieldMessages.isEmpty
            ? error.message
            : '${error.message}\n$fieldMessages';
      });
      _showMessage(_submissionError!);
    } catch (_) {
      if (!mounted) return;
      const message =
          'Pengiriman gagal atau belum terkonfirmasi. Isian tetap tersimpan; periksa status sebelum mencoba lagi.';
      setState(() => _submissionError = message);
      _showMessage(message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _fieldLabel(String key) => switch (key.split('.').first) {
    'nama_pelapor' => 'Nama pelapor',
    'email_pelapor' => 'Email pelapor',
    'nomor_telepon' => 'Nomor telepon',
    'kategori' => 'Kategori',
    'lokasi_kejadian' => 'Halaman atau fitur',
    'deskripsi' => 'Deskripsi',
    'persetujuan' => 'Persetujuan',
    'media' => 'Lampiran',
    _ => 'Isian',
  };

  String _formatReceivedAt(DateTime value) {
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }
}

class _ContactsBanner extends StatelessWidget {
  const _ContactsBanner({required this.maxContentWidth});

  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahFullWidthTitleBackground(
      showContours: false,
      color: tokens.headerBg,
      maxContentWidth: maxContentWidth,
      bottomBorder: BorderSide(color: tokens.line),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: RanahPageHeaderStyle.minHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: RanahPageHeaderStyle.horizontalPadding,
          vertical: RanahPageHeaderStyle.verticalPadding,
        ),
        color: tokens.headerBg,
        child: Row(
          children: [
            Icon(
              Icons.phone_in_talk_outlined,
              size: RanahPageHeaderStyle.iconSize,
              color: tokens.accent,
            ),
            const SizedBox(width: RanahPageHeaderStyle.iconGap),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Siaga bencana',
                    maxLines: 1,
                    style: RanahPageHeaderStyle.kicker.copyWith(
                      color: tokens.accent,
                    ),
                  ),
                  Text(
                    ranahComplaintsEnabled
                        ? 'Kontak & Pengaduan'
                        : 'Kontak Darurat',
                    style: RanahPageHeaderStyle.title.copyWith(
                      color: tokens.textPrimary,
                    ),
                  ),
                  Text(
                    ranahComplaintsEnabled
                        ? 'Hubungi layanan resmi atau laporkan masalah aplikasi'
                        : 'Hubungi layanan darurat resmi',
                    style: RanahPageHeaderStyle.subtitle.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactTab extends StatelessWidget {
  const _ContactTab({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: selected ? tokens.surfaceRaised : Colors.transparent,
      borderRadius: BorderRadius.circular(RanahRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              'Kontak Darurat',
              style: TextStyle(
                color: selected ? tokens.accent : tokens.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ComplaintTab extends StatelessWidget {
  const _ComplaintTab({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: selected ? tokens.surfaceRaised : Colors.transparent,
      borderRadius: BorderRadius.circular(RanahRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              'Pengaduan',
              style: TextStyle(
                color: selected ? tokens.accent : tokens.textSecondary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmergencyNotice extends StatelessWidget {
  const _EmergencyNotice();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: tokens.warningBg,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        border: Border.all(color: tokens.warningBorder),
      ),
      child: Text.rich(
        textScaler: MediaQuery.textScalerOf(context),
        TextSpan(
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 12,
            height: 1.3,
          ),
          children: [
            TextSpan(
              text: 'Catatan: ',
              style: TextStyle(
                color: tokens.warningText,
                fontWeight: FontWeight.w600,
              ),
            ),
            const TextSpan(
              text: 'Untuk kondisi yang mengancam keselamatan jiwa, telepon layanan darurat. Jangan menunggu pengaduan diproses.',
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  const _EmergencyContactCard({
    required this.contact,
    required this.numberGroup,
  });

  final EmergencyContactSample contact;
  final Widget Function(Widget) numberGroup;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final details = Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: tokens.eruption,
            shape: BoxShape.circle,
          ),
          child: Icon(contact.icon, size: 13, color: Colors.white),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                contact.name,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 16,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                contact.organization,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  height: 1.2,
                ),
              ),
              Text(
                contact.note ?? contact.sourceTitle,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final number = numberGroup(
      contact.numberVerified
          ? _PhoneNumberButton(contact: contact)
          : Text(
              'Nomor belum diverifikasi',
              style: TextStyle(color: tokens.eruptionText, fontSize: 12),
            ),
    );
    return Container(
      key: ValueKey('emergency-contact-${contact.id}'),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        border: Border.all(color: tokens.line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= 560
            ? Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: number,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [details, const SizedBox(height: 6), number],
              ),
      ),
    );
  }
}

class _PhoneNumberButton extends StatelessWidget {
  const _PhoneNumberButton({required this.contact});

  final EmergencyContactSample contact;

  @override
  Widget build(BuildContext context) => TextButton(
    key: ValueKey('call-${contact.id}'),
    onPressed: () {
      if (contact.dialNumbers.length == 1) {
        confirmContactDial(
          context,
          name: contact.name,
          numbers: contact.dialNumbers,
          source:
              '${contact.sourceTitle} (${contact.sourceOrganization}), ${contact.sourceAccessedAt}. ${contact.sourceUrl}',
        );
        return;
      }
      showModalBottomSheet<void>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Pilih nomor layanan medis'),
              ),
              for (final number in contact.dialNumbers)
                ListTile(
                  title: Text(number),
                  leading: const Icon(Icons.call_outlined),
                  onTap: () {
                    Navigator.pop(context);
                    confirmContactDial(
                      context,
                      name: contact.name,
                      numbers: [number],
                      source:
                          '${contact.sourceTitle} (${contact.sourceOrganization}), ${contact.sourceAccessedAt}. ${contact.sourceUrl}',
                    );
                  },
                ),
            ],
          ),
        ),
      );
    },
    style: TextButton.styleFrom(
      foregroundColor: context.ranah.accent,
      minimumSize: const Size(48, 48),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
    child: Text(contact.displayNumber),
  );
}

class _ComplaintForm extends StatelessWidget {
  const _ComplaintForm({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.locationController,
    required this.descriptionController,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.selectedFiles,
    required this.onPickFiles,
    required this.onSubmit,
    required this.isSubmitting,
    required this.consented,
    required this.consentError,
    required this.onConsentChanged,
    required this.submissionError,
    required this.fieldErrors,
    required this.isPickingFiles,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController locationController;
  final TextEditingController descriptionController;
  final String? selectedCategory;
  final ValueChanged<String?> onCategoryChanged;
  final List<ComplaintAttachment> selectedFiles;
  final VoidCallback onPickFiles;
  final VoidCallback onSubmit;
  final bool isSubmitting;
  final bool consented;
  final bool consentError;
  final ValueChanged<bool> onConsentChanged;
  final String? submissionError;
  final Map<String, String> fieldErrors;
  final bool isPickingFiles;

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: RanahSpacing.md),
          child: Text(
            'Laporkan masalah aplikasi, data yang keliru, atau saran ke tim RANAH. Untuk keadaan darurat, gunakan tab Kontak Darurat.',
            style: TextStyle(
              color: context.ranah.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final fieldWidth = constraints.maxWidth >= 760
                ? (constraints.maxWidth - RanahSpacing.md) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: RanahSpacing.md,
              children: [
                SizedBox(
                  width: fieldWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(context, 'Nama Pelapor'),
                      _textField(
                        context,
                        nameController,
                        hint: 'Masukkan nama pelapor',
                        field: 'nama_pelapor',
                        label: 'Nama pelapor',
                        validator: ComplaintValidation.name,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(context, 'Email pelapor (atau nomor telepon)'),
                      _textField(
                        context,
                        emailController,
                        field: 'email_pelapor',
                        label: 'Email pelapor',
                        hint: 'nama@contoh.id',
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) => ComplaintValidation.email(
                          value,
                          required: !ComplaintValidation.hasText(
                            phoneController.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(context, 'Nomor telepon (opsional)'),
                      _textField(
                        context,
                        phoneController,
                        field: 'nomor_telepon',
                        label: 'Nomor telepon',
                        hint: '+62 812-3456-7890',
                        keyboardType: TextInputType.phone,
                        validator: (value) => ComplaintValidation.hasText(value)
                            ? ComplaintValidation.phone(value)
                            : null,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(context, 'Pilih Kategori'),
                      Semantics(
                        enabled: !isSubmitting,
                        child: ExcludeFocus(
                          excluding: isSubmitting,
                          child: DropdownButtonFormField<String>(
                            key: const ValueKey('complaint-category'),
                            initialValue: selectedCategory,
                            isExpanded: true,
                            dropdownColor: context.ranah.surface,
                            style: TextStyle(
                              color: context.ranah.textPrimary,
                              fontSize: 16,
                            ),
                            decoration: _fieldDecoration(
                              context,
                              'Pilih kategori pengaduan',
                            ).copyWith(errorText: fieldErrors['kategori']),
                            items: [
                              for (final category in _complaintCategories)
                                DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                ),
                            ],
                            onChanged: isSubmitting ? null : onCategoryChanged,
                            validator: (value) =>
                                value == null ? 'Kategori wajib dipilih' : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(context, 'Halaman atau fitur'),
                      _textField(
                        context,
                        locationController,
                        field: 'lokasi_kejadian',
                        label: 'Halaman atau fitur',
                        validator: ComplaintValidation.location,
                        hint: 'Contoh: Peta atau Beranda',
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        _label(context, 'Tangkapan layar (opsional)'),
        Text(
          'Opsional: maksimal 3 foto JPG, PNG, atau WebP, masing-masing 5 MB.',
          style: TextStyle(color: context.ranah.textSecondary, fontSize: 12),
        ),
        OutlinedButton.icon(
          key: const ValueKey('complaint-pick-files'),
          onPressed: isSubmitting || isPickingFiles ? null : onPickFiles,
          icon: const Icon(Icons.attach_file, size: 16),
          label: const Text('Pilih Foto'),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.ranah.textPrimary,
            alignment: Alignment.centerLeft,
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: context.ranah.lineStrong),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RanahRadii.sm),
            ),
          ),
        ),
        for (final entry in fieldErrors.entries.where(
          (entry) => entry.key.startsWith('media'),
        ))
          Text(
            entry.value,
            style: TextStyle(color: context.ranah.eruptionText),
          ),
        if (selectedFiles.isNotEmpty) ...[
          const SizedBox(height: RanahSpacing.sm),
          Text(
            selectedFiles.map((file) => file.name).join(', '),
            style: TextStyle(color: context.ranah.textSecondary, fontSize: 12),
          ),
        ],
        _label(context, 'Deskripsi masalah'),
        _textField(
          context,
          descriptionController,
          field: 'deskripsi',
          label: 'Deskripsi masalah',
          hint: 'Jelaskan apa yang terjadi atau apa yang perlu diperbaiki',
          maxLines: 5,
          validator: ComplaintValidation.description,
        ),
        const SizedBox(height: RanahSpacing.sm),
        CheckboxListTile(
          key: const ValueKey('complaint-consent'),
          value: consented,
          onChanged: isSubmitting
              ? null
              : (value) => onConsentChanged(value ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            'Saya setuju tim RANAH menerima laporan, email, dan lampiran untuk menindaklanjuti masukan.',
            style: TextStyle(color: context.ranah.textSecondary, fontSize: 12),
          ),
        ),
        if (consentError || fieldErrors.containsKey('persetujuan'))
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              fieldErrors['persetujuan'] ??
                  'Persetujuan diperlukan sebelum mengirim.',
              style: TextStyle(color: context.ranah.eruptionText, fontSize: 12),
            ),
          ),
        if (submissionError != null) ...[
          const SizedBox(height: RanahSpacing.sm),
          Text(
            submissionError!,
            key: const ValueKey('complaint-submit-error'),
            style: TextStyle(color: context.ranah.eruptionText, fontSize: 12),
          ),
        ],
        const SizedBox(height: RanahSpacing.lg),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            key: const ValueKey('complaint-submit'),
            onPressed: isSubmitting || isPickingFiles ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.ranah.eruption,
              foregroundColor: Colors.white,
              disabledBackgroundColor: context.ranah.textMuted,
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RanahRadii.sm),
              ),
            ),
            child: isSubmitting
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: ExcludeSemantics(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text('Mengirim laporan...'),
                    ],
                  )
                : const Text(
                    'Kirim laporan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(
      top: RanahSpacing.md,
      bottom: RanahSpacing.xs,
    ),
    child: Text(
      text,
      style: TextStyle(
        color: context.ranah.textPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _textField(
    BuildContext context,
    TextEditingController controller, {
    required String hint,
    required String field,
    required String label,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final tokens = context.ranah;
    return TextFormField(
      controller: controller,
      enabled: !isSubmitting,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator:
          validator ??
          (value) =>
              (value ?? '').trim().isEmpty ? 'Kolom ini wajib diisi' : null,
      style: TextStyle(color: tokens.textPrimary, fontSize: 16),
      decoration: _fieldDecoration(context, hint).copyWith(
        suffixIcon: field == 'email_pelapor'
            ? RanahTooltip(
                iconColor: tokens.textSecondary,
                message: 'Tim RANAH bisa membalas ke alamat ini.',
              )
            : field == 'deskripsi'
            ? RanahTooltip(
                iconColor: tokens.textSecondary,
                message: 'Jelaskan masalah atau saran dalam 10 sampai 10.000 karakter. Hindari menyertakan data pribadi orang lain.',
              )
            : null,
        labelText: label,
        labelStyle: TextStyle(color: tokens.textSecondary),
        floatingLabelStyle: TextStyle(color: tokens.accent),
        errorText: fieldErrors[field],
        errorMaxLines: 3,
        errorStyle: TextStyle(color: tokens.eruptionText),
      ),
    );
  }

  InputDecoration _fieldDecoration(BuildContext context, String hint) {
    final tokens = context.ranah;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: tokens.textMuted, fontSize: 12),
      filled: true,
      fillColor: tokens.surfaceRaised,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: RanahSpacing.md,
        vertical: RanahSpacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        borderSide: BorderSide(color: tokens.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        borderSide: BorderSide(color: tokens.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        borderSide: BorderSide(color: tokens.accent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        borderSide: BorderSide(color: tokens.eruptionBorder),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        borderSide: BorderSide(color: tokens.eruptionBorder, width: 2),
      ),
      errorStyle: TextStyle(fontSize: 12, color: tokens.eruptionText),
    );
  }
}
