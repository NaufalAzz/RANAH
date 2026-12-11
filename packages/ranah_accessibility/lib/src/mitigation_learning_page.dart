import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:url_launcher/url_launcher.dart';
import 'guide_illustration.dart';
import 'mitigation_content.dart';
import 'ranah_feature_header.dart';
import 'ranah_theme_system.dart';

Color _lessonAccent(MitigationLesson lesson, RanahThemeTokens tokens) =>
    tokens.blendColor(switch (lesson.id) {
      'before-eruption' => const Color(0xFF1D5FA8),
      'during-eruption' => const Color(0xFF8A5200),
      'evacuation' => const Color(0xFFB21636),
      'after-eruption' => const Color(0xFF0F6B45),
      _ => RanahThemeTokens.light.accent,
    }, lesson.accent);

class MitigationLearningPage extends StatefulWidget {
  const MitigationLearningPage({required this.onBack, super.key});
  final VoidCallback onBack;
  @override
  State<MitigationLearningPage> createState() => _MitigationLearningPageState();
}

class _MitigationLearningPageState extends State<MitigationLearningPage> {
  final _scroll = ScrollController();
  final _stepHeading = FocusNode(debugLabel: 'Mitigation step heading');
  MitigationLesson? _lesson;
  int _step = 0;
  bool _summary = false;
  @override
  void dispose() {
    _stepHeading.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _top() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final lesson = _lesson;
    final headingContext = _stepHeading.context;
    if (lesson == null || headingContext == null) return;
    _stepHeading.requestFocus();
    Scrollable.ensureVisible(
      headingContext,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    if (MediaQuery.supportsAnnounceOf(context)) {
      final message = _summary
          ? 'Ringkasan tahap ${lesson.title}. ${lesson.takeaway}'
          : 'Langkah ${_step + 1} dari ${lesson.steps.length}. ${lesson.steps[_step].title}';
      // ignore: deprecated_member_use
      SemanticsService.announce(message, Directionality.of(context));
    }
  });
  void _choose(MitigationLesson? lesson) {
    setState(() {
      _lesson = lesson;
      _step = 0;
      _summary = false;
    });
    _top();
  }

  void _move(int delta) {
    setState(() {
      _step += delta;
      _summary = false;
    });
    _top();
  }

