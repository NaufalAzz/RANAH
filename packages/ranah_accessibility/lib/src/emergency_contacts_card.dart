import 'package:flutter/material.dart';
import 'phone_actions.dart';
import 'ranah_theme_system.dart';

class QuickEmergencyContact {
  const QuickEmergencyContact({
    required this.name,
    required this.numbers,
    required this.source,
    required this.verified,
    this.icon = Icons.phone_in_talk_rounded,
  });
  final String name;
  final List<String> numbers;
  final String source;
  final bool verified;
  final IconData icon;
}

class EmergencyContactsCard extends StatelessWidget {
  const EmergencyContactsCard({
    required this.contacts,
    this.onOpenAll,
    this.openDialer,
    super.key,
  });
  final List<QuickEmergencyContact> contacts;
  final VoidCallback? onOpenAll;
  final Future<void> Function(String)? openDialer;

  Future<void> _call(
    BuildContext context,
    QuickEmergencyContact contact,
  ) async {
    await confirmContactDial(
      context,
      name: contact.name,
      numbers: contact.numbers,
      source: contact.source,
      dialer: openDialer,
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme.apply(
        bodyColor: Theme.of(context).colorScheme.onSurface,
        displayColor: Theme.of(context).colorScheme.onSurface,
      ),
    ),
    child: Builder(builder: _buildCard),
  );

  Widget _buildCard(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: tokens.eruptionBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.eruptionBorder),
                ),
                child: Icon(
                  Icons.phone_in_talk_rounded,
                  color: tokens.eruptionText,
                  size: 17,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kontak Darurat',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    Text(
                      'Akses cepat layanan bantuan',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final contact in contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: BoxDecoration(
                    color: tokens.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.line),
                  ),
                  child: Semantics(
                    label:
                        '${contact.name}, ${contact.numbers.join(' atau ')}. Buka pilihan telepon',
                    button: true,
                    enabled: contact.verified && contact.numbers.isNotEmpty,
                    excludeSemantics: true,
                    child: InkWell(
                      key: ValueKey('home-emergency-${contact.name}'),
                      onTap: contact.verified && contact.numbers.isNotEmpty
                          ? () => _call(context, contact)
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      splashColor: tokens.accentSoft,
                      highlightColor: tokens.accentSoft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final compact =
                                box.maxWidth <
                                MediaQuery.textScalerOf(context).scale(360);
                            final label = Row(
                              children: [
                                Icon(
                                  contact.icon,
                                  color: tokens.eruptionText,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        contact.name,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: 15,
                                          height: 1.3,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        contact.verified
                                            ? 'Layanan bantuan'
                                            : 'Nomor belum terverifikasi',
                                        style: TextStyle(
                                          color: tokens.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                            final number = Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  Icons.call_outlined,
                                  size: 16,
                                  color: tokens.textMuted,
                                ),
                                Text(
                                  contact.numbers.join(' / '),
                                  style: TextStyle(
                                    color: tokens.accent,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            );
                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  label,
                                  const SizedBox(height: 7),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 32),
                                    child: number,
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: label),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: number,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Text(
            'Ketersediaan layanan bergantung wilayah dan jaringan telepon.',
            style: TextStyle(color: tokens.textMuted, fontSize: 12),
          ),
          if (onOpenAll != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onOpenAll,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                style: TextButton.styleFrom(
                  foregroundColor: tokens.accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                label: const Text(
                  'Lihat semua kontak',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
