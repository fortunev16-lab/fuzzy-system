import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// Calm notice strip for the top of the Hub.
///
/// Notices play one at a time in a smooth loop. Each notice stays long enough
/// to read in full, then slides away to the next one. Tapping does nothing.
class HubNoticeStrip extends StatefulWidget {
  const HubNoticeStrip({super.key});

  @override
  State<HubNoticeStrip> createState() => _HubNoticeStripState();
}

class _HubNoticeStripState extends State<HubNoticeStrip> {
  StreamSubscription<DatabaseEvent>? _sub;
  Timer? _timer;
  int _index = 0;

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
    _scheduleNext();
    try {
      final DatabaseReference db = FirebaseDatabase.instance.ref();
      _sub = db
          .child('config/marquee_announcements')
          .onValue
          .listen(
            (DatabaseEvent event) {
              final List<String> fetched = _read(event.snapshot);
              if (fetched.isNotEmpty) {
                _setNotices(fetched);
              } else {
                _loadBackup(db);
              }
            },
            onError: (_) => _setNotices(_fallbackNotices),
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
          _setNotices(fetched.isNotEmpty ? fetched : _fallbackNotices);
        })
        .catchError((_) {
          _setNotices(_fallbackNotices);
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

  void _setNotices(List<String> next) {
    if (!mounted) return;
    if (_sameNotices(_notices, next)) return;
    setState(() {
      _notices = List<String>.from(next);
      _index = 0;
    });
    _scheduleNext();
  }

  bool _sameNotices(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Longer notices stay up longer so they can be read in full.
  Duration _dwellFor(String text) {
    final int ms = (2500 + text.length * 55).clamp(4500, 12000);
    return Duration(milliseconds: ms);
  }

  void _scheduleNext() {
    _timer?.cancel();
    if (!mounted || _notices.length <= 1) return;
    final String current = _notices[_index % _notices.length];
    _timer = Timer(_dwellFor(current), () {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % _notices.length);
      _scheduleNext();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_notices.isEmpty) return const SizedBox.shrink();
    final int safeIndex = _index % _notices.length;
    final String current = _notices[safeIndex];
    final bool reduce = AppMotion.reduceMotion(context);
    // Two lines must fit at the user's text size, including large system text.
    final double lineHeight =
        MediaQuery.textScalerOf(context).scale(12) * 1.2;
    final double noticeHeight = (lineHeight * 2).ceilToDouble() + 2;

    return Container(
      constraints: const BoxConstraints(minHeight: 44),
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
      padding: const EdgeInsets.only(left: 8, right: 12, top: 5, bottom: 5),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.mintAccent.withValues(alpha: 0.14),
            ),
            child: Icon(
              Icons.campaign_rounded,
              color: AppColors.mintAccent,
              size: 14,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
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
            child: SizedBox(
              height: noticeHeight,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (Widget? currentChild, List<Widget> previous) {
                    return Stack(
                      alignment: Alignment.centerLeft,
                      children: <Widget>[
                        ...previous,
                        if (currentChild != null) currentChild,
                      ],
                    );
                  },
                  transitionBuilder: (Widget child, Animation<double> anim) {
                    final Animation<Offset> slide = Tween<Offset>(
                      begin: const Offset(0, 0.55),
                      end: Offset.zero,
                    ).animate(anim);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: Align(
                    key: ValueKey<String>('$safeIndex-${current.hashCode}'),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      current,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
