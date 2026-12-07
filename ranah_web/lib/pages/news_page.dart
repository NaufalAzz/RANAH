import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/home_stories.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';
import '../widgets/home_story_image.dart';

class NewsPage extends StatefulWidget {
  const NewsPage({
    required this.onStoryTap,
    this.stories = newsStories,
    this.volcanoFilter,
    this.isLoading = false,
    this.error,
    this.onRetry,
    super.key,
  });

  final ValueChanged<HomeStory> onStoryTap;
  final Widget? volcanoFilter;
  final List<HomeStory> stories;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _category = 'Semua';
  String _region = '';
  DateTimeRange? _range;

  List<String> get _categories => [
    'Semua',
    ...newsCategories(
      widget.stories.map((s) => s.category).where((s) => s != 'Semua'),
      _category == 'Semua' ? '' : _category,
    ),
  ];

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _category = 'Semua';
      _region = '';
      _range = null;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final activeCategory = categories.contains(_category) ? _category : 'Semua';
    final filteredStories = widget.stories.where((story) {
      final matchesCategory =
          activeCategory == 'Semua' || story.category == activeCategory;
      final matchesRegion = newsRegionMatches(story.region, _region);
      final matchesDate = newsDateMatches(
        story.eventAt,
        _range,
        bulletinDays: story.bulletinDays,
      );
      final searchableText =
          '${story.title} ${story.summary} ${story.category} ${story.date} ${story.content} ${story.source ?? ''} ${story.region ?? ''}'
              .toLowerCase();
      return matchesCategory &&
          matchesRegion &&
          matchesDate &&
          searchableText.contains(_query.toLowerCase());
    }).toList();

