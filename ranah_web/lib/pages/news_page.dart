import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/home_stories.dart';
import '../services/news_repository.dart' show NewsQuery, defaultNewsQuery;
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';
import '../widgets/home_story_image.dart';

/// Readability veil painted over disaster photography. Photos are mid-tone in
/// both themes, so the scrim stays dark instead of following the page canvas.
const _photoScrim = Color(0xE60B1622);

class NewsPage extends StatefulWidget {
  const NewsPage({
    required this.onStoryTap,
    this.stories = newsStories,
    this.volcanoFilter,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.filters,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onFiltersChanged,
    this.onLoadMore,
    super.key,
  });

  final ValueChanged<HomeStory> onStoryTap;
  final Widget? volcanoFilter;
  final List<HomeStory> stories;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;

  /// When set, filters run on the server and [stories] is already filtered.
  /// Without it, this page filters its local [stories] list.
  final NewsQuery? filters;
  final bool hasMore;
  final bool isLoadingMore;
  final ValueChanged<NewsQuery>? onFiltersChanged;
  final VoidCallback? onLoadMore;

  bool get isServerFiltered => onFiltersChanged != null;

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  final _searchController = TextEditingController();
  late NewsQuery _filters = widget.filters ?? defaultNewsQuery;

  String get _query => _filters.query;
  String get _category => _filters.category;
  String get _region => _filters.region;
  DateTimeRange? get _range => _filters.range;
  NewsEdition get _edition => _filters.edition;

  bool get _hasActiveFilters =>
      _query.isNotEmpty ||
      _category != 'Semua' ||
      _region.isNotEmpty ||
      _range != null;

