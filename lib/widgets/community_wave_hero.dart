import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dialogs/squad_dialogs.dart';
import '../providers/sync_provider.dart';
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
    final bool active = provider.isActive;
    final bool initializing = provider.isInitializing;
    final Color accent = active ? AppColors.coralAccent : AppColors.cyanAccent;
    final BorderRadius radius = BorderRadius.circular(AppRadii.hero + 2);
    final bool isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final String title = initializing
        ? 'Uniting on the wave'
        : (active ? "You're on the wave" : 'Join the community');
    final String subtitle = initializing
        ? 'Setting up your connection. Hold on.'
        : (active
            ? 'Your connection keeps the Squad alive.'
            : 'Slide the orb across to connect with the Squad.');

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: active ? AppGradients.waveActive : AppGradients.wave,
        border: Border.all(
          color: accent.withValues(alpha: active ? 0.38 : 0.30),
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
                            accent.withValues(alpha: 0.20),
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
            Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                isLandscape ? 10 : 16,
                18,
                isLandscape ? 10 : 16,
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
                        initializing: initializing,
                        accent: accent,
                      ),
                    ],
                  ),
                  SizedBox(height: isLandscape ? 6 : 10),
                  AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.medium),
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, if (current != null) current],
                    ),
                    child: Row(
                      key: ValueKey<String>(title),
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.headlineLarge?.copyWith(
                                  fontSize: isLandscape ? 19 : 22,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (!isLandscape) ...[
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: isLandscape ? 8 : 12),
                  PulseHubSlider(
                    isActive: provider.isActive,
                    isInitializing: provider.isInitializing,
                    onToggle: (enable) async {
                      if (enable) {
                        if (!provider.legalConsentGiven) {
                          showSquadLegalSheet(context, provider);
                        } else if (provider.handle.startsWith('Friend_')) {
                          showSquadProfileSetup(context, provider);
                        } else {
                          final bool success = await provider.toggle(true);
                          if (success && context.mounted) {
                            showWaveConnectedDialog(context, onDismiss: () {
                              checkAndShowReferralDialog(context);
                            });
                          }
                        }
                      } else {
                        await provider.toggle(false);
                        if (context.mounted) {
                          showWaveDisconnectedDialog(context);
                        }
                      }
                    },
                  ),
                  SizedBox(height: isLandscape ? 8 : 10),
                  Row(
                    children: [
                      _LivePulseDot(active: active),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          '${formatCount(provider.memberCount)} members',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textSubtle,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (provider.kenyaMemberCount > 0) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          child: Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              color: AppColors.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${formatCount(provider.kenyaMemberCount)} in Kenya 🇰🇪',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.textSubtle,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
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

class _Eyebrow extends StatelessWidget {
  final String label;

  const _Eyebrow({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.iceCyan,
              fontSize: 9.5,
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
    final String label =
        initializing ? 'CONNECTING' : (active ? 'CONNECTED' : 'INVITE');
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.medium),
      curve: AppMotion.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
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
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
          ),
        ],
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
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final double t = Curves.easeInOut.transform(_pulse.value);
        return SizedBox(
          width: 14,
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: 0.20 + (0.35 * (1 - t)) * (widget.active ? 1 : 0.45),
                child: Container(
                  width: 7 + (7 * t),
                  height: 7 + (7 * t),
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
    );
  }
}
