import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/app_theme.dart';
import 'widgets/squad_sheet.dart';

/// App version shown in the Me tab and in "What's new".
/// Keep these values in step with `version:` in pubspec.yaml.
const String kAppVersion = '7.6.0';
const int kAppBuild = 76;

/// Short list of changes in this release.
const List<String> kReleaseNotes = <String>[
  'Faster screens: taps and swipes respond at once, saves follow in the background.',
  'The Hub is calmer: one notice strip, a smaller spotlight and a foldable pulse card.',
  'Explore has one listings grid, lighter category chips and cleaner project details.',
  'The Squad tab opens on the board, with simpler rows that open a member card.',
  'The Collab board has a clearer filter, a post detail sheet and full text.',
  'The Me tab shows the real version, in-app terms and a feedback form.',
  'Readability, touch size and offline warnings are improved across the app.',
];

const String _whatsNewSeenKey = 'whats_new_seen_version';

/// Opens the "What's new" sheet.
Future<void> showWhatsNewSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (sheetContext) => _InfoSheet(
      eyebrow: 'RELEASE NOTES',
      title: "What's new",
      subtitle: 'Version $kAppVersion ($kAppBuild)',
      children: [
        for (final String note in kReleaseNotes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.mintAccent,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    note,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      height: 1.42,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Shows the "What's new" sheet once after the app updates.
Future<void> maybeShowWhatsNew(BuildContext context) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String seen = prefs.getString(_whatsNewSeenKey) ?? '';
    if (seen == kAppVersion) return;
    await prefs.setString(_whatsNewSeenKey, kAppVersion);
    if (!context.mounted) return;
    await showWhatsNewSheet(context);
  } catch (_) {}
}

/// Opens a short in-app Terms of use sheet.
Future<void> showTermsSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (sheetContext) => const _InfoSheet(
      eyebrow: 'TERMS OF USE',
      title: 'Community and technical terms',
      subtitle: 'My Squad',
      children: [
        _TermBlock(
          icon: Icons.groups_rounded,
          title: 'Build your community',
          body:
              'My Squad helps creators connect, keep daily streaks and share their projects.',
        ),
        _TermBlock(
          icon: Icons.local_fire_department_rounded,
          title: 'Streaks and features',
          body:
              'Keep your streak active to show your presence and to feature work in the Spotlight.',
        ),
        _TermBlock(
          icon: Icons.wifi_tethering_rounded,
          title: 'Bandwidth sharing',
          body:
              'My Squad is free because a connected device can share unused internet bandwidth. You can disconnect at any time.',
        ),
        _TermBlock(
          icon: Icons.verified_user_rounded,
          title: 'Age and eligibility',
          body:
              'You must be 18 or older, or have a parent or guardian consent, to connect.',
        ),
        _TermBlock(
          icon: Icons.security_rounded,
          title: 'Private and encrypted',
          body:
              'Network routing is encrypted. Your files, photos, contacts and browsing history are not read or stored.',
        ),
      ],
    ),
  );
}

class _TermBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _TermBlock({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.cyanAccent, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    body,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.42,
                    ),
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
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.sheet),
                ),
                border: Border.all(color: AppColors.glassBorder),
              ),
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
    );
  }
}
