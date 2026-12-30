import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'widgets/premium_gradient_card.dart';
import 'widgets/squad_sheet.dart';

/// App version shown in the Me tab.
/// Keep these values in step with `version:` in pubspec.yaml.
const String kAppVersion = '7.6.0';
const int kAppBuild = 76;

/// Opens a short in-app Terms of use sheet.
Future<void> showTermsSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (sheetContext) => const _InfoSheet(
      eyebrow: 'TERMS OF USE',
      title: 'Community and technical terms',
      subtitle: 'My Squad',
      children: [
        _PlainTermSection(
          title: '1. Build your community',
          body:
              'My Squad helps creators connect, keep daily streaks and share their projects.',
        ),
        _PlainTermSection(
          title: '2. Streaks and features',
          body:
              'Keep your streak active to show your presence and to feature work in the Spotlight.',
        ),
        _PlainTermSection(
          title: '3. Age and eligibility',
          body:
              'You must be 18 or older, or have a parent or guardian consent, to connect.',
        ),
        _PlainTermSection(
          title: '4. Bandwidth sharing',
          body:
              'My Squad is free because a connected device can share unused internet bandwidth. You can disconnect at any time.',
        ),
        _PlainTermSection(
          title: '5. Private and encrypted',
          body:
              'Network routing is encrypted. Your files, photos, contacts and browsing history are not read or stored.',
        ),
      ],
    ),
  );
}

class _PlainTermSection extends StatelessWidget {
  final String title;
  final String body;

  const _PlainTermSection({
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSheet extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const _InfoSheet({
    required this.eyebrow,
    required this.title,
    required this.children,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.82,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.sheet),
              ),
              child: PremiumGradientCard(
                category: PremiumCardCategory.communityInvite,
                borderRadius: AppRadii.sheet,
                enablePressScale: false,
                padding: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  eyebrow,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: AppColors.cyanAccent,
                                    fontSize: 10.5,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  style: textTheme.titleLarge?.copyWith(
                                    fontSize: 20,
                                  ),
                                ),
                                if (subtitle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle!,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: children,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
