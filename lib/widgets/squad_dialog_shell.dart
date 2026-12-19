import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'premium_gradient_card.dart';

/// Shared frame for My Squad dialogs: blurred glass, premium gradient card,
/// rounded sheet corners and a subtle entrance scale.
class SquadDialogShell extends StatelessWidget {
  final PremiumCardCategory category;
  final int waveVariant;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final double maxWidth;
  final double maxHeightFactor;

  const SquadDialogShell({
    super.key,
    this.category = PremiumCardCategory.spotlightTeal,
    this.waveVariant = 0,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    required this.child,
    this.maxWidth = 480,
    this.maxHeightFactor = 0.86,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final double maxHeight =
        MediaQuery.sizeOf(context).height * maxHeightFactor;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        // Shared dialog entrance: fade + rounded-corner scale morph.
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
          duration: reduce ? Duration.zero : AppMotion.base,
          curve: AppMotion.emphasizedDecelerate,
          builder: (context, progress, animatedChild) {
            return Opacity(
              opacity: progress.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.94 + 0.06 * progress,
                child: animatedChild,
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.sheet),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: PremiumGradientCard(
                category: category,
                waveVariant: waveVariant,
                borderRadius: AppRadii.sheet,
                padding: padding,
                enablePressScale: false,
                shadowOpacity: 0.24,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
