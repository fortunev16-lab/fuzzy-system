import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// Geometry and style of the card that starts the Explore morph transition.
/// Captured at tap time from the tapped card's image and title render boxes.
class ExploreMorphSource {
  final ExplorePromo promo;
  final Rect imageRect;
  final Rect titleRect;
  final TextStyle titleStyle;
  final double cornerRadius;

  const ExploreMorphSource({
    required this.promo,
    required this.imageRect,
    required this.titleRect,
    required this.titleStyle,
    required this.cornerRadius,
  });

  /// Reads the on-screen rects of the tapped image and title.
  /// Falls back to safe centre rects if a render box is not ready.
  static ExploreMorphSource capture({
    required BuildContext context,
    required ExplorePromo promo,
    required GlobalKey? imageKey,
    required GlobalKey? titleKey,
    required TextStyle titleStyle,
    required double cornerRadius,
  }) {
    final Size screen = MediaQuery.sizeOf(context);
    final RenderObject? imageObject = imageKey?.currentContext
        ?.findRenderObject();
    final RenderObject? titleObject = titleKey?.currentContext
        ?.findRenderObject();

    Rect imageRect;
    if (imageObject is RenderBox && imageObject.hasSize) {
      final Offset origin = imageObject.localToGlobal(Offset.zero);
      imageRect = origin & imageObject.size;
    } else {
      imageRect = Rect.fromCenter(
        center: Offset(screen.width / 2, screen.height * 0.36),
        width: screen.width * 0.76,
        height: screen.height * 0.22,
      );
    }

    Rect titleRect;
    if (titleObject is RenderBox && titleObject.hasSize) {
      final Offset origin = titleObject.localToGlobal(Offset.zero);
      titleRect = origin & titleObject.size;
    } else {
      titleRect = Rect.fromLTWH(
        imageRect.left + 14,
        imageRect.bottom - 46,
        math.max(60, imageRect.width - 28),
        28,
      );
    }

    return ExploreMorphSource(
      promo: promo,
      imageRect: imageRect,
      titleRect: titleRect,
      titleStyle: titleStyle,
      cornerRadius: cornerRadius,
    );
  }
}

/// Destination layout metrics for the full-screen Explore detail view.
/// Shared by the detail view and the morph transition so the flying image
/// and title land exactly on their final positions.
class ExploreDetailMetrics {
  final Size screen;
  final double contentLeft;
  final double contentWidth;
  final double headerHeight;
  final double titleGap;
  final Rect imageRect;
  final Rect titleRect;
  final TextStyle titleStyle;

  const ExploreDetailMetrics._({
    required this.screen,
    required this.contentLeft,
    required this.contentWidth,
    required this.headerHeight,
    required this.titleGap,
    required this.imageRect,
    required this.titleRect,
    required this.titleStyle,
  });

  static const double titleGapValue = 16;
  static const double maxContentWidth = 640;

  static const TextStyle titleTextStyle = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.14,
    letterSpacing: -0.6,
    color: AppColors.textPrimary,
  );

  factory ExploreDetailMetrics.of(BuildContext context, String title) {
    final MediaQueryData media = MediaQuery.of(context);
    final Size screen = media.size;
    final bool landscape = screen.width > screen.height;
    final double gutter = screen.width < 360
        ? AppSpacing.pageXCompact
        : AppSpacing.pageX;
    final double contentWidth = math.min(
      screen.width - gutter * 2,
      maxContentWidth,
    );
    final double contentLeft = (screen.width - contentWidth) / 2;

    double header = landscape
        ? (screen.height * 0.42).clamp(160.0, 240.0)
        : (screen.width * 0.68).clamp(240.0, 360.0);
    header = math.min(header, screen.height * 0.46);

    final TextPainter painter = TextPainter(
      text: TextSpan(text: title, style: titleTextStyle),
      maxLines: 2,
      ellipsis: '\u2026',
      textDirection: TextDirection.ltr,
      textScaler: media.textScaler,
    )..layout(maxWidth: contentWidth);
    final double titleHeight = painter.height;
    painter.dispose();

    final Rect imageRect = Rect.fromLTWH(0, 0, screen.width, header);
    final Rect titleRect = Rect.fromLTWH(
      contentLeft,
      header + titleGapValue,
      contentWidth,
      titleHeight,
    );

    return ExploreDetailMetrics._(
      screen: screen,
      contentLeft: contentLeft,
      contentWidth: contentWidth,
      headerHeight: header,
      titleGap: titleGapValue,
      imageRect: imageRect,
      titleRect: titleRect,
      titleStyle: titleTextStyle,
    );
  }
}
