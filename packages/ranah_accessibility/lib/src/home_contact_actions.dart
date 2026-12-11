import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'contact_repository.dart';
import 'ranah_theme_system.dart';

/// Copy and favorite actions for the primary Home number. Rendered inline so
/// they sit inside the same container as the number, never in a separate row.
class HomeContactActions extends StatefulWidget {
  const HomeContactActions({
    required this.repository,
    required this.primaryNumber,
    this.iconSize = 18,
    this.dense = false,
    super.key,
  });

  final ContactRepository repository;
  final String primaryNumber;
  final double iconSize;

  /// Tighter 36 dp boxes for narrow home tiles so the number keeps the space.
  final bool dense;

  @override
  State<HomeContactActions> createState() => _HomeContactActionsState();
}

class _HomeContactActionsState extends State<HomeContactActions> {
  @override
  void initState() {
    super.initState();
    widget.repository.load();
  }

  void _feedback(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        final contact = repo.contacts
            .where(
              (item) =>
                  item.builtIn &&
                  item.verified &&
                  item.numbers.contains(widget.primaryNumber),
            )
            .firstOrNull;
        if (contact == null) return const SizedBox.shrink();
        final size = Size.square(widget.dense ? 36 : 44);
        final tapTarget = widget.dense
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded;
        final style = IconButton.styleFrom(
          minimumSize: size,
          maximumSize: size,
          padding: EdgeInsets.zero,
          tapTargetSize: tapTarget,
          iconSize: widget.iconSize,
          foregroundColor: tokens.textSecondary,
          disabledForegroundColor: tokens.textMuted.withValues(alpha: .5),
        );
        final starStyle = IconButton.styleFrom(
          minimumSize: size,
          maximumSize: size,
          padding: EdgeInsets.zero,
          tapTargetSize: tapTarget,
          iconSize: widget.iconSize,
          foregroundColor: tokens.accentWarm,
          disabledForegroundColor: tokens.textMuted.withValues(alpha: .5),
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Salin nomor ${widget.primaryNumber}',
              style: style,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                try {
                  await Clipboard.setData(
                    ClipboardData(text: widget.primaryNumber),
                  );
                  if (mounted) _feedback('Nomor disalin.');
                } catch (_) {
                  if (mounted) {
                    _feedback('Nomor tidak dapat disalin. Coba lagi.');
                  }
                }
              },
            ),
            IconButton(
              tooltip: repo.restricted
                  ? 'Buka kunci daftar kontak untuk mengubah favorit'
                  : contact.favorite
                  ? 'Hapus dari favorit'
                  : 'Tambahkan ke favorit',
              style: contact.favorite ? starStyle : style,
              icon: Icon(
                contact.favorite
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
              ),
              onPressed: !repo.loaded || repo.restricted
                  ? null
                  : () async {
                      try {
                        await repo.toggleFavorite(contact.id);
                      } catch (_) {
                        if (mounted) {
                          _feedback('Favorit tidak dapat disimpan. Coba lagi.');
                        }
                      }
                    },
            ),
          ],
        );
      },
    );
  }
}
