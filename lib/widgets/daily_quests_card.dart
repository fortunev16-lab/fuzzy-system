import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_sounds.dart';
import '../services/quest_service.dart';
import '../theme/app_theme.dart';
import 'mosaic_tile.dart';
import 'tactile.dart';

class _QuestVisual {
  final IconData icon;
  final Color color;

  const _QuestVisual(this.icon, this.color);
}

_QuestVisual _visualFor(String questId) {
  switch (questId) {
    case 'checkin':
      return const _QuestVisual(Icons.today_rounded, AppColors.coralAccent);
    case 'rate':
      return const _QuestVisual(Icons.star_rounded, AppColors.goldAccent);
    case 'share':
      return _QuestVisual(Icons.ios_share_rounded, AppColors.cyanAccent);
    case 'feedback':
      return _QuestVisual(
        Icons.rate_review_rounded,
        AppColors.purpleAccent,
      );
    default:
      return _QuestVisual(Icons.explore_rounded, AppColors.mintAccent);
  }
}

/// Daily quests card for the Squad tab. Three small missions a day and the
/// member's Squad Points. Stays folded to one slim row until opened. Calm and
/// optional: no popups, no nagging.
class DailyQuestsCard extends StatefulWidget {
  const DailyQuestsCard({super.key});

  @override
  State<DailyQuestsCard> createState() => _DailyQuestsCardState();
}

