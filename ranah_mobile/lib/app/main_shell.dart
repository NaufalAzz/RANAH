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
import '../widgets/news_feed_notice.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_header.dart';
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
  Object? _newsError;
  late Future<HomeForecast> _homeForecast;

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
    _homeForecast = loadHomeForecast(_notificationsRepository);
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
    final feed = await _notificationsRepository.load();
    if (!mounted) return;
    if (feed.error != null) {
      setState(() => _earthquakeCount = 0);
      return;
    }
    setState(
      () => _earthquakeCount = feed.items
          .where((item) => item.kind == NotificationKind.earthquake)
          .length,
    );
  }

  Future<void> _loadNews() async {
    final result = await _newsRepository.load();
    if (!mounted) return;
    setState(() {
      _newsItems = result.items;
      _newsUsingFallback = result.isUsingFallback;
      _newsFromCache = result.isFromCache;
      _newsError = result.error;
      _newsLoading = false;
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

  Future<HomeForecast> _reloadHomeForecast() {
    setState(() {
      _homeForecast = loadHomeForecast(_notificationsRepository);
    });
    return _homeForecast;
  }

  void _openWeather() {
    Navigator.of(context).push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => WeatherDetailPage(
          forecast: _homeForecast,
          onRetry: _reloadHomeForecast,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    contactRepository.lock();
    _newsTimer?.cancel();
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
      _selectedIndex = index;
      _showingNotifications = false;
    });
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
        setState(() => _showingNotifications = true);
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
    if (!_showingNotifications) _loadEarthquakeCount();
    setState(() {
      _openWeatherTab = weather;
      _showingNotifications = !_showingNotifications;
    });
  }

  void _openNews(NewsItem item) {
    setState(() {
      _notificationNewsId = item.id;
      _notificationSelectionRevision++;
      _selectedIndex = 2;
      _showingNotifications = false;
    });
  }

  @override
  Widget build(BuildContext context) {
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
        items: _newsItems,
        isUsingFallback: _newsUsingFallback,
        isFromCache: _newsFromCache,
        loadError: _newsError,
        isLoading: _newsLoading,
        onRetry: _loadNews,
      ),
      MapPage(
        initialLocation: _sharedLocation,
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
        onRetry: _loadNews,
      ),
      MenuPage(
        onOpenMap: () => _openTab(1),
        complaintApi: widget.complaintApi,
        mediaPicker: widget.mediaPicker,
      ),
    ];

    return PopScope<Object?>(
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
                              ...pages,
                              NotificationsPage(
                                key: ValueKey(_openWeatherTab),
                                initialWeather: _openWeatherTab,
                                repository: _notificationsRepository,
                              ),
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
              responsiveNavigationHeight + MediaQuery.paddingOf(context).bottom,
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
                      top: BorderSide(color: context.ranah.line, width: 1.0),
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
                      labelTextStyle: WidgetStateProperty.resolveWith((states) {
                        final selected = states.contains(WidgetState.selected);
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
                      animationDuration: MediaQuery.disableAnimationsOf(context)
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
    );
  }
}
