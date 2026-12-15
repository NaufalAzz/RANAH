import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/sample_emergency_contacts.dart';
import '../models/emergency_contact.dart';
import '../services/api_service.dart';
import '../services/complaint_api.dart';
import '../services/complaint_media_picker.dart';
import '../services/phone_dialer.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_card_surface.dart';
import '../widgets/app_page_banner.dart';
import '../widgets/page_motion.dart';

class ContactComplaintPage extends StatefulWidget {
  const ContactComplaintPage({
    required this.onBack,
    this.complaintApi,
    this.mediaPicker,
    this.onOpenPrivacy,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onOpenPrivacy;
  final ComplaintApi? complaintApi;
  final ComplaintMediaPicker? mediaPicker;

  @override
  State<ContactComplaintPage> createState() => _ContactComplaintPageState();
}

class _ContactComplaintPageState extends State<ContactComplaintPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _phoneDialer = PhoneDialer();
  late final ComplaintApi _complaintApi;
  late final ComplaintMediaPicker _mediaPicker;

  int _selectedTab = 0;
  int _submissionCount = 0;
  String? _selectedCategory;
  bool _consented = false;
  bool _isSubmitting = false;
  bool _isPickingMedia = false;
  List<XFile> _attachments = [];
  Map<String, String> _fieldErrors = {};
  bool _consentError = false;

  @override
  void initState() {
    super.initState();
    _complaintApi = widget.complaintApi ?? ApiService();
    _mediaPicker = widget.mediaPicker ?? GalleryComplaintMediaPicker();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _handleContactTap(EmergencyContact contact) async {
    if (!contact.numberVerified || contact.dialNumbers.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nomor belum terverifikasi'),
          content: Text(
            '${contact.displayNumber} belum diverifikasi dan tidak dapat '
            'dibuka melalui aplikasi telepon. ${contact.note ?? ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
      return;
    }

    final selectedNumber = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hubungi ${contact.organization}?'),
        content: Text(
          'Aplikasi Telepon akan dibuka dengan nomor ${contact.displayNumber}. '
          'Periksa ketersediaan layanan di wilayah Anda sebelum menelepon.'
          '${contact.note == null ? '' : '\n\n${contact.note}'}\n\n'
          'Sumber: ${contact.sourceTitle} (${contact.sourceOrganization}), '
          'diakses ${contact.sourceAccessedAt}.\n${contact.sourceUrl}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          for (final number in contact.dialNumbers)
            FilledButton(
              onPressed: () => Navigator.pop(context, number),
              child: Text('Buka Telepon $number'),
            ),
        ],
      ),
    );

    if (selectedNumber == null || !mounted) return;
    try {
      await _phoneDialer.openDialer(selectedNumber);
    } catch (_) {
      if (mounted) await showPhoneFallback(context, selectedNumber);
    }
  }

  Future<void> _submitComplaint() async {
    if (_isSubmitting || _isPickingMedia) return;
    setState(() => _fieldErrors = {});
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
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
      _showMessage('Setujui pengiriman data untuk melanjutkan.');
      return;
    }
    if (_isSubmitting) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    try {
      final receipt = await _complaintApi.submitComplaint(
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
        attachments: _attachments,
      );
      if (!mounted) return;

      _formKey.currentState?.reset();
      setState(() {
        _submissionCount++;
        _nameController.clear();
        _emailController.clear();
        _phoneController.clear();
        _locationController.clear();
        _descriptionController.clear();
        _attachments = [];
        _selectedCategory = null;
        _consented = false;
      });

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final tokens = dialogContext.ranah;
          return AlertDialog(
            backgroundColor: tokens.surface,
            icon: Icon(
              Icons.cloud_done_outlined,
              size: 36,
              color: tokens.safeText,
            ),
            title: Text(
              'Pengaduan Berhasil Dikirim',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Text(
              'Server menerima pengaduan. Nomor referensi: '
              '#${receipt.id}. Waktu diterima: ${_formatReceivedAt(receipt.receivedAt)}.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, height: 1.45),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('OK'),
              ),
            ],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.card),
              side: BorderSide(color: tokens.line),
            ),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;
      if (error is ComplaintApiException) {
        setState(() => _fieldErrors = error.fieldErrors);
      }
      final message = error is ComplaintApiException
          ? error.message
          : 'Pengiriman belum terkonfirmasi. Isian tetap tersimpan; periksa koneksi sebelum mencoba lagi.';
      _showMessage(message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickAttachments() async {
    if (_isPickingMedia || _isSubmitting) return;
    setState(() => _isPickingMedia = true);
    try {
      final picked = await _mediaPicker.pickImages();
      if (!mounted || picked.isEmpty) return;
      if (picked.length > 3) {
        _showMessage('Pilih maksimal tiga foto.');
        return;
      }
      for (final file in picked) {
        final size = await file.length();
        if (size == 0 ||
            size > 5 * 1024 * 1024 ||
            !RegExp(
              r'\.(jpe?g|png|webp)$',
              caseSensitive: false,
            ).hasMatch(file.name)) {
          _showMessage(
            'Pilih foto JPG, PNG, atau WebP berukuran lebih dari 0 dan maksimal 5 MB.',
          );
          return;
        }
      }
      if (mounted) setState(() => _attachments = picked);
    } on PlatformException {
      if (mounted) _showMessage('Galeri tidak dapat dibuka. Coba lagi.');
    } catch (_) {
      if (mounted) _showMessage('Foto tidak dapat dipilih. Coba lagi.');
    } finally {
      if (mounted) setState(() => _isPickingMedia = false);
    }
  }

  void _removeAttachment(XFile file) {
    if (_isSubmitting) return;
    setState(
      () => _attachments = _attachments
          .where((item) => item.path != file.path)
          .toList(),
    );
  }

  String _formatReceivedAt(DateTime value) {
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return DecoratedBox(
      decoration: AppBackground.of(context),
      child: Column(
        children: [
          const _ContactBanner(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: const Text('Kembali ke Menu'),
                style: TextButton.styleFrom(
                  foregroundColor: tokens.textPrimary,
                  minimumSize: const Size(0, AppSizes.minimumTapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ),
          ),
          if (ranahComplaintsEnabled)
            _ContactTabs(
              selectedIndex: _selectedTab,
              onSelected: (index) => setState(() => _selectedTab = index),
            ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: RanahTabStack(
              index: _selectedTab,
              children: [
                _EmergencyContactList(
                  onContactTap: _handleContactTap,
                  onOpenPrivacy: widget.onOpenPrivacy,
                ),
                if (ranahComplaintsEnabled)
                  _ComplaintForm(
                    formKey: _formKey,
                    nameController: _nameController,
                    emailController: _emailController,
                    phoneController: _phoneController,
                    locationController: _locationController,
                    descriptionController: _descriptionController,
                    attachments: _attachments,
                    onPickAttachments: _pickAttachments,
                    onRemoveAttachment: _removeAttachment,
                    isPickingMedia: _isPickingMedia,
                    selectedCategory: _selectedCategory,
                    onCategoryChanged: (category) =>
                        setState(() => _selectedCategory = category),
                    consented: _consented,
                    onConsentChanged: (value) => setState(() {
                      _consented = value;
                      _consentError = false;
                    }),
                    submissionCount: _submissionCount,
                    isSubmitting: _isSubmitting,
                    onSubmit: _submitComplaint,
                    fieldErrors: _fieldErrors,
                    consentError: _consentError,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactBanner extends StatelessWidget {
  const _ContactBanner();

  @override
  Widget build(BuildContext context) => AppPageBanner(
    showContours: false,
    icon: Icons.phone_in_talk_rounded,
    eyebrow: 'LAYANAN RANAH',
    title: ranahComplaintsEnabled ? 'Kontak & Pengaduan' : 'Kontak Darurat',
    subtitle: ranahComplaintsEnabled
        ? 'Hubungi layanan resmi atau laporkan masalah aplikasi'
        : 'Hubungi layanan darurat resmi',
    minHeight: 76,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: 10,
    ),
    iconSize: 37,
    iconGap: AppSpacing.md,
    eyebrowStyle: TextStyle(
      color: context.ranah.accent,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.7,
    ),
  );
}

class _ContactTabs extends StatelessWidget {
  const _ContactTabs({required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            child: _ContactTabButton(
              label: 'Kontak Darurat',
              selected: selectedIndex == 0,
              onTap: () => onSelected(0),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _ContactTabButton(
              label: 'Pengaduan',
              selected: selectedIndex == 1,
              onTap: () => onSelected(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactTabButton extends StatelessWidget {
  const _ContactTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: selected ? tokens.accent : tokens.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: selected ? tokens.accent : tokens.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: AppSizes.minimumTapTarget,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? tokens.onAccent : tokens.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmergencyContactList extends StatelessWidget {
  const _EmergencyContactList({required this.onContactTap, this.onOpenPrivacy});

  final ValueChanged<EmergencyContact> onContactTap;
  final VoidCallback? onOpenPrivacy;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: padangContactRegion,
    builder: (context, _, _) => _contactContent(context),
  );

  Widget _contactContent(BuildContext context) {
    final tokens = context.ranah;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.eruptionBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Nyawa terancam? Telepon sekarang, jangan tunggu pengaduan.',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 13,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(height: 8),
        ContactManagement(
          onOpenPrivacy: onOpenPrivacy,
          repository: contactRepository,
          dialer: PhoneDialer().openDialer,
          builtInBuilder: (context, contact, numberGroup) {
            final original = allEmergencyContacts.firstWhere(
              (c) => c.id == contact.id,
            );
            return _EmergencyContactCard(
              contact: original,
              numberGroup: numberGroup,
              onTap: () => onContactTap(original),
            );
          },
        ),
      ],
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  const _EmergencyContactCard({
    required this.contact,
    required this.numberGroup,
    required this.onTap,
  });

  final EmergencyContact contact;
  final Widget Function(Widget) numberGroup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppCardSurface(
      variant: AppCardVariant.contact,
      minimumHeight: 52,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.eruption,
                  shape: BoxShape.circle,
                ),
                child: Icon(contact.icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          numberGroup(
            TextButton(
              key: ValueKey('call-${contact.id}'),
              onPressed: onTap,
              style: TextButton.styleFrom(
                foregroundColor: contact.numberVerified
                    ? tokens.eruptionText
                    : tokens.warningText,
                minimumSize: const Size(48, 48),
                visualDensity: VisualDensity.standard,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(contact.displayNumber),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComplaintForm extends StatelessWidget {
  const _ComplaintForm({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.locationController,
    required this.descriptionController,
    required this.attachments,
    required this.onPickAttachments,
    required this.onRemoveAttachment,
    required this.isPickingMedia,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.consented,
    required this.onConsentChanged,
    required this.submissionCount,
    required this.isSubmitting,
    required this.onSubmit,
    required this.fieldErrors,
    required this.consentError,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController locationController;
  final TextEditingController descriptionController;
  final List<XFile> attachments;
  final VoidCallback onPickAttachments;
  final ValueChanged<XFile> onRemoveAttachment;
  final bool isPickingMedia;
  final String? selectedCategory;
  final ValueChanged<String?> onCategoryChanged;
  final bool consented;
  final ValueChanged<bool> onConsentChanged;
  final int submissionCount;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final Map<String, String> fieldErrors;
  final bool consentError;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Form(
      key: formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Form Pengaduan',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Laporkan masalah aplikasi, data yang keliru, atau saran ke tim RANAH. Untuk keadaan darurat, gunakan tab Kontak Darurat.',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 13),
            _FormLabel(label: 'Nama Pelapor'),
            _TextInput(
              controller: nameController,
              enabled: !isSubmitting,
              errorText: fieldErrors['nama_pelapor'],
              label: 'Nama pelapor',
              hint: 'Masukkan nama lengkap',
              validator: ComplaintValidation.name,
            ),
            const SizedBox(height: 12),
            _FormLabel(label: 'Email pelapor (atau nomor telepon)'),
            _TextInput(
              controller: emailController,
              enabled: !isSubmitting,
              errorText: fieldErrors['email_pelapor'],
              label: 'Email pelapor',
              hint: 'nama@contoh.id',
              keyboardType: TextInputType.emailAddress,
              validator: (value) => ComplaintValidation.email(
                value,
                required: !ComplaintValidation.hasText(phoneController.text),
              ),
            ),
            const SizedBox(height: 12),
            _FormLabel(label: 'Nomor telepon (opsional)'),
            _TextInput(
              controller: phoneController,
              enabled: !isSubmitting,
              errorText: fieldErrors['nomor_telepon'],
              label: 'Nomor telepon',
              hint: '+62 812-3456-7890',
              keyboardType: TextInputType.phone,
              validator: (value) => ComplaintValidation.hasText(value)
                  ? ComplaintValidation.phone(value)
                  : null,
            ),
            const SizedBox(height: 12),
            const _FormLabel(label: 'Pilih Kategori'),
            Semantics(
              enabled: !isSubmitting,
              child: ExcludeFocus(
                excluding: isSubmitting,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  isExpanded: true,
                  dropdownColor: tokens.surface,
                  style: AppTypography.bodyLarge.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _inputDecoration(
                    context,
                    'Pilih kategori...',
                  ).copyWith(errorText: fieldErrors['kategori']),
                  items: [
                    for (final category in complaintCategories)
                      DropdownMenuItem(
                        value: category,
                        child: Text(
                          category,
                          style: AppTypography.bodyLarge.copyWith(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                  validator: (value) =>
                      value == null ? 'Pilih kategori pengaduan.' : null,
                  onChanged: isSubmitting ? null : onCategoryChanged,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _FormLabel(label: 'Halaman atau fitur'),
            _TextInput(
              controller: locationController,
              enabled: !isSubmitting,
              errorText: fieldErrors['lokasi_kejadian'],
              label: 'Halaman atau fitur',
              hint: 'Contoh: Peta atau Beranda',
              validator: ComplaintValidation.location,
            ),
            const SizedBox(height: 12),
            const _FormLabel(label: 'Tangkapan layar (opsional)'),
            OutlinedButton.icon(
              onPressed: isPickingMedia || isSubmitting
                  ? null
                  : onPickAttachments,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(
                isPickingMedia ? 'Membuka galeri...' : 'Pilih foto dari galeri',
              ),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                foregroundColor: tokens.textPrimary,
                backgroundColor: tokens.surface,
                disabledForegroundColor: tokens.textMuted,
                side: BorderSide(color: tokens.lineStrong),
                minimumSize: const Size(0, AppSizes.minimumTapTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Pilih hingga 3 foto JPG, PNG, atau WebP (maksimal 5 MB per foto).',
                style: TextStyle(color: tokens.textSecondary, fontSize: 13),
              ),
            ),
            if (attachments.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final file in attachments)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.image, color: tokens.textSecondary),
                  title: Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textPrimary),
                  ),
                  trailing: RanahTooltip(
                    message: isSubmitting
                        ? 'Tunggu sampai pengiriman selesai.'
                        : 'Hapus foto dari laporan',
                    child: IconButton(
                      onPressed: isSubmitting
                          ? null
                          : () => onRemoveAttachment(file),
                      icon: Icon(Icons.close, color: tokens.textSecondary),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            const _FormLabel(label: 'Deskripsi masalah'),
            _TextInput(
              controller: descriptionController,
              enabled: !isSubmitting,
              errorText: fieldErrors['deskripsi'],
              label: 'Deskripsi masalah',
              hint: 'Jelaskan apa yang terjadi atau apa yang perlu diperbaiki',
              maxLines: 5,
              validator: ComplaintValidation.description,
            ),
            for (final entry in fieldErrors.entries.where(
              (entry) => entry.key.startsWith('media'),
            ))
              Text(entry.value, style: TextStyle(color: tokens.eruptionText)),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: consented,
              onChanged: isSubmitting
                  ? null
                  : (value) => onConsentChanged(value ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              activeColor: tokens.accent,
              checkColor: tokens.onAccent,
              title: Text(
                'Saya setuju tim RANAH menerima laporan, email, dan lampiran '
                'untuk menindaklanjuti masukan.',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ),
            if (consentError || fieldErrors.containsKey('persetujuan'))
              Text(
                fieldErrors['persetujuan'] ??
                    'Persetujuan diperlukan sebelum mengirim.',
                style: TextStyle(color: tokens.eruptionText),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: isSubmitting || isPickingMedia ? null : onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: tokens.accent,
                foregroundColor: tokens.onAccent,
                minimumSize: const Size(0, AppSizes.minimumTapTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(isSubmitting ? 'MENGIRIM...' : 'KIRIM LAPORAN'),
            ),
            const SizedBox(height: 8),
            Text(
              submissionCount == 0
                  ? 'Belum ada pengaduan yang terkirim dari sesi ini.'
                  : 'Berhasil dikirim dari sesi ini: $submissionCount',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: TextStyle(
          color: tokens.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TextInput extends StatelessWidget {
  const _TextInput({
    required this.controller,
    required this.hint,
    required this.label,
    this.enabled = true,
    this.errorText,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
  });

  final TextEditingController controller;
  final String hint;
  final String label;
  final bool enabled;
  final String? errorText;
  final TextInputType? keyboardType;
  final int maxLines;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: TextStyle(color: tokens.textPrimary, fontSize: 13),
      decoration: _inputDecoration(context, hint).copyWith(
        labelText: label,
        errorText: errorText,
        errorMaxLines: 3,
        suffixIcon: keyboardType == TextInputType.emailAddress
            ? const RanahTooltip(
                message: 'Tim RANAH bisa membalas ke alamat ini.',
              )
            : maxLines > 1
            ? const RanahTooltip(
                message: 'Jelaskan masalah atau saran dalam 10 sampai 10.000 karakter. Hindari menyertakan data pribadi orang lain.',
              )
            : null,
      ),
    );
  }
}

InputDecoration _inputDecoration(BuildContext context, String hint) {
  final tokens = context.ranah;
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: tokens.textMuted, fontSize: 13),
    labelStyle: TextStyle(color: tokens.textSecondary, fontSize: 13),
    filled: true,
    fillColor: tokens.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: tokens.lineStrong),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: tokens.lineStrong),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: tokens.accent, width: 1.5),
    ),
    errorStyle: TextStyle(color: tokens.eruptionText, fontSize: 13),
  );
}
