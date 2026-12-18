import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/app_theme.dart';
import 'premium_gradient_card.dart';
import 'squad_button.dart';
import 'squad_dialog_shell.dart';

class PulseWelcomeDialog extends StatefulWidget {
  final VoidCallback onProceed;
  final String referralCode;
  const PulseWelcomeDialog({
    super.key,
    required this.onProceed,
    required this.referralCode,
  });

  @override
  State<PulseWelcomeDialog> createState() => _PulseWelcomeDialogState();
}

class _PulseWelcomeDialogState extends State<PulseWelcomeDialog> {
  static const List<String> _messages = [
    "Yo, ssup Bro! 👊",
    "Major thanks for jumping in to support the squad. You're a real one!",
    "The Wave is real! 🚀 People are joining every second.",
    "Be a total MVP: Invite 5 buddies to build our squad network together! 📈",
    "Stay active. Stay connected. Let's build this movement together. 🎁",
  ];

  Timer? _timer;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _startSequence();
  }

  void _startSequence() {
    _timer = Timer.periodic(const Duration(milliseconds: 1800), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_step >= _messages.length) {
        timer.cancel();
        return;
      }
      setState(() => _step++);
    });
  }

  void _skipIntro() {
    _timer?.cancel();
    if (mounted && _step < _messages.length) {
      setState(() => _step = _messages.length);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _shareWithSquad() {
    final String message =
        "Yo! 👊 I'm part of the My Squad community. Join me, use my code: ${widget.referralCode} and let's build together! 🚀\n\nDownload here: https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk";
    Share.share(message);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Size size = MediaQuery.sizeOf(context);
    final bool isLandscape = size.width > size.height || size.height < 500;
    final bool reduce = AppMotion.reduceMotion(context);

    return SquadDialogShell(
      category: PremiumCardCategory.communityInvite,
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? AppSpacing.xl : 26,
        vertical: isLandscape ? 18 : 26,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(isLandscape ? 10 : AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.cyanAccent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.cyanAccent.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.iceCyan,
                size: isLandscape ? 28 : 34,
              ),
            ),
            if (!isLandscape) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'MY SQUAD',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.iceCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                ),
              ),
            ],
            SizedBox(height: isLandscape ? AppSpacing.sm : AppSpacing.md),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: isLandscape ? 56 : 90),
              child: Center(
                child: AnimatedSwitcher(
                  duration: reduce ? Duration.zero : AppMotion.medium,
                  transitionBuilder: (Widget child, Animation<double> anim) {
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    _step == 0 ? 'Hang tight...' : _messages[_step - 1],
                    key: ValueKey<int>(_step),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isLandscape ? 15 : 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.38,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.md : AppSpacing.lg),
            AnimatedSwitcher(
              duration: reduce ? Duration.zero : AppMotion.medium,
              child: _step < _messages.length
                  ? Column(
                      key: const ValueKey<String>('progress'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            minHeight: 5,
                            value: _step / _messages.length,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.10),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.cyanAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(
                          onPressed: _skipIntro,
                          child: Text(
                            'Skip intro',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey<String>('actions'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SquadPrimaryButton(
                          label: 'Share with the Squad',
                          icon: Icons.ios_share_rounded,
                          height: isLandscape ? 48 : 52,
                          onPressed: _shareWithSquad,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextButton(
                          onPressed: widget.onProceed,
                          child: Text(
                            "Let's get it",
                            style: textTheme.titleSmall?.copyWith(
                              fontSize: isLandscape ? 13 : 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
