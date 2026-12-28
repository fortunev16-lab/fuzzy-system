import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Slim app-wide chip that warns the user when Firebase is offline.
/// It ignores touches and stays out of the way when the connection is fine.
class OfflineChip extends StatefulWidget {
  const OfflineChip({super.key});

  @override
  State<OfflineChip> createState() => _OfflineChipState();
}

class _OfflineChipState extends State<OfflineChip> {
  StreamSubscription<DatabaseEvent>? _sub;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    try {
      _sub = FirebaseDatabase.instance
          .ref('.info/connected')
          .onValue
          .listen(
            (DatabaseEvent event) {
              final bool connected = event.snapshot.value == true;
              if (mounted && _offline == connected) {
                setState(() => _offline = !connected);
              }
            },
            onError: (_) {
              if (mounted && !_offline) setState(() => _offline = true);
            },
          );
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 6,
          left: 16,
          right: 16,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: AnimatedSlide(
            offset: _offline ? Offset.zero : const Offset(0, -1.4),
            duration: reduce ? Duration.zero : AppMotion.medium,
            curve: AppMotion.easeOut,
            child: AnimatedOpacity(
              opacity: _offline ? 1 : 0,
              duration: reduce ? Duration.zero : AppMotion.fast,
              child: Semantics(
                liveRegion: true,
                label: 'You are offline. Changes will not save.',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: AppColors.coralAccent.withValues(alpha: 0.45),
                    ),
                    boxShadow: AppElevation.level1,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        color: AppColors.coralAccent,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'You are offline. Changes will not save.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }
}