class _DailyQuestsCardState extends State<DailyQuestsCard>
    with WidgetsBindingObserver {
  static const String _openKey = 'daily_quests_open_v1';

  bool _open = false;
  bool _wasAllDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wasAllDone = QuestService.instance.allDoneToday;
    QuestService.instance.addListener(_onQuestsChanged);
    unawaited(QuestService.instance.ensureStarted());
    _loadOpenState();
  }

  /// A short chime when the last quest of the day lands.
  void _onQuestsChanged() {
    final bool allDone = QuestService.instance.allDoneToday;
    if (allDone && !_wasAllDone) AppSounds.cue(AppSound.milestone);
    _wasAllDone = allDone;
  }

  Future<void> _loadOpenState() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool saved = prefs.getBool(_openKey) ?? false;
      if (mounted && saved != _open) setState(() => _open = saved);
    } catch (_) {}
  }

  @override
  void dispose() {
    QuestService.instance.removeListener(_onQuestsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back on a new day marks the fresh check-in quest.
    if (state == AppLifecycleState.resumed) {
      unawaited(QuestService.instance.ensureStarted());
    }
  }

  void _toggle() {
    final bool next = !_open;
    setState(() => _open = next);
    SharedPreferences.getInstance()
        .then((SharedPreferences prefs) => prefs.setBool(_openKey, next))
        .catchError((_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool reduce = AppMotion.reduceMotion(context);
    final Duration motion = reduce ? Duration.zero : AppMotion.base;
    return ListenableBuilder(
      listenable: QuestService.instance,
      builder: (context, _) {
        final QuestService service = QuestService.instance;
        final List<QuestDef> quests = service.todayQuests;
        final bool allDone = service.allDoneToday;
        final int doneCount =
            quests.where((QuestDef quest) => service.isDone(quest.id)).length;
        final QuestLevel level = service.level;
        final QuestLevel? next = service.nextLevel;
        final String summary = _open
            ? 'Small wins today'
            : (allDone
                ? 'All three done today'
                : '$doneCount of ${quests.length} done today');
        return MosaicTile(
          borderRadius: AppRadii.card,
          elevation: 1,
          accent: AppColors.goldAccent,
          mosaicVariant: 3,
          mosaicOpacity: 0.38,
          rightSideOnly: true,
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                expanded: _open,
                label: 'Daily quests. $summary. ${service.points} points.',
                hint: _open
                    ? 'Double tap to close the quests'
                    : 'Double tap to open the quests',
                excludeSemantics: true,
                onTap: _toggle,
                child: TactilePressable(
                  onTap: _toggle,
                  spec: TactileSpec.subtle,
                  provideSemantics: false,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.goldAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.goldAccent.withValues(alpha: 0.24),
                          ),
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          color: AppColors.amberSoft,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'DAILY QUESTS',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.goldAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                for (int i = 0; i < quests.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 4),
                                  Container(
                                    width: 20,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: service.isDone(quests[i].id)
                                          ? (allDone
                                              ? AppColors.mintAccent
                                              : AppColors.goldAccent)
                                          : Colors.white.withValues(
                                              alpha: 0.10,
                                            ),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: AppColors.goldAccent.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              color: AppColors.amberSoft,
                              size: 14,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${service.points} pts',
                              style: const TextStyle(
                                color: AppColors.amberSoft,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: motion,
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
              AnimatedSize(
                duration: motion,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: !_open
                    ? const SizedBox(width: double.infinity, height: 0)
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < quests.length; i++) ...[
                              if (i > 0) const SizedBox(height: 6),
                              _QuestRow(
                                quest: quests[i],
                                done: service.isDone(quests[i].id),
                                visual: _visualFor(quests[i].id),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  allDone
                                      ? Icons.check_circle_rounded
                                      : Icons.auto_awesome_rounded,
                                  size: 14,
                                  color: allDone
                                      ? AppColors.mintAccent
                                      : AppColors.textMuted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    allDone
                                        ? 'All three done. Bonus +${QuestService.allDoneBonus} pts added.'
                                        : 'Finish all three for a +${QuestService.allDoneBonus} bonus.',
                                    style: TextStyle(
                                      color: allDone
                                          ? AppColors.mintAccent
                                          : AppColors.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: allDone
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                11,
                                10,
                                11,
                                11,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.035),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.chip,
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.06),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.military_tech_rounded,
                                        color: AppColors.amberSoft,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Level ${level.number} · ${level.title}',
                                        style: const TextStyle(
                                          color: AppColors.amberSoft,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        next == null
                                            ? 'Top level'
                                            : '${(next.minPoints - service.points).clamp(0, 999999)} pts to ${next.title}',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(5),
                                    child: LinearProgressIndicator(
                                      value: service.levelProgress,
                                      minHeight: 6,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.07,
                                      ),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        AppColors.amberSoft,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  const Text(
                                    'Points unlock your level. Your level shows next to your name on the leaderboard.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5,
                                      height: 1.35,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Divider(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                            const SizedBox(height: 10),
                            _WeekStrip(service: service),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WeekStrip extends StatelessWidget {
  final QuestService service;

  const _WeekStrip({required this.service});

  static const List<String> _letters = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'LAST 7 DAYS',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 7),
        Row(
          children: List<Widget>.generate(7, (int i) {
            final DateTime day = today.subtract(Duration(days: 6 - i));
            return Expanded(
              child: _DayColumn(
                letter: _letters[day.weekday - 1],
                count: service.completedOn(day),
                isToday: i == 6,
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _DayColumn extends StatelessWidget {
  final String letter;
  final int count;
  final bool isToday;

  const _DayColumn({
    required this.letter,
    required this.count,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final int done = count.clamp(0, 3);
    return Semantics(
      label: '$done of 3 quests done${isToday ? ' today' : ''}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            Container(
              width: 16,
              height: 4,
              decoration: BoxDecoration(
                color: i >= 3 - done
                    ? (done >= 3 ? AppColors.mintAccent : AppColors.goldAccent)
                    : Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
          const SizedBox(height: 5),
          Text(
            letter,
            style: TextStyle(
              color: isToday ? AppColors.textPrimary : AppColors.textMuted,
              fontSize: 11,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestRow extends StatelessWidget {
  final QuestDef quest;
  final bool done;
  final _QuestVisual visual;

  const _QuestRow({
    required this.quest,
    required this.done,
    required this.visual,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    return Semantics(
      label: done
          ? '${quest.title}. Done. Plus ${quest.points} points.'
          : '${quest.title}. ${quest.subtitle}. Plus ${quest.points} points.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: done ? 0.03 : 0.045),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(
            color: done
                ? AppColors.mintAccent.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: visual.color.withValues(alpha: done ? 0.08 : 0.13),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: visual.color.withValues(alpha: done ? 0.18 : 0.26),
                ),
              ),
              child: Icon(
                visual.icon,
                color: visual.color.withValues(alpha: done ? 0.6 : 1.0),
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    quest.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: done
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    quest.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: reduce ? Duration.zero : AppMotion.fast,
              child: done
                  ? Icon(
                      Icons.check_circle_rounded,
                      key: ValueKey<String>('done'),
                      color: AppColors.mintAccent,
                      size: 20,
                    )
                  : Text(
                      '+${quest.points}',
                      key: const ValueKey<String>('points'),
                      style: const TextStyle(
                        color: AppColors.amberSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
