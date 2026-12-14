import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../models/news_item.dart';
import '../services/news_repository.dart' show NewsQuery, defaultNewsQuery;
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_page_banner.dart';
import '../widgets/news_artwork.dart';
import '../widgets/page_motion.dart';
import '../widgets/ranah_page_route.dart';

class NewsPage extends StatefulWidget {
  const NewsPage({
    super.key,
    this.initialNewsId,
    this.selectionRevision = 0,
    this.items = const [],
    this.volcanoFilter,
    this.loadError,
    this.isLoading = false,
    this.onRetry,
    this.filters,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isUsingStoredData = false,
    this.onFiltersChanged,
    this.onLoadMore,
    this.onOpenArticle,
  });

  final String? initialNewsId;
  final int selectionRevision;
  final Widget? volcanoFilter;
  final List<NewsItem> items;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;
  final NewsQuery? filters;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isUsingStoredData;
  final ValueChanged<NewsQuery>? onFiltersChanged;
  final VoidCallback? onLoadMore;
  final Future<NewsItem?> Function(NewsItem item)? onOpenArticle;

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  static const _allCategories = '__all_categories__';

  final _searchController = TextEditingController();
  late NewsQuery _filters = widget.filters ?? defaultNewsQuery;
  NewsItem? _selectedItem;

  bool get _isServerFiltered => widget.onFiltersChanged != null;
  String get _query => _filters.query;
  String get _category =>
      _filters.category == 'Semua' ? _allCategories : _filters.category;
  String get _region => _filters.region;
  DateTimeRange? get _range => _filters.range;
  NewsEdition get _edition => _filters.edition;

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _category != _allCategories ||
      _region.isNotEmpty ||
      _range != null;

  Iterable<NewsItem> get _editionItems =>
      widget.items.where((item) => item.edition == _edition);

  List<String> get _categories => newsCategories(
    widget.items.map((s) => s.category),
    _category == _allCategories ? '' : _category,
  );

  @override
  void initState() {
    super.initState();
    _selectNewsById(widget.initialNewsId);
  }

  @override
  void didUpdateWidget(covariant NewsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final filters = widget.filters;
    if (filters != null && filters != _filters) _filters = filters;
    if (oldWidget.selectionRevision != widget.selectionRevision ||
        oldWidget.initialNewsId != widget.initialNewsId) {
      _selectNewsById(widget.initialNewsId);
    } else if (oldWidget.items != widget.items) {
      _selectNewsById(
        _selectedItem?.id ??
            (oldWidget.items.isEmpty ? widget.initialNewsId : null),
      );
    }
  }

