import 'package:flutter/material.dart';

import 'tactile.dart';

/// Shared press micro-interaction: tactile squish, spring rebound, haptic
/// tick and semantics. Used by cards, mosaic boxes and custom buttons.
///
/// [pressedScale] is the vertical scale reached at full press. A small
/// horizontal expansion is derived from it so every element squashes like a
/// soft cushion.
class SquadPressable extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double pressedScale;
  final bool haptic;
  final String? semanticLabel;
  final HitTestBehavior behavior;
  final TactileWeight weight;
  final TactileHaptic? hapticType;
  final bool provideSemantics;
  final bool? selected;
  final bool excludeSemantics;

  const SquadPressable({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.pressedScale = 0.97,
    this.haptic = true,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
    this.weight = TactileWeight.soft,
    this.hapticType,
    this.provideSemantics = true,
    this.selected,
    this.excludeSemantics = false,
  });

  @override
  Widget build(BuildContext context) {
    final TactileSpec base =
        weight == TactileWeight.soft && pressedScale <= 0.90
        ? TactileSpec.icon
        : TactileSpec.of(weight);
    return TactilePressable(
      onTap: onTap,
      enabled: enabled,
      haptic: haptic,
      hapticType: hapticType,
      semanticLabel: semanticLabel,
      selected: selected,
      excludeSemantics: excludeSemantics,
      behavior: behavior,
      provideSemantics: provideSemantics,
      spec: TactileSpec.fromScale(pressedScale, base: base),
      child: child,
    );
  }
}
