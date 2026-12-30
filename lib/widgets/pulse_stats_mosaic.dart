import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'tactile.dart';

/// Foldable pulse block for the Hub: streak, weekly activity strip and the
/// share entry. The header shows the streak and the week count. Tap it to
/// open or close the week strip. Open state is kept between visits.
class PulseStatsMosaic extends StatefulWidget {
  static final GlobalKey globalKey = GlobalKey();

  PulseStatsMosaic({Key? key}) : super(key: key ?? globalKey);

  @override
  State<PulseStatsMosaic> createState() => _PulseStatsMosaicState();
}

class _PulseStatsMosaicState extends State<PulseStatsMosaic> {
  static const String _openKey = 'hub_pulse_open_v1';

  late Future<List<String>> _activeDatesFuture;
  SyncProvider? _provider;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _loadOpenState();
  }

  Future<void> _loadOpenState() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool saved = prefs.getBool(_openKey) ?? false;
      if (mounted && saved != _open) setState(() => _open = saved);
    } catch (_) {}
  }

  void _toggle() {
    final bool next = !_open;
    setState(() => _open = next);
    SharedPreferences.getInstance()
        .then((SharedPreferences prefs) => prefs.setBool(_openKey, next))
        .catchError((_) => false);
  }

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
    final bool reduce = AppMotion.reduceMotion(context);

    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicVariant: 4,
      mosaicOpacity: 0.34,
      rightSideOnly: true,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
        child: FutureBuilder<List<String>>(
          future: _activeDatesFuture,
          builder: (context, snapshot) {
            final bool loading =
                snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData;
            final List<String> activeDates = snapshot.data ?? const <String>[];
            final List<_WeekDay> days = _buildWeek(
              activeDates: activeDates,
              isActive: provider.isActive,
            );
            final int completed = days.where((_WeekDay d) => d.done).length;
            final String weekText = '$completed of 7 days active this week';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  expanded: _open,
                  label:
                      'Your pulse. ${provider.streak} day streak. $weekText.',
                  hint: _open
                      ? 'Double tap to close the week'
                      : 'Double tap to open the week',
                  excludeSemantics: true,
                  onTap: _toggle,
                  child: TactilePressable(
                    onTap: _toggle,
                    spec: TactileSpec.subtle,
                    provideSemantics: false,
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.orangeAccent.withValues(
                              alpha: 0.13,
                            ),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: AppColors.orangeAccent.withValues(
                                alpha: 0.26,
                              ),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'YOUR PULSE',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.cyanAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 1),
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
                                      style: textTheme.displaySmall?.copyWith(
                                        fontSize: 26,
                                        height: 1.05,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'day streak',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (loading)
                          const SquadSkeleton(
                            width: 42,
                            height: 42,
                            shape: BoxShape.circle,
                          )
                        else
                          Semantics(
                            label: weekText,
                            excludeSemantics: true,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned.fill(
                                    child: CircularProgressIndicator(
                                      value: completed / 7,
                                      strokeWidth: 4.2,
                                      strokeCap: StrokeCap.round,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.08,
                                      ),
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                            AppColors.mintAccent,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    '$completed/7',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.mintAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _open ? 0.5 : 0,
                          duration: reduce ? Duration.zero : AppMotion.base,
                          curve: AppMotion.standard,
                          child: const Icon(
                            Icons.expand_more_rounded,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  duration: reduce ? Duration.zero : AppMotion.base,
                  sizeCurve: Curves.easeOutCubic,
                  firstCurve: Curves.easeIn,
                  secondCurve: Curves.easeOut,
                  crossFadeState: _open
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  alignment: Alignment.topCenter,
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          loading ? 'Loading your week...' : weekText,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11.8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final _WeekDay day in days)
                              Expanded(
                                child: _DayCell(day: day, loading: loading),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Open the app each day to keep your streak.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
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
    final DateTime mondayDate = now.subtract(
      Duration(days: currentWeekday - 1),
    );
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
              const SquadSkeleton(width: 30, height: 30, shape: BoxShape.circle)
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
                ),
                child: Center(
                  child: day.active
                      ? const Icon(
                          Icons.local_fire_department_rounded,
                          color: AppColors.coralAccent,
                          size: 16,
                        )
                      : (day.done
                            ? Icon(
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
                  fontSize: 10.5,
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
