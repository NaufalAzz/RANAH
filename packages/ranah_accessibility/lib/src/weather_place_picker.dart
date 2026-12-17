import 'package:flutter/material.dart';

import 'ranah_glass_bento_card.dart';
import 'ranah_theme_system.dart';
import 'ranah_weather.dart';

/// One picker for Web and Android: GPS or an Indonesian place search.
Future<RanahWeatherPlace?> showRanahWeatherPlacePicker(
  BuildContext context, {
  required Future<RanahWeatherPlace?> Function() useGps,
}) => showDialog<RanahWeatherPlace>(
  context: context,
  builder: (_) => _WeatherPlaceDialog(useGps: useGps),
);

class _WeatherPlaceDialog extends StatefulWidget {
  const _WeatherPlaceDialog({required this.useGps});

  final Future<RanahWeatherPlace?> Function() useGps;

  @override
  State<_WeatherPlaceDialog> createState() => _WeatherPlaceDialogState();
}

class _WeatherPlaceDialogState extends State<_WeatherPlaceDialog> {
  final _controller = TextEditingController();
  List<RanahWeatherPlaceResult> _results = const [];
  bool _searching = false;
  bool _locating = false;
  bool _searched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    final place = await widget.useGps();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (place == null) {
      setState(() => _locating = false);
      return;
    }
    Navigator.of(context).pop(place);
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.length < 2) return;
    setState(() {
      _searching = true;
      _searched = true;
    });
    final results = await searchRanahWeatherPlaces(query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: RanahGlassBentoCard(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pilih lokasi cuaca',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _locating ? null : _useGps,
                icon: _locating
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Gunakan Lokasi Saat Ini (GPS)'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: const InputDecoration(
                  labelText: 'Cari kota atau kecamatan',
                  hintText: 'Contoh: Padang Panjang',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_results.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _results.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: tokens.line),
                    itemBuilder: (context, index) {
                      final result = _results[index];
                      return ListTile(
                        title: Text(result.name),
                        subtitle: result.admin1 == null
                            ? null
                            : Text(result.admin1!),
                        onTap: () => Navigator.of(context).pop(
                          RanahWeatherPlace(
                            latitude: result.latitude,
                            longitude: result.longitude,
                            label: result.label,
                            province: result.admin1,
                            source: RanahWeatherPlaceSource.manual,
                          ),
                        ),
                      );
                    },
                  ),
                )
              else if (_searched)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Tempat tidak ditemukan. Coba nama lain.',
                    style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _searching ? null : _search,
                  child: const Text('Cari'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