  Future<void> _source(GuideSource source) async {
    try {
      if (!await launchUrl(
        Uri.parse(source.url),
        mode: LaunchMode.externalApplication,
      ))
        throw StateError('Tidak tersedia');
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tautan belum dapat dibuka. Alamat sumber: ${source.url}',
            ),
          ),
        );
    }
  }

  Widget _text(
    String value, {
    double size = 16,
    Color? color,
    FontWeight weight = FontWeight.normal,
    double height = 1.5,
  }) => Text(
    value,
    style: TextStyle(
      color: color ?? context.ranah.textSecondary,
      fontSize: size,
      fontWeight: weight,
      height: height,
    ),
  );

  Widget _sources(Iterable<GuideSource> values) {
    final tokens = context.ranah;
    final sources = {for (final source in values) source.id: source}.values;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          key: ValueKey('guide-sources-${sources.map((s) => s.id).join('-')}'),
          iconColor: tokens.accent,
          collapsedIconColor: tokens.accent,
          title: _text(
            'Sumber materi',
            color: tokens.textPrimary,
            weight: FontWeight.w600,
          ),
          subtitle: _text(
            'Ringkasan RANAH dari ${sources.map((s) => s.organization).toSet().join(' & ')}',
            size: 13,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            for (final source in sources)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _text(
                      '${source.organization} · ${source.title}',
                      color: tokens.textPrimary,
                      weight: FontWeight.w600,
                    ),
                    _text(source.locator, size: 14),
                    _text('Diakses ${GuideSource.checkedAt}', size: 13),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _source(source),
                        style: TextButton.styleFrom(
                          foregroundColor: tokens.accent,
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Buka sumber resmi'),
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

  Widget _category(
    MitigationLesson lesson,
    int index,
    double width, {
    required bool compact,
  }) {
    final tokens = context.ranah;
    final ink = _lessonAccent(lesson, tokens);
    return SizedBox(
      width: width,
      child: Material(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('guide-category-${lesson.id}'),
          onTap: () => _choose(lesson),
          child: Container(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                : const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ink.withValues(alpha: .55)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(compact ? 7 : 11),
                      decoration: BoxDecoration(
                        color: ink.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        lesson.icon,
                        color: ink,
                        size: compact ? 22 : 30,
                      ),
                    ),
                    if (compact) ...[
                      const SizedBox(width: 10),
                      Expanded(child: _categoryTitle(lesson, compact: true)),
                      const SizedBox(width: 8),
                    ] else
                      const Spacer(),
                    _text(
                      '0${index + 1}',
                      color: ink,
                      size: compact ? 18 : 20,
                      weight: FontWeight.w600,
                      height: compact ? 1.2 : 1.5,
                    ),
                  ],
                ),
                if (!compact) ...[
                  const SizedBox(height: 16),
                  _categoryTitle(lesson, compact: false),
                ],
                const SizedBox(height: 5),
                _text(lesson.subtitle, height: compact ? 1.25 : 1.5),
                SizedBox(height: compact ? 5 : 16),
                Row(
                  children: [
                    Expanded(
                      child: _text(
                        '${lesson.steps.length} langkah bergambar',
                        color: ink,
                        size: 14,
                        weight: FontWeight.w600,
                        height: compact ? 1.25 : 1.5,
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: ink, size: 22),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryTitle(MitigationLesson lesson, {required bool compact}) =>
      _text(
        lesson.title,
        color: context.ranah.textPrimary,
        size: compact ? 19 : 22,
        weight: FontWeight.w600,
        height: compact ? 1.2 : 1.5,
      );

  List<Widget> _overview({required bool compact}) => [
    _text(
      'Pilih tahap yang ingin dipelajari. Baca satu tindakan, lihat ilustrasinya, lalu lanjut sesuai kebutuhan.',
      size: compact ? 14 : 16,
      height: compact ? 1.25 : 1.5,
    ),
    SizedBox(height: compact ? 12 : 22),
    LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 700 ? 2 : 1;
        final gap = compact ? 10.0 : 16.0;
        final width = (box.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < mitigationLessons.length; i++)
              _category(mitigationLessons[i], i, width, compact: compact),
          ],
        );
      },
    ),
    const SizedBox(height: 22),
    _text(
      'Ilustrasi dan materi tersimpan di aplikasi. Membuka tautan sumber memerlukan internet.',
      size: 14,
    ),
    const SizedBox(height: 18),
    _sources(
      mitigationLessons.expand(
        (lesson) => lesson.steps.map((step) => step.source),
      ),
    ),
  ];

  Widget _action(IllustratedGuideStep step, Color ink) {
    final tokens = context.ranah;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(step.title, size: 26),
        const SizedBox(height: 14),
        _text(step.action, size: 20, color: tokens.textPrimary),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surfaceRaised,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.lightbulb_outline_rounded, color: ink, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _text(
                      'Kenapa penting?',
                      color: ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _text(step.reason),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.eruptionBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.eruptionBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _text(
                'Hindari',
                color: tokens.eruptionText,
                weight: FontWeight.w600,
              ),
              const SizedBox(height: 6),
              _text(step.avoid, color: tokens.eruptionText),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heading(String title, {required double size}) => Focus(
    focusNode: _stepHeading,
    skipTraversal: true,
    child: Semantics(
      header: true,
      child: _text(
        title,
        color: context.ranah.textPrimary,
        size: size,
        weight: FontWeight.w600,
      ),
    ),
  );

  List<Widget> _detail(MitigationLesson lesson) {
    final tokens = context.ranah;
    final ink = _lessonAccent(lesson, tokens);
    final onInk = tokens.blendColor(
      RanahThemeTokens.light.onAccent,
      RanahThemeTokens.dark.pageBg,
    );
    final step = lesson.steps[_step];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in mitigationLessons)
            ChoiceChip(
              label: Text(item.title),
              selected: item.id == lesson.id,
              selectedColor: _lessonAccent(item, tokens),
              backgroundColor: tokens.surfaceRaised,
              labelStyle: TextStyle(
                color: item.id == lesson.id ? onInk : tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              checkmarkColor: onInk,
              onSelected: (_) {
                if (item.id != lesson.id) _choose(item);
              },
            ),
        ],
      ),
      const SizedBox(height: 22),
      _text(lesson.title, color: ink, weight: FontWeight.w600, size: 18),
      const SizedBox(height: 8),
      _text(
        _summary
            ? 'Ringkasan tahap'
            : 'Langkah ${_step + 1} dari ${lesson.steps.length}',
        size: 14,
      ),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: _summary ? 1 : (_step + 1) / lesson.steps.length,
          minHeight: 6,
          color: ink,
          backgroundColor: tokens.surfaceRaised,
        ),
      ),
      const SizedBox(height: 22),
      if (_summary) ...[
        _heading(lesson.takeaway, size: 25),
        const SizedBox(height: 18),
        for (var i = 0; i < lesson.steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _text(
              '${i + 1}. ${lesson.steps[i].action}',
              color: tokens.textPrimary,
              size: 18,
            ),
          ),
        _text(
          'Membaca ringkasan bukan penilaian kesiapan atau izin beraktivitas di kawasan bahaya.',
          size: 14,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const ValueKey('guide-choose-another'),
          onPressed: () => _choose(null),
          icon: const Icon(Icons.grid_view_rounded),
          label: const Padding(
            padding: EdgeInsets.all(14),
            child: Text('Pilih panduan lain'),
          ),
        ),
      ] else ...[
        AnimatedSwitcher(
          // Only the incoming step should expose content or own heading focus.
          layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          child: LayoutBuilder(
            key: ValueKey('guide-step-${lesson.id}-$_step'),
            builder: (context, box) {
              final illustration = GuideIllustration(
                key: ValueKey('guide-illustration-${lesson.id}-$_step'),
                step: step,
                accent: lesson.accent,
                controlAccent: ink,
              );
              if (box.maxWidth >= 760)
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: illustration),
                    const SizedBox(width: 24),
                    Expanded(flex: 5, child: _action(step, ink)),
                  ],
                );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  illustration,
                  const SizedBox(height: 22),
                  _action(step, ink),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('guide-step-previous'),
              onPressed: _step > 0 ? () => _move(-1) : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: tokens.textPrimary,
                disabledForegroundColor: tokens.textMuted,
                minimumSize: const Size(48, 52),
                side: BorderSide(color: tokens.lineStrong),
              ),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Sebelumnya'),
            ),
            FilledButton.icon(
              key: const ValueKey('guide-step-next'),
              onPressed: () {
                if (_step == lesson.steps.length - 1) {
                  setState(() => _summary = true);
                  _top();
                } else {
                  _move(1);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: ink,
                foregroundColor: onInk,
                minimumSize: const Size(48, 52),
              ),
              icon: Icon(
                _step == lesson.steps.length - 1
                    ? Icons.summarize_outlined
                    : Icons.arrow_forward_rounded,
              ),
              label: Text(
                _step == lesson.steps.length - 1
                    ? 'Lihat ringkasan'
                    : 'Langkah berikutnya',
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(
            color: tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.line),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: ValueKey('guide-all-steps-${lesson.id}'),
              iconColor: ink,
              collapsedIconColor: ink,
              title: _text(
                'Lihat semua langkah',
                color: tokens.textPrimary,
                weight: FontWeight.w600,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (var i = 0; i < lesson.steps.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: _text(
                      '${i + 1}. ${lesson.steps[i].title}',
                      color: ink,
                      weight: FontWeight.w600,
                    ),
                    subtitle: _text(lesson.steps[i].action),
                    onTap: () {
                      setState(() {
                        _step = i;
                        _summary = false;
                      });
                      _top();
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 18),
      _sources(
        _summary ? lesson.steps.map((item) => item.source) : [step.source],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return PopScope<Object?>(
      canPop: _lesson == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _lesson != null) _choose(null);
      },
      child: ColoredBox(
        color: tokens.pageBg,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 600;
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: constraints.maxWidth > 1100
                    ? 1100
                    : constraints.maxWidth,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: compact
                      ? const EdgeInsets.fromLTRB(16, 4, 16, 16)
                      : const EdgeInsets.all(30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RanahFeatureHeader(
                        icon: Icons.shield_outlined,
                        eyebrow: 'Edukasi kesiapsiagaan',
                        title: 'Panduan Mitigasi',
                        subtitle:
                            'Langkah praktis sebelum, saat, dan pasca erupsi',
                        compact: compact,
                        actions: [
                          RanahHeaderAction(
                            key: const ValueKey('guide-back'),
                            icon: Icons.arrow_back_rounded,
                            label: 'Kembali',
                            onPressed: _lesson == null
                                ? widget.onBack
                                : () => _choose(null),
                          ),
                        ],
                      ),
                      SizedBox(height: compact ? 8 : 12),
                      _text(
                        'Materi edukasi umum. Saat darurat, ikuti arahan PVMBG dan BPBD setempat.',
                        size: 13,
                        height: compact ? 1.3 : 1.5,
                      ),
                      SizedBox(height: compact ? 10 : 16),
                      ...(_lesson == null
                          ? _overview(compact: compact)
                          : _detail(_lesson!)),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
