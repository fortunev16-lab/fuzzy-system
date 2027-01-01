import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// Font families bundled with the app.
///
/// Both families are licensed under the SIL Open Font License 1.1.
/// License texts live in `assets/fonts/licenses/`.
class AppFonts {
  const AppFonts._();

  /// Display and heading family. Used for big statements and titles.
  /// Sora: a square, technical display face that fits the mosaic identity.
  static const String display = 'Sora';

  /// Body family. Used for reading text, labels and controls.
  /// Inter: a neutral, highly legible UI face with clear numerals.
  static const String body = 'Inter';
}

/// Type scale for My Squad. Sizes, weights, line heights and tracking live
/// here so every screen uses the same rhythm.
class AppTypeScale {
  const AppTypeScale._();

  static const TextStyle displayLarge = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.06,
    letterSpacing: -0.9,
    color: AppColors.textPrimary,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -0.6,
    color: AppColors.textPrimary,
  );

  static const TextStyle displaySmall = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 25,
    fontWeight: FontWeight.w800,
    height: 1.12,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
  );

  static const TextStyle headlineLarge = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 23,
    fontWeight: FontWeight.w800,
    height: 1.16,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.3,
    color: AppColors.textPrimary,
  );

  static const TextStyle headlineSmall = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.24,
    letterSpacing: -0.2,
    color: AppColors.textPrimary,
  );

  static const TextStyle titleLarge = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    height: 1.26,
    letterSpacing: -0.1,
    color: AppColors.textPrimary,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.28,
    color: AppColors.textPrimary,
  );

  static const TextStyle titleSmall = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.textPrimary,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
    color: AppColors.textPrimary,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.42,
    color: AppColors.textSecondary,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    height: 1.38,
    color: AppColors.textSecondary,
  );

  static const TextStyle labelLarge = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
    color: AppColors.textPrimary,
  );

  static const TextStyle labelMedium = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    color: AppColors.textSecondary,
  );

  static const TextStyle labelSmall = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    color: AppColors.textSecondary,
  );

  static const TextTheme textTheme = TextTheme(
    displayLarge: displayLarge,
    displayMedium: displayMedium,
    displaySmall: displaySmall,
    headlineLarge: headlineLarge,
    headlineMedium: headlineMedium,
    headlineSmall: headlineSmall,
    titleLarge: titleLarge,
    titleMedium: titleMedium,
    titleSmall: titleSmall,
    bodyLarge: bodyLarge,
    bodyMedium: bodyMedium,
    bodySmall: bodySmall,
    labelLarge: labelLarge,
    labelMedium: labelMedium,
    labelSmall: labelSmall,
  );
}

/// Registers the bundled font licenses so they show in the app licenses page.
void registerAppFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final String inter = await rootBundle.loadString(
      'assets/fonts/licenses/Inter-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const <String>['Inter'], inter);

    final String sora = await rootBundle.loadString(
      'assets/fonts/licenses/Sora-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const <String>['Sora'], sora);

    final String manrope = await rootBundle.loadString(
      'assets/fonts/licenses/Manrope-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const <String>['Manrope'], manrope);
  });
}
