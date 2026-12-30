import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A full app colour palette.
///
/// The Squad Elite card shows [background], [accent] and the two glow colours.
/// The rest of the app takes its surfaces and accents from the same colours,
/// so one pick changes the whole look.
class AppPalette {
  final String id;
  final String label;
  final List<Color> background;
  final Color accent;
  final Color glowTop;
  final Color glowBottom;
  final Color handleText;
  final String bgImageUrl;

  const AppPalette({
    required this.id,
    required this.label,
    required this.background,
    required this.accent,
    required this.glowTop,
    required this.glowBottom,
    required this.handleText,
    required this.bgImageUrl,
  });

  /// Small preview of the wallpaper for the theme picker tiles.
  String get bgThumbUrl =>
      bgImageUrl.replaceFirst('/upload/', '/upload/c_fill,w_320,h_220/');

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  // Surfaces, derived from the card gradient and ordered dark to raised.
  Color get bgDeep => _mix(background[2], Colors.black, 0.35);
  Color get deepNavy => _mix(background[2], background[1], 0.22);
  Color get navySurface => background[1];
  Color get cardSurface => _mix(background[0], background[1], 0.55);
  Color get surfaceRaised => _mix(background[0], Colors.white, 0.08);
  Color get borderSubtle => _mix(background[1], accent, 0.18);
  Color get borderLight => _mix(background[0], accent, 0.32);

  // Accent family: one primary accent, with lighter and deeper steps.
  Color get cyanAccent => accent;
  Color get cyanDeep => _mix(accent, background[1], 0.35);
  Color get skyAccent => _mix(_mix(accent, glowBottom, 0.35), Colors.white, 0.12);
  Color get iceCyan => _mix(accent, Colors.white, 0.32);
  Color get tealAccent => _mix(glowTop, Colors.white, 0.10);
  Color get tealSoft => _mix(glowTop, glowBottom, 0.35);
  Color get mintAccent => _mix(glowTop, Colors.white, 0.35);
  Color get purpleAccent => _mix(glowBottom, Colors.white, 0.30);
  Color get magentaAccent => _mix(glowBottom, accent, 0.25);
  Color get pinkAccent => _mix(glowBottom, Colors.white, 0.22);
  Color get roseSoft => _mix(glowBottom, Colors.white, 0.42);

  static const AppPalette midnight = AppPalette(
    id: 'midnight',
    label: 'Midnight',
    background: [Color(0xFF14203A), Color(0xFF0B1426), Color(0xFF060A14)],
    accent: Color(0xFF2DD4E8),
    glowTop: Color(0xFF2DD4E8),
    glowBottom: Color(0xFF9B7BFF),
    handleText: Color(0xFFF8FAFC),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631541/midnight.png',
  );

  static const AppPalette ember = AppPalette(
    id: 'ember',
    label: 'Ember',
    background: [Color(0xFF3A1620), Color(0xFF1F0A10), Color(0xFF0D0508)],
    accent: Color(0xFFFFB07C),
    glowTop: Color(0xFFF97316),
    glowBottom: Color(0xFFEC4899),
    handleText: Color(0xFFFFF1E8),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631257/ember.png',
  );

  static const AppPalette aurora = AppPalette(
    id: 'aurora',
    label: 'Aurora',
    background: [Color(0xFF0F2E2A), Color(0xFF0A1E1B), Color(0xFF06110F)],
    accent: Color(0xFF7CE7D9),
    glowTop: Color(0xFF2DD4BF),
    glowBottom: Color(0xFF60A5FA),
    handleText: Color(0xFFEFFFFA),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631086/aurora.png',
  );

  static const AppPalette gold = AppPalette(
    id: 'gold',
    label: 'Gold',
    background: [Color(0xFF3A2A10), Color(0xFF221709), Color(0xFF0D0905)],
    accent: Color(0xFFFFE08A),
    glowTop: Color(0xFFF0B454),
    glowBottom: Color(0xFFF97316),
    handleText: Color(0xFFFFF8E7),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631513/gold.png',
  );