  void _selectNewsById(String? id) {
    _selectedItem = null;
    if (id == null) return;
    for (final item in widget.items) {
      if (item.id == id) {
        _selectedItem = item;
        return;
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<NewsItem> get _filteredNews {
    if (_isServerFiltered) return widget.items;
    final query = _query.trim().toLowerCase();
    return _editionItems.where((item) {
      final matchesCategory =
          _category == _allCategories || item.category == _category;
      final matchesRegion = newsRegionMatches(item.region, _region);
      final matchesDate = newsDateMatches(
        item.eventAt,
        _range,
        bulletinDays: item.bulletinDays,
      );
      final matchesQuery =
          query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.summary.toLowerCase().contains(query) ||
          item.body.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          (item.source ?? '').toLowerCase().contains(query) ||
          (item.region ?? '').toLowerCase().contains(query);
      return matchesCategory && matchesRegion && matchesDate && matchesQuery;
    }).toList();
  }

  NewsQuery _with({
    NewsEdition? edition,
    String? query,
    String? category,
    String? region,
    DateTimeRange? range,
    bool clearRange = false,
  }) => (
    edition: edition ?? _filters.edition,
    query: query ?? _filters.query,
    category: category ?? _filters.category,
    region: region ?? _filters.region,
    range: clearRange ? null : (range ?? _filters.range),
  );

  void _update(NewsQuery filters) {
    setState(() => _filters = filters);
    widget.onFiltersChanged?.call(filters);
  }

  void _applySearchText(String value) => _update(_with(query: value));

  void _clearFilters() {
    _searchController.clear();
    _update(_with(query: '', category: 'Semua', region: '', clearRange: true));
  }

  void _openItem(NewsItem item) {
    final loader = widget.onOpenArticle;
    if (loader == null) {
      setState(() => _selectedItem = item);
      return;
    }
    final navigator = Navigator.of(context);
    navigator.push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => NewsArticlePage(
          load: () => loader(item),
          onBack: () => navigator.pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: AppBackground.of(context),
      child: RanahPageSwitcher(
        rootPageKey: const ValueKey('news-list'),
        child: _selectedItem == null
            ? _NewsListContent(
                key: const ValueKey('news-list'),
                volcanoFilter: widget.volcanoFilter,
                categories: _categories,
                regions: widget.items.map((item) => item.region),
                selectedCategory: _category,
                selectedRegion: _region,
                range: _range,
                searchController: _searchController,
                items: _filteredNews,
                hasPublishedNews: widget.items.isNotEmpty,
                emptyEditionMessage: _isServerFiltered
                    ? (_hasActiveFilters
                          ? 'Tidak ada berita yang sesuai dengan filter.'
                          : _edition.emptyMessage)
                    : (_editionItems.isEmpty && widget.items.isNotEmpty
                          ? _edition.emptyMessage
                          : null),
                editionPicker: NewsEditionPicker(
                  selected: _edition,
                  showWarnings:
                      _isServerFiltered ||
                      _edition == NewsEdition.warnings ||
                      widget.items.any(
                        (item) => item.edition == NewsEdition.warnings,
                      ),
                  onChanged: (value) => _update(_with(edition: value)),
                ),
                showWarningNote: _edition == NewsEdition.warnings,
                loadError: widget.loadError,
                isLoading: widget.isLoading,
                onRetry: widget.onRetry,
                hasMore: widget.hasMore,
                isLoadingMore: widget.isLoadingMore,
                isUsingStoredData: widget.isUsingStoredData,
                onLoadMore: widget.onLoadMore,
                onQueryChanged: _applySearchText,
                onCategorySelected: (value) => _update(
                  _with(category: value == _allCategories ? 'Semua' : value),
                ),
                onRegionSelected: (value) => _update(_with(region: value)),
                onRangeSelected: (value) => _update(_with(range: value)),
                onClearFilters: _clearFilters,
                onItemSelected: _openItem,
              )
            : _NewsDetailContent(
                key: ValueKey('news-detail-${_selectedItem!.title}'),
                item: _selectedItem!,
                onBack: () => setState(() => _selectedItem = null),
              ),
      ),
    );
  }
}

class _NewsListContent extends StatelessWidget {
  const _NewsListContent({
    required this.categories,
    required this.regions,
    required this.selectedCategory,
    required this.selectedRegion,
    required this.range,
    required this.searchController,
    required this.items,
    required this.hasPublishedNews,
    required this.emptyEditionMessage,
    required this.editionPicker,
    required this.showWarningNote,
    this.volcanoFilter,
    required this.loadError,
    required this.isLoading,
    required this.onRetry,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isUsingStoredData = false,
    this.onLoadMore,
    required this.onQueryChanged,
    required this.onCategorySelected,
    required this.onRegionSelected,
    required this.onRangeSelected,
    required this.onClearFilters,
    required this.onItemSelected,
    super.key,
  });

  final List<String> categories;
  final Iterable<String?> regions;
  final String selectedCategory;
  final String selectedRegion;
  final DateTimeRange? range;
  final TextEditingController searchController;
  final List<NewsItem> items;
  final bool hasPublishedNews;
  final String? emptyEditionMessage;
  final Widget editionPicker;
  final bool showWarningNote;
  final Widget? volcanoFilter;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isUsingStoredData;
  final VoidCallback? onLoadMore;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<String> onRegionSelected;
  final ValueChanged<DateTimeRange> onRangeSelected;
  final VoidCallback onClearFilters;
  final ValueChanged<NewsItem> onItemSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return ListView(
      key: const PageStorageKey('news-list-scroll'),
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      children: [
        const _NewsSectionBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: editionPicker,
        ),
        if (showWarningNote)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: Text('Untuk info resmi BMKG, buka Info BMKG.'),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          child: _NewsSearchField(
            controller: searchController,
            onChanged: onQueryChanged,
          ),
        ),
        if (volcanoFilter != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: volcanoFilter,
          ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SizedBox(
            height: AppSizes.minimumTapTarget,
            child: ListView.separated(
              key: const ValueKey('news-category-filter'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: categories.length + 1,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = index == 0
                    ? _NewsPageState._allCategories
                    : categories[index - 1];
                final selected = category == selectedCategory;
                return Material(
                  color: selected ? tokens.accent : tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onCategorySelected(category),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: AppSizes.minimumTapTarget,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: selected ? tokens.accent : tokens.line,
                        ),
                      ),
                      child: Text(
                        category == _NewsPageState._allCategories
                            ? 'Semua'
                            : category,
                        style: TextStyle(
                          color: selected
                              ? tokens.onAccent
                              : tokens.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Row(
            children: [
              Expanded(
                child: NewsRegionField(
                  key: const ValueKey('news-region-filter'),
                  value: selectedRegion,
                  locations: regions,
                  onChanged: onRegionSelected,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NewsDateRangeField(
                  key: const ValueKey('news-date-range'),
                  value: range,
                  onChanged: onRangeSelected,
                ),
              ),
            ],
          ),
        ),
        if (selectedCategory != _NewsPageState._allCategories ||
            selectedRegion.isNotEmpty ||
            range != null ||
            searchController.text.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('news-clear-filters'),
              onPressed: onClearFilters,
              style: TextButton.styleFrom(
                foregroundColor: tokens.accent,
                minimumSize: const Size(48, 44),
              ),
              icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
              label: const Text('Hapus semua filter'),
            ),
          ),
        const SizedBox(height: 30),
        if (items.isEmpty)
          _EmptyNewsResults(
            hasPublishedNews: hasPublishedNews,
            emptyEditionMessage: emptyEditionMessage,
            loadError: loadError,
            isLoading: isLoading,
            onRetry: onRetry,
          )
        else ...[
          if (isUsingStoredData)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Text(
                'Menampilkan berita tersimpan di perangkat. Pencarian dan filter hanya mencakup data ini.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 13),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: _NewsLeadCard(
              item: items.first,
              onTap: () => onItemSelected(items.first),
            ),
          ),
          for (final item in items.skip(1)) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _NewsStreamCard(
                item: item,
                onTap: () => onItemSelected(item),
              ),
            ),
          ],
          if (hasMore)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              child: FilledButton.tonalIcon(
                key: const ValueKey('news-load-more'),
                onPressed: isLoadingMore ? null : onLoadMore,
                icon: const Icon(Icons.expand_more_rounded),
                label: Text(isLoadingMore ? 'Memuat…' : 'Muat lebih banyak'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.minimumTapTarget),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _NewsSectionBanner extends StatelessWidget {
  const _NewsSectionBanner({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppPageBanner(
      icon: Icons.newspaper_rounded,
      eyebrow: 'Berita & buletin',
      title: 'Berita Kebencanaan',
      subtitle: 'Informasi kejadian dan pembaruan resmi kebencanaan',
      accent: tokens.accent,
      actions: [
        if (onBack != null)
          RanahHeaderAction(
            icon: Icons.arrow_back_rounded,
            label: 'Kembali',
            onPressed: onBack,
          ),
      ],
      minHeight: AppSizes.pageBannerMinHeight,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      iconSize: 38,
      iconGap: AppSpacing.lg,
      titleStyle: AppTypography.pageTitle.copyWith(
        color: tokens.textPrimary,
        fontSize: 20,
        height: 1.1,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Full-width lead story: photo header, tonal body, no divider lines.
class _NewsLeadCard extends StatelessWidget {
  const _NewsLeadCard({required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      onTap: onTap,
      radius: AppRadii.card,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: NewsArtwork(
              item: item,
              featured: true,
              borderRadius: BorderRadius.zero,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NewsMeta(item: item),
                const SizedBox(height: 7),
                Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 23,
                    height: 1.16,
                    letterSpacing: -.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.summary.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 13,
                      height: 1.45,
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

/// Framed tonal card in the mobile stream; the thumbnail collapses cleanly
/// when an article has no photo so the text takes the full width.
class _NewsStreamCard extends StatelessWidget {
  const _NewsStreamCard({required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final hasPhoto = item.imageUrl != null;
    return RanahGlassBentoCard(
      onTap: onTap,
      radius: AppRadii.card,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NewsMeta(item: item),
                const SizedBox(height: 6),
                Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 16,
                    height: 1.25,
                    letterSpacing: -.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (item.summary.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12.5,
                      height: 1.42,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasPhoto) ...[
            const SizedBox(width: 12),
            SizedBox(
              width: 88,
              height: 88,
              child: NewsArtwork(
                item: item,
                featured: false,
                height: 88,
                borderRadius: BorderRadius.circular(AppRadii.image),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Category eyebrow plus date metadata, shared by both card types.
class _NewsMeta extends StatelessWidget {
  const _NewsMeta({required this.item});

  final NewsItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final label = item.timeLabel;
    final source = item.source?.trim();
    final metaStyle = TextStyle(
      color: tokens.textMuted,
      fontSize: 10.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        Text(
          item.category.toUpperCase(),
          style: TextStyle(
            color: item.accent,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: .7,
          ),
        ),
        if (label != null) Text(label, style: metaStyle),
        if (source != null && source.isNotEmpty) Text(source, style: metaStyle),
      ],
    );
  }
}

class _NewsSearchField extends StatelessWidget {
  const _NewsSearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SizedBox(
      height: AppSizes.minimumTapTarget,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(color: tokens.textPrimary, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Cari berita...',
          hintStyle: TextStyle(color: tokens.textMuted, fontSize: 14),
          prefixIcon: Icon(Icons.search_rounded, color: tokens.textMuted),
          filled: true,
          fillColor: tokens.surface,
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            borderSide: BorderSide(color: tokens.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            borderSide: BorderSide(color: tokens.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            borderSide: BorderSide(color: tokens.accent, width: 2),
          ),
        ),
      ),
    );
  }
}

class _EmptyNewsResults extends StatelessWidget {
  const _EmptyNewsResults({
    required this.hasPublishedNews,
    required this.emptyEditionMessage,
    this.loadError,
    this.isLoading = false,
    this.onRetry,
  });

  final bool hasPublishedNews;
  final String? emptyEditionMessage;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: tokens.line),
          boxShadow: tokens.elevation,
        ),
        child: Column(
          children: [
            Text(
              isLoading
                  ? 'Memuat berita dari server...'
                  : loadError != null
                  ? 'Berita belum dapat dimuat dari server. Periksa koneksi lalu coba lagi.'
                  : emptyEditionMessage ??
                        (hasPublishedNews
                            ? 'Berita tidak ditemukan. Coba kata kunci atau kategori lain.'
                            : 'Belum ada berita yang dipublikasikan.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 14),
            ),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LoadingSkeleton(),
              )
            else if (loadError != null && onRetry != null)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
          ],
        ),
      ),
    );
  }
}

class NewsArticlePage extends StatefulWidget {
  const NewsArticlePage({required this.load, required this.onBack, super.key});

  final Future<NewsItem?> Function() load;
  final VoidCallback onBack;

  @override
  State<NewsArticlePage> createState() => _NewsArticlePageState();
}

class _NewsArticlePageState extends State<NewsArticlePage> {
  late Future<NewsItem?> _article = widget.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<NewsItem?>(
        future: _article,
        builder: (context, snapshot) {
          final article = snapshot.data;
          if (article != null) {
            return _NewsDetailContent(item: article, onBack: widget.onBack);
          }
          return Column(
            children: [
              _NewsSectionBanner(onBack: widget.onBack),
              Expanded(
                child: Center(
                  child: snapshot.connectionState != ConnectionState.done
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                snapshot.hasError
                                    ? 'Artikel belum dapat dimuat.'
                                    : 'Artikel tidak tersedia.',
                                textAlign: TextAlign.center,
                              ),
                              if (snapshot.hasError)
                                TextButton(
                                  onPressed: () => setState(() {
                                    _article = widget.load();
                                  }),
                                  child: const Text('Coba lagi'),
                                ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _NewsDetailContent extends StatelessWidget {
  const _NewsDetailContent({
    required this.item,
    required this.onBack,
    super.key,
  });

  final NewsItem item;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Column(
      children: [
        _NewsSectionBanner(onBack: onBack),
        Expanded(
          child: Container(
            decoration: AppBackground.of(context),
            child: ListView(
              key: const PageStorageKey('news-detail-scroll'),
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
              children: [
                if (item.imageUrl != null)
                  AspectRatio(
                    aspectRatio: 1.8,
                    child: NewsArtwork(item: item, featured: true),
                  ),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(10, 12, 10, 0),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: tokens.line),
                    boxShadow: tokens.elevation,
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.category.toUpperCase(),
                        style: TextStyle(
                          color: item.accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 22,
                          height: 1.24,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (item.region != null)
                        Text(
                          'Wilayah: ${item.region}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (item.timeLabel case final timeLabel?) ...[
                        const SizedBox(height: 3),
                        Text(
                          timeLabel,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (item.eventAt != null &&
                          item.bulletinDays == null &&
                          item.publishedAt.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Diterbitkan: ${item.publishedAt}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (item.expiresAt != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Berakhir: ${_formatSourceDate(item.expiresAt!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (item.retrievedAt != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Data diambil: ${_formatSourceDate(item.retrievedAt!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 8),
                      if (item.author != null)
                        Text(
                          'Penulis: ${item.author}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (item.imageUrl != null && item.imageCaption != null)
                        Text(
                          item.imageCaption!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 12),
                      Text(
                        readableNewsBody(item.title, item.body),
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(fontSize: 16, height: 1.55),
                      ),
                      const SizedBox(height: 12),
                      NewsSourceLink(
                        source: _displaySource(item),
                        url: item.sourceUrl,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _formatSourceDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String _displaySource(NewsItem item) =>
    item.source?.toUpperCase().contains('BNPB') ?? false
    ? 'BNPB'
    : item.source ?? 'belum dicantumkan';
