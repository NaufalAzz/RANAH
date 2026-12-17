import 'dart:async';

import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter/material.dart';

import '../data/home_stories.dart';
import '../data/emergency_contacts.dart';
import '../services/browser_geolocation.dart';
import '../services/news_repository.dart';
import '../models/gunung_data.dart';
import '../services/gunung_repository.dart';
import '../services/administrative_area_lookup.dart';
import '../services/hazard_analysis_repository.dart';
import '../pages/map_page.dart';
import '../pages/menu_page.dart';
import '../pages/evacuation_route_page.dart';
import '../pages/news_detail_page.dart';
import '../pages/news_page.dart';
import '../pages/notifications_page.dart';
import '../services/notifications_repository.dart';
import '../services/web_history.dart';
import '../pages/home_page.dart';
import '../pages/emergency_contacts_page.dart';
import '../pages/admin_login_page.dart';
import '../pages/admin_panel_page.dart';
import '../pages/mitigation_guide_page.dart';
import '../pages/volcanic_activity_page.dart';
import '../pages/volcano_report_page.dart';
import '../pages/weather_page.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_background.dart';
import '../widgets/ranah_header.dart';

enum _Page {
  home,
  map,
  evacuationRoute,
  activity,
  volcanoReport,
  news,
  contact,
  mitigation,
  menu,
  weather,
  notifications,
  story,
  adminLogin,
  adminPreview,
}

class RanahShell extends StatefulWidget {
  const RanahShell({
    this.newsRepository,
    this.voiceEngine,
    this.gunungRepository,
    this.locationReader,
    this.areaLookup,
    this.hazardAnalysisRepository,
    this.osmLoader,
    this.volcanoMapTilesEnabled = true,
    super.key,
  });

  final NewsRepository? newsRepository;
  final VoiceEngine? voiceEngine;
  final GunungDataRepository? gunungRepository;
  final BrowserLocationReader? locationReader;
  final AdministrativeAreaLookup? areaLookup;
  final HazardAnalysisRepository? hazardAnalysisRepository;
  final MapOsmReferenceLoader? osmLoader;
  final bool volcanoMapTilesEnabled;

  @override
  State<RanahShell> createState() => _RanahShellState();
}

class _RanahShellState extends State<RanahShell> {
  late _Page _page;
  final List<_Page> _voiceHistory = [];
  _Page _reportReturnPage = _Page.map;
  _Page _storyReturnPage = _Page.home;
  _Page _mitigationReturnPage = _Page.home;
  _Page _notificationsReturnPage = _Page.home;
  _Page _activityReturnPage = _Page.map;
  _Page _contactsReturnPage = _Page.home;
  final _Page _routeReturnPage = _Page.map;
  Timer? _newsTimer;
  Timer? _notificationTimer;
  int _earthquakeCount = 0;
  late final NotificationsRepository _notificationRepository;
  BrowserLocation? _mapLocation;
  BrowserAdministrativeArea? _mapArea;
  bool _mapEverOpened = false;
  GunungRecord? _selectedVolcano;
  HomeStory? _selectedStory;
  String? _pendingStoryId;
  int? _pendingVolcanoId;
  StreamSubscription<void>? _webHistorySubscription;
  late final NewsRepository _newsRepository;
  late final GunungDataRepository _gunungRepository;
  final CriticalAlertManager _alerts = CriticalAlertManager();
  List<HomeStory> _newsStories = const [];
  List<HomeStory> _homeStories = const [];
  bool _homeNewsLoading = false;
  bool _homeNewsLoaded = false;
  String? _homeNewsError;
  bool _newsLoaded = false;
  NewsQuery _newsQuery = defaultNewsQuery;
  int _newsPage = 1;
  bool _newsHasMore = false;
  bool _newsLoadingMore = false;
  int _newsRequest = 0;
  Timer? _newsDebounce;
  bool _storyError = false;
  int _storyRequest = 0;
  List<GunungRecord> _gunung = const [];
  bool _newsLoading = false;
  bool _gunungLoading = false;
  bool _gunungLoaded = false;
  String? _newsError;
  String? _gunungError;
  bool _homeHeaderSolid = false;

