import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../providers/sync_provider.dart';
import '../services/app_sounds.dart';
import '../services/live_write.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';

/// In-app feedback form. Sends a short note to the app team.
Future<void> showAppFeedbackSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (_) => const _AppFeedbackSheet(),
  );
}

class _AppFeedbackSheet extends StatefulWidget {
  const _AppFeedbackSheet();

  @override
  State<_AppFeedbackSheet> createState() => _AppFeedbackSheetState();
}

class _AppFeedbackSheetState extends State<_AppFeedbackSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  static const int _maxLength = 600;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final String text = _controller.text.trim();
    if (text.length < 4) {
      setState(() => _error = 'Write a little more first.');
      return;
    }
    final SyncProvider provider = context.read<SyncProvider>();
    final String uid = await PulseAnalyticsService().getDeviceId();
    if (!mounted) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    final DatabaseReference ref = FirebaseDatabase.instance
        .ref('app_feedback')
        .push();
    try {
      await liveWrite<void>(
        (LiveWriteGuard guard) async {
          guard.ensureActive();
          await ref.set(<String, dynamic>{
            'text': text,
            'handle': provider.handle,
            'uid': uid,
            'version': '$kAppVersion+$kAppBuild',
            'createdAt': DateTime.now().millisecondsSinceEpoch,
          });
          guard.ensureActive();
        },
        revert: () async {
          await ref.remove();
        },
      );
      if (!mounted) return;
      final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
        context,
      );
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        const SnackBar(content: Text('Thanks. Your feedback was sent.')),
      );
      AppHaptics.success();
      AppSounds.cue(AppSound.success);
    } catch (error) {
      debugPrint('SYSLOG: App feedback failed: $error');
      AppHaptics.warning();
      AppSounds.cue(AppSound.error);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error =
            'Could not send your feedback. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool reduce = AppMotion.reduceMotion(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: MosaicTile(
            borderRadius: AppRadii.sheet,
            accent: AppColors.cyanAccent,
            baseColor: AppColors.cardSurface,
            elevation: 3,
            mosaicOpacity: 0.45,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'SEND FEEDBACK',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.cyanAccent,
                                fontSize: 10.5,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Help us improve My Squad',
                              style: textTheme.titleLarge?.copyWith(
                                fontSize: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _sending
                            ? null
                            : () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Found a bug, have an idea or want to say thanks? Write a short note.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.42,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    enabled: !_sending,
                    maxLength: _maxLength,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'What should we fix or add?',
                      counterStyle: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.coralAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SquadPrimaryButton(
                    label: 'Send feedback',
                    icon: Icons.send_rounded,
                    height: 48,
                    isLoading: _sending,
                    onPressed: _sending ? null : _send,
                  ),
                  if (!reduce) const SizedBox(height: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