  static const AppPalette ocean = AppPalette(
    id: 'ocean',
    label: 'Ocean',
    background: [Color(0xFF13355C), Color(0xFF0A2239), Color(0xFF04101D)],
    accent: Color(0xFF6FD3FF),
    glowTop: Color(0xFF38BDF8),
    glowBottom: Color(0xFF2563EB),
    handleText: Color(0xFFEAF7FF),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631562/ocean.png',
  );

  static const AppPalette orchid = AppPalette(
    id: 'orchid',
    label: 'Orchid',
    background: [Color(0xFF3B1D5E), Color(0xFF231038), Color(0xFF0C0517)],
    accent: Color(0xFFD8B4FE),
    glowTop: Color(0xFFA855F7),
    glowBottom: Color(0xFFEC4899),
    handleText: Color(0xFFF8EFFF),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631582/orchid.png',
  );

  static const AppPalette rose = AppPalette(
    id: 'rose',
    label: 'Rose',
    background: [Color(0xFF4A1528), Color(0xFF2A0B17), Color(0xFF100409)],
    accent: Color(0xFFFFB3C7),
    glowTop: Color(0xFFFB7185),
    glowBottom: Color(0xFFF43F5E),
    handleText: Color(0xFFFFF1F5),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631602/rose.png',
  );

  static const AppPalette forest = AppPalette(
    id: 'forest',
    label: 'Forest',
    background: [Color(0xFF123524), Color(0xFF0A1F15), Color(0xFF040D08)],
    accent: Color(0xFFB7F0A8),
    glowTop: Color(0xFF4ADE80),
    glowBottom: Color(0xFF14B8A6),
    handleText: Color(0xFFF0FFF0),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631307/forest.png',
  );

  static const AppPalette sunset = AppPalette(
    id: 'sunset',
    label: 'Sunset',
    background: [Color(0xFF3D1B33), Color(0xFF24102A), Color(0xFF0F0714)],
    accent: Color(0xFFFFC2A1),
    glowTop: Color(0xFFFF8A5B),
    glowBottom: Color(0xFFC084FC),
    handleText: Color(0xFFFFF3EC),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631630/sunset.png',
  );

  static const AppPalette cosmic = AppPalette(
    id: 'cosmic',
    label: 'Cosmic',
    background: [Color(0xFF1B1B4B), Color(0xFF0E0E2A), Color(0xFF050515)],
    accent: Color(0xFFA5B4FC),
    glowTop: Color(0xFF818CF8),
    glowBottom: Color(0xFFF472B6),
    handleText: Color(0xFFF2F0FF),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631210/cosmic.png',
  );

  static const AppPalette crimson = AppPalette(
    id: 'crimson',
    label: 'Crimson',
    background: [Color(0xFF451320), Color(0xFF240A13), Color(0xFF0E0408)],
    accent: Color(0xFFFFB4BA),
    glowTop: Color(0xFFF43F5E),
    glowBottom: Color(0xFFF97316),
    handleText: Color(0xFFFFF1F2),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631235/crimson.png',
  );

  static const AppPalette glacier = AppPalette(
    id: 'glacier',
    label: 'Glacier',
    background: [Color(0xFF1B3446), Color(0xFF0E2233), Color(0xFF050F19)],
    accent: Color(0xFFC9F0FF),
    glowTop: Color(0xFF7DD3FC),
    glowBottom: Color(0xFFA5B4FC),
    handleText: Color(0xFFF0FAFF),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631329/glacier.png',
  );

  static const AppPalette citrus = AppPalette(
    id: 'citrus',
    label: 'Citrus',
    background: [Color(0xFF33300F), Color(0xFF1E1C08), Color(0xFF0A0903)],
    accent: Color(0xFFFDE68A),
    glowTop: Color(0xFFA3E635),
    glowBottom: Color(0xFFF59E0B),
    handleText: Color(0xFFFFFCEB),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631192/citrus.png',
  );

