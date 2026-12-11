import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

class FeaturePlaceholderPage extends StatelessWidget {
  const FeaturePlaceholderPage({
    required this.title,
    required this.description,
    required this.icon,
    super.key,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: tokens.line),
                ),
                child: Icon(icon, color: tokens.accent, size: 42),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Chip(
                avatar: Icon(
                  Icons.construction_outlined,
                  size: 18,
                  color: tokens.accent,
                ),
                label: Text(
                  'Fondasi UI',
                  style: TextStyle(color: tokens.textPrimary),
                ),
                backgroundColor: tokens.surface,
                side: BorderSide(color: tokens.line),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
