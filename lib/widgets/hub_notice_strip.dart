import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'squad_sheet.dart';
import 'tactile.dart';

/// Calm notice strip for the top of the Hub.
///
/// It replaces the old auto-scrolling pitch ticker. The strip shows one
/// notice at a time and never moves on its own, so it respects reduced
/// motion. Tapping it opens the full notices sheet.
class HubNoticeStrip extends StatefulWidget {
  const HubNoticeStrip({super.key});

  @override
  State<HubNoticeStrip> createState() => _HubNoticeStripState();
}

class _HubNoticeStripState extends State<HubNoticeStrip> {
  StreamSubscription<DatabaseEvent>? _sub;

  static const List<String> _fallbackNotices = <String>[
    'Share your project with the community from Explore.',
    'Finish all three daily quests for bonus points.',
    'Invite a friend and grow your squad.',
    'Open Collab to find a teammate or lend a skill.',
  ];

  List<String> _notices = List<String>.from(_fallbackNotices);

  @override
  void initState() {
    super.initState();
    try {
      final DatabaseReference db = FirebaseDatabase.instance.ref();
      _sub = db
          .child('config/marquee_announcements')
          .onValue
          .listen(
            (DatabaseEvent event) {
              final List<String> fetched = _read(event.snapshot);
              if (fetched.isNotEmpty) {
                if (mounted) setState(() => _notices = fetched);
              } else {
                _loadBackup(db);
              }
            },
            onError: (_) {
              if (mounted)
                setState(() => _notices = List<String>.from(_fallbackNotices));
            },
          );
    } catch (_) {}
  }

  void _loadBackup(DatabaseReference db) {
    db
        .child('marquee')
        .get()
        .then((DataSnapshot snapshot) {
          final List<String> fetched = _read(snapshot);
          if (!mounted) return;
          setState(() {
            _notices = fetched.isNotEmpty
                ? fetched
                : List<String>.from(_fallbackNotices);
          });
        })
        .catchError((_) {
          if (mounted) {
            setState(() => _notices = List<String>.from(_fallbackNotices));
          }
        });
  }

  List<String> _read(DataSnapshot snapshot) {
    final List<String> fetched = <String>[];
    if (!snapshot.exists || snapshot.value == null) return fetched;
    final dynamic rawVal = snapshot.value;
    void addItem(dynamic item) {
      if (item == null) return;
      if (item is Map) {
        final String text = (item['text'] ?? item['title'] ?? item.toString())
            .toString()
            .trim();
        if (text.isNotEmpty) fetched.add(text);
      } else {
        final String text = item.toString().trim();
        if (text.isNotEmpty) fetched.add(text);
      }
    }

    if (rawVal is List) {
      for (final dynamic item in rawVal) {
        addItem(item);
      }
    } else if (rawVal is Map) {
      for (final dynamic val in rawVal.values) {
        addItem(val);
      }
    } else if (rawVal is String && rawVal.trim().isNotEmpty) {
      fetched.add(rawVal.trim());
    }
    return fetched;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _openNotices() {
    showSquadSheet<void>(
      context: context,
      builder: (_) => _NoticesSheet(notices: _notices),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_notices.isEmpty) return const SizedBox.shrink();
    final String first = _notices.first;
    return Semantics(
      button: true,
      label: 'Notices. $first',
      hint: 'Double tap to see all notices',
      excludeSemantics: true,
      child: TactilePressable(
        onTap: _openNotices,
        spec: TactileSpec.soft,
        provideSemantics: false,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF122A33), Color(0xFF111B2B)],
            ),
            border: Border.all(
              color: AppColors.mintAccent.withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.only(left: 8, right: 10),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.mintAccent.withValues(alpha: 0.14),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: AppColors.mintAccent,
                  size: 14,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Text(
                'NOTICES',
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  color: AppColors.mintAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticesSheet extends StatelessWidget {
  final List<String> notices;

  const _NoticesSheet({required this.notices});

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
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
                              'NOTICES',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.mintAccent,
                                fontSize: 10.5,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Community notices',
                              style: textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close notices',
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
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                    itemCount: notices.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(AppRadii.chip),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.campaign_rounded,
                              color: AppColors.mintAccent,
                              size: 17,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                notices[index],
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
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
