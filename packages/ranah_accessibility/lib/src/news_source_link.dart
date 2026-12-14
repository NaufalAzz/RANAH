import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class NewsSourceLink extends StatelessWidget {
  const NewsSourceLink({required this.source, this.url, super.key});

  final String source;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url ?? '');
    final label = 'Sumber: $source';
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return Text(label, style: Theme.of(context).textTheme.bodySmall);
    }

    return TextButton.icon(
      icon: const Icon(Icons.open_in_new, size: 16),
      label: Text(label),
      onPressed: () async {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {
          // The platform can reject opening an external browser.
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tautan sumber belum dapat dibuka.')),
          );
        }
      },
    );
  }
}
