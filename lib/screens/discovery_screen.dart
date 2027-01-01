import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/explore_promo.dart';
import '../services/explore_bookmarks_service.dart';
import '../services/explore_engagement_service.dart';
import '../services/explore_interest_service.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_chrome.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/explore_cards.dart';
import '../widgets/explore_detail_route.dart';
import '../widgets/explore_morph.dart';
import '../widgets/champion_spotlight_dialog.dart';
import '../widgets/explore_spotlight_banner.dart';
import '../widgets/explore_visuals.dart';
import '../widgets/mosaic_tile.dart';
import '../widgets/promotion_request_sheet.dart';
import '../widgets/squad_button.dart';
import '../widgets/squad_sheet.dart';

class _SpotlightSlot {
  final int rank;
  final bool isUnbooked;
  final ExplorePromo promo;

  const _SpotlightSlot({
    required this.rank,
    required this.isUnbooked,
    required this.promo,
  });
}

/// One category group on the Explore page: top-rated picks (up to 3) get the
/// same carousel as Featured Spotlight, every other listing goes in a grid.
class _ExploreCluster {
  final String key;
  final String label;
  final String chipLabel;
  final int order;
  final List<_TopPick> topPicks;
  final List<ExplorePromo> rest;

  const _ExploreCluster({
    required this.key,
    required this.label,
    required this.chipLabel,
    required this.order,
    required this.topPicks,
    required this.rest,
  });
}

/// A top-rated listing and its average rating, ready for the cluster carousel.
class _TopPick {
  final ExplorePromo promo;
  final double rating;

  const _TopPick(this.promo, this.rating);
}

