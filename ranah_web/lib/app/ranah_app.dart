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
  notifications,
  story,
  adminLogin,
  adminPreview,
}

class RanahShell extends StatefulWidget {
  const RanahShell({
    this.newsRepository,
    this.voiceEngine,
    this.onVoiceVisibilityChanged,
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
  final ValueChanged<bool>? onVoiceVisibilityChanged;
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
  late final BmkgNotificationRepository _notificationRepository;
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
  bool _menuOpen = false;
  final _menuLink = LayerLink();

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
    if (_page != next) _voiceHistory.add(_page);
    _page = next;
  }

  void _voiceGoBack() {
    if (!mounted) return;
    setState(() {
      _menuOpen = false;
      _page = _voiceHistory.isEmpty ? _Page.home : _voiceHistory.removeLast();
    });
  }

  void _navigate(_Page page) {
    setState(() {
      if (page == _Page.map) _mapEverOpened = true;
      _setPage(page);
      _menuOpen = false;
    });
  }

  void _openVolcanoReport(GunungRecord volcano, _Page returnPage) {
    setState(() {
      _selectedVolcano = volcano;
      _reportReturnPage = returnPage;
      _setPage(_Page.volcanoReport);
      _menuOpen = false;
    });
  }

  void _openStory(HomeStory story, _Page returnPage) {
    setState(() {
      _selectedStory = story;
      _storyReturnPage = returnPage;
      _setPage(_Page.story);
      _menuOpen = false;
    });
  }

  void _openMitigationGuide() {
    setState(() {
      _mitigationReturnPage = _page;
      _setPage(_Page.mitigation);
      _menuOpen = false;
    });
  }

  void _openNotifications() {
    _loadEarthquakeCount();
    setState(() {
      if (_page != _Page.notifications) {
        _notificationsReturnPage = _page;
      }
      _setPage(_Page.notifications);
      _menuOpen = false;
    });
  }

  void _openActivity(_Page returnPage) {
    if (!_gunungLoaded && !_gunungLoading) _loadGunung();
    setState(() {
      _activityReturnPage = returnPage;
      _setPage(_Page.activity);
      _menuOpen = false;
    });
  }

  void _openContacts() {
    setState(() {
      _contactsReturnPage = _page;
      _setPage(_Page.contact);
      _menuOpen = false;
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
    setState(() => _menuOpen = false);
    widget.onVoiceVisibilityChanged?.call(true);
    final VoiceDestination? destination;
    try {
      destination = await showVoiceNavigation(
        context,
        engine: widget.voiceEngine,
        explainNavigation: true,
        contacts: contactRepository,
        onGoBack: _voiceGoBack,
      );
    } finally {
      widget.onVoiceVisibilityChanged?.call(false);
    }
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
        setState(() => _menuOpen = true);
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
        setState(() => _menuOpen = !_menuOpen);
    }
  }

  RanahDestination? get _selectedDestination {
    if (_menuOpen) return RanahDestination.menu;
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
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final selected = _selectedDestination;
          final menuClearance =
              RanahHeader.wideHeight +
              RanahSpacing.sm * 2 +
              (compact
                  ? RanahBottomNavigation.height +
                        MediaQuery.paddingOf(context).bottom
                  : 0);
          final overlayHome = _page == _Page.home;
          final header = RanahHeader(
            menuLink: _menuLink,
            overlay: overlayHome,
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
                                child: _buildOtherPage(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (compact)
                    RanahBottomNavigation(
                      menuLink: _menuLink,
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
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x73000000), Color(0x00000000)],
                      ),
                    ),
                    child: SafeArea(bottom: false, child: header),
                  ),
                ),
              if (_menuOpen)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _menuOpen = false),
                    child: const SizedBox.expand(),
                  ),
                ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: CompositedTransformFollower(
                    link: _menuLink,
                    showWhenUnlinked: false,
                    targetAnchor: compact
                        ? Alignment.topRight
                        : Alignment.bottomRight,
                    followerAnchor: compact
                        ? Alignment.bottomRight
                        : Alignment.topRight,
                    offset: Offset(
                      0,
                      compact ? -RanahSpacing.sm : RanahSpacing.sm,
                    ),
                    child: AnimatedSwitcher(
                      layoutBuilder: (current, previous) => Stack(
                        alignment: compact
                            ? Alignment.bottomRight
                            : Alignment.topRight,
                        children: [...previous, ?current],
                      ),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween(
                            begin: 0.96,
                            end: 1.0,
                          ).animate(animation),
                          alignment: compact
                              ? Alignment.bottomRight
                              : Alignment.topRight,
                          child: child,
                        ),
                      ),
                      child: _menuOpen
                          ? KeyedSubtree(
                              key: const ValueKey('ranah-menu-popup'),
                              child: _MenuPopup(
                                maxHeight:
                                    (constraints.maxHeight - menuClearance)
                                        .clamp(0.0, double.infinity)
                                        .toDouble(),
                                onActivity: () => _openActivity(_page),
                                onContact: _openContacts,
                                onMitigation: _openMitigationGuide,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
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
        onAlerts: _openNotifications,
        onActivity: () => _openActivity(_page),
        onAllNews: () => _navigate(_Page.news),
        onOpenVoice: _openVoice,
        onOpenContacts: _openContacts,
        onEvacuation: () => _navigate(_Page.evacuationRoute),
        volcanoes: _gunung,
        alertCount: _earthquakeCount,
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
    if (_page == _Page.notifications) {
      return NotificationsPage(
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

class _MenuPopup extends StatelessWidget {
  const _MenuPopup({
    required this.onActivity,
    required this.onContact,
    required this.onMitigation,
    required this.maxHeight,
  });

  final VoidCallback onActivity;
  final VoidCallback onContact;
  final VoidCallback onMitigation;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      width: MediaQuery.sizeOf(context).width < 352
          ? MediaQuery.sizeOf(context).width - RanahSpacing.xxl
          : 320,
      padding: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: tokens.lineStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MenuOption(
              index: '01',
              icon: Icons.landscape_outlined,
              title: 'Aktivitas Gunung Api',
              description:
                  'Lihat daftar gunung dan laporan aktivitas yang tersedia.',
              onTap: onActivity,
            ),
            _MenuOption(
              index: '02',
              icon: Icons.health_and_safety_outlined,
              title: 'Panduan Mitigasi',
              description: 'Langkah sebelum, saat, dan setelah erupsi.',
              onTap: onMitigation,
            ),
            _MenuOption(
              index: '03',
              icon: Icons.phone_in_talk_rounded,
              title: 'Kontak Darurat & Pengaduan',
              description: 'Daftar kontak dan formulir laporan kejadian.',
              onTap: onContact,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuOption extends StatelessWidget {
  const _MenuOption({
    required this.index,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String index;
  final IconData icon;
  final String title;
  final String description;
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
          padding: const EdgeInsets.symmetric(
            horizontal: RanahSpacing.md,
            vertical: RanahSpacing.md,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: tokens.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  index,
                  style: TextStyle(
                    color: tokens.accentWarm,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: RanahSpacing.sm),
              Icon(icon, color: tokens.accent, size: 20),
              const SizedBox(width: RanahSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: RanahSpacing.xs),
                    Text(
                      description,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: RanahSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.arrow_outward_rounded,
                  size: 18,
                  color: tokens.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
