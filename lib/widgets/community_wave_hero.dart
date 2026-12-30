import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dialogs/squad_dialogs.dart';
import '../providers/sync_provider.dart';
import '../services/app_sounds.dart';
import '../theme/app_theme.dart';
import '../utils/number_format.dart';
import 'glass_mosaic_texture.dart';
import 'pulse_hub_slider.dart';

/// First block of the Hub: the community invitation and its drag-to-join
/// slider. It stays above the fold so users can join without scrolling.
///
/// The slider interaction itself lives in [PulseHubSlider] and is unchanged.
/// This widget adds the lit surface, live member readout and idle motion.
class CommunityWaveHero extends StatefulWidget {
  const CommunityWaveHero({super.key});

  @override
  State<CommunityWaveHero> createState() => _CommunityWaveHeroState();
}

class _CommunityWaveHeroState extends State<CommunityWaveHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _idle;

  /// Optimistic visual state for the slider. Null means "show the provider
  /// state". The background join/leave logic is unchanged.
  bool? _optimisticActive;
  bool _toggleBusy = false;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(vsync: this, duration: AppMotion.idle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _idle.stop();
      _idle.value = 0.5;
    } else if (!_idle.isAnimating) {
      _idle.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SyncProvider provider = context.watch<SyncProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool active = _optimisticActive ?? provider.isActive;
    final bool connecting =
        provider.isInitializing || _optimisticActive == true;
    final Color accent = active ? AppColors.coralAccent : AppColors.cyanAccent;
    final BorderRadius radius = BorderRadius.circular(AppRadii.hero);
    final bool isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final String title = active ? "You're on the wave" : 'Join the community';
    final String subtitle = active
        ? 'Your connection keeps the Squad alive.'
        : 'Slide the orb across to connect with the Squad.';

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: active ? AppGradients.waveActive : AppGradients.wave,
        border: Border.all(
          color: accent.withValues(alpha: active ? 0.40 : 0.28),
          width: 1,
        ),
        boxShadow: AppElevation.lift(accent, glow: active ? 0.26 : 0.18),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // Idle aurora that drifts across the hero surface.
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _idle,
                    builder: (context, _) {
                      final double t = _idle.value;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(-0.7 + (t * 1.4), -0.9),
                            radius: 1.5,
                            colors: [
                              accent.withValues(alpha: 0.22),
                              const Color(0xFF6D5DF6).withValues(alpha: 0.07),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.4, 1.0],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            // Soft left scrim keeps the title and subtitle clear of the
            // mosaic tiles behind them.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.34),
                        Colors.black.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -64,
              bottom: -90,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.mintAccent.withValues(alpha: 0.16),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: GlassMosaicOverlay(
                variant: 2,
                theme: GlassMosaicTheme.cyanTeal,
                primaryTint: accent,
                opacityMultiplier: 0.55,
                density: 0.65,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
            // Thin specular line on the top edge.
            const Positioned(
              top: 0,
              left: 26,
              right: 26,
              child: IgnorePointer(
                child: SizedBox(
                  height: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppDepth.topHighlightLine,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                isLandscape ? 12 : 18,
                20,
                isLandscape ? 12 : 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const _Eyebrow(label: 'THE WAVE'),
                      const Spacer(),
                      _StatusPill(
                        active: active,
                        initializing: connecting,
                        accent: accent,
                      ),
                    ],
                  ),
                  SizedBox(height: isLandscape ? 6 : 12),
                  AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.medium),
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, if (current != null) current],
                    ),
                    child: Column(
                      key: ValueKey<String>(title),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: textTheme.headlineLarge?.copyWith(
                              fontSize: isLandscape ? 20 : 25,
                              height: 1.12,
                              letterSpacing: -0.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: isLandscape ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSubtle,
                            fontSize: 12.5,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: isLandscape ? 8 : 14),
                  PulseHubSlider(
                    isActive: active,
                    isInitializing: provider.isInitializing || _toggleBusy,
                    isRevving: provider.isTermsModalOpen,
                    onToggle: (enable) async {
                      if (_toggleBusy) return;
                      if (enable) {
                        if (!provider.legalConsentGiven) {
                          provider.setTermsModalOpen(true);
                          await showSquadLegalSheet(context, provider);
                          provider.setTermsModalOpen(false);
                        } else if (provider.handle.startsWith('Friend_')) {
                          showSquadProfileSetup(context, provider);
                        } else {
                          // Show the joined state at once, then let the
                          // existing join logic finish in the background.
                          AppSounds.cue(AppSound.join);
                          setState(() {
                            _toggleBusy = true;
                            _optimisticActive = true;
                          });
                          try {
                            await provider.toggle(true);
                          } catch (e) {
                            debugPrint('SYSLOG: Join toggle failed: $e');
                          }
                          if (!mounted) return;
                          setState(() {
                            _toggleBusy = false;
                            _optimisticActive = null;
                          });
                        }
                      } else {
                        // Show the join slider at once, then let the existing
                        // leave and cleanup logic finish in the background.
                        AppSounds.cue(AppSound.leave);
                        setState(() {
                          _toggleBusy = true;
                          _optimisticActive = false;
                        });
                        try {
                          await provider.toggle(false);
                        } catch (e) {
                          debugPrint('SYSLOG: Leave toggle failed: $e');
                        }
                        if (!mounted) return;
                        setState(() {
                          _toggleBusy = false;
                          _optimisticActive = null;
                        });
                      }
                    },
                  ),
                  SizedBox(height: isLandscape ? 8 : 14),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _HeroStat(
                        leading: _LivePulseDot(active: active),
                        value: formatCount(provider.memberCount),
                        label: 'members',
                      ),
                      if (provider.kenyaMemberCount > 0)
                        _HeroStat(
                          leading: const Icon(
                            Icons.public_rounded,
                            size: 13,
                            color: AppColors.textSecondary,
                          ),
                          value: formatCount(provider.kenyaMemberCount),
                          label: 'in Kenya',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact stat pair: a small marker, a bold count and a quiet label.
class _HeroStat extends StatelessWidget {
  final Widget leading;
  final String value;
  final String label;

  const _HeroStat({
    required this.leading,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle? base = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(width: 6),
        Text(
          value,
          style: base?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: base?.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

class _Eyebrow extends StatelessWidget {
  final String label;

  const _Eyebrow({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: AppColors.iceCyan,
          fontSize: 10.5,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool active;
  final bool initializing;
  final Color accent;

  const _StatusPill({
    required this.active,
    required this.initializing,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final String label = initializing
        ? 'CONNECTING'
        : (active ? 'CONNECTED' : 'INVITE');
    return Semantics(
      label: initializing
          ? 'Connecting to the wave'
          : (active ? 'Connected to the wave' : 'Not connected yet'),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, AppMotion.medium),
        curve: AppMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: accent.withValues(alpha: 0.32)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (initializing)
              SizedBox(
                width: 9,
                height: 9,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: accent,
                ),
              )
            else
              Icon(
                active ? Icons.check_circle_rounded : Icons.touch_app_rounded,
                color: accent,
                size: 11,
              ),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LivePulseDot extends StatefulWidget {
  final bool active;

  const _LivePulseDot({required this.active});

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: AppMotion.idle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _pulse.stop();
      _pulse.value = 0.5;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.active ? AppColors.online : AppColors.cyanAccent;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) {
            final double t = Curves.easeInOut.transform(_pulse.value);
            return SizedBox(
              width: 12,
              height: 12,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity:
                        0.20 + (0.35 * (1 - t)) * (widget.active ? 1 : 0.45),
                    child: Container(
                      width: 6 + (6 * t),
                      height: 6 + (6 * t),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                      ),
                    ),
                  ),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.6),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