  List<String> get _categories => [
    'Semua',
    // shortcut: in server mode the chips only list categories already loaded;
    // send a category lookup endpoint when the catalog needs every category.
    ...newsCategories(
      widget.stories.map((s) => s.category).where((s) => s != 'Semua'),
      _category == 'Semua' ? '' : _category,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _syncSearchText();
  }

  @override
  void didUpdateWidget(NewsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.filters;
    // Keep typing untouched: the shell echoes the query the user just typed.
    if (next != null) _filters = next;
  }

  void _syncSearchText() {
    if (_searchController.text != _filters.query) {
      _searchController.text = _filters.query;
    }
  }

  void _update(NewsQuery next) {
    setState(() => _filters = next);
    widget.onFiltersChanged?.call(next);
  }

  void _clearFilters() {
    _searchController.clear();
    _update((
      edition: _edition,
      query: '',
      category: 'Semua',
      region: '',
      range: null,
    ));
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
    final editionStories = widget.stories.where(
      (story) => story.edition == _edition,
    );
    final query = _query.trim().toLowerCase();
    final filteredStories = widget.isServerFiltered
        ? widget.stories
        : editionStories.where((story) {
            final matchesCategory =
                activeCategory == 'Semua' || story.category == activeCategory;
            final matchesRegion = newsRegionMatches(story.region, _region);
            final matchesDate = newsDateMatches(
              story.eventAt,
              _range,
              bulletinDays: story.bulletinDays,
            );
            final matchesQuery =
                query.isEmpty ||
                [
                  story.title,
                  story.summary,
                  story.content,
                  story.category,
                  story.source,
                  story.region,
                ].whereType<String>().any(
                  (field) => field.toLowerCase().contains(query),
                );
            return matchesCategory &&
                matchesRegion &&
                matchesDate &&
                matchesQuery;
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
              RanahSpacing.lg,
              horizontal,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NewsEditionPicker(
                  selected: _edition,
                  showWarnings:
                      widget.isServerFiltered ||
                      _edition == NewsEdition.warnings ||
                      widget.stories.any(
                        (story) => story.edition == NewsEdition.warnings,
                      ),
                  onChanged: (value) => _update((
                    edition: value,
                    query: _query,
                    category: _category,
                    region: _region,
                    range: _range,
                  )),
                ),
                if (_edition == NewsEdition.warnings)
                  const Text('Untuk info resmi BMKG, buka Info BMKG.'),
                const SizedBox(height: RanahSpacing.sm),
                LayoutBuilder(
                  builder: (context, bar) {
                    final wide = bar.maxWidth >= 860;
                    final chips = _CategoryChips(
                      categories: categories,
                      active: activeCategory,
                      onChanged: (value) => _update((
                        edition: _edition,
                        query: _query,
                        category: value,
                        region: _region,
                        range: _range,
                      )),
                    );
                    final search = _SearchField(
                      controller: _searchController,
                      onChanged: (value) => _update((
                        edition: _edition,
                        query: value.trim(),
                        category: _category,
                        region: _region,
                        range: _range,
                      )),
                    );
                    if (!wide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [search, const SizedBox(height: 12), chips],
                      );
                    }
                    return Row(
                      children: [
                        SizedBox(width: 260, child: search),
                        const SizedBox(width: RanahSpacing.md),
                        Expanded(child: chips),
                      ],
                    );
                  },
                ),
                const SizedBox(height: RanahSpacing.md),
                LayoutBuilder(
                  builder: (context, row) {
                    final fields = widget.volcanoFilter == null ? 2 : 3;
                    final columns = row.maxWidth >= 930
                        ? fields
                        : row.maxWidth >= 570
                        ? 2
                        : 1;
                    const gap = RanahSpacing.md;
                    final fieldWidth =
                        (row.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: RanahSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (widget.volcanoFilter != null)
                          SizedBox(
                            width: fieldWidth,
                            height: 48,
                            child: widget.volcanoFilter,
                          ),
                        SizedBox(
                          width: fieldWidth,
                          child: NewsRegionField(
                            key: const ValueKey('web-news-region-filter'),
                            value: _region,
                            locations: widget.stories.map((s) => s.region),
                            onChanged: (value) => _update((
                              edition: _edition,
                              query: _query,
                              category: _category,
                              region: value,
                              range: _range,
                            )),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: NewsDateRangeField(
                            key: const ValueKey('web-news-date-range'),
                            value: _range,
                            onChanged: (value) => _update((
                              edition: _edition,
                              query: _query,
                              category: _category,
                              region: _region,
                              range: value,
                            )),
                          ),
                        ),
                        if (_hasActiveFilters)
                          TextButton.icon(
                            key: const ValueKey('web-news-clear-filters'),
                            onPressed: _clearFilters,
                            style: TextButton.styleFrom(
                              foregroundColor: tokens.accent,
                              minimumSize: const Size(48, 44),
                            ),
                            icon: const Icon(
                              Icons.filter_alt_off_rounded,
                              size: 18,
                            ),
                            label: const Text('Hapus semua filter'),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: RanahSpacing.lg),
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
                  _EmptyNewsState(
                    message: !widget.isServerFiltered
                        ? 'Belum ada berita tersedia dari server.'
                        : _hasActiveFilters
                        ? 'Tidak ada berita yang sesuai dengan filter.'
                        : _edition.emptyMessage,
                  )
                else if (!widget.isServerFiltered && editionStories.isEmpty)
                  _EmptyNewsState(message: _edition.emptyMessage)
                else if (!widget.isServerFiltered && filteredStories.isEmpty)
                  const _EmptyNewsState()
                else ...[
                  _NewsFeed(
                    stories: filteredStories,
                    onStoryTap: widget.onStoryTap,
                  ),
                  if (widget.hasMore)
                    Padding(
                      padding: const EdgeInsets.only(top: RanahSpacing.lg),
                      child: Center(
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('web-news-load-more'),
                          onPressed: widget.isLoadingMore
                              ? null
                              : widget.onLoadMore,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: widget.isLoadingMore
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.expand_more_rounded),
                          label: Text(
                            widget.isLoadingMore
                                ? 'Memuat…'
                                : 'Muat lebih banyak',
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Compact search input used in the news toolbar.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(RanahRadii.sm),
      borderSide: BorderSide(color: tokens.line),
    );
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: tokens.textPrimary, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Cari berita',
          hintStyle: TextStyle(color: tokens.textMuted, fontSize: 14),
          prefixIcon: Icon(Icons.search, color: tokens.textMuted, size: 19),
          filled: true,
          fillColor: tokens.surface,
          contentPadding: EdgeInsets.zero,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: tokens.accent, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// Compact category chips that wrap when the toolbar runs out of room.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.active,
    required this.onChanged,
  });

  final List<String> categories;
  final String active;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      key: const ValueKey('web-news-category-filter'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [for (final category in categories) _chip(tokens, category)],
      ),
    );
  }

  Widget _chip(RanahThemeTokens tokens, String category) {
    final selected = category == active;
    return Material(
      color: selected ? tokens.accent : tokens.surface,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('web-news-category-$category'),
        onTap: () => onChanged(category),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? tokens.accent : tokens.line),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              category,
              style: TextStyle(
                color: selected ? tokens.onAccent : tokens.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asymmetric editorial composition: lead story, two stacked secondaries, then
/// a structured grid when more stories exist.
class _NewsFeed extends StatelessWidget {
  const _NewsFeed({required this.stories, required this.onStoryTap});

  final List<HomeStory> stories;
  final ValueChanged<HomeStory> onStoryTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
        final featured = !largeText && stories.length >= 3 && width >= 760;
        if (!featured) {
          return _StoryGrid(
            stories: stories,
            width: width,
            onStoryTap: onStoryTap,
            singleColumn: largeText,
          );
        }
        final leadHeight = width >= 1024 ? 448.0 : 380.0;
        final lead = stories.first;
        final secondary = stories.skip(1).take(2).toList();
        final rest = stories.skip(3).toList();
        final secondaryHeight = (leadHeight - RanahSpacing.md) / 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: leadHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 3,
                    child: _LeadStoryCard(
                      story: lead,
                      wide: width >= 1024,
                      onTap: () => onStoryTap(lead),
                    ),
                  ),
                  const SizedBox(width: RanahSpacing.md),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        SizedBox(
                          height: secondaryHeight,
                          child: _SecondaryStoryCard(
                            story: secondary[0],
                            onTap: () => onStoryTap(secondary[0]),
                          ),
                        ),
                        const SizedBox(height: RanahSpacing.md),
                        SizedBox(
                          height: secondaryHeight,
                          child: _SecondaryStoryCard(
                            story: secondary[1],
                            onTap: () => onStoryTap(secondary[1]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (rest.isNotEmpty) ...[
              const SizedBox(height: RanahSpacing.lg),
              _StoryGrid(stories: rest, width: width, onStoryTap: onStoryTap),
            ],
          ],
        );
      },
    );
  }
}

class _StoryGrid extends StatelessWidget {
  const _StoryGrid({
    required this.stories,
    required this.width,
    required this.onStoryTap,
    this.singleColumn = false,
  });

  final List<HomeStory> stories;
  final double width;
  final ValueChanged<HomeStory> onStoryTap;
  final bool singleColumn;

  @override
  Widget build(BuildContext context) {
    final columns = singleColumn
        ? 1
        : (width >= 1024 ? 3 : (width >= 640 ? 2 : 1));
    const gap = RanahSpacing.md;
    final cardWidth = columns == 1
        ? width
        : (width - gap * (columns - 1)) / columns;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final story in stories)
          SizedBox(
            width: cardWidth,
            child: _GridStoryCard(story: story, onTap: () => onStoryTap(story)),
          ),
      ],
    );
  }
}

class _StoryMeta extends StatelessWidget {
  const _StoryMeta({
    required this.story,
    this.onPhoto = false,
    this.wrap = false,
  });

  final HomeStory story;
  final bool onPhoto;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final label = story.isApiRecord
        ? story.category.toUpperCase()
        : 'CONTOH \u00B7 ${story.category.toUpperCase()}';
    final source = story.source?.trim();
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        for (final part in [
          label,
          story.dateLabel,
          if (source != null && source.isNotEmpty) source,
        ])
          Text(
            part,
            maxLines: wrap ? null : 1,
            overflow: wrap ? null : TextOverflow.ellipsis,
            style: TextStyle(
              color: onPhoto ? tokens.accentWarm : tokens.accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: .7,
            ),
          ),
      ],
    );
  }
}

