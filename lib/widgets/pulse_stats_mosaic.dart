import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'tactile.dart';

/// Pulse block for the Hub: streak, weekly progress ring and a link to the
/// full weekly calendar on the Me tab. Tapping "View week" opens the Me tab.
class PulseStatsMosaic extends StatefulWidget {
  static final GlobalKey globalKey = GlobalKey();

  /// Opens the Me tab, where the full weekly streak calendar lives.
  final VoidCallback? onOpenProfile;

  PulseStatsMosaic({Key? key, this.onOpenProfile})
      : super(key: key ?? globalKey);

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
      mosaicOpacity: 0.34,
      rightSideOnly: true,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: FutureBuilder<List<String>>(
          future: _activeDatesFuture,
          builder: (context, snapshot) {
            final bool loading =
                snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData;
            final List<String> activeDates = snapshot.data ?? const <String>[];
            final int completed = _buildWeek(
              activeDates: activeDates,
              isActive: provider.isActive,
            ).where((bool done) => done).length;
            final String weekText = '$completed of 7 days active this week';

            return Semantics(
              container: true,
              label: 'Your pulse. ${provider.streak} day streak. $weekText.',
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.orangeAccent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: AppColors.orangeAccent.withValues(alpha: 0.26),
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
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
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
                                valueColor: AlwaysStoppedAnimation<Color>(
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
                  const SizedBox(width: 6),
                  TactilePressable(
                    onTap: widget.onOpenProfile,
                    enabled: widget.onOpenProfile != null,
                    spec: TactileSpec.subtle,
                    semanticLabel: 'View week on the Me tab',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View week',
                            style: TextStyle(
                              color: AppColors.cyanAccent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 1),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.cyanAccent,
                            size: 17,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<bool> _buildWeek({
    required List<String> activeDates,
    required bool isActive,
  }) {
    final DateTime now = DateTime.now();
    final int currentWeekday = now.weekday;
    final DateTime mondayDate = now.subtract(
      Duration(days: currentWeekday - 1),
    );
    final List<bool> days = [];
    for (int i = 0; i < 7; i++) {
      final DateTime dayDate = mondayDate.add(Duration(days: i));
      final String dateStr = dayDate.toIso8601String().substring(0, 10);
      final bool isToday = (i + 1) == currentWeekday;
      bool done = activeDates.contains(dateStr);
      if (isToday && isActive) {
        done = true;
      }
      days.add(done);
    }
    return days;
  }
}
