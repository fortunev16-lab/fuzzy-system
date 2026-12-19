import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/explore_promo.dart';
import '../services/explore_engagement_service.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_chrome.dart';
import '../theme/app_theme.dart';
import '../utils/url_utils.dart';
import '../widgets/champion_spotlight_dialog.dart';
import '../widgets/explore_cards.dart';
import '../widgets/explore_detail_route.dart';
import '../widgets/explore_morph.dart';
import '../widgets/explore_spotlight_banner.dart';
import '../widgets/explore_visuals.dart';
import '../widgets/mosaic_tile.dart';
import '../widgets/squad_button.dart';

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

/// Explore: a premium discovery destination.
///
/// Layout: a clean header with an on-demand search field, Browse by Category
/// tiles with live counts, a Featured Spotlight carousel reserved for the 3
/// paid spotlight slots, a Trending Now rail ranked by ratings, and a
/// New & Noteworthy grid that skips promos already shown above.
///
/// When a category is active or a search is running, the page switches to a
/// focused results view: hero, trending and category rails step aside, so the
/// screen stays calm and every promo appears only once.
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
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _pageValue = ValueNotifier<double>(0.0);
  final Map<String, GlobalKey> _imageKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _titleKeys = <String, GlobalKey>{};
  final GlobalKey _browseKey = GlobalKey();
  String _selectedCategory = 'All';
  bool _searchOpen = false;
  bool _detailOpen = false;

  static List<Map<String, dynamic>>? _cachedItems;
  static dynamic _cachedSpotlightRaw;
  static Map<String, double> _cachedRatings = <String, double>{};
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
    _heroPageController = PageController(viewportFraction: 0.92);
    _heroPageController.addListener(_onPageScroll);
    _loadFromPrefs();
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

      final Map<String, double> cachedRatings =
          await ExploreEngagementService.instance.cachedRatingsMap();

      if (!mounted) return;
      setState(() {
        if (!_hasLoadedOnce && cachedItems != null && cachedItems.isNotEmpty) {
          _cachedItems = cachedItems;
        }
        if (spotRaw != null) {
          _cachedSpotlightRaw = spotRaw;
        }
        if (cachedRatings.isNotEmpty) {
          _cachedRatings = cachedRatings;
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
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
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
  }

  void _selectCategory(String label) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedCategory = label);
    if (_heroPageController.hasClients) {
      _heroPageController.jumpToPage(0);
    }
    _pageValue.value = 0;
  }

  GlobalKey _keyFor(String id, Map<String, GlobalKey> store) {
    return store.putIfAbsent(id, () => GlobalKey());
  }

  Future<void> _openDetail(ExploreMorphSource source) async {
    if (_detailOpen || !mounted) return;
    _detailOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await showExploreDetailMorph(context, source);
    } finally {
      _detailOpen = false;
    }
  }

  void _contactPromotions() {
    launchSquadURL(createMailtoUri(
      recipient: ExplorePromoContactCard.contactEmail,
      subject: 'My Squad Promotions',
      body: 'Hi My Squad team,\n\nI want to promote this on Explore:\n\n'
          'Title:\nCategory:\nLink:\nDetails:\n',
    ).toString());
  }

  void _scrollToBrowse() {
    final BuildContext? ctx = _browseKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.02,
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
    );
  }

  @override
  void dispose() {
    AppChrome.resetExploreDock();
    _heroPageController.removeListener(_onPageScroll);
    _heroPageController.dispose();
    _scrollController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    _pageValue.dispose();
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
                final Map<String, dynamic> subMap =
                    Map<String, dynamic>.from(subVal);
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

  double _lastScrollPixels = 0;

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      FocusManager.instance.primaryFocus?.unfocus();
      _lastScrollPixels = notification.metrics.pixels;
    }
    if (notification is ScrollUpdateNotification) {
      final double pixels = notification.metrics.pixels;
      final double delta = pixels - _lastScrollPixels;
      _lastScrollPixels = pixels;
      if (pixels <= 8) {
        AppChrome.setExploreDockCollapsed(false);
      } else if (delta > 1.5 && pixels > 48) {
        AppChrome.setExploreDockCollapsed(true);
      } else if (delta < -1.5) {
        AppChrome.setExploreDockCollapsed(false);
      }
    }
    if (notification is ScrollEndNotification &&
        notification.metrics.pixels <= 8) {
      AppChrome.setExploreDockCollapsed(false);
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

    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref().child('promotions').onValue,
      builder: (context, promoSnapshot) {
        return StreamBuilder<DatabaseEvent>(
          stream: PulseAnalyticsService().getTop3SpotlightsStream(),
          builder: (context, spotSnapshot) {
            return StreamBuilder<Map<String, double>>(
              stream: ExploreEngagementService.instance.allRatingsStream(),
              builder: (context, ratingsSnapshot) {
                if (ratingsSnapshot.hasData &&
                    ratingsSnapshot.data!.isNotEmpty) {
                  _cachedRatings =
                      Map<String, double>.from(ratingsSnapshot.data!);
                }
                final Map<String, double> ratingsMap =
                    (ratingsSnapshot.hasData &&
                            ratingsSnapshot.data!.isNotEmpty)
                        ? ratingsSnapshot.data!
                        : _cachedRatings;

                List<Map<String, dynamic>> items = [];

                if (promoSnapshot.hasData &&
                    promoSnapshot.data!.snapshot.value != null) {
                  items = _parsePromotions(promoSnapshot.data!.snapshot.value);
                  if (items.isNotEmpty) {
                    _cachedItems = List.from(items);
                    _hasLoadedOnce = true;
                    _cachePromos(_cachedItems!);
                  }
                }

                if (items.isEmpty &&
                    _cachedItems != null &&
                    _cachedItems!.isNotEmpty) {
                  items = List.from(_cachedItems!);
                }

                if (items.isEmpty) {
                  items = List.from(_defaultPromotions);
                }

                final List<Map<String, dynamic>> categories =
                    _getDynamicCategories(items);

                final String query = _searchController.text.trim();
                final bool searching = query.isNotEmpty;
                final bool categoryActive =
                    _selectedCategory.toLowerCase() != 'all';
                final bool focusedMode = searching || categoryActive;

                final List<Map<String, dynamic>> filtered = items.where((item) {
                  final dynamic active = item['active'] ?? true;
                  if (active == false) return false;
                  final String cat = item['category'] as String? ?? 'all';
                  // Search covers all categories; browsing uses the tile.
                  if (!searching &&
                      !_matchesCategory(cat, _selectedCategory)) {
                    return false;
                  }
                  if (!_matchesSearch(item, query)) return false;
                  return true;
                }).toList();

                final bool noMatches = filtered.isEmpty;

                // 3 Paid Spotlight slots for the top banner carousel.
                final dynamic liveSpotRaw = spotSnapshot.data?.snapshot.value;
                if (liveSpotRaw != null) {
                  _cacheSpotlightRaw(liveSpotRaw);
                }
                final List<_SpotlightSlot> spotlightSlots =
                    _parseSpotlightSlots(liveSpotRaw ?? _cachedSpotlightRaw);

                final List<ExplorePromo> allFilteredPromos =
                    filtered.map(ExplorePromo.fromMap).toList();

                // Default view: Trending Now ranked by rating, and the grid
                // skips promos already shown in Trending. Focused view:
                // only the matching results in one grid.
                List<ExplorePromo> trendingPromos = [];
                List<ExplorePromo> gridPromos = [];
                if (focusedMode) {
                  gridPromos = allFilteredPromos;
                } else {
                  final List<Map<String, dynamic>> ratedItems =
                      filtered.where((item) {
                    final String id = item['id']?.toString() ??
                        item['title']?.toString() ??
                        '';
                    return (ratingsMap[id] ?? 0.0) > 0.0;
                  }).toList();

                  ratedItems.sort((a, b) {
                    final String idA = a['id']?.toString() ??
                        a['title']?.toString() ??
                        '';
                    final String idB = b['id']?.toString() ??
                        b['title']?.toString() ??
                        '';
                    final double rA = ratingsMap[idA] ?? 0.0;
                    final double rB = ratingsMap[idB] ?? 0.0;
                    return rB.compareTo(rA);
                  });

                  final List<Map<String, dynamic>> source =
                      ratedItems.isNotEmpty ? ratedItems : filtered;
                  final int maxTrending =
                      math.min(8, math.max(0, allFilteredPromos.length - 3));
                  final int trendingCount =
                      math.min(source.length, maxTrending);
                  trendingPromos = source
                      .take(trendingCount)
                      .map(ExplorePromo.fromMap)
                      .toList();
                  final Set<String> shownIds =
                      trendingPromos.map((p) => p.id).toSet();
                  gridPromos = allFilteredPromos
                      .where((p) => !shownIds.contains(p.id))
                      .toList();
                }

                // Category tiles with live counts from active items.
                final List<Map<String, dynamic>> categoryTiles =
                    categories.map((c) {
                  final String rawLabel = c['label'] as String;
                  final bool isAll = rawLabel.toLowerCase() == 'all';
                  final int count = items.where((item) {
                    final dynamic active = item['active'] ?? true;
                    if (active == false) return false;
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

                final double contentWidth =
                    math.min(screen.width, 840.0) - (gutter * 2);
                final double bannerHeight = isLandscape
                    ? 184.0
                    : (contentWidth * 0.58).clamp(196.0, 256.0).toDouble();
                final double trendingWidth = compact ? 128.0 : 144.0;
                final double trendingHeight =
                    ExploreTrendingCard.heightFor(context, trendingWidth);
                final double categoryHeight =
                    ExploreCategoryCard.heightFor(context);
                const double railGap = 12;

                final int gridColumns = contentWidth >= 620 ? 3 : 2;
                final double gridTileWidth =
                    (contentWidth - railGap * (gridColumns - 1)) / gridColumns;
                final double gridTileHeight =
                    gridTileWidth / ExploreGridCard.imageAspect +
                        ExploreGridCard.textBlockFor(context);
                final double gridAspect = gridTileWidth / gridTileHeight;

                final String resultTitle;
                final String resultTrailing;
                final VoidCallback? resultTrailingTap;
                if (searching) {
                  resultTitle = 'Search results';
                  resultTrailing = '${gridPromos.length} found';
                  resultTrailingTap = null;
                } else if (categoryActive) {
                  resultTitle = '$_selectedCategory spotlights';
                  resultTrailing = 'Show all';
                  resultTrailingTap = _resetFilters;
                } else {
                  resultTitle = 'New & Noteworthy';
                  resultTrailing = '${gridPromos.length} spotlights';
                  resultTrailingTap = null;
                }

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
                                      AppSpacing.xs,
                                      gutter,
                                      AppSpacing.xs,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _buildHeader(),
                                        AnimatedSize(
                                          duration: AppMotion.reduceMotion(
                                                  context)
                                              ? Duration.zero
                                              : AppMotion.medium,
                                          curve: AppMotion.easeOut,
                                          alignment: Alignment.topCenter,
                                          child: _searchOpen
                                              ? Padding(
                                                  padding: const EdgeInsets.only(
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
                                // Browse by Category tiles (the single
                                // category filter, with live counts).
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
                                        title: 'Browse by Category',
                                        trailing: categoryActive
                                            ? 'Clear'
                                            : null,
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
                                      child: SizedBox(
                                        height: categoryHeight,
                                        child: ListView.separated(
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
                                              const SizedBox(width: railGap),
                                          itemBuilder: (context, index) {
                                            final Map<String, dynamic> tile =
                                                categoryTiles[index];
                                            final String label =
                                                tile['label'] as String;
                                            final String rawLabel =
                                                tile['rawLabel'] as String;
                                            final ExploreCategoryStyle style =
                                                ExploreCategoryStyle.of(
                                                    rawLabel);
                                            final bool selected =
                                                _selectedCategory
                                                        .toLowerCase() ==
                                                    rawLabel.toLowerCase();
                                            return ExploreCategoryCard(
                                              label: label,
                                              icon: style.icon,
                                              accent: style.accent,
                                              count: tile['count'] as int,
                                              selected: selected,
                                              onTap: () =>
                                                  _selectCategory(rawLabel),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                // Featured Spotlight carousel (only in the
                                // default, unfiltered view).
                                if (!focusedMode) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.md,
                                        gutter,
                                        0,
                                      ),
                                      child: const ExploreSectionHeader(
                                        title: 'Featured Spotlight',
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.sm,
                                        gutter,
                                        0,
                                      ),
                                      child: SizedBox(
                                        height: bannerHeight,
                                        child: _buildSpotlightCarousel(
                                          spotlightSlots,
                                          dense: isLandscape,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: _buildPageDots(
                                          spotlightSlots.length),
                                    ),
                                  ),
                                ],
                                // Trending Now horizontal rail.
                                if (!focusedMode &&
                                    trendingPromos.isNotEmpty) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        gutter,
                                        AppSpacing.md,
                                        gutter,
                                        0,
                                      ),
                                      child: ExploreSectionHeader(
                                        title: 'Trending Now',
                                        trailing: 'See all',
                                        onTrailingTap: _scrollToBrowse,
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.sm,
                                        bottom: 4,
                                      ),
                                      child: SizedBox(
                                        height: trendingHeight,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          physics:
                                              const BouncingScrollPhysics(
                                            parent:
                                                AlwaysScrollableScrollPhysics(),
                                          ),
                                          padding: EdgeInsets.symmetric(
                                            horizontal: gutter,
                                          ),
                                          itemCount: trendingPromos.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(width: railGap),
                                          itemBuilder: (context, index) {
                                            final ExplorePromo promo =
                                                trendingPromos[index];
                                            final String base =
                                                'trending-${promo.id}-$index';
                                            final double? rating =
                                                ratingsMap[promo.id];
                                            return ExploreTrendingCard(
                                              promo: promo,
                                              width: trendingWidth,
                                              rating: rating,
                                              imageKey:
                                                  _keyFor(base, _imageKeys),
                                              titleKey:
                                                  _keyFor(base, _titleKeys),
                                              onOpen: _openDetail,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                // Grid header: default or focused results.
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
                                      ),
                                    ),
                                  )
                                else
                                  SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      gutter,
                                      0,
                                      gutter,
                                      0,
                                    ),
                                    sliver: SliverGrid(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: gridColumns,
                                        crossAxisSpacing: railGap,
                                        mainAxisSpacing: AppSpacing.md,
                                        childAspectRatio: gridAspect,
                                      ),
                                      delegate: SliverChildBuilderDelegate(
                                        (context, index) {
                                          final ExplorePromo promo =
                                              gridPromos[index];
                                          final String base =
                                              'grid-${promo.id}-$index';
                                          return ExploreGridCard(
                                            promo: promo,
                                            imageKey: _keyFor(base, _imageKeys),
                                            titleKey: _keyFor(base, _titleKeys),
                                            onOpen: _openDetail,
                                          );
                                        },
                                        childCount: gridPromos.length,
                                      ),
                                    ),
                                  ),
                                // Free promotions contact card at the bottom.
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      gutter,
                                      AppSpacing.lg,
                                      gutter,
                                      0,
                                    ),
                                    child: ExplorePromoContactCard(
                                      onContact: _contactPromotions,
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
              const SizedBox(height: 2),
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
          iconColor:
              _searchOpen ? AppColors.cyanAccent : AppColors.textPrimary,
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
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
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

  Widget _buildNoMatchesBanner({required bool searching}) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String query = _searchController.text.trim();
    final String message = searching
        ? 'No spotlights match "$query".'
        : 'No spotlights in "$_selectedCategory" yet.';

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
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: _resetFilters,
            child: const Text('Show all'),
          ),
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
                    onTapUnbooked: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) =>
                            ChampionSpotlightDialog(initialRank: slot.rank),
                      );
                    },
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

  Widget _buildPageDots(int count) {
    if (count <= 1) return const SizedBox(height: 14);
    return ValueListenableBuilder<double>(
      valueListenable: _pageValue,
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
