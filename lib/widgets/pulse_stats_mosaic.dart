import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import '../utils/share_utils.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'squad_button.dart';

/// Compact community pulse block: streak, weekly activity strip and share
/// action in one card. It replaces the old giant pulse card, the two stat
/// cards and the separate weekly tracker.
///
/// All values keep their original source and meaning: the streak comes from
/// [SyncProvider.streak], the week strip uses [SyncProvider.getActiveDates]
/// and the current day counts as done when the user is active.
class PulseStatsMosaic extends StatefulWidget {
  const PulseStatsMosaic({super.key});

  @override
  State<PulseStatsMosaic> createState() => _PulseStatsMosaicState();
}

class _PulseStatsMosaicState extends State<PulseStatsMosaic> {
  late Future<List<String>> _activeDatesFuture;
  SyncProvider? _provider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final SyncProvider provider = context.watch<SyncProvider>();
    if (_provider == null) {
      _provider = provider;
      _activeDatesFuture = provider.getActiveDates();
    } else if (!identical(_provider, provider) ||
        _provider!.isActive != provider.isActive ||
        _provider!.streak != provider.streak) {
      _provider = provider;
      _activeDatesFuture = provider.getActiveDates();
    }
  }

  @override
  Widget build(BuildContext context) {
    final SyncProvider provider = context.watch<SyncProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicVariant: 4,
      mosaicOpacity: 0.38,
      rightSideOnly: true,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            left: -50,
            top: -60,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.cyanAccent.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'YOUR PULSE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.cyanAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    SquadIconButton(
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareSquadApp(provider),
                      tooltip: 'Share My Squad',
                      iconSize: 17,
                      iconColor: AppColors.textPrimary,
                      background: Colors.white.withValues(alpha: 0.08),
                      borderColor: AppColors.glassBorder,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FutureBuilder<List<String>>(
                  future: _activeDatesFuture,
                  builder: (context, snapshot) {
                    final bool loading =
                        snapshot.connectionState == ConnectionState.waiting &&
                            !snapshot.hasData;
                    final List<String> activeDates =
                        snapshot.data ?? const <String>[];
                    final List<_WeekDay> days = _buildWeek(
                      activeDates: activeDates,
                      isActive: provider.isActive,
                    );
                    final int completed =
                        days.where((_WeekDay d) => d.done).length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color:
                                    AppColors.orangeAccent.withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.orangeAccent
                                      .withValues(alpha: 0.26),
                                ),
                              ),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                color: AppColors.coralAccent,
                                size: 23,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${provider.streak}',
                                          style:
                                              textTheme.displaySmall?.copyWith(
                                            fontSize: 31,
                                            height: 1.0,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          'day streak',
                                          style:
                                              textTheme.bodyMedium?.copyWith(
                                            color: AppColors.textSecondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  if (loading)
                                    const SquadSkeleton(
                                      width: 130,
                                      height: 10,
                                      borderRadius: 5,
                                    )
                                  else
                                    Text(
                                      '$completed of 7 days active this week',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (loading)
                              const SquadSkeleton(
                                width: 44,
                                height: 44,
                                shape: BoxShape.circle,
                              )
                            else
                              Semantics(
                                label:
                                    '$completed of 7 days active this week',
                                excludeSemantics: true,
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: CircularProgressIndicator(
                                          value: completed / 7,
                                          strokeWidth: 4.5,
                                          strokeCap: StrokeCap.round,
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.08),
                                          valueColor:
                                              const AlwaysStoppedAnimation<Color>(
                                            AppColors.mintAccent,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$completed/7',
                                        style:
                                            textTheme.labelSmall?.copyWith(
                                          color: AppColors.mintAccent,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(width: 12),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Row(
                            children: [
                              for (final _WeekDay day in days)
                                Expanded(
                                  child: _DayCell(day: day, loading: loading),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const List<String> _labels = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  List<_WeekDay> _buildWeek({
    required List<String> activeDates,
    required bool isActive,
  }) {
    final DateTime now = DateTime.now();
    final int currentWeekday = now.weekday;
    final DateTime mondayDate =
        now.subtract(Duration(days: currentWeekday - 1));
    final List<_WeekDay> days = [];
    for (int i = 0; i < 7; i++) {
      final DateTime dayDate = mondayDate.add(Duration(days: i));
      final String dateStr = dayDate.toIso8601String().substring(0, 10);
      final bool isToday = (i + 1) == currentWeekday;
      bool done = activeDates.contains(dateStr);
      if (isToday && isActive) {
        done = true;
      }
      days.add(_WeekDay(
        label: _labels[i],
        active: isToday,
        done: done,
      ));
    }
    return days;
  }

}

class _WeekDay {
  final String label;
  final bool active;
  final bool done;

  const _WeekDay({
    required this.label,
    required this.active,
    required this.done,
  });
}

class _DayCell extends StatelessWidget {
  final _WeekDay day;
  final bool loading;

  const _DayCell({required this.day, required this.loading});

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final Color fill = day.active
        ? AppColors.surfaceRaised
        : (day.done
            ? AppColors.mintAccent
            : Colors.white.withValues(alpha: 0.05));
    final Color borderColor = day.active
        ? AppColors.mintAccent
        : (day.done
            ? AppColors.mintAccent
            : Colors.white.withValues(alpha: 0.10));

    final String state = day.active
        ? (day.done ? 'today, active' : 'today, not active yet')
        : (day.done ? 'active' : 'not active');

    return Semantics(
      label: '${day.label}: $state',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const SquadSkeleton(
                width: 30,
                height: 30,
                shape: BoxShape.circle,
              )
            else
              AnimatedContainer(
                duration: reduce ? Duration.zero : AppMotion.medium,
                curve: AppMotion.easeOut,
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: day.active ? 1.8 : 1.0,
                  ),
                  boxShadow: day.done && !day.active
                      ? [
                          BoxShadow(
                            color: AppColors.mintAccent.withValues(alpha: 0.22),
                            blurRadius: 8,
                            spreadRadius: -2,
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: day.active
                      ? const Icon(
                          Icons.local_fire_department_rounded,
                          color: AppColors.coralAccent,
                          size: 16,
                        )
                      : (day.done
                          ? const Icon(
                              Icons.check_rounded,
                              color: AppColors.navySurface,
                              size: 16,
                            )
                          : const SizedBox.shrink()),
                ),
              ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                day.label.substring(0, 3),
                maxLines: 1,
                style: TextStyle(
                  color: day.active
                      ? AppColors.mintAccent
                      : (day.done
                          ? AppColors.textSecondary
                          : AppColors.textMuted),
                  fontSize: 9.5,
                  fontWeight: day.active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