    final tokens = context.ranah;
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth < 600;
        final horizontal = mobile ? 16.0 : 36.0;
        final maxWidth = constraints.maxWidth > RanahLayout.maxContentWidth
            ? RanahLayout.maxContentWidth
            : constraints.maxWidth;
        return RanahPageScrollLayout(
          maxContentWidth: maxWidth,
          title: NewsPageBanner(maxContentWidth: maxWidth),
          content: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              RanahSpacing.md,
              horizontal,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value.trim()),
                    style: TextStyle(color: tokens.textPrimary, fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'Cari berita',
                      hintStyle: TextStyle(color: tokens.textMuted),
                      prefixIcon: Icon(
                        Icons.search,
                        color: tokens.textMuted,
                        size: 19,
                      ),
                      filled: true,
                      fillColor: tokens.surfaceRaised,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(RanahRadii.sm),
                        borderSide: BorderSide(color: tokens.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(RanahRadii.sm),
                        borderSide: BorderSide(color: tokens.line),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: RanahSpacing.md),
                LayoutBuilder(
                  builder: (context, filterConstraints) {
                    const gap = RanahSpacing.md;
                    final fields = widget.volcanoFilter == null ? 3 : 4;
                    final columns = filterConstraints.maxWidth >= 930
                        ? fields
                        : filterConstraints.maxWidth >= 570
                        ? 2
                        : 1;
                    final filterWidth =
                        (filterConstraints.maxWidth - gap * (columns - 1)) /
                        columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: RanahSpacing.md,
                      children: [
                        if (widget.volcanoFilter != null)
                          SizedBox(
                            width: filterWidth,
                            height: 56,
                            child: widget.volcanoFilter,
                          ),
                        SizedBox(
                          width: filterWidth,
                          child: DropdownButtonFormField<String>(
                            key: const ValueKey('web-news-category-filter'),
                            initialValue: activeCategory,
                            isExpanded: true,
                            isDense: false,
                            dropdownColor: tokens.surface,
                            icon: Icon(
                              Icons.expand_more,
                              size: 18,
                              color: tokens.textSecondary,
                            ),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: tokens.surfaceRaised,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 3,
                              ),
                              prefixIcon: Icon(
                                Icons.category_outlined,
                                size: 19,
                                color: tokens.accent,
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 29,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                  color: tokens.lineStrong,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                  color: tokens.lineStrong,
                                ),
                              ),
                            ),
                            selectedItemBuilder: (context) => [
                              for (final category in categories)
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kategori',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: tokens.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      category == 'Semua'
                                          ? 'Semua kategori'
                                          : category,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                            items: [
                              for (final category in categories)
                                DropdownMenuItem(
                                  value: category,
                                  child: Text(
                                    category == 'Semua'
                                        ? 'Semua kategori'
                                        : category,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _category = value);
                              }
                            },
                          ),
                        ),
                        SizedBox(
                          width: filterWidth,
                          child: NewsRegionField(
                            key: const ValueKey('web-news-region-filter'),
                            value: _region,
                            locations: widget.stories.map((s) => s.region),
                            onChanged: (value) =>
                                setState(() => _region = value),
                          ),
                        ),
                        SizedBox(
                          width: filterWidth,
                          child: NewsDateRangeField(
                            key: const ValueKey('web-news-date-range'),
                            value: _range,
                            onChanged: (value) =>
                                setState(() => _range = value),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const ValueKey('web-news-clear-filters'),
                    onPressed: _clearFilters,
                    style: TextButton.styleFrom(foregroundColor: tokens.accent),
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Hapus semua filter'),
                  ),
                ),
                const SizedBox(height: RanahSpacing.xl),
                if (widget.isLoading && widget.stories.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(RanahSpacing.xl),
                      child: LoadingSkeleton(),
                    ),
                  )
                else if (widget.error != null && widget.stories.isEmpty)
                  _NewsFeedMessage(
                    message: 'Berita belum dapat dimuat.',
                    onRetry: widget.onRetry,
                  )
                else if (widget.isLoading && widget.stories.isNotEmpty)
                  const LinearProgressIndicator()
                else if (widget.error != null)
                  _NewsFeedMessage(
                    message: 'Pembaruan gagal. Menampilkan data terakhir yang berhasil dimuat.',
                    onRetry: widget.onRetry,
                  )
                else if (widget.stories.isEmpty)
                  const _EmptyNewsState(apiEmpty: true)
                else if (filteredStories.isEmpty)
                  const _EmptyNewsState()
                else
                  LayoutBuilder(
                    builder: (context, gridConstraints) {
                      final columns = gridConstraints.maxWidth < 760 ? 1 : 2;
                      final gap = columns == 1 ? 0.0 : 32.0;
                      final cardWidth = columns == 1
                          ? gridConstraints.maxWidth
                          : (gridConstraints.maxWidth - gap) / columns;
                      return Wrap(
                        spacing: gap,
                        runSpacing: 0,
                        children: [
                          for (var i = 0; i < filteredStories.length; i++)
                            SizedBox(
                              width: cardWidth,
                              child: _NewsStoryCard(
                                story: filteredStories[i],
                                index: i + 1,
                                onTap: () =>
                                    widget.onStoryTap(filteredStories[i]),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class NewsPageBanner extends StatelessWidget {
  const NewsPageBanner({this.maxContentWidth, super.key});

  final double? maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahFullWidthTitleBackground(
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
              Icons.newspaper_rounded,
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
                    'Informasi bencana',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RanahPageHeaderStyle.kicker.copyWith(
                      color: tokens.accent,
                    ),
                  ),
                  Text(
                    'Berita dan Event',
                    maxLines: 1,
                    style: RanahPageHeaderStyle.title.copyWith(
                      color: tokens.textPrimary,
                    ),
                  ),
                  Text(
                    'Informasi terkini seputar bencana',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _NewsStoryCard extends StatelessWidget {
  const _NewsStoryCard({
    required this.story,
    required this.index,
    required this.onTap,
  });

  final HomeStory story;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: tokens.accentSoft,
        highlightColor: tokens.accentSoft,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: tokens.lineStrong),
              bottom: BorderSide(color: tokens.line),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    index.toString().padLeft(2, '0'),
                    style: TextStyle(
                      color: tokens.accentWarm,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      story.isApiRecord
                          ? story.category
                          : 'CONTOH \u00B7 ${story.category}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    story.date,
                    maxLines: 1,
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 11.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                story.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 17.5,
                  height: 1.22,
                  letterSpacing: -.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRect(
                    child: SizedBox(
                      width: 148,
                      height: 96,
                      child: HomeStoryImage(story: story, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      story.summary,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNewsState extends StatelessWidget {
  const _EmptyNewsState({this.apiEmpty = false});

  final bool apiEmpty;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
      ),
      child: Text(
        apiEmpty
            ? 'Belum ada berita tersedia dari server.'
            : 'Tidak ada berita yang sesuai dengan filter.',
        textAlign: TextAlign.center,
        style: TextStyle(color: tokens.textSecondary),
      ),
    );
  }
}

class _NewsFeedMessage extends StatelessWidget {
  const _NewsFeedMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: tokens.textPrimary)),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
        ],
      ),
    );
  }
}