  static const AppPalette velvet = AppPalette(
    id: 'velvet',
    label: 'Velvet',
    background: [Color(0xFF331838), Color(0xFF1C0E21), Color(0xFF0A050D)],
    accent: Color(0xFFE9B8FF),
    glowTop: Color(0xFFD946EF),
    glowBottom: Color(0xFF6366F1),
    handleText: Color(0xFFFAF0FF),
    bgImageUrl:
        'https://res.cloudinary.com/z6ermctx/image/upload/f_auto,q_auto/v1798631656/velvet.png',
  );

  static const List<AppPalette> all = <AppPalette>[
    midnight,
    ember,
    aurora,
    gold,
    ocean,
    orchid,
    rose,
    forest,
    sunset,
    cosmic,
    crimson,
    glacier,
    citrus,
    velvet,
  ];

  /// Returns the palette for [id], or Midnight when the id is unknown.
  static AppPalette byId(String? id) {
    for (final AppPalette palette in all) {
      if (palette.id == id) return palette;
    }
    return midnight;
  }
}

/// Holds the active palette and saves the user's pick on the device.
class AppPaletteController extends ValueNotifier<AppPalette> {
  AppPaletteController._() : super(AppPalette.midnight);

  static final AppPaletteController instance = AppPaletteController._();

  static const String _prefsKey = 'app_palette_v1';

  /// Old key from when the choice only changed the Squad Elite card.
  static const String _legacyPrefsKey = 'share_card_theme_v1';

  /// Reads the saved palette. Call once before the app starts.
  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved =
          prefs.getString(_prefsKey) ?? prefs.getString(_legacyPrefsKey);
      if (saved == null) return;
      value = AppPalette.byId(saved);
    } catch (_) {}
  }

  /// Changes the palette for the whole app and saves it on the device.
  Future<void> select(AppPalette palette) async {
    if (palette.id != value.id) value = palette;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, palette.id);
    } catch (_) {}
  }
}

/// Rebuilds every widget below it when the palette changes, without losing
/// any State. Scroll offsets, open sheets and form text stay in place.
class PaletteRebuilder extends StatefulWidget {
  final Widget child;

  const PaletteRebuilder({super.key, required this.child});

  @override
  State<PaletteRebuilder> createState() => _PaletteRebuilderState();
}

class _PaletteRebuilderState extends State<PaletteRebuilder> {
  final GlobalKey _anchor = GlobalKey();
  AppPalette? _last;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _last = AppPaletteController.instance.value;
    AppPaletteController.instance.addListener(_onPaletteChanged);
  }

  void _onPaletteChanged() {
    final AppPalette next = AppPaletteController.instance.value;
    if (identical(next, _last)) return;
    _last = next;
    if (_scheduled) return;
    _scheduled = true;
    // Wait for the end of the frame so no element is rebuilt mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final BuildContext? anchor = _anchor.currentContext;
      if (anchor is Element && anchor.mounted) _markAll(anchor);
    });
  }

  void _markAll(Element element) {
    if (!element.mounted) return;
    element.markNeedsBuild();
    element.visitChildren(_markAll);
  }

  @override
  void dispose() {
    AppPaletteController.instance.removeListener(_onPaletteChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: _anchor, child: widget.child);
  }
}

/// Lets widgets subscribe to palette changes and read the active palette.
class AppPaletteScope extends InheritedNotifier<AppPaletteController> {
  const AppPaletteScope({
    super.key,
    required AppPaletteController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Returns the active palette and rebuilds the caller when it changes.
  static AppPalette of(BuildContext context) {
    final AppPaletteScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppPaletteScope>();
    return scope?.notifier?.value ?? AppPaletteController.instance.value;
  }
}