/// Explore: a premium discovery destination.
///
/// Layout: a clean header with an on-demand search field, category chips
/// with live counts, the Featured Spotlight carousel reserved for the 3 paid
/// spotlight slots, then one cluster per category. Each cluster opens with
/// its top-rated picks (up to 3) in a carousel that matches Featured
/// Spotlight, then its other listings in a grid. Clusters open in the order
/// of the user's interest on this device.
///
/// When a category is active or a search is running, the page switches to a
/// focused results view: one calm grid. Every promo still appears only once.
class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({super.key});

  @override
  State<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends State<DiscoveryPage>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  late final PageController _heroPageController;
  final Stream<Map<String, double>> _ratingsStream =
      ExploreEngagementService.instance.allRatingsStream();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _categoryScrollController = ScrollController();
  final ValueNotifier<double> _pageValue = ValueNotifier<double>(0.0);
  final Map<String, PageController> _clusterControllers =
      <String, PageController>{};
  final Map<String, ValueNotifier<double>> _clusterPageValues =
      <String, ValueNotifier<double>>{};
  final Map<String, GlobalKey> _imageKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _titleKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _categoryKeys = <String, GlobalKey>{};
  final GlobalKey _browseKey = GlobalKey();
  String _selectedCategory = 'All';
  String _lastQuery = '';
  bool _searchOpen = false;
  bool _detailOpen = false;

  // Parsed data keyed by the last raw stream value, so repeated builds from
  // filter or search changes do not re-sort or re-encode the same data.
  dynamic _lastPromoRaw;
  List<Map<String, dynamic>>? _lastParsedPromos;
  dynamic _lastSpotRaw;
  List<_SpotlightSlot>? _lastParsedSlots;

  static List<Map<String, dynamic>>? _cachedItems;
  static dynamic _cachedSpotlightRaw;
  static String? _lastSavedPromosJson;
  static String? _lastSavedSpotlightsJson;
  static bool _hasLoadedOnce = false;

  static const String _promosCacheKey = 'cached_promotions_json_v1';
  static const String _spotlightsCacheKey = 'cached_spotlights_v1';

  @override
  bool get wantKeepAlive => true;

  final List<Map<String, dynamic>> _defaultPromotions = [
    {
      'id': 'p1',
      'title': 'New Track: PULSE 🎵',
      'desc':
          'Fresh track out now! Give it a spin and tell us what you think 🎶',
      'image':
          'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png',
      'link': 'https://spotify.com',
      'category': 'music',
      'active': true,
    },
    {
      'id': 'p2',
      'title': 'Squad Arena Game 🎮',
      'desc': 'Join the multiplayer gaming squad tournament today!',
      'image':
          'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png',
      'link': 'https://my-squad.app',
      'category': 'game',
      'active': true,
    },
    {
      'id': 'p3',
      'title': 'Launch My App 🚀',
      'desc': 'Our new app just dropped. Be one of the first 100 to try it!',
      'image':
          'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png',
      'link': 'https://my-squad.app',
      'category': 'app',
      'active': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
    _heroPageController = PageController(viewportFraction: 0.92);
    _heroPageController.addListener(_onPageScroll);
    AppChrome.tabReselectTick.addListener(_onTabReselect);
    ExploreBookmarksService.instance.addListener(_onBookmarksChanged);
    unawaited(ExploreBookmarksService.instance.load());
    _loadFromPrefs();
  }

  void _onBookmarksChanged() {
    if (mounted) setState(() {});
  }

  void _onTabReselect() {
    if (AppChrome.lastReselectedTab != 1) return;
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
    );
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onPageScroll() {
    if (!_heroPageController.hasClients) return;
    final double page = _heroPageController.page ?? 0.0;
    if ((page - _pageValue.value).abs() > 0.001) {
      _pageValue.value = page;
    }
  }

  Future<void> _loadFromPrefs() async {
    try {
      await ExploreInterestService.instance.load();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString(_promosCacheKey);
      List<Map<String, dynamic>>? cachedItems;
      if (rawJson != null && rawJson.isNotEmpty) {
        try {
          final dynamic decoded = json.decode(rawJson);
          if (decoded is List) {
            cachedItems = decoded
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
          }
        } catch (_) {}
      }

      dynamic spotRaw;
      final String? spotJson = prefs.getString(_spotlightsCacheKey);
      if (spotJson != null && spotJson.isNotEmpty) {
        try {
          spotRaw = json.decode(spotJson);
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        if (!_hasLoadedOnce && cachedItems != null && cachedItems.isNotEmpty) {
          _cachedItems = cachedItems;
        }
        if (spotRaw != null) {
          _cachedSpotlightRaw = spotRaw;
        }
      });
    } catch (_) {}
  }

  void _cachePromos(List<Map<String, dynamic>> items) {
    try {
      final String encoded = json.encode(items);
      if (encoded == _lastSavedPromosJson) return;
      _lastSavedPromosJson = encoded;
      _persistString(_promosCacheKey, encoded);
    } catch (_) {}
  }

  void _cacheSpotlightRaw(dynamic raw) {
    try {
      final String encoded = json.encode(raw);
      if (encoded == _lastSavedSpotlightsJson) return;
      _lastSavedSpotlightsJson = encoded;
      _persistString(_spotlightsCacheKey, encoded);
    } catch (_) {}
  }

  Future<void> _persistString(String key, String value) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }

  void _onSearchChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_heroPageController.hasClients && _pageValue.value.round() != 0) {
        _heroPageController.jumpToPage(0);
        _pageValue.value = 0;
      }
    });
  }

  void _openSearch() {
    // Bring back the last query when search is opened again.
    if (_searchController.text.isEmpty && _lastQuery.isNotEmpty) {
      _searchController.text = _lastQuery;
      _searchController.selection = TextSelection.collapsed(
        offset: _searchController.text.length,
      );
      _lastQuery = '';
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    // Keep the last query so reopening search restores it.
    final String current = _searchController.text.trim();
    if (current.isNotEmpty) _lastQuery = current;
    _searchController.clear();
    _searchFocus.unfocus();
    if (_searchOpen && mounted) {
      setState(() => _searchOpen = false);
    }
  }

  void _resetFilters() {
    _searchController.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    if (mounted) {
      setState(() {
        _selectedCategory = 'All';
        _searchOpen = false;
      });
    }
    if (_heroPageController.hasClients) {
      _heroPageController.jumpToPage(0);
    }
    _pageValue.value = 0;
    // Bring the chip row back to "For You" so the active chip is visible.
    if (_categoryScrollController.hasClients) {
      _categoryScrollController.animateTo(
        0,
        duration:
            AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.easeOut,
      );
    }
    // Back to the top so the For You page opens on its first cluster.
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration:
            AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.easeOut,
      );
    }
  }

  void _selectCategory(String label) {
    FocusManager.instance.primaryFocus?.unfocus();
    final String lowered = label.toLowerCase().trim();
    if (lowered != 'all' && lowered != 'saved') {
      ExploreInterestService.instance.boost(
        label,
        amount: ExploreInterestService.categoryBoost,
      );
    }
    setState(() => _selectedCategory = label);
    if (_heroPageController.hasClients) {
      _heroPageController.jumpToPage(0);
    }
    _pageValue.value = 0;
    // A "See all" tap deep in the page brings the results header into view.
    if (label.toLowerCase().trim() != 'all' &&
        _scrollController.hasClients &&
        _scrollController.offset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? ctx = _browseKey.currentContext;
        if (ctx == null || !mounted) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.0,
          duration: AppMotion.reduceMotion(context)
              ? Duration.zero
              : AppMotion.medium,
          curve: AppMotion.easeOut,
        );
      });
    }
    // Bring the chosen category chip fully into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? ctx = _categoryKeys[label]?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration:
            AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.easeOut,
      );
    });
  }

  GlobalKey _keyFor(String id, Map<String, GlobalKey> store) {
    return store.putIfAbsent(id, () => GlobalKey());
  }

  Future<void> _openDetail(ExploreMorphSource source) async {
    if (_detailOpen || !mounted) return;
    _detailOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    ExploreInterestService.instance.boost(
      source.promo.category,
      amount: ExploreInterestService.openBoost,
    );
    try {
      await showExploreDetailMorph(context, source);
    } finally {
      _detailOpen = false;
      if (mounted) setState(() {});
    }
  }

  void _contactPromotions() {
    showPromotionRequestSheet(context);
  }

  /// Opens the paid Spotlight booking form for one open rank.
  void _openSpotlightBooking(int rank) {
    showSquadDialog<void>(
      context: context,
      builder: (_) => ChampionSpotlightDialog(initialRank: rank),
    );
  }

  @override
  void dispose() {
    ExploreBookmarksService.instance.removeListener(_onBookmarksChanged);
    AppChrome.tabReselectTick.removeListener(_onTabReselect);
    AppChrome.resetExploreDock();
    _heroPageController.removeListener(_onPageScroll);
    _heroPageController.dispose();
    _scrollController.dispose();
    _categoryScrollController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchFocus.removeListener(_onSearchFocusChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    _pageValue.dispose();
    for (final PageController controller in _clusterControllers.values) {
      controller.dispose();
    }
    for (final ValueNotifier<double> value in _clusterPageValues.values) {
      value.dispose();
    }
    super.dispose();
  }

  List<Map<String, dynamic>> _parsePromotions(dynamic raw) {
    final List<Map<String, dynamic>> items = [];
    if (raw == null) return items;

    if (raw is Map) {
      raw.forEach((key, val) {
        if (val is Map) {
          final Map<String, dynamic> valMap = Map<String, dynamic>.from(val);
          final bool isCategoryFolder = valMap.values.any(
            (v) =>
                v is Map &&
                (v.containsKey('title') ||
                    v.containsKey('link') ||
                    v.containsKey('desc')),
          );
          if (isCategoryFolder) {
            valMap.forEach((subKey, subVal) {
              if (subVal is Map) {
                final Map<String, dynamic> subMap = Map<String, dynamic>.from(
                  subVal,
                );
                subMap['id'] ??= subKey;
                subMap['category'] ??= key;
                items.add(subMap);
              }
            });
          } else {
            valMap['id'] ??= key;
            items.add(valMap);
          }
        }
      });
    } else if (raw is List) {
      for (final dynamic item in raw) {
        if (item is Map) {
          items.add(Map<String, dynamic>.from(item));
        }
      }
    }

    items.sort((a, b) {
      final num orderA = a['order'] is num
          ? a['order'] as num
          : num.tryParse(a['order']?.toString() ?? '') ?? 999;
      final num orderB = b['order'] is num
          ? b['order'] as num
          : num.tryParse(b['order']?.toString() ?? '') ?? 999;
      return orderA.compareTo(orderB);
    });

    return items;
  }

  List<_SpotlightSlot> _parseSpotlightSlots(dynamic raw) {
    final List<_SpotlightSlot> slots = [];
    final Map<int, Map<String, dynamic>> rankMap = {};
    final int now = DateTime.now().millisecondsSinceEpoch;

    if (raw != null) {
      try {
        if (raw is Map) {
          final rootMap = Map<String, dynamic>.from(raw);
          for (int r = 1; r <= 3; r++) {
            final key = 'rank_$r';
            if (rootMap.containsKey(key) && rootMap[key] is Map) {
              final item = Map<String, dynamic>.from(rootMap[key] as Map);
              if (PulseAnalyticsService.isSpotlightActive(item, nowMs: now)) {
                rankMap[r] = item;
              }
            }
          }
        }
      } catch (_) {}
    }

    for (int r = 1; r <= 3; r++) {
      final item = rankMap[r];
      if (item != null) {
        final promo = ExplorePromo(
          id: 'spotlight_rank_$r',
          title: item['projectTitle']?.toString() ?? 'Featured Project',
          description: item['shoutout']?.toString() ??
              item['projectCategory']?.toString() ??
              '',
          imageUrl: item['imageUrl']?.toString() ??
              item['projectImageUrl']?.toString() ??
              ExplorePromo.fallbackImageUrl,
          link: item['externalLink']?.toString() ??
              item['projectLinkUrl']?.toString() ??
              '',
          category: item['projectCategory']?.toString() ?? 'spotlight',
        );
        slots.add(_SpotlightSlot(rank: r, isUnbooked: false, promo: promo));
      } else {
        final promo = ExplorePromo(
          id: 'unbooked_rank_$r',
          title: 'Claim Spotlight #$r 🚀',
          description: 'Feature your project at the top of Explore!',
          imageUrl: ExplorePromo.fallbackImageUrl,
          link: '',
          category: 'spotlight',
        );
        slots.add(_SpotlightSlot(rank: r, isUnbooked: true, promo: promo));
      }
    }

    return slots;
  }

  List<Map<String, dynamic>> _getDynamicCategories(
    List<Map<String, dynamic>> items,
  ) {
    const Map<String, IconData> knownIcons = {
      'all': Icons.auto_awesome_rounded,
      'music': Icons.music_note_rounded,
      'games': Icons.sports_esports_rounded,
      'game': Icons.sports_esports_rounded,
      'apps': Icons.grid_view_rounded,
      'app': Icons.grid_view_rounded,
      'projects': Icons.bolt_rounded,
      'project': Icons.bolt_rounded,
      'art': Icons.palette_rounded,
    };

    // Skip data categories that already map to a built-in tile, so the list
    // never shows duplicates such as "Apps" and "App".
    final Set<String> seen = {
      'ALL',
      'MUSIC',
      'GAMES',
      'GAME',
      'GAMING',
      'APPS',
      'APP',
      'PROJECTS',
      'PROJECT',
    };
    final List<Map<String, dynamic>> categoryList = [
      {'label': 'All', 'icon': Icons.auto_awesome_rounded},
      {'label': 'Music', 'icon': Icons.music_note_rounded},
      {'label': 'Games', 'icon': Icons.sports_esports_rounded},
      {'label': 'Apps', 'icon': Icons.grid_view_rounded},
      {'label': 'Projects', 'icon': Icons.bolt_rounded},
    ];

    for (final Map<String, dynamic> item in items) {
      final String? rawCat = item['category']?.toString().trim();
      if (rawCat != null && rawCat.isNotEmpty) {
        final String upper = rawCat.toUpperCase();
        if (!seen.contains(upper)) {
          seen.add(upper);
          final IconData icon =
              knownIcons[rawCat.toLowerCase()] ?? Icons.category_rounded;
          categoryList.add({
            'label': rawCat[0].toUpperCase() + rawCat.substring(1),
            'icon': icon,
          });
        }
      }
    }

    return categoryList;
  }

  bool _matchesCategory(String itemCategory, String selected) {
    if (selected == 'All') return true;
    final String cat = itemCategory.toLowerCase().trim();
    final String sel = selected.toLowerCase().trim();
    if (sel == 'music') return cat == 'music';
    if (sel == 'games') {
      return cat == 'game' || cat == 'games' || cat == 'gaming';
    }
    if (sel == 'apps') return cat == 'app' || cat == 'apps';
    if (sel == 'projects') {
      return cat == 'project' ||
          cat == 'projects' ||
          cat == 'shop' ||
          cat == 'shops';
    }
    return cat == sel;
  }

  // A listing shows only while it is active, after its optional start date
  // and before its optional end date.
  bool _isPromoLive(Map<String, dynamic> item) {
    final dynamic active = item['active'] ?? true;
    if (active == false) return false;
    final int now = DateTime.now().millisecondsSinceEpoch;
    final dynamic start = item['startsAt'];
    if (start is num && start > 0 && start > now) return false;
    final dynamic exp = item['expiresAt'];
    if (exp is num && exp > 0 && exp < now) return false;
    return true;
  }

  bool _matchesSearch(Map<String, dynamic> item, String query) {
    if (query.isEmpty) return true;
    final String q = query.toLowerCase();
    final String title = (item['title'] as String? ?? '').toLowerCase();
    final String desc =
        (item['desc'] as String? ?? item['subtitle'] as String? ?? '')
            .toLowerCase();
    final String cat = (item['category'] as String? ?? '').toLowerCase();
    return title.contains(q) || desc.contains(q) || cat.contains(q);
  }

  // The dock stays steady while you scroll: it never hides on scroll.
  // Scrolling only closes the keyboard.
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool compact = MediaQuery.sizeOf(context).width < 360;
    final double gutter = compact ? AppSpacing.pageXCompact : AppSpacing.pageX;
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bool isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final Size screen = MediaQuery.sizeOf(context);
    final AppPalette palette = AppPaletteScope.of(context);

    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref().child('promotions').onValue,
      builder: (context, promoSnapshot) {
        return StreamBuilder<DatabaseEvent>(
          stream: PulseAnalyticsService().getTop3SpotlightsStream(),
          builder: (context, spotSnapshot) {
            List<Map<String, dynamic>> items = [];

            final dynamic promoRaw = promoSnapshot.hasData
                ? promoSnapshot.data!.snapshot.value
                : null;
            if (promoRaw != null) {
              if (!identical(promoRaw, _lastPromoRaw)) {
                _lastPromoRaw = promoRaw;
                _lastParsedPromos = _parsePromotions(promoRaw);
                final List<Map<String, dynamic>> parsed =
                    _lastParsedPromos ?? const <Map<String, dynamic>>[];
                if (parsed.isNotEmpty) {
                  _cachedItems = List.from(parsed);
                  _hasLoadedOnce = true;
                  _cachePromos(_cachedItems!);
                }
              }
              items = List.from(_lastParsedPromos ?? const []);
            }

            if (items.isEmpty &&
                _cachedItems != null &&
                _cachedItems!.isNotEmpty) {
              items = List.from(_cachedItems!);
            }

            if (items.isEmpty) {
              items = List.from(_defaultPromotions);
            }

            final List<Map<String, dynamic>> categories = _getDynamicCategories(
              items,
            );

            final String query = _searchController.text.trim();
            final bool searching = query.isNotEmpty;
            final bool categoryActive =
                _selectedCategory.toLowerCase() != 'all';
            final bool focusedMode = searching || categoryActive;
            final bool savedMode = _selectedCategory == 'Saved';

            final List<Map<String, dynamic>> filtered;
            if (savedMode) {
              filtered = ExploreBookmarksService.instance.savedMaps
                  .where((Map<String, dynamic> item) {
                return _matchesSearch(item, query);
              }).toList();
            } else {
              filtered = items.where((item) {
                if (!_isPromoLive(item)) return false;
                final String cat = item['category'] as String? ?? 'all';
                // Search covers all categories; browsing uses the tile.
                if (!searching && !_matchesCategory(cat, _selectedCategory)) {
                  return false;
                }
                if (!_matchesSearch(item, query)) return false;
                return true;
              }).toList();
            }

            final bool noMatches = filtered.isEmpty;

            // Booked Spotlight slots only. Empty paid slots are never
            // shown in Explore.
            final dynamic liveSpotRaw = spotSnapshot.data?.snapshot.value;
            final dynamic spotSource = liveSpotRaw ?? _cachedSpotlightRaw;
            if (_lastParsedSlots == null ||
                !identical(spotSource, _lastSpotRaw)) {
              _lastSpotRaw = spotSource;
              _lastParsedSlots = _parseSpotlightSlots(spotSource);
              if (liveSpotRaw != null) {
                _cacheSpotlightRaw(liveSpotRaw);
              }
            }
            final List<_SpotlightSlot> bookedSlots =
                (_lastParsedSlots ?? const <_SpotlightSlot>[])
                    .where((_SpotlightSlot slot) => !slot.isUnbooked)
                    .toList();
            final List<_SpotlightSlot> openSlots =
                (_lastParsedSlots ?? const <_SpotlightSlot>[])
                    .where((_SpotlightSlot slot) => slot.isUnbooked)
                    .toList();
            // Booked cards when there are any; otherwise one card to book an
            // open spot. A booked spot never hides the Feature action.
            final List<_SpotlightSlot> spotlightCarouselSlots =
                bookedSlots.isNotEmpty
                    ? bookedSlots
                    : openSlots.take(1).toList();

            // One grid for every listing. Focused views (search or a
            // category) use the same grid.
            final List<ExplorePromo> gridPromos =
                filtered.map(ExplorePromo.fromMap).toList();

            // Category tiles with live counts from active items.
            final List<Map<String, dynamic>> categoryTiles = categories.map((
              c,
            ) {
              final String rawLabel = c['label'] as String;
              final bool isAll = rawLabel.toLowerCase() == 'all';
              final int count = items.where((item) {
                if (!_isPromoLive(item)) return false;
                final String cat = item['category'] as String? ?? '';
                return isAll || _matchesCategory(cat, rawLabel);
              }).length;
              return <String, dynamic>{
                'label': isAll ? 'For You' : rawLabel,
                'rawLabel': rawLabel,
                'icon': c['icon'],
                'count': count,
              };
            }).toList();
            categoryTiles.insert(
              math.min(1, categoryTiles.length),
              <String, dynamic>{
                'label': 'Saved',
                'rawLabel': 'Saved',
                'icon': Icons.bookmark_rounded,
                'count': ExploreBookmarksService.instance.count,
              },
            );

            final double contentWidth =
                math.min(screen.width, 840.0) - (gutter * 2);
            final double bannerHeight = isLandscape
                ? 184.0
                : (contentWidth * 0.58).clamp(196.0, 256.0).toDouble();
            final double categoryHeight = ExploreCategoryCard.heightFor(
              context,
            );
            const double railGap = 12;

            final int gridColumns = contentWidth >= 620 ? 3 : 2;
            final double gridTileWidth =
                (contentWidth - railGap * (gridColumns - 1)) / gridColumns;
            final double gridTileHeight =
                gridTileWidth / ExploreGridCard.imageAspect +
                    ExploreGridCard.textBlockFor(context);
            final double gridAspect = gridTileWidth / gridTileHeight;

            final String resultTitle = searching
                ? 'Search results'
                : (savedMode
                    ? 'Saved listings'
                    : '$_selectedCategory listings');
            final String resultTrailing =
                searching ? '${gridPromos.length} found' : 'Show all';
            final VoidCallback? resultTrailingTap =
                searching ? null : _resetFilters;

            return StreamBuilder<Map<String, double>>(
              stream: _ratingsStream,
              builder: (context, ratingSnapshot) {
                final Map<String, double> ratings =
                    ratingSnapshot.data ?? const <String, double>{};
                final List<_ExploreCluster> clusters = focusedMode
                    ? const <_ExploreCluster>[]
                    : _buildClusters(
                        items: filtered,
                        categoryTiles: categoryTiles,
                        ratings: ratings,
                      );
                return SafeArea(
                  bottom: false,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScrollNotification,
                    child: Scrollbar(
                      controller: _scrollController,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 840),
                          child: PrimaryScrollController(
                            controller: _scrollController,
                            child: CustomScrollView(
                              controller: _scrollController,
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                // Header and on-demand search field.
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      gutter,
                                      12,
                                      gutter,
                                      AppSpacing.xs,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _buildHeader(),
                                        AnimatedSize(
                                          duration:
                                              AppMotion.reduceMotion(context)
                                                  ? Duration.zero
                                                  : AppMotion.medium,
                                          curve: AppMotion.easeOut,
                                          alignment: Alignment.topCenter,
                                          child: _searchOpen
                                              ? Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 10,
                                                  ),
                                                  child: _buildSearchBar(),
                                                )
                                              : const SizedBox(height: 0),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                // Compact category chips: the single
                                // category filter, with live counts.
                                if (!searching && categoryTiles.isNotEmpty) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.xs,
                                        gutter,
                                        0,
                                      ),
                                      child: ExploreSectionHeader(
                                        title: 'Categories',
                                        trailing:
                                            categoryActive ? 'Clear' : null,
                                        onTrailingTap: categoryActive
                                            ? _resetFilters
                                            : null,
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.sm,
                                        bottom: 4,
                                      ),
                                      child: ShaderMask(
                                        blendMode: BlendMode.dstIn,
                                        shaderCallback: (Rect bounds) {
                                          return const LinearGradient(
                                            colors: [
                                              Colors.transparent,
                                              Colors.white,
                                              Colors.white,
                                              Colors.transparent,
                                            ],
                                            stops: [0.0, 0.025, 0.95, 1.0],
                                          ).createShader(bounds);
                                        },
                                        child: SizedBox(
                                          height: categoryHeight,
                                          child: ListView.separated(
                                            controller:
                                                _categoryScrollController,
                                            scrollDirection: Axis.horizontal,
                                            physics:
                                                const BouncingScrollPhysics(
                                              parent:
                                                  AlwaysScrollableScrollPhysics(),
                                            ),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: gutter,
                                            ),
                                            itemCount: categoryTiles.length,
                                            separatorBuilder: (_, __) =>
                                                const SizedBox(width: 8),
                                            itemBuilder: (context, index) {
                                              final Map<String, dynamic> tile =
                                                  categoryTiles[index];
                                              final String label =
                                                  tile['label'] as String;
                                              final String rawLabel =
                                                  tile['rawLabel'] as String;
                                              final ExploreCategoryStyle style =
                                                  ExploreCategoryStyle.of(
                                                rawLabel,
                                                palette: palette,
                                              );
                                              final bool selected =
                                                  _selectedCategory
                                                          .toLowerCase() ==
                                                      rawLabel.toLowerCase();
                                              return KeyedSubtree(
                                                key: _categoryKeys.putIfAbsent(
                                                  rawLabel,
                                                  () => GlobalKey(),
                                                ),
                                                child: ExploreCategoryCard(
                                                  label: label,
                                                  icon: style.icon,
                                                  accent: style.accent,
                                                  count: tile['count'] as int,
                                                  selected: selected,
                                                  onTap: () =>
                                                      _selectCategory(rawLabel),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                // Featured Spotlight carousel in the default
                                // unfiltered view. Open spots stay reachable
                                // through the Feature action.
                                if (!focusedMode &&
                                    spotlightCarouselSlots.isNotEmpty) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.md,
                                        gutter,
                                        0,
                                      ),
                                      child: ExploreSectionHeader(
                                        title: 'Featured Spotlight',
                                        trailing:
                                            bookedSlots.isNotEmpty &&
                                                openSlots.isNotEmpty
                                            ? 'Feature'
                                            : null,
                                        onTrailingTap:
                                            bookedSlots.isNotEmpty &&
                                                openSlots.isNotEmpty
                                            ? () => _openSpotlightBooking(
                                                openSlots.first.rank,
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      // Edge to edge: the next card peeks clearly.
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.sm,
                                      ),
                                      child: SizedBox(
                                        height: bannerHeight,
                                        child: _buildSpotlightCarousel(
                                          spotlightCarouselSlots,
                                          dense: isLandscape,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (spotlightCarouselSlots.length > 1 ||
                                      bookedSlots.isNotEmpty)
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: _buildPageDots(
                                          spotlightCarouselSlots.length,
                                          _pageValue,
                                        ),
                                      ),
                                    ),
                                ],
                                // Focused results keep one calm grid. The default
                                // view groups listings into category clusters,
                                // each with its own top-rated carousel.
                                if (focusedMode) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      key: _browseKey,
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.md,
                                        gutter,
                                        AppSpacing.sm,
                                      ),
                                      child: ExploreSectionHeader(
                                        title: resultTitle,
                                        trailing: resultTrailing,
                                        onTrailingTap: resultTrailingTap,
                                      ),
                                    ),
                                  ),
                                  if (noMatches)
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          gutter,
                                          0,
                                          gutter,
                                          0,
                                        ),
                                        child: _buildNoMatchesBanner(
                                          searching: searching,
                                          savedMode: savedMode,
                                        ),
                                      ),
                                    )
                                  else
                                    _buildPromoGrid(
                                      promos: gridPromos,
                                      ratings: ratings,
                                      gutter: gutter,
                                      gridColumns: gridColumns,
                                      gridAspect: gridAspect,
                                      railGap: railGap,
                                      keyPrefix: 'grid',
                                    ),
                                ] else if (clusters.isEmpty)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        0,
                                        gutter,
                                        0,
                                      ),
                                      child: _buildNoMatchesBanner(
                                        searching: false,
                                        savedMode: savedMode,
                                      ),
                                    ),
                                  )
                                else
                                  ..._buildClusterSlivers(
                                    clusters: clusters,
                                    ratings: ratings,
                                    gutter: gutter,
                                    bannerHeight: bannerHeight,
                                    dense: isLandscape,
                                    gridColumns: gridColumns,
                                    gridAspect: gridAspect,
                                    railGap: railGap,
                                  ),
                                // Small footer link for free promotions.
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      gutter,
                                      AppSpacing.lg,
                                      gutter,
                                      0,
                                    ),
                                    child: Center(
                                      child: TextButton.icon(
                                        onPressed: _contactPromotions,
                                        icon: const Icon(
                                          Icons.mail_outline_rounded,
                                          size: 15,
                                        ),
                                        label: const Text(
                                          'Promote your project for free',
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              AppColors.textSecondary,
                                          textStyle: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: bottomInset +
                                        AppSpacing.navClearance +
                                        AppSpacing.md,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  List<_ExploreCluster> _buildClusters({
    required List<Map<String, dynamic>> items,
    required List<Map<String, dynamic>> categoryTiles,
    required Map<String, double> ratings,
  }) {
    final Map<String, List<Map<String, dynamic>>> grouped =
        <String, List<Map<String, dynamic>>>{};
    for (final Map<String, dynamic> item in items) {
      final String cat = item['category'] as String? ?? '';
      grouped
          .putIfAbsent(ExploreInterestService.groupKey(cat), () => [])
          .add(item);
    }

    final List<_ExploreCluster> clusters = <_ExploreCluster>[];
    final Set<String> added = <String>{};
    int order = 0;

    // Chips give the default cluster order: Music, Gaming, Apps, then the rest.
    for (final Map<String, dynamic> tile in categoryTiles) {
      final String rawLabel = tile['rawLabel'] as String;
      if (rawLabel.toLowerCase().trim() == 'all') continue;
      final String key = ExploreInterestService.groupKey(rawLabel);
      if (!added.add(key)) continue;
      final List<Map<String, dynamic>>? group = grouped[key];
      if (group == null || group.isEmpty) continue;
      clusters.add(
        _makeCluster(
          key: key,
          label: ExploreInterestService.groupLabel(key),
          chipLabel: rawLabel,
          order: order++,
          items: group,
          ratings: ratings,
        ),
      );
    }

    // Any group without a chip (for example an empty category) goes last.
    for (final MapEntry<String, List<Map<String, dynamic>>> entry
        in grouped.entries) {
      if (entry.value.isEmpty || !added.add(entry.key)) continue;
      clusters.add(
        _makeCluster(
          key: entry.key,
          label: ExploreInterestService.groupLabel(entry.key),
          chipLabel: '',
          order: order++,
          items: entry.value,
          ratings: ratings,
        ),
      );
    }

    final ExploreInterestService interest = ExploreInterestService.instance;
    clusters.sort((_ExploreCluster a, _ExploreCluster b) {
      final int byScore =
          interest.scoreFor(b.key).compareTo(interest.scoreFor(a.key));
      if (byScore != 0) return byScore;
      return a.order.compareTo(b.order);
    });
    return clusters;
  }

  _ExploreCluster _makeCluster({
    required String key,
    required String label,
    required String chipLabel,
    required int order,
    required List<Map<String, dynamic>> items,
    required Map<String, double> ratings,
  }) {
    final List<ExplorePromo> promos = items.map(ExplorePromo.fromMap).toList();
    final List<int> rated = <int>[];
    for (int i = 0; i < promos.length; i++) {
      final double avg = ratings[promos[i].id] ?? 0;
      if (avg > 0) rated.add(i);
    }

    final List<_TopPick> topPicks = <_TopPick>[];
    final List<ExplorePromo> rest = <ExplorePromo>[];
    // The carousel only appears when more listings stay in the grid, so the
    // page never hides a whole group behind swipes.
    if (promos.length > 3 && rated.isNotEmpty) {
      rated.sort((int a, int b) {
        final int byRating = (ratings[promos[b].id] ?? 0).compareTo(
          ratings[promos[a].id] ?? 0,
        );
        return byRating != 0 ? byRating : a.compareTo(b);
      });
      final List<int> pickedList = rated.take(3).toList();
      final Set<int> picked = pickedList.toSet();
      for (final int i in pickedList) {
        topPicks.add(_TopPick(promos[i], ratings[promos[i].id] ?? 0));
      }
      for (int i = 0; i < promos.length; i++) {
        if (!picked.contains(i)) rest.add(promos[i]);
      }
    } else {
      rest.addAll(promos);
    }

    return _ExploreCluster(
      key: key,
      label: label,
      chipLabel: chipLabel,
      order: order,
      topPicks: topPicks,
      rest: rest,
    );
  }

  Widget _buildClusterHeader(
    _ExploreCluster cluster,
    ExploreCategoryStyle style,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: style.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: style.accent.withValues(alpha: 0.32)),
          ),
          child: Icon(style.icon, color: style.accent, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            cluster.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleLarge?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (cluster.chipLabel.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.xs),
          SquadTextTrailing(
            label: 'See all',
            onTap: () => _selectCategory(cluster.chipLabel),
          ),
        ],
      ],
    );
  }

  SliverPadding _buildPromoGrid({
    required List<ExplorePromo> promos,
    required Map<String, double> ratings,
    required double gutter,
    required int gridColumns,
    required double gridAspect,
    required double railGap,
    required String keyPrefix,
    double topPadding = 0,
  }) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(gutter, topPadding, gutter, 0),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: gridColumns,
          crossAxisSpacing: railGap,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: gridAspect,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final ExplorePromo promo = promos[index];
          final String base = '$keyPrefix-${promo.id}-$index';
          return ExploreGridCard(
            promo: promo,
            rating: ratings[promo.id],
            saved: ExploreBookmarksService.instance.isSaved(promo.id),
            onToggleSave: () => unawaited(
              ExploreBookmarksService.instance.toggle(promo),
            ),
            imageKey: _keyFor(base, _imageKeys),
            titleKey: _keyFor(base, _titleKeys),
            onOpen: _openDetail,
          );
        }, childCount: promos.length),
      ),
    );
  }

  PageController _clusterController(String key) {
    return _clusterControllers.putIfAbsent(key, () {
      final PageController controller = PageController(viewportFraction: 0.92);
      controller.addListener(() {
        if (!controller.hasClients) return;
        final double page = controller.page ?? 0.0;
        final ValueNotifier<double> value = _clusterPageValue(key);
        if ((page - value.value).abs() > 0.001) value.value = page;
      });
      return controller;
    });
  }

  ValueNotifier<double> _clusterPageValue(String key) {
    return _clusterPageValues.putIfAbsent(
      key,
      () => ValueNotifier<double>(0.0),
    );
  }

  /// Top-rated carousel: same banner, scale, fade and edge peek as the
  /// Featured Spotlight carousel, with one page per top pick.
  Widget _buildTopRatedCarousel(
    _ExploreCluster cluster, {
    required bool dense,
  }) {
    final PageController controller = _clusterController(cluster.key);
    final ValueNotifier<double> pageValue = _clusterPageValue(cluster.key);
    return PageView.builder(
      controller: controller,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      itemCount: cluster.topPicks.length,
      itemBuilder: (context, index) {
        final _TopPick pick = cluster.topPicks[index];
        final String base = 'top-${cluster.key}-${pick.promo.id}-$index';
        return AnimatedBuilder(
          animation: pageValue,
          builder: (context, _) {
            final double delta = index - pageValue.value;
            final double absDelta = delta.abs();
            final double scale = (1.0 - (absDelta * 0.04)).clamp(0.94, 1.0);
            final double opacity = (1.0 - (absDelta * 0.25)).clamp(0.55, 1.0);

            return Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ExploreSpotlightBanner(
                    promo: pick.promo,
                    dense: dense,
                    badgeLabel: '#${index + 1} TOP RATED',
                    subtitleOverride: '★ ${pick.rating.toStringAsFixed(1)} · '
                        'Top rated in ${cluster.label}',
                    imageKey: _keyFor(base, _imageKeys),
                    titleKey: _keyFor(base, _titleKeys),
                    onOpen: _openDetail,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildClusterCarousel({
    required _ExploreCluster cluster,
    required double bannerHeight,
    required bool dense,
    required double topPadding,
  }) {
    return <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: SizedBox(
            height: bannerHeight,
            child: _buildTopRatedCarousel(cluster, dense: dense),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _buildPageDots(
            cluster.topPicks.length,
            _clusterPageValue(cluster.key),
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildClusterSlivers({
    required List<_ExploreCluster> clusters,
    required Map<String, double> ratings,
    required double gutter,
    required double bannerHeight,
    required bool dense,
    required int gridColumns,
    required double gridAspect,
    required double railGap,
  }) {
    final List<Widget> slivers = <Widget>[];

    for (int i = 0; i < clusters.length; i++) {
      final _ExploreCluster cluster = clusters[i];
      final ExploreCategoryStyle style = ExploreCategoryStyle.of(
        cluster.key,
        palette: AppPaletteScope.of(context),
      );
      final bool hasCarousel = cluster.topPicks.isNotEmpty;

      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            key: i == 0 ? _browseKey : null,
            padding: EdgeInsets.fromLTRB(
              gutter,
              AppSpacing.lg,
              gutter,
              AppSpacing.sm,
            ),
            child: _buildClusterHeader(cluster, style),
          ),
        ),
      );

      if (hasCarousel) {
        slivers.addAll(
          _buildClusterCarousel(
            cluster: cluster,
            bannerHeight: bannerHeight,
            dense: dense,
            topPadding: 0,
          ),
        );
      }

      if (cluster.rest.isNotEmpty) {
        slivers.add(
          _buildPromoGrid(
            promos: cluster.rest,
            ratings: ratings,
            gutter: gutter,
            gridColumns: gridColumns,
            gridAspect: gridAspect,
            railGap: railGap,
            keyPrefix: 'cluster-${cluster.key}',
            topPadding: hasCarousel ? AppSpacing.md : 0,
          ),
        );
      }
    }
    return slivers;
  }

  Widget _buildHeader() {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Explore',
                style: textTheme.displaySmall?.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 4),
              Text(
                'Creators, music, apps & more.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        SquadIconButton(
          icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
          tooltip: _searchOpen ? 'Close search' : 'Search Explore',
          onPressed: _searchOpen ? _closeSearch : _openSearch,
          size: 44,
          iconColor: _searchOpen ? AppColors.cyanAccent : AppColors.textPrimary,
          background: AppColors.navySurface.withValues(alpha: 0.80),
          borderColor: _searchOpen
              ? AppColors.cyanAccent.withValues(alpha: 0.34)
              : AppColors.glassBorder,
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return MosaicTile(
      padding: EdgeInsets.zero,
      borderRadius: 16,
      elevation: 1,
      rightSideOnly: true,
      mosaicOpacity: 0.5,
      // The frame lights up in cyan while the keyboard focus is here.
      selected: _searchFocus.hasFocus,
      accent: AppColors.cyanAccent,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 14),
            const Icon(
              Icons.search_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                onSubmitted: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                ),
                decoration: InputDecoration(
                  hintText: 'Search anything...',
                  hintStyle: TextStyle(
                    color: AppColors.textMuted.withValues(alpha: 0.9),
                    fontSize: 13.5,
                  ),
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, value, _) {
                if (value.text.isEmpty) {
                  return const SizedBox(width: AppSpacing.sm);
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    onPressed: _searchController.clear,
                    tooltip: 'Clear search',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                      size: 19,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMatchesBanner({
    required bool searching,
    required bool savedMode,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String query = _searchController.text.trim();
    final String message;
    if (searching) {
      message = savedMode
          ? 'No saved listings match "$query". Try another word, or show all saved listings.'
          : 'No listings match "$query". Try another word, or show all listings.';
    } else if (savedMode) {
      message =
          'No saved listings yet. Open any listing and tap Save to keep it here.';
    } else {
      message =
          'No listings in "$_selectedCategory" yet. Tap Show all to browse every category.';
    }

    return MosaicTile(
      borderRadius: AppRadii.cardSmall,
      elevation: 1,
      accent: AppColors.cyanAccent,
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      child: Row(
        children: [
          const Icon(
            Icons.search_off_rounded,
            color: AppColors.textSecondary,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(onPressed: _resetFilters, child: const Text('Show all')),
        ],
      ),
    );
  }

  Widget _buildSpotlightCarousel(
    List<_SpotlightSlot> slots, {
    required bool dense,
  }) {
    return PageView.builder(
      controller: _heroPageController,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      itemCount: slots.length,
      itemBuilder: (context, index) {
        final _SpotlightSlot slot = slots[index];
        final String base = 'banner-spotlight-${slot.rank}-$index';
        return AnimatedBuilder(
          animation: _pageValue,
          builder: (context, _) {
            final double delta = index - _pageValue.value;
            final double absDelta = delta.abs();
            final double scale = (1.0 - (absDelta * 0.04)).clamp(0.94, 1.0);
            final double opacity = (1.0 - (absDelta * 0.25)).clamp(0.55, 1.0);

            return Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ExploreSpotlightBanner(
                    promo: slot.promo,
                    dense: dense,
                    rank: slot.rank,
                    isUnbooked: slot.isUnbooked,
                    onTapUnbooked: slot.isUnbooked
                        ? () => _openSpotlightBooking(slot.rank)
                        : null,
                    imageKey: _keyFor(base, _imageKeys),
                    titleKey: _keyFor(base, _titleKeys),
                    onOpen: _openDetail,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPageDots(int count, ValueListenable<double> pageListenable) {
    if (count <= 1) return const SizedBox(height: 14);
    return ValueListenableBuilder<double>(
      valueListenable: pageListenable,
      builder: (context, page, _) {
        final int active = page.round().clamp(0, count - 1);
        const int maxDots = 5;
        final bool windowed = count > maxDots;
        final int visible = windowed ? maxDots : count;
        final int start =
            windowed ? (active - maxDots ~/ 2).clamp(0, count - maxDots) : 0;
        return ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(visible, (int slot) {
              final int index = start + slot;
              final bool isActive = index == active;
              final bool reduce = AppMotion.reduceMotion(context);
              return AnimatedContainer(
                duration: reduce ? Duration.zero : AppMotion.fast,
                curve: AppMotion.easeOut,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isActive ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.cyanAccent
                      : Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
