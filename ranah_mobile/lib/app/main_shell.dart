import 'dart:async';

import '../services/mobile_location_provider.dart';

import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../pages/mitigation_page.dart';
import '../data/sample_emergency_contacts.dart';
import '../services/phone_dialer.dart';
import '../pages/contact_complaint_page.dart';

import 'package:flutter/material.dart';

import '../models/news_item.dart';
import '../models/notification_item.dart';
import '../pages/home_page.dart';
import '../pages/gunung_report_page.dart';
import '../pages/map_page.dart';
import '../pages/menu_page.dart';
import '../pages/news_page.dart';
import '../pages/notifications_page.dart';
import '../pages/volcanic_activity_page.dart';
import '../pages/weather_detail_page.dart';
import '../services/news_repository.dart';
import '../services/notifications_repository.dart';
import '../services/complaint_api.dart';
import '../services/complaint_media_picker.dart';
import '../services/internet_status_monitor.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_header.dart';
import '../widgets/news_feed_notice.dart';
import '../widgets/page_motion.dart';
import '../widgets/ranah_page_route.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    this.locationProvider,
    this.newsRepository,
    this.voiceEngine,
    this.notificationsRepository,
    this.complaintApi,
    this.mediaPicker,
    this.internetStatusMonitor,
    this.mapTilesEnabled = true,
    super.key,
  });

  final MobileLocationProvider? locationProvider;
  final NewsRepository? newsRepository;
  final VoiceEngine? voiceEngine;
  final NotificationsRepository? notificationsRepository;
  final ComplaintApi? complaintApi;
  final ComplaintMediaPicker? mediaPicker;
  final InternetStatusMonitor? internetStatusMonitor;
  final bool mapTilesEnabled;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  DeviceLocationFix? _sharedLocation;
  Timer? _newsTimer;
  Timer? _notificationTimer;
  int _earthquakeCount = 0;
  late final NotificationsRepository _notificationsRepository;
  int _selectedIndex = 0;
  final Set<int> _visitedTabs = {0};
  static const int _tabCount = 4;
  bool _showingNotifications = false;
  String? _notificationNewsId;
  int _notificationSelectionRevision = 0;
  late final NewsRepository _newsRepository;
  late final InternetStatusMonitor _internetStatusMonitor;
  List<NewsItem> _newsItems = const [];
  bool _newsUsingFallback = false;
  bool _newsFromCache = false;
  bool _newsLoading = true;
  bool _newsLoaded = false;
  Object? _newsError;
  NewsQuery _newsQuery = defaultNewsQuery;
  int _newsPage = 1;
  bool _newsHasMore = false;
  bool _newsLoadingMore = false;
  bool _newsFromStored = false;
  int _newsRequest = 0;
  bool _offlineCatalogRequested = false;
  Timer? _newsDebounce;
  NewsFeedSnapshot? _homeNews;
  bool _homeNewsFetching = false;
  late Future<HomeForecast> _homeForecast;
  final CriticalAlertManager _alerts = CriticalAlertManager();
  final RanahOpenMeteoService _weatherService = RanahOpenMeteoService();
  RanahWeatherPlace? _weatherManualPlace;
  bool? _weatherSimActive;
  String? _weatherSimPointKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _newsRepository = widget.newsRepository ?? NewsRepository();
    _notificationsRepository =
        widget.notificationsRepository ?? NotificationsRepository();
    _internetStatusMonitor =
        widget.internetStatusMonitor ?? InternetStatusMonitor();
    _internetStatusMonitor.start();
    _homeForecast = Future.value(
      const HomeForecast.notice('Memuat prakiraan cuaca...'),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshWeather();
    });
    _loadHomeNews();
    _loadEarthquakeCount();
    _notificationTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _loadEarthquakeCount(),
    );
    _newsTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (_showingNotifications) return;
      if (_selectedIndex == 0) _loadHomeNews();
      if (_selectedIndex == 2 && _newsPage == 1 && !_newsLoadingMore) {
        _loadNews();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final point = active
        ? '${simulation!.simulatedUserPosition.latitude},'
              '${simulation.simulatedUserPosition.longitude}'
        : null;
    if (_weatherSimActive == active && _weatherSimPointKey == point) return;
    final changed = _weatherSimActive != null;
    _weatherSimActive = active;
    _weatherSimPointKey = point;
    if (changed) _refreshWeather(forceRefresh: true);
  }

  Future<HomeForecast> _refreshWeather({bool forceRefresh = false}) {
    final next = _loadWeather(forceRefresh: forceRefresh);
    setState(() {
      _homeForecast = next;
    });
    return next;
  }

  Future<HomeForecast> _loadWeather({bool forceRefresh = false}) async {
    final simulation = RanahSimulationScope.maybeOf(context);
    RanahWeatherPlace place;
    if (simulation?.isActive == true) {
      place = RanahWeatherPlace(
        latitude: simulation!.simulatedUserPosition.latitude,
        longitude: simulation.simulatedUserPosition.longitude,
        label: simulation.simulatedAddress,
        province: RanahSimulationController.province,
        source: RanahWeatherPlaceSource.simulation,
      );
    } else if (_weatherManualPlace != null) {
      place = _weatherManualPlace!;
    } else {
      final saved = await readSavedRanahWeatherPlace();
      if (saved?.source == RanahWeatherPlaceSource.manual) {
        _weatherManualPlace = saved;
        place = saved!;
      } else {
        place = await resolveGpsRanahWeatherPlace(
          locate: () async {
            final provider =
                widget.locationProvider ?? const GeolocatorLocationProvider();
            final fix = await provider.currentFix();
            return (fix.latitude, fix.longitude);
          },
        );
      }
    }
    final bundle = await _weatherService.load(
      place,
      forceRefresh: forceRefresh,
    );
    if (bundle != null) return HomeForecast.fromWeather(bundle);
    // BMKG stays the honest fallback when Open-Meteo cannot answer.
    try {
      return await loadHomeForecast(_notificationsRepository);
    } catch (_) {
      return HomeForecast.notice(
        'Prakiraan untuk ${place.label} belum tersedia.',
      );
    }
  }

  Future<bool> _pickWeatherPlace() async {
    final place = await showRanahWeatherPlacePicker(
      context,
      useGps: () async {
        final provider =
            widget.locationProvider ?? const GeolocatorLocationProvider();
        try {
          final fix = await provider.currentFix();
          final resolved = await reverseGeocodeRanahWeatherPlace(
            fix.latitude,
            fix.longitude,
          );
          return resolved ??
              coordinateRanahWeatherPlace(
                fix.latitude,
                fix.longitude,
                source: RanahWeatherPlaceSource.gps,
              );
        } catch (_) {
          return null;
        }
      },
    );
    if (place == null || !mounted) return false;
    _weatherManualPlace = place;
    unawaited(saveRanahWeatherPlace(place));
    return true;
  }

  Future<void> _loadEarthquakeCount() async {
    final feed = await _notificationsRepository.load();
    if (!mounted) return;
    if (feed.error != null && feed.items.isEmpty) return;
    setState(
      () => _earthquakeCount = feed.items
          .where((item) => item.kind == NotificationKind.earthquake)
          .length,
    );
    _considerCriticalAlerts(feed.items);
  }

  void _considerCriticalAlerts(List<NotificationItem> items) {
    _alerts.consider([
      for (final item in items)
        if (item.isWarning)
          CriticalAlert(
            id: item.id,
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
  }

  Future<void> _loadHomeNews() async {
    if (!_newsRepository.hasPreviewApi) return _loadNews();
    if (_homeNewsFetching) return;
    _homeNewsFetching = true;
    final result = await _newsRepository.loadPreview();
    if (!mounted) return;
    setState(() {
      _homeNews = result;
      _homeNewsFetching = false;
    });
    if (result.hasUpdates) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(NewsFeedNotice.updated());
      });
    }
  }

  Future<void> _loadNews({bool more = false}) async {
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
    final result = await _newsRepository.loadPage(_newsQuery, page: page);
    if (!mounted || request != _newsRequest) return;
    final failed = result.error != null;
    setState(() {
      _newsItems = more
          ? List.unmodifiable([
              ..._newsItems,
              for (final item in result.items)
                if (!_newsItems.any((existing) => existing.id == item.id)) item,
            ])
          : result.items;
      // A failed later page must not advance the cursor or hide the retry.
      if (!failed) _newsPage = page;
      _newsHasMore = failed ? _newsHasMore : result.hasMore;
      _newsFromStored = result.isFromCache;
      _newsFromCache = result.isFromCache;
      _newsUsingFallback = false;
      _newsError = more ? _newsError : result.error;
      _newsLoading = false;
      _newsLoadingMore = false;
      _newsLoaded = more
          ? _newsLoaded
          : (result.error == null || result.isFromCache);
    });
    if (more && failed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Halaman berikutnya belum dapat dimuat. Coba lagi.'),
          ),
        );
    }
    // One full catalog per app run keeps offline browsing current; the list
    // itself pages through the server.
    if (!more &&
        !result.isFromCache &&
        result.error == null &&
        !_offlineCatalogRequested) {
      _offlineCatalogRequested = true;
      unawaited(
        _newsRepository.load().then<void>((_) {}, onError: (Object _) {}),
      );
    }
  }

  void _onNewsFiltersChanged(NewsQuery query) {
    if (query == _newsQuery) return;
    setState(() {
      _newsQuery = query;
      _newsLoaded = false;
      // Old filter results would not match the new filter.
      _newsItems = const [];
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
      if (mounted && _selectedIndex == 2 && !_showingNotifications) {
        _loadNews();
      }
    });
  }

  Future<HomeForecast> _reloadHomeForecast() =>
      _refreshWeather(forceRefresh: true);

  void _openWeather() {
    Navigator.of(context).push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => WeatherDetailPage(
          forecast: _homeForecast,
          onRetry: _reloadHomeForecast,
          onPickPlace: _pickWeatherPlace,
          bmkgWarning:
              _alerts.current?.source?.toLowerCase().contains('bmkg') == true
              ? _alerts.current?.title
              : null,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    contactRepository.lock();
    _alerts.dispose();
    _newsTimer?.cancel();
    _newsDebounce?.cancel();
    _notificationTimer?.cancel();
    _internetStatusMonitor.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      contactRepository.lock();
    }
  }

  final List<int> _voiceTabHistory = [];

  void _voiceGoBack() {
    if (!mounted) return;
    setState(() {
      if (_showingNotifications) {
        _showingNotifications = false;
      } else {
        _selectedIndex = _voiceTabHistory.isEmpty
            ? 0
            : _voiceTabHistory.removeLast();
      }
    });
  }

  void _openTab(int index) {
    setState(() {
      if (_selectedIndex != index) _voiceTabHistory.add(_selectedIndex);
      _visitedTabs.add(index);
      _selectedIndex = index;
      _showingNotifications = false;
    });
    if (index == 2 && !_newsLoaded) _loadNews();
  }

  /// Horizontal swipe over empty space moves to the neighbouring tab.
  void _swipeToPage(DragEndDetails details) {
    if (_showingNotifications) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 220) return;
    final next = velocity < 0 ? _selectedIndex + 1 : _selectedIndex - 1;
    if (next < 0 || next >= _tabCount) return;
    _openTab(next);
  }

  void _openContacts() {
    Navigator.of(context).push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => ContactComplaintPage(
          onOpenPrivacy: () {
            Navigator.of(context).pop();
            _openTab(3);
          },
          onBack: () => Navigator.of(context).pop(),
          complaintApi: widget.complaintApi,
          mediaPicker: widget.mediaPicker,
        ),
      ),
    );
  }

  Future<void> _openVoice() async {
    final destination = await showVoiceNavigation(
      context,
      engine: widget.voiceEngine,
      contacts: contactRepository,
      dialer: PhoneDialer().openDialer,
      directCalls: DirectVoiceCall.instance,
      onGoBack: _voiceGoBack,
    );
    if (!mounted || destination == null) return;
    _goToDestination(destination);
  }

  void _goToDestination(VoiceDestination destination) {
    switch (destination) {
      case VoiceDestination.home:
        _openTab(0);
      case VoiceDestination.map:
        _openTab(1);
      case VoiceDestination.news:
        _openTab(2);
      case VoiceDestination.menu:
        _openTab(3);
      case VoiceDestination.contacts:
        _openContacts();
      case VoiceDestination.notifications:
        setState(() {
          _visitedTabs.add(_tabCount);
          _showingNotifications = true;
        });
      case VoiceDestination.guide:
        Navigator.of(context).push(
          RanahPageRoute<void>(
            context: context,
            builder: (_) =>
                MitigationPage(onBackToHome: () => Navigator.of(context).pop()),
          ),
        );
      case VoiceDestination.activity:
        _openActivity();
    }
  }

  void _openActivity() {
    final navigator = Navigator.of(context);
    navigator.push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => VolcanicActivityPage(
          onBack: () => navigator.pop(),
          onOpenMap: () {
            navigator.pop();
            _openTab(1);
          },
        ),
      ),
    );
  }

  bool _openWeatherTab = false;

  void _toggleNotifications({bool weather = false}) {
    if (_alerts.hasPending) return;
    if (_alerts.acknowledgedStillActive(DateTime.now()) != null) {
      _alerts.reopen();
      return;
    }
    if (!_showingNotifications) _loadEarthquakeCount();
    setState(() {
      _openWeatherTab = weather;
      _showingNotifications = !_showingNotifications;
      if (_showingNotifications) _visitedTabs.add(_tabCount);
    });
  }

  void _openNews(NewsItem item) {
    if (_newsRepository.hasPreviewApi) {
      final navigator = Navigator.of(context);
      navigator.push(
        RanahPageRoute<void>(
          context: context,
          builder: (_) => NewsArticlePage(
            load: () => _newsRepository.loadDetail(item.id),
            onBack: () => navigator.pop(),
          ),
        ),
      );
      return;
    }
    setState(() {
      _notificationNewsId = item.id;
      _notificationSelectionRevision++;
      _visitedTabs.add(2);
      _selectedIndex = 2;
      _showingNotifications = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    RanahSimulationScope.maybeOf(context)?.openMap = () {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      _openTab(1);
    };
    final session = RanahSimulationScope.maybeOf(context);
    final active = session?.isActive == true;
    final p = session?.simulatedUserPosition;
    final homeNews = _homeNews;
    final usesPreview = _newsRepository.hasPreviewApi;
    final scaledNavigationLabelSize = MediaQuery.textScalerOf(context)
        .scale(AppTypography.label.fontSize!);
    final bottomNavigationHeight =
        scaledNavigationLabelSize + AppSizes.bottomNavigationLabelClearance;
    final responsiveNavigationHeight = bottomNavigationHeight < 82
        ? 82.0
        : bottomNavigationHeight;

    final pages = <Widget>[
      HomePage(
        onMap: () => _openTab(1),
        onActivity: () => _goToDestination(VoiceDestination.activity),
        onAllNews: () => _openTab(2),
        onOpenContacts: _openContacts,
        onOpenNews: _openNews,
        onWeather: _openWeather,
        forecast: _homeForecast,
        onReloadForecast: _reloadHomeForecast,
        onPickLocation: () async {
          if (await _pickWeatherPlace() && mounted) _reloadHomeForecast();
        },
        items: usesPreview ? homeNews?.items ?? const [] : _newsItems,
        isUsingFallback: usesPreview ? false : _newsUsingFallback,
        isFromCache: usesPreview
            ? homeNews?.isFromCache ?? false
            : _newsFromCache,
        loadError: usesPreview ? homeNews?.error : _newsError,
        isLoading: usesPreview ? homeNews == null : _newsLoading,
        onRetry: _loadHomeNews,
      ),
      MapPage(
        key: ValueKey(active),
        initialLocation: active
            ? DeviceLocationFix(
                latitude: p!.latitude,
                longitude: p.longitude,
                accuracyMeters: 0,
                measuredAt: DateTime.utc(2026),
              )
            : _sharedLocation,
        tilesEnabled: widget.mapTilesEnabled,
        onOpenReport: (item) {
          final id = int.tryParse(item['id']?.toString() ?? '');
          if (id == null) return;
          Navigator.of(context).push(
            RanahPageRoute<void>(
              context: context,
              builder: (_) => GunungReportPage(
                gunungId: id,
                namaGunung: item['nama']?.toString(),
              ),
            ),
          );
        },
        onOpenActivity: _openActivity,
      ),
      NewsPage(
        initialNewsId: _notificationNewsId,
        selectionRevision: _notificationSelectionRevision,
        items: _newsItems,
        loadError: _newsError,
        isLoading: _newsLoading,
        filters: _newsQuery,
        hasMore: _newsHasMore,
        isLoadingMore: _newsLoadingMore,
        isUsingStoredData: _newsFromStored,
        onFiltersChanged: _onNewsFiltersChanged,
        onLoadMore: () => _loadNews(more: true),
        onOpenArticle: _newsRepository.hasPreviewApi
            ? (item) => _newsRepository.loadDetail(item.id)
            : null,
        onRetry: () => _loadNews(),
      ),
      MenuPage(
        onOpenMap: () => _openTab(1),
        complaintApi: widget.complaintApi,
        mediaPicker: widget.mediaPicker,
      ),
    ];

    return CriticalAlertScope(
      manager: _alerts,
      child: CriticalAlertLayer(
        manager: _alerts,
        child: PopScope<Object?>(
          canPop: !_showingNotifications,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _showingNotifications) {
              setState(() => _showingNotifications = false);
            }
          },
          child: Scaffold(
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final contentWidth =
                      constraints.maxWidth < AppSizes.maxContentWidth
                      ? constraints.maxWidth
                      : AppSizes.maxContentWidth;

                  return Center(
                    child: SizedBox(
                      width: contentWidth,
                      height: constraints.maxHeight,
                      child: Column(
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: _internetStatusMonitor.isOnline,
                            builder: (context, isOnline, child) =>
                                FutureBuilder<HomeForecast>(
                                  future: _homeForecast,
                                  builder: (context, snapshot) => BrandHeader(
                                    isOnline: isOnline,
                                    onOpenNotifications: _toggleNotifications,
                                    notificationCount: _earthquakeCount,
                                    locationLabel: snapshot.data?.areaLabel,
                                    locationPending:
                                        snapshot.connectionState ==
                                        ConnectionState.waiting,
                                    onSelectLocation: () =>
                                        _toggleNotifications(weather: true),
                                  ),
                                ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onHorizontalDragEnd: _swipeToPage,
                              child: RanahTabStack(
                                index: _showingNotifications
                                    ? pages.length
                                    : _selectedIndex,
                                children: [
                                  for (
                                    var index = 0;
                                    index < pages.length;
                                    index++
                                  )
                                    _visitedTabs.contains(index)
                                        ? pages[index]
                                        : const SizedBox.shrink(),
                                  if (_visitedTabs.contains(_tabCount))
                                    NotificationsPage(
                                      key: ValueKey(_openWeatherTab),
                                      initialWeather: _openWeatherTab,
                                      repository: _notificationsRepository,
                                      onWeatherAreaSelected: () {
                                        _reloadHomeForecast();
                                      },
                                    )
                                  else
                                    const SizedBox.shrink(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomNavigationBar: SizedBox(
              height:
                  responsiveNavigationHeight +
                  MediaQuery.paddingOf(context).bottom,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final contentWidth =
                      constraints.maxWidth < AppSizes.maxContentWidth
                      ? constraints.maxWidth
                      : AppSizes.maxContentWidth;

                  return Center(
                    child: Container(
                      width: contentWidth,
                      decoration: BoxDecoration(
                        color: context.ranah.headerBg,
                        border: Border(
                          top: BorderSide(
                            color: context.ranah.line,
                            width: 1.0,
                          ),
                        ),
                        boxShadow: context.ranah.elevation,
                      ),
                      child: NavigationBarTheme(
                        data: NavigationBarThemeData(
                          backgroundColor: Colors.transparent,
                          surfaceTintColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          indicatorColor: Colors.transparent,
                          elevation: 0,
                          labelTextStyle: WidgetStateProperty.resolveWith((
                            states,
                          ) {
                            final selected = states.contains(
                              WidgetState.selected,
                            );
                            return TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? context.ranah.accent
                                  : context.ranah.textMuted,
                            );
                          }),
                          iconTheme: WidgetStateProperty.resolveWith(
                            (states) => IconThemeData(
                              size: 22,
                              color: states.contains(WidgetState.selected)
                                  ? context.ranah.accent
                                  : context.ranah.textMuted,
                            ),
                          ),
                        ),
                        child: NavigationBar(
                          height: responsiveNavigationHeight,
                          animationDuration:
                              MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          selectedIndex: _selectedIndex < 2
                              ? _selectedIndex
                              : _selectedIndex + 1,
                          onDestinationSelected: (index) {
                            if (index == 2) {
                              _openVoice();
                            } else {
                              _openTab(index < 2 ? index : index - 1);
                            }
                          },
                          labelBehavior:
                              NavigationDestinationLabelBehavior.alwaysShow,
                          destinations: const [
                            NavigationDestination(
                              icon: Icon(Icons.home_outlined),
                              selectedIcon: Icon(Icons.home_rounded),
                              label: 'Beranda',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.map_outlined),
                              selectedIcon: Icon(Icons.map_rounded),
                              label: 'Peta',
                            ),
                            NavigationDestination(
                              icon: RanahVoiceNavIcon(
                                key: ValueKey('voice-navigation-circle'),
                              ),
                              label: 'Suara',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.newspaper_outlined),
                              selectedIcon: Icon(Icons.newspaper_rounded),
                              label: 'Berita',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.menu_rounded),
                              selectedIcon: Icon(Icons.grid_view_rounded),
                              label: 'Menu',
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
