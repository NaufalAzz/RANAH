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
  late final NewsRepository _newsRepository;
  late final GunungDataRepository _gunungRepository;
  List<HomeStory> _newsStories = const [];
  List<GunungRecord> _gunung = const [];
  bool _newsLoading = true;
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

  @override
  void initState() {
    super.initState();
    _newsRepository = widget.newsRepository ?? NewsRepository();
    _gunungRepository = widget.gunungRepository ?? GunungRepository();
    _notificationRepository = NotificationsRepository();
    _page = Uri.base.path == '/admin' || Uri.base.path.startsWith('/admin/')
        ? _Page.adminLogin
        : _Page.home;
    _loadNews();
    if (_page == _Page.home) _loadGunung();
    _loadEarthquakeCount();
    _notificationTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _loadEarthquakeCount(),
    );
    _newsTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _loadNews(),
    );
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
  }

  Future<void> _loadNews() async {
    if (!_newsLoading) {
      setState(() {
        _newsLoading = true;
        _newsError = null;
      });
    }
    try {
      final items = await _newsRepository.load();
      if (!mounted) return;
      setState(() {
        _newsStories = items;
        _newsLoading = false;
        _newsError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _newsLoading = false;
        _newsError = error.toString();
      });
    }
  }

  Future<void> _loadGunung() async {
    if (_gunungLoading) return;
    setState(() {
      _gunungLoading = true;
      _gunungError = null;
    });
    try {
      final records = await _gunungRepository.loadGunung();
      if (!mounted) return;
      setState(() {
        _gunung = records;
        _gunungLoading = false;
        _gunungLoaded = true;
        _gunungError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _gunungLoading = false;
        _gunungError = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _newsTimer?.cancel();
    _notificationTimer?.cancel();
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
    _page = next;
  }

  void _voiceGoBack() {
    if (!mounted) return;
    setState(() {
      final page = _voiceHistory.isEmpty
          ? _Page.home
          : _voiceHistory.removeLast();
      if (_page != page) _homeHeaderSolid = false;
      _page = page;
    });
  }

  void _navigate(_Page page) {
    setState(() {
      if (page == _Page.map) _mapEverOpened = true;
      _setPage(page);
    });
  }

  void _openVolcanoReport(GunungRecord volcano, _Page returnPage) {
    setState(() {
      _selectedVolcano = volcano;
      _reportReturnPage = returnPage;
      _setPage(_Page.volcanoReport);
    });
  }

  void _openStory(HomeStory story, _Page returnPage) {
    setState(() {
      _selectedStory = story;
      _storyReturnPage = returnPage;
      _setPage(_Page.story);
    });
  }

  void _openMitigationGuide() {
    setState(() {
      _mitigationReturnPage = _page;
      _setPage(_Page.mitigation);
    });
  }

  bool _openWeatherTab = false;

  void _openNotifications({bool weather = false}) {
    _loadEarthquakeCount();
    setState(() {
      if (_page != _Page.notifications) {
        _notificationsReturnPage = _page;
      }
      _openWeatherTab = weather;
      _setPage(_Page.notifications);
    });
  }

  void _openActivity(_Page returnPage) {
    if (!_gunungLoaded && !_gunungLoading) _loadGunung();
    setState(() {
      _activityReturnPage = returnPage;
      _setPage(_Page.activity);
    });
  }

  void _openContacts() {
    setState(() {
      _contactsReturnPage = _page;
      _setPage(_Page.contact);
    });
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
    if (_page == _Page.adminLogin) {
      return RanahPageReveal(
        child: AdminLoginPage(
          onBack: () => _navigate(_Page.home),
          onPreview: () => _navigate(_Page.adminPreview),
        ),
      );
    }
    if (_page == _Page.adminPreview) {
      return RanahPageReveal(
        child: AdminPanelPage(onExit: () => _navigate(_Page.adminLogin)),
      );
    }
    if (_page == _Page.weather) {
      return WeatherPage(
        onBack: () => _navigate(_Page.home),
        repository: _notificationRepository,
      );
    }
    return Scaffold(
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
                          if (_page == _Page.news ||
                              (_page == _Page.story &&
                                  _storyReturnPage == _Page.news))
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
                                    ? NotificationListener<ScrollNotification>(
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
    );
  }

  Widget _buildMapPage() => MapPage(
    onActivityTap: () => _openActivity(_Page.map),
    currentLocation: _mapLocation,
    currentArea: _mapArea,
    onLocationChanged: (location) => setState(() {
      _mapLocation = location;
      if (location == null) _mapArea = null;
    }),
    onAreaChanged: _onMapAreaChanged,
    locationReader: widget.locationReader ?? readBrowserLocation,
    areaLookup: widget.areaLookup ?? lookupBrowserAdministrativeArea,
    hazardAnalysisRepository: widget.hazardAnalysisRepository,
    osmLoader: widget.osmLoader,
    gunung: _gunung,
    gunungLoading: _gunungLoading,
    gunungError: _gunungError,
    onRetryGunung: _loadGunung,
    volcanoLoader: _gunungRepository.loadGunung,
    reportLoader: _gunungRepository.loadDetail,
    onOpenReport: (volcano) => _openVolcanoReport(volcano, _Page.map),
    onOpenEvacuation: () => _navigate(_Page.evacuationRoute),
  );

  Widget _buildNewsPage() => NewsPage(
    stories: _newsStories,
    isLoading: _newsLoading,
    error: _newsError,
    onRetry: _loadNews,
    onStoryTap: (story) => _openStory(story, _Page.news),
  );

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
        volcanoes: _gunung,
        volcanoLoading: _gunungLoading,
        volcanoError: _gunungError,
        heroTopInset:
            (MediaQuery.sizeOf(context).width < 600
                ? RanahHeader.compactHeight
                : RanahHeader.wideHeight) +
            MediaQuery.paddingOf(context).top +
            8,
        stories: _newsStories,
        isLoading: _newsLoading,
        error: _newsError,
        onRetry: _loadNews,
        onStoryTap: (story) => _openStory(story, _Page.home),
      );
    }
    if (_page == _Page.evacuationRoute) {
      return EvacuationRoutePage(
        onBack: () => _navigate(_routeReturnPage),
        currentLocation: _mapLocation,
      );
    }
    if (_page == _Page.activity) {
      return VolcanicActivityPage(
        onBack: () => _navigate(_activityReturnPage),
        gunung: _gunung,
        isLoading: _gunungLoading,
        error: _gunungError,
        onRetry: _loadGunung,
        onOpenMap: () => _navigate(_Page.map),
        onViewReport: (volcano) => _openVolcanoReport(volcano, _Page.activity),
      );
    }
    if (_page == _Page.volcanoReport) {
      return VolcanoReportPage(
        gunungId: _selectedVolcano!.id,
        namaGunung: _selectedVolcano!.nama,
        repository: _gunungRepository,
        tilesEnabled: widget.volcanoMapTilesEnabled,
        onBack: () => _navigate(_reportReturnPage),
      );
    }
    if (_page == _Page.story && _selectedStory != null) {
      return NewsDetailPage(
        story: _selectedStory!,
        onBack: () => _navigate(_storyReturnPage),
      );
    }
    if (_page == _Page.mitigation) {
      return MitigationGuidePage(
        onBack: () => _navigate(_mitigationReturnPage),
      );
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
        onBack: () => _navigate(_notificationsReturnPage),
      );
    }
    if (_page == _Page.contact) {
      return EmergencyContactsPage(
        onBack: () => _navigate(_contactsReturnPage),
      );
    }
    return _PlaceholderPage(page: _page, onBack: () => _navigate(_Page.home));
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