class _LeadStoryCard extends StatelessWidget {
  const _LeadStoryCard({
    required this.story,
    required this.wide,
    required this.onTap,
  });

  final HomeStory story;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _HoverCard(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          HomeStoryImage(story: story, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x000B1622), Color(0x660B1622), _photoScrim],
                stops: [.28, .62, 1],
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _StoryMeta(story: story, onPhoto: true),
                const SizedBox(height: 8),
                Text(
                  story.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: wide ? 30 : 25,
                    height: 1.14,
                    letterSpacing: -.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (story.summary.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    story.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xD9FFFFFF),
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Baca selengkapnya',
                      style: TextStyle(
                        color: tokens.accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: tokens.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SecondaryStoryCard extends StatelessWidget {
  const _SecondaryStoryCard({required this.story, required this.onTap});

  final HomeStory story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _HoverCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StoryMeta(story: story),
                  const SizedBox(height: 6),
                  Text(
                    story.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15.5,
                      height: 1.28,
                      letterSpacing: -.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      story.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 12.5,
                        height: 1.42,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 104,
                height: 84,
                child: HomeStoryImage(story: story, fit: BoxFit.cover),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridStoryCard extends StatelessWidget {
  const _GridStoryCard({required this.story, required this.onTap});

  final HomeStory story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _HoverCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: HomeStoryImage(story: story, fit: BoxFit.cover),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StoryMeta(story: story, wrap: true),
                const SizedBox(height: 7),
                Text(
                  story.title,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 17,
                    height: 1.24,
                    letterSpacing: -.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (story.summary.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    story.summary,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 13,
                      height: 1.42,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Glass story card used by the lead, secondary and grid layouts.
class _HoverCard extends StatelessWidget {
  const _HoverCard({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RanahGlassBentoCard(
    onTap: onTap,
    radius: 14,
    padding: EdgeInsets.zero,
    child: child,
  );
}

class NewsPageBanner extends StatelessWidget {
  const NewsPageBanner({this.maxContentWidth, super.key});

  final double? maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return RanahFullWidthTitleBackground(
          color: tokens.surfaceRaised,
          maxContentWidth: maxContentWidth,
          bottomBorder: BorderSide(color: tokens.line),
          showContours: false,
          child: RanahFeatureHeader(
            icon: Icons.newspaper_rounded,
            eyebrow: 'Berita & buletin',
            title: 'Berita Kebencanaan',
            subtitle: 'Informasi kejadian dan pembaruan resmi kebencanaan',
            background: tokens.surfaceRaised,
            borderRadius: BorderRadius.zero,
            border: Border(bottom: BorderSide(color: tokens.line)),
            minHeight: RanahPageHeaderStyle.minHeight,
            compact: compact,
            padding: const EdgeInsets.symmetric(
              horizontal: RanahPageHeaderStyle.horizontalPadding,
              vertical: RanahPageHeaderStyle.verticalPadding,
            ),
            iconSize: RanahPageHeaderStyle.iconSize + 14,
            iconGap: RanahPageHeaderStyle.iconGap,
            eyebrowStyle: RanahPageHeaderStyle.kickerFor(context),
            titleStyle: RanahPageHeaderStyle.titleFor(context),
            subtitleStyle: RanahPageHeaderStyle.subtitleFor(context),
          ),
        );
      },
    );
  }
}

class _EmptyNewsState extends StatelessWidget {
  const _EmptyNewsState({
    this.message = 'Tidak ada berita yang sesuai dengan filter.',
  });

  final String message;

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
        message,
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
