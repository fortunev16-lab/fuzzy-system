import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import '../utils/share_utils.dart';
import 'glass_mosaic_texture.dart';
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
    final BorderRadius radius = BorderRadius.circular(AppRadii.card + 2);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: AppGradients.panel,
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        boxShadow: AppElevation.level1,
      ),
      child: ClipRRect(
        borderRadius: radius,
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
            const Positioned.fill(
              child: GlassMosaicOverlay(
                variant: 4,
                theme: GlassMosaicTheme.cyanTeal,
                opacityMultiplier: 0.32,
                density: 0.55,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.orangeAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color:
                                AppColors.orangeAccent.withValues(alpha: 0.26),
                          ),
                        ),
                        child: const Icon(
                          Icons.local_fire_department_rounded,
                          color: AppColors.coralAccent,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${provider.streak}',
                                style: textTheme.displaySmall?.copyWith(
                                  fontSize: 30,
                                  height: 1.0,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                'day streak',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FutureBuilder<List<String>>(
                        future: _activeDatesFuture,
                        builder: (context, snapshot) {
                          final List<String> activeDates =
                              snapshot.data ?? const <String>[];
                          final int completed = _completedThisWeek(
                            activeDates: activeDates,
                            isActive: provider.isActive,
                          );
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.mintAccent.withValues(alpha: 0.12),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.pill),
                            ),
                            child: Text(
                              '$completed/7',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.mintAccent,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                              for (final _WeekDay day in days)
                                Expanded(
                                  child: _DayCell(day: day, loading: loading),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$completed of 7 days active this week',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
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
      ),
    );
  }

  static const List<String> _labels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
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
      days.add(_WeekDay(label: _labels[i], active: isToday, done: done));
    }
    return days;
  }

  int _completedThisWeek({
    required List<String> activeDates,
    required bool isActive,
  }) {
    final List<_WeekDay> days =
        _buildWeek(activeDates: activeDates, isActive: isActive);
    return days.where((_WeekDay d) => d.done).length;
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const SquadSkeleton(width: 28, height: 28, shape: BoxShape.circle)
          else
            AnimatedContainer(
              duration: reduce ? Duration.zero : AppMotion.medium,
              curve: AppMotion.easeOut,
              width: 28,
              height: 28,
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
                        size: 15,
                      )
                    : (day.done
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppColors.navySurface,
                            size: 15,
                          )
                        : const SizedBox.shrink()),
              ),
            ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              day.label.substring(0, 1),
              maxLines: 1,
              style: TextStyle(
                color: day.active
                    ? AppColors.mintAccent
                    : (day.done
                        ? AppColors.textSecondary
                        : AppColors.textMuted),
                fontSize: 10,
                fontWeight: day.active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
