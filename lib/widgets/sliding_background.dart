import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// Decode width cap for the full-screen wallpapers. The artwork sits under a
/// dark veil, so 480 px wide stays sharp and caps the image cache memory.
const int _wallpaperDecodeWidth = 480;

/// Shared provider for a wallpaper. Preload and paint use the same key, so
/// the decoded image is reused from the cache.
ImageProvider _wallpaperProvider(String url) =>
    ResizeImage(NetworkImage(url), width: _wallpaperDecodeWidth);

/// Full-screen themed wallpaper behind the app content.
///
/// Wallpapers are preloaded. When the palette changes, the old artwork stays
/// visible until the new artwork has its first frame ready. Then the two
/// cross-fade once. Reduce motion swaps the artwork with no fade.
class SlidingBackground extends StatefulWidget {
  final Widget child;

  const SlidingBackground({super.key, required this.child});

  @override
  State<SlidingBackground> createState() => _SlidingBackgroundState();
}

class _SlidingBackgroundState extends State<SlidingBackground> {
  bool _preloadStarted = false;

  /// The palette whose artwork is on screen (or fading out).
  AppPalette? _shown;

  /// The palette whose artwork is loading right now.
  AppPalette? _pending;

  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppPalette palette = AppPaletteScope.of(context);
    if (_shown?.id == palette.id || _pending?.id == palette.id) return;
    _resolve(palette);
    if (!_preloadStarted) {
      _preloadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _preloadRemaining();
      });
    }
  }

  /// Starts loading [palette]'s artwork. The swap happens only when the
  /// artwork has a frame ready, or when loading fails.
  void _resolve(AppPalette palette) {
    _releaseStream();
    final ImageStream stream = _wallpaperProvider(
      palette.bgImageUrl,
    ).resolve(createLocalImageConfiguration(context));
    final ImageStreamListener listener = ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        if (_stream != stream) return;
        _releaseStream();
        if (synchronousCall) {
          // Already in the image cache: safe to set during dependencies.
          _shown = palette;
        } else if (mounted) {
          setState(() => _shown = palette);
        }
      },
      onError: (Object error, StackTrace? stackTrace) {
        if (_stream != stream) return;
        _releaseStream();
        // Keep the old wallpaper if one is on screen. Only fall back to the
        // gradient when the very first wallpaper cannot load.
        if (_shown != null) return;
        if (mounted) setState(() => _shown = palette);
      },
    );
    _pending = palette;
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _releaseStream() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
    _pending = null;
  }

  /// Loads the other wallpapers in the background, one at a time, so a
  /// theme switch needs no wait on a normal network.
  Future<void> _preloadRemaining() async {
    for (final AppPalette palette in AppPalette.all) {
      if (!mounted) return;
      if (palette.id == _shown?.id) continue;
      try {
        await precacheImage(
          _wallpaperProvider(palette.bgImageUrl),
          context,
          onError: (Object error, StackTrace? stackTrace) {},
        );
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _releaseStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette active = AppPaletteScope.of(context);
    final AppPalette palette = _shown ?? active;
    final bool reduce = AppMotion.reduceMotion(context);

    return Stack(
      children: [
        // Deep ink canvas behind everything. It also follows the palette
        // while the new wallpaper is still loading.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.bgDeep, palette.deepNavy, palette.navySurface],
              ),
            ),
          ),
        ),

        // Atmospheric artwork with one smooth cross-fade on theme switch.
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            layoutBuilder:
                (Widget? currentChild, List<Widget> previousChildren) {
                  return Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: <Widget>[
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
            child: _shown == null
                ? const SizedBox.expand(
                    key: ValueKey<String>('wallpaper-empty'),
                  )
                : SizedBox.expand(
                    key: ValueKey<String>(_shown!.id),
                    child: Image(
                      image: _wallpaperProvider(_shown!.bgImageUrl),
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      width: double.infinity,
                      height: double.infinity,
                      gaplessPlayback: true,
                      // Blends the artwork onto the ink canvas in one paint.
                      color: _shown!.bgDeep.withValues(alpha: 0.55),
                      colorBlendMode: BlendMode.srcOver,
                      errorBuilder: (context, error, stackTrace) =>
                          ColoredBox(color: _shown!.bgDeep),
                    ),
                  ),
          ),
        ),

        // Vertical tonal veil keeps foreground content readable.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  palette.bgDeep.withValues(alpha: 0.74),
                  palette.deepNavy.withValues(alpha: 0.58),
                  palette.bgDeep.withValues(alpha: 0.82),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),

        // Soft aura glow over the artwork.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.0, -0.55),
                  radius: 1.25,
                  colors: [
                    palette.cyanAccent.withValues(alpha: 0.10),
                    palette.purpleAccent.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),

        // Main screen content.
        widget.child,
      ],
    );
  }
}
