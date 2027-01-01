import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import 'mosaic_tile.dart';

/// This week's streak calendar on the Me tab. One circle per day, Monday to
/// Sunday. Filled circles are days with an app open; a ring marks today.
class WeeklyStreakCalendar extends StatefulWidget {
  const WeeklyStreakCalendar({super.key});

  @override
  State<WeeklyStreakCalendar> createState() => _WeeklyStreakCalendarState();
}

class _WeeklyStreakCalendarState extends State<WeeklyStreakCalendar> {
  Set<String> _active = <String>{};

  static const List<String> _letters = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S'
  ];

  static String _dateKey(DateTime day) {
    final String month = day.month.toString().padLeft(2, '0');
    final String date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<String> dates =
          await context.read<SyncProvider>().getActiveDates();
      if (!mounted) return;
      setState(() => _active = dates.toSet());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final int streak = context.watch<SyncProvider>().streak;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime monday = today.subtract(Duration(days: today.weekday - 1));
    int activeCount = 0;
    final List<Widget> cells = <Widget>[];
    for (int i = 0; i < 7; i++) {
      final DateTime day = monday.add(Duration(days: i));
      final bool done = _active.contains(_dateKey(day));
      if (done) activeCount++;
      cells.add(
        Expanded(
          child: _DayCell(
            letter: _letters[i],
            done: done,
            isToday: day == today,
            isFuture: day.isAfter(today),
          ),
        ),
      );
    }

    final String helper;
    if (activeCount == 0) {
      helper = 'Open the app each day to start your week.';
    } else if (activeCount == 7) {
      helper = 'All 7 days active this week. Great work.';
    } else {
      helper =
          '$activeCount of 7 days active this week. Come back tomorrow to keep it going.';
    }

    return MosaicTile(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      borderRadius: AppRadii.cardSmall,
      elevation: 1,
      accent: AppColors.mintAccent,
      mosaicOpacity: 0.35,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                color: AppColors.mintAccent,
                size: 16,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'THIS WEEK',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$streak day${streak == 1 ? '' : 's'} streak',
                maxLines: 1,
                style: const TextStyle(
                  color: AppColors.orangeAccent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: cells),
          const SizedBox(height: 10),
          Text(
            helper,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final String letter;
  final bool done;
  final bool isToday;
  final bool isFuture;

  const _DayCell({
    required this.letter,
    required this.done,
    required this.isToday,
    required this.isFuture,
  });

  @override
  Widget build(BuildContext context) {
    final Color borderColor = isToday
        ? AppColors.cyanAccent
        : (done
            ? AppColors.mintAccent.withValues(alpha: 0.45)
            : Colors.white.withValues(alpha: 0.10));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          letter,
          style: TextStyle(
            color: isToday ? AppColors.cyanAccent : AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? AppColors.mintAccent
                : AppColors.surfaceRaised
                    .withValues(alpha: isFuture ? 0.30 : 0.55),
            border: Border.all(color: borderColor, width: isToday ? 1.8 : 1.0),
          ),
          child: done
              ? const Icon(
                  Icons.check_rounded,
                  color: AppColors.onAccent,
                  size: 17,
                )
              : null,
        ),
      ],
    );
  }
}
