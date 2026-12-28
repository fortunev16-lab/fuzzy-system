import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import '../utils/share_utils.dart';
import 'glass_mosaic_texture.dart';
import 'squad_button.dart';

/// Signature teal hero card: community pulse with a giant streak numeral,
/// online status pill, member count and share action.
class SquadPointsCard extends StatelessWidget {
  const SquadPointsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final SyncProvider provider = context.watch<SyncProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BorderRadius radius = BorderRadius.circular(AppRadii.hero);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3FD9CB), Color(0xFF17A8A6), Color(0xFF0A6E78)],
          stops: [0.0, 0.52, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F9D8F).withValues(alpha: 0.34),
            blurRadius: 26,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            const Positioned.fill(
              child: GlassMosaicOverlay(
                variant: 0,
                theme: GlassMosaicTheme.cyanTeal,
                opacityMultiplier: 0.55,
                density: 0.7,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
            // Soft light halo behind the streak numeral.
            Positioned(
              left: -40,
              top: 10,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'COMMUNITY PULSE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: const Color(
                              0xFF022B2E,
                            ).withValues(alpha: 0.78),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      SquadIconButton(
                        icon: Icons.ios_share_rounded,
                        onPressed: () => shareSquadApp(provider),
                        tooltip: 'Share My Squad',
                        iconSize: 18,
                        iconColor: Colors.white,
                        background: Colors.white.withValues(alpha: 0.22),
                        borderColor: Colors.white.withValues(alpha: 0.34),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Streak row scales down as one unit so it never overflows.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${provider.streak}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 78,
                            fontWeight: FontWeight.w800,
                            height: 0.88,
                            letterSpacing: -2.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                            shadows: [
                              Shadow(
                                color: Color(0x55012A2B),
                                blurRadius: 14,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'DAYS 🔥',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.26),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.38),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  provider.isActive
                                      ? Icons.wifi_rounded
                                      : Icons.wifi_off_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  provider.isActive ? 'Connected' : 'Offline',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // Members pill and mascot cluster share one row, so the
                  // mascots never overlap text on small screens.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF04282C,
                            ).withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(AppRadii.chip),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.groups_rounded,
                                color: AppColors.mintAccent,
                                size: 18,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${provider.memberCount} members online',
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const SizedBox(
                        width: 84,
                        height: 48,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomRight,
                          child: SquadMascotsWidget(),
                        ),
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

class SquadMascotsWidget extends StatelessWidget {
  const SquadMascotsWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 56,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            child: _buildMascot(
              size: 40,
              color: const Color(0xFFFF6B81),
              eyeHeight: 10,
              eyeWidth: 3.5,
              eyeSpacing: 5,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: _buildMascot(
              size: 40,
              color: const Color(0xFFFFD166),
              eyeHeight: 10,
              eyeWidth: 3.5,
              eyeSpacing: 5,
            ),
          ),
          Positioned(
            left: 22,
            bottom: 0,
            child: _buildMascot(
              size: 56,
              color: const Color(0xFFD8F3EE),
              eyeHeight: 14,
              eyeWidth: 4.5,
              eyeSpacing: 7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMascot({
    required double size,
    required Color color,
    required double eyeHeight,
    required double eyeWidth,
    required double eyeSpacing,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCapsuleEye(width: eyeWidth, height: eyeHeight),
            SizedBox(width: eyeSpacing),
            _buildCapsuleEye(width: eyeWidth, height: eyeHeight),
          ],
        ),
      ),
    );
  }

  Widget _buildCapsuleEye({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: BorderRadius.circular(width / 2),
      ),
    );
  }
}