  bool _onHomeScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    // Settle the surface after the first deliberate scroll, before hero text
    // or the next section can slide beneath the on-image controls.
    final solid = notification.metrics.extentBefore >= 24;
    if (_homeHeaderSolid != solid) setState(() => _homeHeaderSolid = solid);
    return false;
  }

  String _pathForPage(_Page page) => switch (page) {
    _Page.home => '/',
    _Page.map => '/peta',
    _Page.evacuationRoute => '/simulasi-rute',
    _Page.activity => '/aktivitas',
    _Page.volcanoReport =>
      '/gunung/${_selectedVolcano?.id ?? _pendingVolcanoId ?? ''}',
    _Page.news => '/berita',
    _Page.story =>
      '/berita/${Uri.encodeComponent(_selectedStory?.id ?? _pendingStoryId ?? '')}',
    _Page.contact => '/kontak',
    _Page.mitigation => '/panduan',
    _Page.menu => '/menu',
    _Page.weather => '/cuaca',
    _Page.notifications => '/info-bmkg',
    _Page.adminLogin || _Page.adminPreview => '/admin',
  };

  _Page _pageForPath(String path) {
    final segments = path.split('/').where((part) => part.isNotEmpty).toList();
    if (segments.isEmpty) return _Page.home;
    switch (segments.first) {
      case 'admin':
        return _Page.adminLogin;
      case 'peta':
        _mapEverOpened = true;
        return _Page.map;
      case 'simulasi-rute':
        _mapEverOpened = true;
        return _Page.evacuationRoute;
      case 'aktivitas':
        return _Page.activity;
      case 'gunung':
        final id = segments.length > 1 ? int.tryParse(segments[1]) : null;
        if (id == null) return _Page.activity;
        _pendingVolcanoId = id;
        _reportReturnPage = _Page.activity;
        return _Page.volcanoReport;
      case 'berita':
        if (segments.length == 1) return _Page.news;
        final rawId = segments.length > 2 && segments[1] == 'id'
            ? segments[2]
            : segments[1];
        final String id;
        try {
          id = Uri.decodeComponent(rawId);
        } on ArgumentError {
          return _Page.news;
        } on FormatException {
          return _Page.news;
        }
        if (id.isEmpty) return _Page.news;
        _pendingStoryId = id;
        _storyReturnPage = _Page.news;
        return _Page.story;
      case 'kontak':
        return _Page.contact;
      case 'panduan':
        return _Page.mitigation;
      case 'menu':
        return _Page.menu;
      case 'cuaca':
        return _Page.weather;
      case 'info-bmkg':
        return _Page.notifications;
      default:
        return _Page.home;
    }
  }

  void _applyBrowserPath() {
    setState(() {
      _homeHeaderSolid = false;
      _selectedStory = null;
      _selectedVolcano = null;
      _pendingStoryId = null;
      _storyRequest++;
      _storyError = false;
      _pendingVolcanoId = null;
      _page = _pageForPath(readWebPath());
    });
    if ((_page == _Page.activity ||
            _page == _Page.map ||
            _page == _Page.volcanoReport) &&
        !_gunungLoaded &&
        !_gunungLoading) {
      _loadGunung();
    }
    _resolvePendingVolcano();
    _loadNewsForPage();
  }

  void _resolvePendingVolcano() {
    final id = _pendingVolcanoId;
    if (_page != _Page.volcanoReport || id == null || !_gunungLoaded) return;
    final volcano = _gunung.where((item) => item.id == id).firstOrNull;
    if (volcano == null) {
      setState(() {
        _pendingVolcanoId = null;
        _reportReturnPage = _Page.activity;
        _page = _Page.activity;
      });
      replaceWebPath(_pathForPage(_Page.activity));
      return;
    }
    setState(() {
      _selectedVolcano = volcano;
      _pendingVolcanoId = null;
      _reportReturnPage = _Page.activity;
      _page = _Page.volcanoReport;
    });
  }

  Future<void> _resolvePendingStory() async {
    final id = _pendingStoryId;
    if (_page != _Page.story || id == null) return;
    final request = ++_storyRequest;
    if (_storyError) setState(() => _storyError = false);
    try {
      final story = int.tryParse(id) != null
          ? await _newsRepository.loadDetail(id)
          : (await _newsRepository.load())
                .where((item) => item.id == id || item.sourceId == id)
                .firstOrNull;
      if (!mounted || request != _storyRequest || _page != _Page.story) return;
      setState(() {
        _selectedStory = story;
        _pendingStoryId = null;
      });
      if (story == null) _back(_Page.news);
    } catch (_) {
      if (!mounted || request != _storyRequest || _page != _Page.story) return;
      setState(() => _storyError = true);
    }
  }

  @override
  void initState() {
    super.initState();
    _newsRepository = widget.newsRepository ?? NewsRepository();
    _gunungRepository = widget.gunungRepository ?? GunungRepository();
    _notificationRepository = NotificationsRepository();
    _page = _pageForPath(readWebPath());
    _webHistorySubscription = listenWebHistory(() {
      if (mounted) {
        _applyBrowserPath();
      }
    });
    {
      _loadNewsForPage();
      if (_page == _Page.home) _loadGunung();
      if (_page == _Page.activity || _page == _Page.volcanoReport) {
        _loadGunung();
      }
      _loadEarthquakeCount();
    }
    _notificationTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _loadEarthquakeCount(),
    );
    _newsTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (_page == _Page.home) _loadHomeNews();
      // Keep later pages in place while someone reads them.
      if (_page == _Page.news && _newsPage == 1 && !_newsLoadingMore) {
        _loadNews();
      }
    });
  }

  Future<void> _loadEarthquakeCount() async {
    try {
      final feed = await _notificationRepository.load(
        page: 1,
        kind: 'kejadian',
      );
      if (mounted) setState(() => _earthquakeCount = feed.total);
    } catch (_) {
      if (mounted) setState(() => _earthquakeCount = 0);
    }
    await _loadCriticalAlerts();
  }

  /// Real CAP warnings only; the exercise never reaches this manager.
  Future<void> _loadCriticalAlerts() async {
    try {
      final feed = await _notificationRepository.load(
        page: 1,
        kind: 'peringatan',
      );
      if (!mounted) return;
      _alerts.consider([
        for (final item in feed.items)
          if (item.isWarning)
            CriticalAlert(
              id: item.sourceId ?? item.id,
              title: item.title,
              summary: item.summary,
              severity: parseCriticalAlertSeverity(item.importance),
              source: item.source,
              sourceUrl: item.sourceUrl,
              region: item.region,
              effectiveAt: item.eventAt,
              expiresAt: item.expiresAt,
            ),
      ], now: DateTime.now());
    } catch (_) {
      // A failed warning check must not clear warnings already shown.
    }
  }

  void _loadNewsForPage() {
    if (_page == _Page.home && !_homeNewsLoaded) _loadHomeNews();
    if (_page == _Page.news && !_newsLoaded) _loadNews();
    if (_page == _Page.story) _resolvePendingStory();
  }

  Future<void> _loadHomeNews() async {
    if (_homeNewsLoading) return;
    setState(() {
      _homeNewsLoading = true;
      _homeNewsError = null;
    });
    try {
      final items = await _newsRepository.load(preview: true);
      if (!mounted) return;
      setState(() {
        _homeStories = items;
        _homeNewsLoading = false;
        _homeNewsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _homeNewsLoading = false;
        _homeNewsError = 'Berita belum dapat dimuat.';
      });
    }
  }

  Future<void> _loadNews({bool more = false}) async {
    // shortcut: concurrent full reloads are harmless; the request token below
    // keeps only the newest filter result.
    if (more && _newsLoadingMore) return;
    final page = more ? _newsPage + 1 : 1;
    final request = ++_newsRequest;
    setState(() {
      if (more) {
        _newsLoadingMore = true;
      } else {
        _newsLoading = true;
        _newsError = null;
      }
    });
    try {
      final result = await _newsRepository.loadPage(_newsQuery, page: page);
      if (!mounted || request != _newsRequest) return;
      setState(() {
        _newsStories = more
            ? List.unmodifiable([..._newsStories, ...result.items])
            : result.items;
        _newsPage = page;
        _newsHasMore = result.hasMore;
        _newsLoading = false;
        _newsLoadingMore = false;
        _newsLoaded = true;
        _newsError = null;
      });
    } catch (_) {
      if (!mounted || request != _newsRequest) return;
      setState(() {
        _newsLoading = false;
        _newsLoadingMore = false;
        // Keep the pages already shown when only "load more" failed.
        if (!more) _newsError = 'Berita belum dapat dimuat.';
      });
    }
  }

  void _onNewsFiltersChanged(NewsQuery query) {
    if (query == _newsQuery) return;
    setState(() {
      _newsQuery = query;
      _newsLoaded = false;
      // Old filter results would not match the new filter.
      _newsStories = const [];
      _newsHasMore = false;
      _newsPage = 1;
      _newsLoading = true;
      _newsLoadingMore = false;
      _newsError = null;
      // Invalidate any in-flight response for the previous filters.
      _newsRequest++;
    });
    // Coalesce typing; chips and dates also land here.
    _newsDebounce?.cancel();
    _newsDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted && _page == _Page.news) _loadNews();
    });
  }

  Future<List<GunungRecord>>? _loadingRecords;
  Future<List<GunungRecord>> _mapRecords() => _loadingRecords ??=
      _gunungRepository.loadGunung().whenComplete(() => _loadingRecords = null);

  Future<void> _loadGunung() async {
    if (_gunungLoading) return;
    setState(() {
      _gunungLoading = true;
      _gunungError = null;
    });
    try {
      final records = await _mapRecords();
      if (!mounted) return;
      setState(() {
        _gunung = records;
        _gunungLoading = false;
        _gunungLoaded = true;
        _gunungError = null;
      });
      _resolvePendingVolcano();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gunungLoading = false;
        _gunungError = 'Daftar gunung belum dapat dimuat.';
      });
    }
  }

  @override
  void dispose() {
    _newsTimer?.cancel();
    _newsDebounce?.cancel();
    _notificationTimer?.cancel();
    _webHistorySubscription?.cancel();
    _alerts.dispose();
    _newsRepository.close();
    if (_gunungRepository case final GunungRepository repository) {
      repository.close();
    }
    super.dispose();
  }

  void _setPage(_Page next) {
    if (_page != next) {
      _voiceHistory.add(_page);
      _homeHeaderSolid = false;
    }
    if (next != _Page.story) _pendingStoryId = null;
    if (next != _Page.volcanoReport) _pendingVolcanoId = null;
    _page = next;
  }

  void _back(_Page page) {
    setState(() {
      _homeHeaderSolid = false;
      if (_page == _Page.story && page != _Page.story) _storyRequest++;
      _page = page;
    });
    replaceWebPath(_pathForPage(page));
    _loadNewsForPage();
  }

  void _voiceGoBack() {
    if (!mounted) return;
    setState(() {
      final page = _voiceHistory.isEmpty
          ? _Page.home
          : _voiceHistory.removeLast();
      if (_page != page) _homeHeaderSolid = false;
      if (_page == _Page.story && page != _Page.story) _storyRequest++;
      _page = page;
    });
    replaceWebPath(_pathForPage(_page));
    _loadNewsForPage();
  }

  void _navigate(_Page page) {
    setState(() {
      if (page == _Page.map) _mapEverOpened = true;
      _setPage(page);
    });
    pushWebPath(_pathForPage(page));
    _loadNewsForPage();
  }

  void _openVolcanoReport(GunungRecord volcano, _Page returnPage) {
    setState(() {
      _selectedVolcano = volcano;
      _pendingVolcanoId = null;
      _reportReturnPage = returnPage;
      _setPage(_Page.volcanoReport);
    });
    pushWebPath(_pathForPage(_Page.volcanoReport));
  }

  void _openStory(HomeStory story, _Page returnPage) {
    setState(() {
      _storyRequest++;
      _storyError = false;
      _selectedStory = story.content.isEmpty ? null : story;
      _pendingStoryId = _selectedStory == null ? story.id : null;
      _storyReturnPage = returnPage;
      _setPage(_Page.story);
    });
    pushWebPath(_pathForPage(_Page.story));
    _resolvePendingStory();
  }

  void _openMitigationGuide() {
    setState(() {
      _mitigationReturnPage = _page;
      _setPage(_Page.mitigation);
    });
    pushWebPath(_pathForPage(_Page.mitigation));
  }

  bool _openWeatherTab = false;

  void _openNotifications({bool weather = false}) {
    if (_alerts.hasPending) return;
    if (_alerts.acknowledgedStillActive(DateTime.now()) != null) {
      _alerts.reopen();
      return;
    }
    _loadEarthquakeCount();
    setState(() {
      if (_page != _Page.notifications) {
        _notificationsReturnPage = _page;
      }
      _openWeatherTab = weather;
      _setPage(_Page.notifications);
    });
    pushWebPath(_pathForPage(_Page.notifications));
  }

  void _openActivity(_Page returnPage) {
    if (!_gunungLoaded && !_gunungLoading) _loadGunung();
    setState(() {
      _activityReturnPage = returnPage;
      _setPage(_Page.activity);
    });
    pushWebPath(_pathForPage(_Page.activity));
  }

  void _openContacts() {
    setState(() {
      _contactsReturnPage = _page;
      _setPage(_Page.contact);
    });
    pushWebPath(_pathForPage(_Page.contact));
  }

  void _onMapAreaChanged(BrowserAdministrativeArea? area) {
    setState(() => _mapArea = area);
    if (area?.province?.isNotEmpty == true &&
        !_gunungLoaded &&
        !_gunungLoading) {
      _loadGunung();
    }
  }

  Future<void> _openVoice() async {
    final destination = await showVoiceNavigation(
      context,
      engine: widget.voiceEngine,
      explainNavigation: true,
      contacts: contactRepository,
      onGoBack: _voiceGoBack,
    );
    if (!mounted || destination == null) return;
    switch (destination) {
      case VoiceDestination.home:
        _navigate(_Page.home);
      case VoiceDestination.map:
        _navigate(_Page.map);
      case VoiceDestination.news:
        _navigate(_Page.news);
      case VoiceDestination.guide:
        _openMitigationGuide();
      case VoiceDestination.contacts:
        _openContacts();
      case VoiceDestination.activity:
        _openActivity(_page);
      case VoiceDestination.notifications:
        _openNotifications();
      case VoiceDestination.menu:
        _navigate(_Page.menu);
    }
  }

  void _onDestination(RanahDestination destination) {
    switch (destination) {
      case RanahDestination.home:
        _navigate(_Page.home);
      case RanahDestination.map:
        _navigate(_Page.map);
      case RanahDestination.voice:
        _openVoice();
      case RanahDestination.news:
        _navigate(_Page.news);
      case RanahDestination.menu:
        _navigate(_Page.menu);
    }
  }

  RanahDestination? get _selectedDestination {
    if (_page == _Page.notifications) return null;
    if (_page == _Page.home ||
        (_page == _Page.story && _storyReturnPage == _Page.home)) {
      return RanahDestination.home;
    }
    if (_page == _Page.map ||
        _page == _Page.activity ||
        _page == _Page.volcanoReport ||
        _page == _Page.evacuationRoute) {
      return RanahDestination.map;
    }
    if (_page == _Page.news || _page == _Page.story) {
      return RanahDestination.news;
    }
    return RanahDestination.menu;
  }

  @override
  Widget build(BuildContext context) {
    RanahSimulationScope.maybeOf(context)?.openMap = () {
      if (mounted) _navigate(_Page.map);
    };
    if (_page == _Page.adminLogin) {
      return RanahPageReveal(
        child: AdminLoginPage(
          onBack: () => _back(_Page.home),
          onPreview: () => _navigate(_Page.adminPreview),
        ),
      );
    }
    if (_page == _Page.adminPreview) {
      return RanahPageReveal(
        child: AdminPanelPage(onExit: () => _back(_Page.adminLogin)),
      );
    }
    if (_page == _Page.weather) {
      return WeatherPage(
        onBack: () => _back(_Page.home),
        repository: _notificationRepository,
        bmkgWarning:
            _alerts.current?.source?.toLowerCase().contains('bmkg') == true
            ? _alerts.current?.title
            : null,
      );
    }
    return CriticalAlertScope(
      manager: _alerts,
      child: CriticalAlertLayer(
        manager: _alerts,
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 600;
              final selected = _selectedDestination;
              final overlayHome = _page == _Page.home;
              final header = RanahHeader(
                overlay: overlayHome && !_homeHeaderSolid,
                selected: selected,
                onSelect: _onDestination,
                onNotifications: _openNotifications,
                notificationCount: _earthquakeCount,
                notificationsOpen: _page == _Page.notifications,
              );
              return Stack(
                children: [
                  Column(
                    children: [
                      if (!overlayHome) header,
                      Expanded(
                        child: RanahBackground(
                          showContours:
                              _page != _Page.activity &&
                              _page != _Page.contact &&
                              _page != _Page.mitigation,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_mapEverOpened)
                                Positioned.fill(
                                  child: Offstage(
                                    offstage: _page != _Page.map,
                                    child: TickerMode(
                                      enabled: _page == _Page.map,
                                      child: _buildMapPage(),
                                    ),
                                  ),
                                ),
                              if ((_page == _Page.news ||
                                  (_page == _Page.story &&
                                      _storyReturnPage == _Page.news)))
                                Positioned.fill(
                                  key: const ValueKey('news-layer'),
                                  child: Offstage(
                                    offstage: _page != _Page.news,
                                    child: TickerMode(
                                      enabled: _page == _Page.news,
                                      child: RanahPageReveal(
                                        child: _buildNewsPage(),
                                      ),
                                    ),
                                  ),
                                ),
                              if (_page != _Page.map && _page != _Page.news)
                                Positioned.fill(
                                  child: RanahPageReveal(
                                    key: ValueKey(_page),
                                    child: overlayHome
                                        ? NotificationListener<
                                            ScrollNotification
                                          >(
                                            onNotification: _onHomeScroll,
                                            child: _buildOtherPage(),
                                          )
                                        : _buildOtherPage(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (compact)
                        RanahBottomNavigation(
                          selected: selected,
                          onSelect: _onDestination,
                        ),
                    ],
                  ),
                  if (overlayHome)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            // Pale light hero needs no dark scrim behind the header.
                            colors: [
                              Colors.black.withValues(
                                alpha: context.ranah.blend(0, .45),
                              ),
                              const Color(0x00000000),
                            ],
                          ),
                        ),
                        child: SafeArea(bottom: false, child: header),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMapPage() {
    final session = RanahSimulationScope.maybeOf(context);
    final active = session?.isActive == true;
    if (active && !_gunungLoaded && !_gunungLoading && _gunungError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_gunungLoaded && !_gunungLoading) _loadGunung();
      });
    }
    final p = session?.simulatedUserPosition;
    final fix = active
        ? BrowserLocation(latitude: p!.latitude, longitude: p.longitude)
        : null;
    return MapPage(
      key: ValueKey(active),
      onActivityTap: () => _openActivity(_Page.map),
      currentLocation: fix ?? _mapLocation,
      currentArea: active ? null : _mapArea,
      onLocationChanged: active
          ? (_) {}
          : (location) => setState(() {
              _mapLocation = location;
              if (location == null) _mapArea = null;
            }),
      onAreaChanged: active ? (_) {} : _onMapAreaChanged,
      locationReader: fix != null
          ? () async => fix
          : widget.locationReader ?? readBrowserLocation,
      areaLookup: widget.areaLookup ?? lookupBrowserAdministrativeArea,
      hazardAnalysisRepository: widget.hazardAnalysisRepository,
      osmLoader: widget.osmLoader,
      gunung: _visibleGunung,
      gunungLoading: _gunungLoading,
      gunungError: _gunungError,
      onRetryGunung: _loadGunung,
      volcanoLoader: _mapRecords,
      reportLoader: _gunungRepository.loadDetail,
      onOpenReport: (volcano) => _openVolcanoReport(volcano, _Page.map),
      onOpenEvacuation: () => _navigate(_Page.evacuationRoute),
    );
  }

  Widget _buildNewsPage() => NewsPage(
    stories: _newsStories,
    isLoading: _newsLoading,
    error: _newsError,
    onRetry: () => _loadNews(),
    filters: _newsQuery,
    hasMore: _newsHasMore,
    isLoadingMore: _newsLoadingMore,
    onFiltersChanged: _onNewsFiltersChanged,
    onLoadMore: () => _loadNews(more: true),
    onStoryTap: (story) => _openStory(story, _Page.news),
  );

  List<GunungRecord> get _visibleGunung {
    final simulation = RanahSimulationScope.maybeOf(context);
    if (simulation?.isActive != true) return _gunung;
    return [
      for (final record in _gunung)
        if (simulation!.matches(record.nama))
          record.withSimulationStatus()
        else
          record,
    ];
  }

  Widget _buildOtherPage() {
    if (_page == _Page.home) {
      return HomePage(
        onMap: () => _navigate(_Page.map),
        onGuide: _openMitigationGuide,
        onActivity: () => _openActivity(_page),
        onAllNews: () => _navigate(_Page.news),
        onOpenContacts: _openContacts,
        onWeather: () => _navigate(_Page.weather),
        forecastRepository: _notificationRepository,
        volcanoes: _visibleGunung,
        volcanoLoading: _gunungLoading,
        volcanoError: _gunungError,
        heroTopInset:
            (MediaQuery.sizeOf(context).width < 600
                ? RanahHeader.compactHeight
                : RanahHeader.wideHeight) +
            MediaQuery.paddingOf(context).top +
            8,
        stories: _homeStories,
        isLoading: _homeNewsLoading,
        error: _homeNewsError,
        onRetry: _loadHomeNews,
        onStoryTap: (story) => _openStory(story, _Page.home),
      );
    }
    if (_page == _Page.evacuationRoute) {
      return EvacuationRoutePage(
        onBack: () => _back(_routeReturnPage),
        currentLocation: _mapLocation,
      );
    }
    if (_page == _Page.activity) {
      return VolcanicActivityPage(
        onBack: () => _back(_activityReturnPage),
        gunung: _visibleGunung,
        isLoading: _gunungLoading,
        error: _gunungError,
        onRetry: _loadGunung,
        onOpenMap: () => _navigate(_Page.map),
        onViewReport: (volcano) => _openVolcanoReport(volcano, _Page.activity),
      );
    }
    if (_page == _Page.volcanoReport) {
      final volcano = _selectedVolcano;
      final gunungId = volcano?.id ?? _pendingVolcanoId;
      if (gunungId == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return VolcanoReportPage(
        gunungId: gunungId,
        namaGunung: volcano?.nama,
        repository: _gunungRepository,
        tilesEnabled: widget.volcanoMapTilesEnabled,
        onBack: () => _back(_reportReturnPage),
      );
    }
    if (_page == _Page.story) {
      if (_selectedStory == null) {
        if (_storyError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Berita belum dapat dimuat.'),
                TextButton(
                  onPressed: _resolvePendingStory,
                  child: const Text('Coba lagi'),
                ),
                TextButton(
                  onPressed: () => _back(_Page.news),
                  child: const Text('Kembali ke berita'),
                ),
              ],
            ),
          );
        }
        return const Center(child: CircularProgressIndicator());
      }
      return NewsDetailPage(
        story: _selectedStory!,
        onBack: () => _back(_storyReturnPage),
      );
    }
    if (_page == _Page.mitigation) {
      return MitigationGuidePage(onBack: () => _back(_mitigationReturnPage));
    }
    if (_page == _Page.menu) {
      return MenuPage(
        onActivity: () => _openActivity(_Page.menu),
        onMitigation: _openMitigationGuide,
        onContacts: _openContacts,
        onOpenVoice: _openVoice,
        volcanoCount: _gunungLoaded ? _gunung.length : null,
      );
    }
    if (_page == _Page.notifications) {
      return NotificationsPage(
        initialWeather: _openWeatherTab,
        onBack: () => _back(_notificationsReturnPage),
      );
    }
    if (_page == _Page.contact) {
      return EmergencyContactsPage(onBack: () => _back(_contactsReturnPage));
    }
    return _PlaceholderPage(page: _page, onBack: () => _back(_Page.home));
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.page, required this.onBack});

  final _Page page;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (page) {
      _Page.map => ('Peta', 'Halaman peta belum diimplementasikan.'),
      _Page.evacuationRoute => (
        'Jalur Evakuasi',
        'Detail jalur evakuasi tidak tersedia.',
      ),
      _Page.activity => (
        'Laporan Aktivitas Gunung',
        'Daftar aktivitas gunung belum diimplementasikan.',
      ),
      _Page.volcanoReport => (
        'Laporan Gunung',
        'Detail laporan gunung belum diimplementasikan.',
      ),
      _Page.news => ('Berita', 'Halaman berita belum diimplementasikan.'),
      _Page.contact => (
        'Kontak Darurat',
        'Halaman kontak belum diimplementasikan.',
      ),
      _Page.mitigation => (
        'Panduan Mitigasi',
        'Halaman panduan mitigasi belum diimplementasikan.',
      ),
      _Page.menu => ('Menu', ''),
      _Page.weather => ('Prakiraan Cuaca', ''),
      _Page.notifications => (
        'Notifikasi',
        'Halaman notifikasi belum diimplementasikan.',
      ),
      _Page.story => (
        'Detail Berita',
        'Halaman detail berita belum diimplementasikan.',
      ),
      _Page.home => ('Beranda', ''),
      _Page.adminLogin => ('Masuk Admin', ''),
      _Page.adminPreview => ('Pratinjau Admin', ''),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.ranah.surface,
              borderRadius: BorderRadius.circular(RanahRadii.md),
              border: Border.all(color: context.ranah.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(subtitle, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                RanahBackButton(onPressed: onBack, label: 'Kembali ke Beranda'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
