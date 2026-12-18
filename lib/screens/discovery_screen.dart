import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/explore_promo.dart';
import '../theme/app_chrome.dart';
import '../theme/app_theme.dart';
import '../widgets/explore_cards.dart';
import '../widgets/explore_detail_route.dart';
import '../widgets/explore_morph.dart';
import '../widgets/explore_spotlight_banner.dart';
import '../widgets/explore_visuals.dart';
import '../widgets/pressable_scale.dart';

/// Explore: a premium discovery destination.
///
/// Layout: header with search, category chips, a Featured Spotlight banner
/// carousel with page dots, a horizontal Trending Now rail, Browse by Category
/// tiles with live counts, and a New & Noteworthy grid. All content comes from
/// the existing Firebase `promotions` node. The page owns vertical scrolling.
/// The carousel only claims horizontal drags, so vertical swipes anywhere on a
/// banner or card scroll the page.
class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({super.key});

  @override
  State<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends State<DiscoveryPage>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  late final PageController _heroPageController;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _chipScrollController = ScrollController();
  final ValueNotifier<double> _pageValue = ValueNotifier<double>(0.0);
  final Map<String, GlobalKey> _chipKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _imageKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _titleKeys = <String, GlobalKey>{};
  final GlobalKey _browseKey = GlobalKey();
  String _selectedCategory = 'All';
  bool _detailOpen = false;

  static List<Map<String, dynamic>>? _cachedItems;
  static bool _hasLoadedOnce = false;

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
      final String? rawJson = prefs.getString('cached_promotions_json_v1');
      if (rawJson != null && rawJson.isNotEmpty && !_hasLoadedOnce) {
        final dynamic decoded = json.decode(rawJson);
        if (decoded is List && mounted) {
          setState(() {
            _cachedItems = decoded
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveToPrefs(List<Map<String, dynamic>> items) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_promotions_json_v1', json.encode(items));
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

  void _resetFilters() {
    _searchController.clear();
    if (_selectedCategory != 'All') {
      setState(() => _selectedCategory = 'All');
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (_heroPageController.hasClients) {
      _heroPageController.jumpToPage(0);
    }
    _pageValue.value = 0;
  }

  void _selectCategory(String label) {
    setState(() => _selectedCategory = label);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? chipContext = _chipKeys[label]?.currentContext;
      if (chipContext != null) {
        Scrollable.ensureVisible(
          chipContext,
          alignment: 0.5,
          duration: AppMotion.reduceMotion(context)
              ? Duration.zero
              : AppMotion.medium,
          curve: AppMotion.easeOut,
        );
      }
      if (_heroPageController.hasClients) {
        _heroPageController.jumpToPage(0);
      }
      _pageValue.value = 0;
    });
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
    _chipScrollController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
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

    // Skip data categories that already map to a built-in chip, so the list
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

  /// Explore-only chrome behavior: the bottom dock tucks away as the page
  /// scrolls down and comes back as soon as the user scrolls up or reaches
  /// the top. Only the page's own vertical scroll (depth 0) is considered,
  /// so horizontal carousel swipes never move the dock.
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
      builder: (context, snapshot) {
        List<Map<String, dynamic>> items = [];

        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
          items = _parsePromotions(snapshot.data!.snapshot.value);
          if (items.isNotEmpty) {
            _cachedItems = List.from(items);
            _hasLoadedOnce = true;
            _saveToPrefs(_cachedItems!);
          }
        }

        if (items.isEmpty && _cachedItems != null && _cachedItems!.isNotEmpty) {
          items = List.from(_cachedItems!);
        }

        if (items.isEmpty) {
          items = List.from(_defaultPromotions);
        }

        final List<Map<String, dynamic>> categories =
            _getDynamicCategories(items);

        final String query = _searchController.text.trim();
        final List<Map<String, dynamic>> filtered = items.where((item) {
          final dynamic active = item['active'] ?? true;
          if (active == false) return false;
          final String cat = item['category'] as String? ?? 'all';
          if (!_matchesCategory(cat, _selectedCategory)) return false;
          if (!_matchesSearch(item, query)) return false;
          return true;
        }).toList();

        final bool noMatches = filtered.isEmpty;

        // The promote card always stays as the final spotlight.
        final List<Map<String, dynamic>> displayList =
            List<Map<String, dynamic>>.from(filtered);
        displayList.add({
          'id': 'contact_promote_squad',
          'title': 'Promote Your Squad? 🚀',
          'desc':
              'Reach thousands of active members. Contact us to feature your project in the Daily Spotlight!',
          'image':
              'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png',
          'link':
              'mailto:my.squad.global@gmail.com?subject=Squad%20Promotion%20Query',
          'category': 'promote',
          'active': true,
        });

        final List<ExplorePromo> featuredPromos =
            displayList.map(ExplorePromo.fromMap).toList();
        final List<ExplorePromo> filteredPromos =
            filtered.map(ExplorePromo.fromMap).toList();

        // Category tiles with live counts from the active items.
        final List<Map<String, dynamic>> categoryTiles = categories
            .where((c) => (c['label'] as String).toLowerCase() != 'all')
            .map((c) {
          final String label = c['label'] as String;
          final int count = items.where((item) {
            final dynamic active = item['active'] ?? true;
            if (active == false) return false;
            final String cat = item['category'] as String? ?? '';
            return _matchesCategory(cat, label);
          }).length;
          return <String, dynamic>{
            'label': label,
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
        final double categoryHeight = ExploreCategoryCard.heightFor(context);
        const double railGap = 12;

        final int gridColumns = contentWidth >= 620 ? 3 : 2;
        final double gridTileWidth =
            (contentWidth - railGap * (gridColumns - 1)) / gridColumns;
        final double gridTileHeight =
            gridTileWidth / ExploreGridCard.imageAspect +
                ExploreGridCard.textBlockFor(context);
        final double gridAspect = gridTileWidth / gridTileHeight;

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
                        // Header, tagline and search.
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              gutter,
                              AppSpacing.xs,
                              gutter,
                              AppSpacing.sm,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildHeader(
                                  displayList.length,
                                  onSpringToBottom: () {
                                    if (!_heroPageController.hasClients) {
                                      return;
                                    }
                                    _heroPageController.animateToPage(
                                      displayList.length - 1,
                                      duration: AppMotion.reduceMotion(context)
                                          ? Duration.zero
                                          : const Duration(milliseconds: 650),
                                      curve: Curves.fastOutSlowIn,
                                    );
                                  },
                                ),
                                const SizedBox(height: 10),
                                _buildSearchBar(),
                              ],
                            ),
                          ),
                        ),
                        // Category chips.
                        SliverToBoxAdapter(
                          child: _buildCategoryChips(categories, gutter),
                        ),
                        // Featured Spotlight.
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              gutter,
                              AppSpacing.xs,
                              gutter,
                              0,
                            ),
                            child: ExploreSectionHeader(
                              title: 'Featured Spotlight',
                              trailing: 'View all',
                              onTrailingTap: _scrollToBrowse,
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
                              child: _buildCarousel(
                                featuredPromos,
                                dense: isLandscape,
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _buildPageDots(featuredPromos.length),
                          ),
                        ),
                        // Trending Now.
                        if (filteredPromos.isNotEmpty) ...[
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
                                trailing: 'View all',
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
                                  physics: const BouncingScrollPhysics(
                                    parent: AlwaysScrollableScrollPhysics(),
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: gutter,
                                  ),
                                  itemCount: filteredPromos.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: railGap),
                                  itemBuilder: (context, index) {
                                    final ExplorePromo promo =
                                        filteredPromos[index];
                                    final String base =
                                        'trending-${promo.id}-$index';
                                    return ExploreTrendingCard(
                                      promo: promo,
                                      width: trendingWidth,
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
                        // Browse by Category.
                        if (categoryTiles.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                gutter,
                                AppSpacing.md,
                                gutter,
                                0,
                              ),
                              child: const ExploreSectionHeader(
                                title: 'Browse by Category',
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
                                  physics: const BouncingScrollPhysics(
                                    parent: AlwaysScrollableScrollPhysics(),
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
                                    final ExploreCategoryStyle style =
                                        ExploreCategoryStyle.of(label);
                                    return ExploreCategoryCard(
                                      label: label,
                                      icon: style.icon,
                                      accent: style.accent,
                                      count: tile['count'] as int,
                                      onTap: () => _selectCategory(label),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                        // New & Noteworthy.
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
                              title: 'New & Noteworthy',
                              trailing: '${filteredPromos.length} spotlights',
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
                              child: _buildNoMatchesBanner(),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              gutter,
                              0,
                              gutter,
                              bottomInset +
                                  AppSpacing.navClearance +
                                  AppSpacing.md,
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
                                      filteredPromos[index];
                                  final String base =
                                      'grid-${promo.id}-$index';
                                  return ExploreGridCard(
                                    promo: promo,
                                    imageKey: _keyFor(base, _imageKeys),
                                    titleKey: _keyFor(base, _titleKeys),
                                    onOpen: _openDetail,
                                  );
                                },
                                childCount: filteredPromos.length,
                              ),
                            ),
                          ),
                        if (noMatches)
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
  }

  Widget _buildHeader(
    int displayCount, {
    required VoidCallback onSpringToBottom,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int safeCount = displayCount < 1 ? 1 : displayCount;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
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
        ValueListenableBuilder<double>(
          valueListenable: _pageValue,
          builder: (context, page, _) {
            final int activeIndex = page.round().clamp(0, safeCount - 1);
            final String currentStr =
                (activeIndex + 1).toString().padLeft(2, '0');
            final String totalStr = safeCount.toString().padLeft(2, '0');
            return Semantics(
              button: true,
              label:
                  'Featured spotlight $currentStr of $totalStr. Jump to the last spotlight.',
              child: SquadPressable(
                onTap: onSpringToBottom,
                semanticLabel: null,
                pressedScale: 0.95,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.navySurface.withValues(alpha: 0.80),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: AppColors.cyanAccent.withValues(alpha: 0.24),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '$currentStr / $totalStr',
                        style: const TextStyle(
                          color: AppColors.cyanAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navySurface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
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

  Widget _buildCategoryChips(
    List<Map<String, dynamic>> categories,
    double gutter,
  ) {
    return SizedBox(
      height: 52,
      child: ListView.builder(
        controller: _chipScrollController,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 4),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final Map<String, dynamic> cat = categories[index];
          final String rawLabel = cat['label'] as String;
          final String label =
              rawLabel.toLowerCase() == 'all' ? 'For You' : rawLabel;
          final bool isSelected =
              _selectedCategory.toLowerCase() == rawLabel.toLowerCase();
          final GlobalKey key =
              _chipKeys.putIfAbsent(rawLabel, () => GlobalKey());
          return _CategoryChip(
            key: key,
            label: label,
            icon: cat['icon'] as IconData,
            isSelected: isSelected,
            onTap: () => _selectCategory(rawLabel),
          );
        },
      ),
    );
  }

  Widget _buildNoMatchesBanner() {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.navySurface.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(AppRadii.cardSmall),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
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
              'No spotlights in "$_selectedCategory" yet.',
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

  Widget _buildCarousel(
    List<ExplorePromo> promos, {
    required bool dense,
  }) {
    return PageView.builder(
      controller: _heroPageController,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      itemCount: promos.length,
      itemBuilder: (context, index) {
        final ExplorePromo promo = promos[index];
        final String base = 'banner-${promo.id}-$index';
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
                    promo: promo,
                    dense: dense,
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

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryChip({
    super.key,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);

    return Semantics(
      selected: isSelected,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: SquadPressable(
          onTap: onTap,
          semanticLabel: label,
          child: SizedBox(
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration:
                    reduce ? Duration.zero : const Duration(milliseconds: 200),
                curve: AppMotion.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  gradient: isSelected ? AppColors.primaryGradient : null,
                  color: isSelected
                      ? null
                      : AppColors.navySurface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.24)
                        : Colors.white.withValues(alpha: 0.08),
                    width: 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.cyanAccent.withValues(alpha: 0.24),
                            blurRadius: 12,
                            spreadRadius: -3,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 15,
                      color: isSelected
                          ? AppColors.onAccent
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.onAccent
                            : AppColors.textPrimary,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 12.5,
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
  }
}
