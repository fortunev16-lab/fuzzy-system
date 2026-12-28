import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared modal sheet opener for My Squad.
///
/// Every bottom sheet gets the same scrim, the same clear background and the
/// same short ease-out slide. Reduce motion turns the slide off.
Future<T?> showSquadSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final bool reduce = AppMotion.reduceMotion(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.58),
    sheetAnimationStyle: reduce
        ? const AnimationStyle(
            duration: Duration.zero,
            reverseDuration: Duration.zero,
          )
        : const AnimationStyle(
            duration: Duration(milliseconds: 280),
            reverseDuration: Duration(milliseconds: 220),
          ),
    builder: builder,
  );
}
