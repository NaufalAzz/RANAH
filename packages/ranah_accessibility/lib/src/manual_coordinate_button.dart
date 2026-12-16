import 'package:flutter/material.dart';

class ManualCoordinateButton extends StatelessWidget {
  const ManualCoordinateButton({required this.onSelected, super.key});
  final void Function(double latitude, double longitude) onSelected;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    child: const Text('Masukkan koordinat'),
    onPressed: () async {
      final form = GlobalKey<FormState>();
      late double latitude, longitude;
      Widget field(String label, int limit, ValueChanged<double> save) =>
          TextFormField(
            decoration: InputDecoration(labelText: label),
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            validator: (raw) {
              final value = double.tryParse(
                (raw ?? '').trim().replaceAll(',', '.'),
              );
              if (value == null || !value.isFinite || value.abs() > limit)
                return 'Isi angka antara -$limit dan $limit.';
              return null;
            },
            onSaved: (raw) =>
                save(double.parse(raw!.trim().replaceAll(',', '.'))),
          );
      final chosen = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('Masukkan koordinat'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                field('Lintang', 90, (v) => latitude = v),
                field('Bujur', 180, (v) => longitude = v),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                form.currentState!.save();
                Navigator.pop(dialog, true);
              },
              child: const Text('Tampilkan titik'),
            ),
          ],
        ),
      );
      if (chosen == true && context.mounted) onSelected(latitude, longitude);
    },
  );
}
